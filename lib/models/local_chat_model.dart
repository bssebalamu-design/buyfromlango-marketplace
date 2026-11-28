class LocalChatConversation {
  const LocalChatConversation({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.updatedAt,
    required this.messages,
    this.archived = false,
    this.tag,
  });

  final String id;
  final String title;
  final String subtitle;
  final DateTime updatedAt;
  final List<LocalChatMessage> messages;
  final bool archived;
  final String? tag;

  String get preview {
    if (messages.isEmpty) return 'Start a private conversation on this device.';
    final LocalChatMessage last = messages.last;
    if (last.kind == 'text') return last.text;
    return switch (last.kind) {
      'photo' => 'Photo',
      'video' => 'Video',
      'video_note' => 'Video note',
      'audio' => 'Audio',
      'audio_note' => 'Audio note',
      _ => 'Attachment',
    };
  }

  LocalChatConversation copyWith({
    String? title,
    String? subtitle,
    DateTime? updatedAt,
    List<LocalChatMessage>? messages,
    bool? archived,
    String? tag,
    bool clearTag = false,
  }) {
    return LocalChatConversation(
      id: id,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      updatedAt: updatedAt ?? this.updatedAt,
      messages: messages ?? this.messages,
      archived: archived ?? this.archived,
      tag: clearTag ? null : tag ?? this.tag,
    );
  }

  factory LocalChatConversation.fromJson(Map<String, dynamic> json) {
    final DateTime? updatedAt = DateTime.tryParse(
      json['updatedAt']?.toString() ?? '',
    );
    final Object? rawMessages = json['messages'];
    if (updatedAt == null || rawMessages is! List) {
      throw const FormatException('A saved conversation is invalid.');
    }

    return LocalChatConversation(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Conversation',
      subtitle: json['subtitle']?.toString() ?? '',
      updatedAt: updatedAt,
      messages: rawMessages.map((Object? message) {
        if (message is! Map<String, dynamic>) {
          throw const FormatException('A saved message is invalid.');
        }
        return LocalChatMessage.fromJson(message);
      }).toList(),
      archived: json['archived'] == true,
      tag: json['tag']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'title': title,
    'subtitle': subtitle,
    'updatedAt': updatedAt.toIso8601String(),
    'archived': archived,
    'tag': tag,
    'messages': messages
        .map((LocalChatMessage message) => message.toJson())
        .toList(),
  };
}

class LocalChatMessage {
  const LocalChatMessage({
    required this.id,
    required this.text,
    required this.createdAt,
    required this.kind,
    this.attachmentPath,
    this.replyText,
    this.reaction,
    this.mine = true,
  });

  final String id;
  final String text;
  final DateTime createdAt;
  final String kind;
  final String? attachmentPath;
  final String? replyText;
  final String? reaction;
  final bool mine;

  LocalChatMessage copyWith({
    String? text,
    DateTime? createdAt,
    String? kind,
    String? attachmentPath,
    String? replyText,
    String? reaction,
    bool clearReaction = false,
    bool? mine,
  }) {
    return LocalChatMessage(
      id: id,
      text: text ?? this.text,
      createdAt: createdAt ?? this.createdAt,
      kind: kind ?? this.kind,
      attachmentPath: attachmentPath ?? this.attachmentPath,
      replyText: replyText ?? this.replyText,
      reaction: clearReaction ? null : reaction ?? this.reaction,
      mine: mine ?? this.mine,
    );
  }

  factory LocalChatMessage.fromJson(Map<String, dynamic> json) {
    final DateTime? createdAt = DateTime.tryParse(
      json['createdAt']?.toString() ?? '',
    );
    if (createdAt == null) {
      throw const FormatException('A saved message has an invalid date.');
    }

    return LocalChatMessage(
      id: json['id']?.toString() ?? '',
      text: json['text']?.toString() ?? '',
      createdAt: createdAt,
      kind: json['kind']?.toString() ?? 'text',
      attachmentPath: json['attachmentPath']?.toString(),
      replyText: json['replyText']?.toString(),
      reaction: json['reaction']?.toString(),
      mine: json['mine'] != false,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'text': text,
    'createdAt': createdAt.toIso8601String(),
    'kind': kind,
    'attachmentPath': attachmentPath,
    'replyText': replyText,
    'reaction': reaction,
    'mine': mine,
  };
}
