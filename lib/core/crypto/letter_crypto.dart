// lib/core/crypto/letter_crypto.dart
//
// AES-256-GCM encryption for future-letter bodies.
//
// A future letter is written now and opened years from now, which rules out
// the Signal Double Ratchet used for chat: the ratchet advances continuously
// and deliberately destroys old key material, so a message sealed today would
// be undecryptable long before its unlock date. Letters therefore use one
// long-lived key per couple, held only on the two devices.
//
// This is the second of two independent layers. The first is server-side: the
// RLS policy in `20260807000004_future_letters_seal.sql` withholds the
// ciphertext entirely until `unlock_at`. The split matters — the key reaches
// the recipient's device when the letter is written, but the ciphertext does
// not arrive until the day it opens, so possession of either one alone opens
// nothing.
//
// DURABILITY LIMIT, deliberate and worth stating plainly: the key lives in
// device secure storage and is never escrowed to the server. If both spouses
// lose their devices between writing a letter and its unlock date, that letter
// is unreadable by anyone, permanently. The far more common
// single-device loss is recoverable: a device with no key makes a new one and
// sends it, and any device that receives a key it didn't have answers with the
// ones it holds (`ChatService`). No device ever drops a key.
import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import 'secure_store.dart';

final _algorithm = AesGcm.with256bits();

/// A sealed letter body: GCM ciphertext with its 16-byte tag appended, plus
/// the nonce it was sealed under.
///
/// The nonce is stored alongside the ciphertext (it is not secret); the key is
/// not, and never touches the row.
class SealedLetter {
  const SealedLetter({required this.nonce, required this.ciphertext});

  final Uint8List nonce;
  final Uint8List ciphertext;

  /// Wire form written to `future_letters.body_ciphertext`: the 12-byte nonce
  /// followed by the ciphertext, so one column carries both and they can never
  /// be separated in storage.
  Uint8List toBytes() {
    final out = Uint8List(nonce.length + ciphertext.length)
      ..setAll(0, nonce)
      ..setAll(nonce.length, ciphertext);
    return out;
  }

  /// Parses [bytes] written by [toBytes]. Throws [FormatException] when the
  /// blob is too short to contain a nonce and a GCM tag, rather than returning
  /// something that would fail confusingly later.
  factory SealedLetter.fromBytes(Uint8List bytes) {
    const nonceLength = 12;
    const tagLength = 16;
    if (bytes.length < nonceLength + tagLength) {
      throw const FormatException('letter ciphertext is truncated');
    }
    return SealedLetter(
      nonce: Uint8List.sublistView(bytes, 0, nonceLength),
      ciphertext: Uint8List.sublistView(bytes, nonceLength),
    );
  }
}

/// Generates a couple's long-lived 32-byte letter key.
Future<Uint8List> generateLetterKey() async {
  final key = await _algorithm.newSecretKey();
  return Uint8List.fromList(await key.extractBytes());
}

/// Seals [body] under [key] with a fresh random nonce.
///
/// A new nonce per letter is required, not merely preferred: reusing a nonce
/// under the same key breaks GCM catastrophically, leaking the XOR of the two
/// plaintexts and the authentication subkey. Since one key covers every letter
/// a couple ever writes, the nonce is the only thing keeping them distinct.
Future<SealedLetter> sealLetter({
  required String body,
  required Uint8List key,
}) async {
  final nonce = _algorithm.newNonce();
  final box = await _algorithm.encrypt(
    utf8.encode(body),
    secretKey: SecretKey(key),
    nonce: nonce,
  );
  final cipher = box.cipherText;
  final mac = box.mac.bytes;
  final combined = Uint8List(cipher.length + mac.length)
    ..setAll(0, cipher)
    ..setAll(cipher.length, mac);
  return SealedLetter(
    nonce: Uint8List.fromList(nonce),
    ciphertext: combined,
  );
}

