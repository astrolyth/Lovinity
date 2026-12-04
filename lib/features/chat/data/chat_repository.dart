// lib/features/chat/data/chat_repository.dart
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/crypto/signal_session_service.dart';

String _hex(List<int> b) =>
    b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();

class ChatRepository {
  ChatRepository(this._client);
  final SupabaseClient _client;

  Future<({String messageId, DateTime createdAt})> sendEnvelopes({
    required int senderDeviceNum,
    required List<EncryptedCopy> copies,
    String? messageId,
    bool silent = false, // no push for the spouse
  }) async {
    final envelopes = [
      for (final c in copies)
        {
          'recipient_id': c.userId,
          'recipient_device_num': c.deviceNum,
          'cipher_type': c.cipherType,
          'ciphertext': _hex(c.ciphertext),
        }
    ];
    final rows = await _client.rpc('send_message', params: {
      'p_sender_device_num': senderDeviceNum,
      'p_envelopes': envelopes,
      if (messageId != null) 'p_message_id': messageId,
      if (silent) 'p_notify_kind': 'silent',
    });
    final row = (rows is List) ? rows.first : rows;
    final m = Map<String, dynamic>.from(row as Map);
    return (
      messageId: m['message_id'] as String,
      createdAt: DateTime.parse(m['created_at'] as String),
    );
  }

  Stream<List<Map<String, dynamic>>> watchInbox(String userId) {
    // Realtime only signals that envelopes changed; re-fetch the rows over
    // REST so `ciphertext` bytea is the reliable Postgres `\x`-hex form the
    // decoder expects. Supabase Realtime's bytea encoding isn't guaranteed to
    // match, and a mis-decoded ciphertext fails silently (it gets
    // dead-lettered), so we never decrypt from the realtime payload's bytea.
    // The re-fetch also means already-deleted envelopes never reappear.
    return _client
        .from('message_envelopes')
        .stream(primaryKey: ['id'])
        .eq('recipient_id', userId)
        .asyncMap((_) async {
      final rows = await _client
          .from('message_envelopes')
          .select()
          .eq('recipient_id', userId);
      return [for (final r in rows) Map<String, dynamic>.from(r as Map)];
    });
  }

  Stream<List<Map<String, dynamic>>> watchMyMessages(String coupleId) {
    return _client
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('couple_id', coupleId)
        // shortcut: receipts only track the newest 500 messages; older ones
        // keep their last status. Raise if couples reply to very old messages.
        .order('created_at')
        .limit(500)
        .map((rows) => [for (final r in rows) Map<String, dynamic>.from(r)]);
  }

  Future<void> deleteEnvelope(String envelopeId) =>
      _client.from('message_envelopes').delete().eq('id', envelopeId);

  Future<void> markDelivered(String messageId) =>
      _client.rpc('mark_delivered', params: {'p_message_id': messageId});

  Future<void> markRead(List<String> messageIds) =>
      _client.rpc('mark_read_many', params: {'p_message_ids': messageIds});

  static const _attachmentBucket = 'chat-media';

  /// Uploads opaque AES-GCM ciphertext. The explicit content-type matters:
  /// without it Supabase Storage defaults the object to
  /// `text/plain;charset=UTF-8`, which is wrong for random binary and invites
  /// transcoding/sniffing on the way back down.
  Future<void> uploadAttachment(String storageKey, Uint8List ciphertext) =>
      _client.storage.from(_attachmentBucket).uploadBinary(
            storageKey,
            ciphertext,
            fileOptions: const FileOptions(contentType: 'application/octet-stream'),
          );

  Future<Uint8List> downloadAttachment(String storageKey) =>
      _client.storage.from(_attachmentBucket).download(storageKey);
}
