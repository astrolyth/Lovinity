import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lovinity/core/crypto/letter_crypto.dart';
import 'package:lovinity/core/crypto/secure_store.dart';
import 'package:lovinity/features/chat/domain/chat_providers.dart';
import 'package:lovinity/features/chat/domain/chat_service.dart';
import 'package:lovinity/features/letters/domain/letter_providers.dart';
import 'package:lovinity/features/pairing/domain/pairing_providers.dart';
import 'package:lovinity/shared/models/couple.dart';

/// Answers after a timer tick, like the real platform channel.
class _SlowStore extends InMemorySecureStore {
  @override
  Future<String?> read(String key) async {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return super.read(key);
  }
}

class _Chat extends Fake implements ChatService {
  _Chat(this.delivers);
  final bool delivers;
  final sent = <Uint8List>[];
  @override
  Future<bool> sendLetterKey(Uint8List letterKey) async {
    sent.add(letterKey);
    return delivers;
  }
}

class _Couple extends Fake implements Couple {
  @override
  String get id => 'c1';
}

void main() {
  for (final delivers in [true, false]) {
    test('first key, read without a listener: delivered=$delivers', () async {
      final chat = _Chat(delivers);
      final keys = LetterKeyService(_SlowStore());
      final c = ProviderContainer(overrides: [
        currentCoupleProvider.overrideWith((ref) => Stream.value(_Couple())),
        chatServiceProvider.overrideWith((ref) async => chat),
        letterKeyServiceProvider.overrideWithValue(keys),
      ]);
      addTearDown(c.dispose);
      c.listen(currentCoupleProvider, (_, _) {});
      await c.read(currentCoupleProvider.future);

      final key = await c.read(ensureLetterKeyProvider.future);
      expect(chat.sent, hasLength(1));
      expect(key, delivers ? chat.sent.single : isNull);
      expect(await keys.read('c1'), delivers ? key : isNull,
          reason: 'a key the spouse never got must not be kept');
    });
  }
}