/// Opens a sealed letter.
///
/// Throws [SecretBoxAuthenticationError] when the ciphertext has been altered
/// or the wrong key is supplied — GCM authenticates, so a tampered letter
/// fails loudly instead of decrypting to plausible nonsense.
Future<String> openLetter({
  required SealedLetter sealed,
  required Uint8List key,
}) async {
  const tagLength = 16;
  final bytes = sealed.ciphertext;
  final cipher = Uint8List.sublistView(bytes, 0, bytes.length - tagLength);
  final mac = Uint8List.sublistView(bytes, bytes.length - tagLength);
  final clear = await _algorithm.decrypt(
    SecretBox(cipher, nonce: sealed.nonce, mac: Mac(mac)),
    secretKey: SecretKey(key),
  );
  return utf8.decode(clear);
}

/// Opens a sealed letter with whichever of [keys] it was sealed under. Throws
/// [SecretBoxAuthenticationError] when none of them fits.
Future<String> openLetterWithAny({
  required SealedLetter sealed,
  required List<Uint8List> keys,
}) async {
  for (final key in keys) {
    try {
      return await openLetter(sealed: sealed, key: key);
    } on SecretBoxAuthenticationError {
      continue;
    }
  }
  throw SecretBoxAuthenticationError();
}

/// Stores and retrieves the couple's letter keys on this device.
///
/// Usually one. Devices that each made their own hold several, so letters
/// sealed under any of them still open. The first is used for sealing.
///
/// Keyed by couple id so re-pairing starts a clean key rather than silently
/// carrying the previous relationship's letters forward.
class LetterKeyService {
  LetterKeyService(this._store);

  final SecureStore _store;

  static String storageKey(String coupleId) => 'letter_key:$coupleId';

  // A spouse can't fill the store (or trigger endless replies) with new keys.
  static const _maxKeys = 32;

  // Chat and letters use separate instances over the same entry, so their
  // read-then-write steps share one queue.
  static Future<void> _queue = Future.value();
  static Future<T> _exclusive<T>(Future<T> Function() body) {
    final result = _queue.then((_) => body());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<Uint8List?> read(String coupleId) async =>
      (await readAll(coupleId)).firstOrNull;

  Future<List<Uint8List>> readAll(String coupleId) async {
    final encoded = await _store.read(storageKey(coupleId));
    final keys = <Uint8List>[];
    for (final part in encoded?.split(',') ?? const <String>[]) {
      try {
        keys.add(base64Decode(part));
      } on FormatException {
        // A corrupt entry is worse than none: it would fail every decrypt with
        // a confusing authentication error. Skip it.
      }
    }
    return keys;
  }

  Future<void> _write(String coupleId, List<Uint8List> keys) => keys.isEmpty
      ? _store.delete(storageKey(coupleId))
      : _store.write(storageKey(coupleId), keys.map(base64Encode).join(','));

  static bool _same(Uint8List a, Uint8List b) =>
      base64Encode(a) == base64Encode(b);

  /// Keeps [key] alongside any others. False when it was already held.
  Future<bool> add(String coupleId, Uint8List key) => _exclusive(() async {
        final keys = await readAll(coupleId);
        if (keys.length >= _maxKeys || keys.any((k) => _same(k, key))) {
          return false;
        }
        await _write(coupleId, [...keys, key]);
        return true;
      });

  /// Returns this device's key, generating one if the couple has none yet.
  ///
  /// Generation is deliberately NOT idempotent across devices: if both spouses
  /// generate independently they end up with different keys and cannot read
  /// each other's letters. The caller must distribute the key to the spouse
  /// (over the Signal session) whenever [existed] comes back false.
  Future<({Uint8List key, bool existed})> ensure(String coupleId) =>
      _exclusive(() async {
        final existing = await read(coupleId);
        if (existing != null) return (key: existing, existed: true);
        final fresh = await generateLetterKey();
        await _write(coupleId, [fresh]);
        return (key: fresh, existed: false);
      });

  /// Drops one key, for when it could not be delivered to the spouse.
  Future<void> remove(String coupleId, Uint8List key) => _exclusive(() async {
        final keys = await readAll(coupleId);
        await _write(coupleId, [
          for (final k in keys)
            if (!_same(k, key)) k,
        ]);
      });
}
