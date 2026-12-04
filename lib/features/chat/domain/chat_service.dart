// lib/features/chat/domain/chat_service.dart
import 'dart:async';
import 'dart:typed_data';
import 'package:uuid/uuid.dart';
import '../../../core/crypto/attachment_crypto.dart';
import '../../../core/crypto/letter_crypto.dart';
import '../../../core/crypto/signal_session_service.dart';
import '../../../core/storage/media_cache.dart';
import '../data/chat_repository.dart';
import '../data/chat_store.dart';
import 'chat_payload.dart';

class ChatService {
  ChatService({
    required this.session,
    required this.repo,
    required this.store,
    required this.selfUserId,
    required this.spouseUserId,
    required this.selfDeviceNum,
    required this.coupleId,
    required this.cache,
    this.letterKeys,
  });

  final SignalSessionService session;
  final ChatRepository repo;
  final ChatStore store;
  final String selfUserId;
  final String spouseUserId;
  final int selfDeviceNum;
  final String coupleId;
  final MediaCache cache;

  /// Persists the couple's future-letter key when the spouse's device sends
  /// it. Optional so existing ChatService construction sites (and tests that
  /// only exercise messaging) need no change; a null store simply drops the
  /// control message, and the sender re-delivers on the next request.
  final LetterKeyService? letterKeys;

  /// Bounded retry for envelopes that fail to decrypt (e.g. corrupt
  /// ciphertext, or a session we can never rebuild). Counted in-memory only:
  /// a dead-letter delete persists, so a corrupt envelope survives at most
  /// one session's worth of retries.
  static const int maxDecryptAttempts = 8;
  final Map<String, int> _decryptAttempts = {};

  /// Envelope ids already successfully processed this session. The text-message
  /// `messageExists` dedup doesn't cover reactions (they create no
  /// chat_messages row), so without this a re-delivered reaction envelope would
  /// re-decrypt a spent ratchet and fail. Applies to every envelope type.
  final Set<String> _processedEnvelopes = {};

  Future<void> sendText(String body, {String? replyToMessageId}) async {
    final id = const Uuid().v4();
    final now = DateTime.now();
    // The whole body — including the optimistic write — is covered here so
    // sendText never throws. It's invoked via unawaited(...) from _send, so
    // an escaping exception would become an unhandled async error.
    try {
      // Optimistic row shown immediately, before the network round-trip.
      await store.upsertMessage(
        id: id,
        senderId: selfUserId,
        body: body,
        replyToMessageId: replyToMessageId,
        createdAt: now,
        status: 'sending',
      );
      final payload = TextPayload(body: body, replyToMessageId: replyToMessageId);
      final copies = await session.encryptFor(
        recipientUserId: spouseUserId,
        plaintext: encodePayload(payload),
      );
      // The client-generated id is passed through as p_message_id so the
      // server message shares this same id — required for receipts to land
      // on this row instead of a different server-generated one.
      await repo.sendEnvelopes(
          senderDeviceNum: selfDeviceNum, copies: copies, messageId: id);
      await store.setStatus(id, 'sent');
    } catch (_) {
      try {
        await store.setStatus(id, 'failed');
      } catch (_) {
        // The optimistic write itself may have failed, so there's no row to
        // mark 'failed' against. Nothing more we can do here.
      }
    }
  }

