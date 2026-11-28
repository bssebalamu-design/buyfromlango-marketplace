import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/local_chat_model.dart';

class LocalChatStore {
  LocalChatStore._();

  static String _keyForOwner(String ownerId) =>
      'private_chat_inbox_${Uri.encodeComponent(ownerId)}';

  static Future<List<LocalChatConversation>> load(String ownerId) async {
    if (ownerId.trim().isEmpty) {
      throw ArgumentError.value(ownerId, 'ownerId', 'Cannot be empty.');
    }

    final SharedPreferences preferences = await SharedPreferences.getInstance();
    final String? encoded = preferences.getString(_keyForOwner(ownerId));
    if (encoded == null || encoded.isEmpty) {
      return <LocalChatConversation>[];
    }

    final Object? decoded = jsonDecode(encoded);
    if (decoded is! List) {
      throw const FormatException('The local inbox is not a list.');
    }

    final List<LocalChatConversation> conversations = decoded.map((
      Object? item,
    ) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('A local conversation is invalid.');
      }
      return LocalChatConversation.fromJson(item);
    }).toList();
    conversations.sort(
      (LocalChatConversation a, LocalChatConversation b) =>
          b.updatedAt.compareTo(a.updatedAt),
    );
    return conversations;
  }

  static Future<void> save(
    String ownerId,
    LocalChatConversation conversation,
  ) async {
    final List<LocalChatConversation> conversations = await load(ownerId);
    final int index = conversations.indexWhere(
      (LocalChatConversation item) => item.id == conversation.id,
    );
    if (index == -1) {
      conversations.add(conversation);
    } else {
      conversations[index] = conversation;
    }
    conversations.sort(
      (LocalChatConversation a, LocalChatConversation b) =>
          b.updatedAt.compareTo(a.updatedAt),
    );
    await _write(ownerId, conversations);
  }

  static Future<void> delete(String ownerId, String conversationId) async {
    final List<LocalChatConversation> conversations = await load(ownerId)
      ..removeWhere(
        (LocalChatConversation conversation) =>
            conversation.id == conversationId,
      );
    await _write(ownerId, conversations);
  }

  static Future<void> _write(
    String ownerId,
    List<LocalChatConversation> conversations,
  ) async {
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    final bool saved = await preferences.setString(
      _keyForOwner(ownerId),
      jsonEncode(
        conversations
            .map((LocalChatConversation conversation) => conversation.toJson())
            .toList(),
      ),
    );
    if (!saved) {
      throw StateError('The private inbox could not be saved on this device.');
    }
  }
}
