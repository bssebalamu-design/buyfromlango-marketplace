import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/remote_chat_model.dart';

class RemoteChatRepository {
  RemoteChatRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  static const String mediaBucket = 'chat-media';
  final SupabaseClient _client;

  String get _userId {
    final String? id = _client.auth.currentUser?.id;
    if (id == null) {
      throw StateError('An authenticated session is required to use chat.');
    }
    return id;
  }

  Future<String> openProductConversation(String productId) async {
    final dynamic result = await _client.rpc(
      'open_product_chat',
      params: <String, dynamic>{'p_product_id': productId},
    );
    if (result is! String || result.isEmpty) {
      throw StateError('Could not open a conversation for this listing.');
    }
    return result;
  }

  Future<String> openBulkDemandConversation(String demandId) async {
    final dynamic result = await _client.rpc(
      'open_bulk_demand_chat',
      params: <String, dynamic>{'p_demand_id': demandId},
    );
    if (result is! String || result.isEmpty) {
      throw StateError('Could not open a conversation for this demand.');
    }
    return result;
  }

  Future<List<RemoteChatConversation>> loadInbox({
    int limit = 30,
    int offset = 0,
  }) async {
    final List<dynamic> rows = await _client
        .from('chat_conversations')
        .select(
          'id, product_id, listing_title, created_at, last_message_text, last_message_kind, last_message_at',
        )
        .order('last_message_at', ascending: false)
        .range(offset, offset + limit - 1);
    final List<String> conversationIds = rows
        .map(
          (dynamic row) =>
              (row as Map<String, dynamic>)['id'].toString(),
        )
        .toList();
    final List<dynamic> settingRows = conversationIds.isEmpty
        ? <dynamic>[]
        : await _client
              .from('chat_inbox_settings')
              .select('conversation_id, archived, hidden, tag, last_read_at')
              .eq('user_id', _userId)
              .inFilter('conversation_id', conversationIds);
    final Map<String, Map<String, dynamic>> settingsByConversation =
        <String, Map<String, dynamic>>{
          for (final dynamic setting in settingRows)
            (setting as Map<String, dynamic>)['conversation_id'].toString():
                setting,
        };

    return rows.map((dynamic row) {
      final Map<String, dynamic> conversation = row as Map<String, dynamic>;
      return RemoteChatConversation.fromRows(
        conversation,
        settingsByConversation[conversation['id'].toString()],
      );
    }).toList();
  }

  Future<RemoteChatConversation> loadConversation(String id) async {
    final Map<String, dynamic> row = await _client
        .from('chat_conversations')
        .select(
          'id, product_id, listing_title, created_at, last_message_text, last_message_kind, last_message_at',
        )
        .eq('id', id)
        .single();
    final Map<String, dynamic>? settings = await _client
        .from('chat_inbox_settings')
        .select('archived, hidden, tag, last_read_at')
        .eq('user_id', _userId)
        .eq('conversation_id', id)
        .maybeSingle();
    return RemoteChatConversation.fromRows(row, settings);
  }

  Future<List<RemoteChatMessage>> loadMessages(
    String conversationId, {
    int limit = 50,
    int offset = 0,
  }) async {
    final List<dynamic> rows = await _client
        .from('chat_messages')
        .select()
        .eq('conversation_id', conversationId)
        .order('created_at', ascending: false)
        .range(offset, offset + limit - 1);
    return rows
        .map(
          (dynamic row) =>
              RemoteChatMessage.fromRow(row as Map<String, dynamic>),
        )
        .toList();
  }

  Future<void> sendText({
    required String conversationId,
    required String text,
    String? replyText,
  }) async {
    final String body = text.trim();
    if (body.isEmpty) return;
    await _client.from('chat_messages').insert(<String, dynamic>{
      'conversation_id': conversationId,
      'sender_user_id': _userId,
      'body': body,
      'kind': 'text',
      'reply_text': replyText,
    });
  }

