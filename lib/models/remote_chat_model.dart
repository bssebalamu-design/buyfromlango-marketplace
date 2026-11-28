class RemoteChatConversation {
  const RemoteChatConversation({
    required this.id,
    required this.productId,
    required this.title,
    required this.updatedAt,
    required this.preview,
    required this.previewKind,
    this.archived = false,
    this.hidden = false,
    this.tag,
    this.unread = false,
  });

  final String id;
  final String productId;
  final String title;
  final DateTime updatedAt;
  final String preview;
  final String previewKind;
  final bool archived;
  final bool hidden;
  final String? tag;
  final bool unread;

  factory RemoteChatConversation.fromRows(
    Map<String, dynamic> row,
    Map<String, dynamic>? settings,
  ) {
    final DateTime? updatedAt = DateTime.tryParse(
      row['last_message_at']?.toString() ?? row['created_at']?.toString() ?? '',
    );
    if (updatedAt == null) {
      throw const FormatException('A chat conversation has an invalid date.');
    }

    final DateTime? lastReadAt = DateTime.tryParse(
      settings?['last_read_at']?.toString() ?? '',
    );
    return RemoteChatConversation(
      id: row['id']?.toString() ?? '',
      productId: row['product_id']?.toString() ?? '',
      title: row['listing_title']?.toString() ?? 'Listing conversation',
      updatedAt: updatedAt,
      preview: row['last_message_text']?.toString() ?? '',
      previewKind: row['last_message_kind']?.toString() ?? 'text',
      archived: settings?['archived'] == true,
      hidden: settings?['hidden'] == true,
      tag: settings?['tag']?.toString(),
      unread:
          settings?['hidden'] != true &&
          (lastReadAt == null || updatedAt.isAfter(lastReadAt)),
    );
  }
}

class RemoteChatMessage {
  const RemoteChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderUserId,
    required this.body,
    required this.kind,
    required this.createdAt,
    this.storagePath,
    this.replyText,
    this.reaction,
  });

  final String id;
  final String conversationId;
  final String senderUserId;
  final String body;
  final String kind;
  final DateTime createdAt;
  final String? storagePath;
  final String? replyText;
  final String? reaction;

  factory RemoteChatMessage.fromRow(Map<String, dynamic> row) {
    final DateTime? createdAt = DateTime.tryParse(
      row['created_at']?.toString() ?? '',
    );
    if (createdAt == null) {
      throw const FormatException('A chat message has an invalid date.');
    }

    return RemoteChatMessage(
      id: row['id']?.toString() ?? '',
      conversationId: row['conversation_id']?.toString() ?? '',
      senderUserId: row['sender_user_id']?.toString() ?? '',
      body: row['body']?.toString() ?? '',
      kind: row['kind']?.toString() ?? 'text',
      createdAt: createdAt,
      storagePath: row['storage_path']?.toString(),
      replyText: row['reply_text']?.toString(),
      reaction: row['reaction']?.toString(),
    );
  }
}