  /// Delivers the couple's future-letter key to the spouse's devices.
  ///
  /// Unlike [sendText] this writes no local message row: it is a control
  /// message, and a letter key appearing in the chat thread would be both
  /// confusing and a disclosure of the surprise it protects.
  ///
  /// Returns whether delivery succeeded so the caller can decide whether it is
  /// safe to seal a letter yet — writing one the spouse can never open is
  /// worse than refusing to write it.
  Future<bool> sendLetterKey(Uint8List letterKey) async {
    try {
      final copies = await session.encryptFor(
        recipientUserId: spouseUserId,
        plaintext: encodePayload(
          LetterKeyPayload(coupleId: coupleId, letterKey: letterKey),
        ),
      );
      await repo.sendEnvelopes(
        senderDeviceNum: selfDeviceNum,
        copies: copies,
        messageId: const Uuid().v4(),
        silent: true,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _shareLetterKeys(List<Uint8List> keys) async {
    for (final key in keys) {
      await sendLetterKey(key);
    }
  }

  Future<void> sendPhoto({
    required Uint8List bytes,
    required String mimeType,
    required int width,
    required int height,
    required Uint8List thumbnailBytes,
    String? caption,
    String? replyToMessageId,
  }) {
    return _sendAttachment(
      kind: AttachmentKind.photo,
      bytes: bytes,
      mimeType: mimeType,
      width: width,
      height: height,
      durationMs: null,
      thumbnailBytes: thumbnailBytes,
      caption: caption,
      replyToMessageId: replyToMessageId,
    );
  }

  Future<void> sendVideo({
    required Uint8List bytes,
    required String mimeType,
    required int durationMs,
    required Uint8List thumbnailBytes,
    String? caption,
    String? replyToMessageId,
  }) {
    return _sendAttachment(
      kind: AttachmentKind.video,
      bytes: bytes,
      mimeType: mimeType,
      width: null,
      height: null,
      durationMs: durationMs,
      thumbnailBytes: thumbnailBytes,
      caption: caption,
      replyToMessageId: replyToMessageId,
    );
  }

  /// One live-location update. Each update is its own envelope (fresh message
  /// id, so the server never dedupes it away), but every update of a share
  /// lands on the same local row, keyed by the share's session.
  Future<bool> sendLocation(LocationPayload p) async {
    try {
      // Only the start of a share is worth a push, not every move.
      final started = await store.messageExists(p.session);
      await store.upsertLocation(
        id: p.session,
        senderId: selfUserId,
        json: locationJson(p),
        createdAt: DateTime.now(),
        status: 'sent',
      );
      final copies = await session.encryptFor(
        recipientUserId: spouseUserId,
        plaintext: encodePayload(p),
      );
      await repo.sendEnvelopes(
        senderDeviceNum: selfDeviceNum,
        copies: copies,
        messageId: const Uuid().v4(),
        silent: started,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// An AAC (.m4a) voice note; same encrypted path as photos and videos,
  /// with no thumbnail.
  Future<void> sendVoiceNote({
    required Uint8List bytes,
    required int durationMs,
    String? replyToMessageId,
  }) {
    return _sendAttachment(
      kind: AttachmentKind.audio,
      bytes: bytes,
      mimeType: 'audio/mp4',
      width: null,
      height: null,
      durationMs: durationMs,
      thumbnailBytes: Uint8List(0),
      caption: null,
      replyToMessageId: replyToMessageId,
    );
  }

  Future<void> _sendAttachment({
    required AttachmentKind kind,
    required Uint8List bytes,
    required String mimeType,
    required int? width,
    required int? height,
    required int? durationMs,
    required Uint8List thumbnailBytes,
    required String? caption,
    required String? replyToMessageId,
  }) async {
    final id = const Uuid().v4();
    final now = DateTime.now();
    try {
      final storageKey = '$coupleId/$id';

      // Mint the per-attachment key/nonce BEFORE encrypting. Generating key
      // material never touches the attachment bytes, so it's instant even for
      // a 200MB video -- only `encryptAttachment` itself is expensive. Having
      // it up front lets the optimistic row (with its thumbnail) land in the
      // conversation immediately, the same way sendText's row does, instead of
      // the UI looking frozen until encryption finishes.
      final keyMaterial = await generateAttachmentKey();

      await store.upsertAttachmentMessage(
        id: id,
        senderId: selfUserId,
        attachmentKind: kind.name,
        mimeType: mimeType,
        sizeBytes: bytes.length,
        width: width,
        height: height,
        durationMs: durationMs,
        storageKey: storageKey,
        encKey: keyMaterial.key,
        nonce: keyMaterial.nonce,
        thumbnailBytes: thumbnailBytes,
        caption: caption,
        replyToMessageId: replyToMessageId,
        createdAt: now,
        status: 'sending',
        // Not 'downloaded' yet: there is no localMediaPath to point at until
        // the cache write below succeeds, so don't claim a local copy exists.
        downloadStatus: 'none',
      );

      // The expensive part. Same key/nonce as the row just written and as the
      // payload built below -- they must all agree or the spouse's download
      // can never decrypt.
      final enc = await encryptAttachment(bytes, keyMaterial: keyMaterial);

      // The sender already holds the plaintext -- cache it locally so opening
      // your own just-sent photo/video never re-downloads it from Storage.
      final localPath = await cache.write(id, bytes);

      await repo.uploadAttachment(storageKey, enc.ciphertext);

      // Ciphertext is uploaded and the plaintext is cached: the sender's own
      // copy is ready, no download round-trip needed.
      await store.updateDownloadStatus(
          id: id, status: 'downloaded', localMediaPath: localPath);

      final payload = AttachmentPayload(
        kind: kind,
        mimeType: mimeType,
        sizeBytes: bytes.length,
        width: width,
        height: height,
        durationMs: durationMs,
        storageKey: storageKey,
        encKey: enc.key,
        nonce: enc.nonce,
        thumbnailBytes: thumbnailBytes,
        caption: caption,
        replyToMessageId: replyToMessageId,
      );
      final copies = await session.encryptFor(
        recipientUserId: spouseUserId,
        plaintext: encodePayload(payload),
      );
      await repo.sendEnvelopes(
          senderDeviceNum: selfDeviceNum, copies: copies, messageId: id);
      await store.setStatus(id, 'sent');
    } catch (_) {
      try {
        await store.setStatus(id, 'failed');
      } catch (_) {
        // The optimistic write itself may have failed; nothing more to do.
      }
    }
  }

  /// Downloads and decrypts the attachment for [messageId] (a local row
  /// previously stored by `_handleInboxRow`'s AttachmentPayload case), caches
  /// the plaintext locally, and updates the row's download state. No-op if
  /// [messageId] isn't a known attachment row.
  Future<void> downloadAttachment(String messageId) async {
    final row = await store.messageById(messageId);
    final storageKey = row?.storageKey;
    final encKey = row?.encKey;
    final nonce = row?.nonce;
    if (storageKey == null || encKey == null || nonce == null) return;

    await store.updateDownloadStatus(id: messageId, status: 'downloading');
    try {
      final ciphertext = await repo.downloadAttachment(storageKey);
      final plaintext =
          await decryptAttachment(ciphertext: ciphertext, key: encKey, nonce: nonce);
      final path = await cache.write(messageId, plaintext);
      await store.updateDownloadStatus(
          id: messageId, status: 'downloaded', localMediaPath: path);
    } catch (_) {
      await store.updateDownloadStatus(id: messageId, status: 'failed');
    }
  }

  Future<void> sendReaction({
    required String targetMessageId,
    required String emoji,
    required bool add,
  }) async {
    try {
      final payload = ReactionPayload(
          targetMessageId: targetMessageId, emoji: emoji, add: add);
      final copies = await session.encryptFor(
        recipientUserId: spouseUserId,
        plaintext: encodePayload(payload),
      );
      await repo.sendEnvelopes(senderDeviceNum: selfDeviceNum, copies: copies);
      // Reflect our own reaction locally only once it's actually been sent.
      await store.applyReaction(
          messageId: targetMessageId,
          reactorId: selfUserId,
          emoji: emoji,
          add: add);
    } catch (_) {
      // Reaction couldn't be sent (e.g. spouse not yet registered, offline).
      // A reaction is best-effort; don't crash the caller or leave an
      // unhandled async error.
    }
  }

  /// Mark every unread incoming message read: locally (clears the unread badge)
  /// and on the server (so the spouse's sent messages flip to "read"), in one
  /// request. If the server call fails (offline), nothing is marked locally,
  /// so the next chat open retries instead of losing the receipts.
  Future<void> markConversationRead() async {
    final ids = await store.incomingUnreadIds(selfUserId);
    if (ids.isEmpty) return;
    try {
      await repo.markRead(ids);
    } catch (_) {
      return;
    }
    await store.markRead(ids);
  }

  Future<void> _inboxLock = Future<void>.value();

  /// Decrypt one inbound envelope, apply it, acknowledge, and delete it.
  /// Never throws for a bad envelope — logs via return.
  ///
  /// Serialized: Supabase realtime delivers overlapping row batches, and Dart
  /// does not await an async stream listener before delivering the next event,
  /// so two calls could otherwise run concurrently. `decryptFrom` mutates
  /// Double Ratchet state, which is not concurrency-safe, so inbound handling
  /// must run one at a time.
  Future<void> handleInboxRow(Map<String, dynamic> env) {
    final result = _inboxLock.then((_) => _handleInboxRow(env));
    _inboxLock = result.catchError((_) {});
    return result;
  }

  Future<void> _handleInboxRow(Map<String, dynamic> env) async {
    // Only handle envelopes addressed to THIS device. A user's other devices
    // share the same recipient_id and appear in this stream, but their
    // envelopes are theirs to fetch — we must not read or delete them.
    final recipientDeviceNum = (env['recipient_device_num'] as num?)?.toInt();
    if (recipientDeviceNum != selfDeviceNum) return;

    final envId = env['id'] as String?;
    // Dedup EVERY envelope type (text, reaction, …): re-decrypting a spent
    // ratchet fails, and reactions have no chat_messages row to gate on.
    if (envId != null && _processedEnvelopes.contains(envId)) {
      await repo.deleteEnvelope(envId);
      return;
    }

    final messageId = env['message_id'] as String;
    if (await store.messageExists(messageId) && envId != null) {
      // Already processed this logical message; just clean up the envelope.
      _processedEnvelopes.add(envId);
      await repo.deleteEnvelope(envId);
      return;
    }
    // Sender address comes from the envelope itself (denormalized): it may be
    // the spouse OR the recipient's own other device (multi-device sync).
    final String senderId = env['sender_id'] as String;
    final int senderDeviceNum = (env['sender_device_num'] as num).toInt();
    final Uint8List ciphertext = _bytes(env['ciphertext']);
    late final ChatPayload payload;
    try {
      final plain = await session.decryptFrom(
        senderUserId: senderId,
        senderDeviceNum: senderDeviceNum,
        ciphertext: ciphertext,
        cipherType: (env['cipher_type'] as num).toInt(),
      );
      payload = decodePayload(Uint8List.fromList(plain));
      _decryptAttempts.remove(env['id']);
    } catch (_) {
      final id = env['id'] as String?;
      if (id == null) return;
      final n = (_decryptAttempts[id] ?? 0) + 1;
      _decryptAttempts[id] = n;
      if (n >= maxDecryptAttempts) {
        // Unrecoverable (corrupt, or a session we can never rebuild). Dead-letter
        // it so the inbox stream stops re-delivering it every tick.
        _decryptAttempts.remove(id);
        await repo.deleteEnvelope(id);
      }
      return; // otherwise leave it for the next tick
    }

    switch (payload) {
      case TextPayload():
        await store.upsertMessage(
          id: messageId,
          senderId: senderId,
          body: payload.body,
          replyToMessageId: payload.replyToMessageId,
          createdAt: DateTime.parse(env['created_at'] as String),
          // Own-device sync copies are already-sent; spouse copies are delivered.
          status: senderId == selfUserId ? 'sent' : 'delivered',
        );
        if (senderId != selfUserId) await repo.markDelivered(messageId);
      case AttachmentPayload():
        await store.upsertAttachmentMessage(
          id: messageId,
          senderId: senderId,
          attachmentKind: payload.kind.name,
          mimeType: payload.mimeType,
          sizeBytes: payload.sizeBytes,
          width: payload.width,
          height: payload.height,
          durationMs: payload.durationMs,
          storageKey: payload.storageKey,
          encKey: payload.encKey,
          nonce: payload.nonce,
          thumbnailBytes: payload.thumbnailBytes,
          caption: payload.caption,
          replyToMessageId: payload.replyToMessageId,
          createdAt: DateTime.parse(env['created_at'] as String),
          status: senderId == selfUserId ? 'sent' : 'delivered',
        );
        if (senderId != selfUserId) await repo.markDelivered(messageId);
      case ReactionPayload():
        await store.applyReaction(
          messageId: payload.targetMessageId,
          reactorId: senderId,
          emoji: payload.emoji,
          add: payload.add,
        );
      case LetterKeyPayload():
        // A control message, never a conversation turn: it is deliberately NOT
        // written to the message store, so it cannot surface in the chat
        // thread as an empty or garbled bubble.
        //
        // Added, never swapped in: letters already sealed need the old key. A
        // key that is new here means its sender lacked ours, so send those
        // back. That ends once every device holds the same set.
        final keys = letterKeys;
        if (keys != null && payload.coupleId == coupleId) {
          final held = await keys.readAll(coupleId);
          if (await keys.add(coupleId, payload.letterKey)) {
            unawaited(_shareLetterKeys(held));
          }
        }
      case LocationPayload():
        await store.upsertLocation(
          id: payload.session,
          senderId: senderId,
          json: locationJson(payload),
          createdAt: DateTime.parse(env['created_at'] as String),
          status: senderId == selfUserId ? 'sent' : 'delivered',
        );
      case UnsupportedPayload():
        break; // skip, still delete the envelope below
    }
    if (envId != null) _processedEnvelopes.add(envId);
    await repo.deleteEnvelope(env['id'] as String);
  }
}

Uint8List _bytes(dynamic v) {
  if (v is String) {
    final hex = v.startsWith('\\x') ? v.substring(2) : v;
    return Uint8List.fromList([
      for (var i = 0; i < hex.length; i += 2)
        int.parse(hex.substring(i, i + 2), radix: 16)
    ]);
  }
  return Uint8List.fromList((v as List).cast<int>());
}
