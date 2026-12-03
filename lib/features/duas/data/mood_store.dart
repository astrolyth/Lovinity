import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../domain/dua_suggestions.dart';

/// Today's mood, on-device per account (`mood:<userId>:<dayKey>`), so accounts
/// sharing a device don't see each other's.
class MoodStore {
  MoodStore(this._storage);
  final FlutterSecureStorage _storage;

  static const _prefix = 'mood:';

  static String _key(String userId, String dayKey) =>
      '$_prefix$userId:$dayKey';

  Future<Mood?> read(String userId, String dayKey) async {
    final key = _key(userId, dayKey);
    final all = await _storage.readAll();
    for (final k in all.keys) {
      // Own past days, plus old `mood:<dayKey>` keys that had no owner.
      final stale = k.startsWith('$_prefix$userId:') && k != key;
      if (stale || (k.startsWith(_prefix) && k.split(':').length == 2)) {
        await _storage.delete(key: k);
      }
    }
    final raw = all[key];
    return Mood.values.where((m) => m.name == raw).firstOrNull;
  }

  Future<void> write(String userId, String dayKey, Mood? mood) =>
      mood == null
      ? _storage.delete(key: _key(userId, dayKey))
      : _storage.write(key: _key(userId, dayKey), value: mood.name);
}