  Future<void> sendAttachment({
    required String conversationId,
    required String kind,
    required String fileName,
    required Uint8List bytes,
    String? replyText,
  }) async {
    if (!<String>{
      'photo',
      'video',
      'video_note',
      'audio',
      'audio_note',
    }.contains(kind)) {
      throw ArgumentError.value(kind, 'kind', 'Unsupported chat attachment.');
    }

    final String extension = _extension(fileName);
    final String path =
        '$conversationId/${DateTime.now().microsecondsSinceEpoch}.$extension';
    await _client.storage
        .from(mediaBucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            upsert: false,
            contentType: _contentType(kind, extension),
          ),
        );
    await _client.from('chat_messages').insert(<String, dynamic>{
      'conversation_id': conversationId,
      'sender_user_id': _userId,
      'body': fileName,
      'kind': kind,
      'storage_path': path,
      'reply_text': replyText,
    });
  }

  Future<String> signedMediaUrl(String path) =>
      _client.storage.from(mediaBucket).createSignedUrl(path, 3600);

  Future<Uint8List> downloadMedia(String path) =>
      _client.storage.from(mediaBucket).download(path);

  Future<void> setReaction(String messageId, String? reaction) async {
    await _client.rpc(
      'set_chat_reaction',
      params: <String, dynamic>{
        'p_message_id': messageId,
        'p_reaction': reaction ?? '',
      },
    );
  }

  Future<void> deleteMessage(String messageId) async {
    final Map<String, dynamic> message = await _client
        .from('chat_messages')
        .select('sender_user_id, storage_path')
        .eq('id', messageId)
        .single();
    if (message['sender_user_id']?.toString() != _userId) {
      throw StateError('Only the message sender can delete this message.');
    }
    final String? storagePath = message['storage_path']?.toString();
    if (storagePath != null && storagePath.isNotEmpty) {
      await _client.storage.from(mediaBucket).remove(<String>[storagePath]);
    }
    await _client.from('chat_messages').delete().eq('id', messageId);
  }

  Future<void> setInboxSettings({
    required String conversationId,
    bool? archived,
    bool? hidden,
    String? tag,
    bool clearTag = false,
  }) async {
    final Map<String, dynamic>? existing = await _client
        .from('chat_inbox_settings')
        .select('archived, hidden, tag')
        .eq('user_id', _userId)
        .eq('conversation_id', conversationId)
        .maybeSingle();
    final Map<String, dynamic> values = <String, dynamic>{
      'user_id': _userId,
      'conversation_id': conversationId,
      'updated_at': DateTime.now().toIso8601String(),
      'archived': archived ?? (existing?['archived'] == true),
      'hidden': hidden ?? (existing?['hidden'] == true),
      'tag': clearTag ? null : tag ?? existing?['tag'],
    };
    await _client
        .from('chat_inbox_settings')
        .upsert(values, onConflict: 'user_id,conversation_id');
  }

  Future<void> markConversationRead(String conversationId) async {
    await _client.from('chat_inbox_settings').upsert(<String, dynamic>{
      'user_id': _userId,
      'conversation_id': conversationId,
      'last_read_at': DateTime.now().toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    }, onConflict: 'user_id,conversation_id');
  }

  Future<RealtimeChannel> watchInbox(void Function() onChanged) async {
    final String userId = _userId;
    final RealtimeChannel channel = _client
        .channel('chat-inbox-$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'chat_conversations',
          callback: (_) => onChanged(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'chat_messages',
          callback: (_) => onChanged(),
        );
    return channel.subscribe();
  }

  RealtimeChannel watchMessages(
    String conversationId,
    void Function() onChanged,
  ) {
    final RealtimeChannel channel = _client
        .channel('chat-messages-$conversationId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'chat_messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'conversation_id',
            value: conversationId,
          ),
          callback: (_) => onChanged(),
        );
    return channel.subscribe();
  }

  Future<void> removeChannel(RealtimeChannel channel) =>
      _client.removeChannel(channel);

  String _extension(String name) {
    final int index = name.lastIndexOf('.');
    final String value = index < 0 ? 'bin' : name.substring(index + 1);
    final String safe = value.toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9]'),
      '',
    );
    return safe.isEmpty ? 'bin' : safe;
  }

  String _contentType(String kind, String extension) {
    if (kind == 'photo') {
      return switch (extension) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        _ => 'image/jpeg',
      };
    }
    if (kind == 'video' || kind == 'video_note') {
      return extension == 'mov' ? 'video/quicktime' : 'video/mp4';
    }
    if (extension == 'mp3') return 'audio/mpeg';
    if (extension == 'wav') return 'audio/wav';
    return 'audio/mp4';
  }
}
