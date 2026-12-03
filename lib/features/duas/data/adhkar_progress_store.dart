import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'adhkar_repository.dart';

/// Adhkar counts, on-device per account, so accounts sharing a device don't
/// mix.
class AdhkarProgressStore {
  AdhkarProgressStore(this._storage);
  final FlutterSecureStorage _storage;

  static const _prefix = 'adhkar:';
  String _key(String userId, String dayKey, AdhkarSet s) =>
      '$_prefix$userId:$dayKey:${s.dbValue}';

  Future<Map<String, int>> load(
    String userId,
    String dayKey,
    AdhkarSet set,
  ) async {
    final all = await _storage.readAll();
    // Drop own prior days, plus old `adhkar:<dayKey>:<set>` keys that had no
    // owner.
    for (final k in all.keys) {
      if (!k.startsWith(_prefix)) continue;
      final parts = k.split(':');
      if (parts.length == 3 || (parts[1] == userId && parts[2] != dayKey)) {
        await _storage.delete(key: k);
      }
    }
    final raw = all[_key(userId, dayKey, set)];
    if (raw == null) return {};
    try {
      return (jsonDecode(raw) as Map).map((k, v) => MapEntry('$k', v as int));
    } catch (_) {
      return {};
    }
  }

  Future<void> save(
    String userId,
    String dayKey,
    AdhkarSet set,
    Map<String, int> countsByDuaId,
  ) =>
      _storage.write(
        key: _key(userId, dayKey, set),
        value: jsonEncode(countsByDuaId),
      );
}
