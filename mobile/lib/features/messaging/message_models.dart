class ConversationSummary {
  const ConversationSummary({
    required this.id,
    required this.peerId,
    required this.nickname,
    this.photoKey,
    this.lastContent,
    this.lastAt,
    this.unread = 0,
    this.messageCount,
  });
  factory ConversationSummary.fromJson(Map<String, dynamic> row) =>
      ConversationSummary(
        id: row['conversation_id'] as String,
        peerId: row['other_profile_id'] as String,
        nickname: row['other_nickname'] as String? ?? '',
        photoKey: row['other_photo_key'] as String?,
        lastContent: row['last_message_content'] as String?,
        lastAt: DateTime.tryParse(row['last_message_at'] as String? ?? ''),
        unread: (row['unread_count'] as num?)?.toInt() ?? 0,
        messageCount: (row['message_count'] as num?)?.toInt(),
      );
  final String id, peerId, nickname;
  final String? photoKey, lastContent;
  final DateTime? lastAt;
  final int unread;
  // Null supports servers that have not applied the counts migration yet.
  final int? messageCount;
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.recipientId,
    required this.content,
    required this.createdAt,
    this.isRead = false,
  });
  factory ChatMessage.fromJson(Map<String, dynamic> row) => ChatMessage(
    id: row['id'] as String,
    conversationId: row['conversation_id'] as String,
    senderId: row['sender_profile_id'] as String,
    recipientId: row['recipient_profile_id'] as String,
    content: row['content'] as String,
    createdAt: DateTime.parse(row['created_at'] as String),
    isRead: row['is_read'] == true,
  );
  final String id, conversationId, senderId, recipientId, content;
  final DateTime createdAt;
  final bool isRead;
  ChatMessage read() => ChatMessage(
    id: id,
    conversationId: conversationId,
    senderId: senderId,
    recipientId: recipientId,
    content: content,
    createdAt: createdAt,
    isRead: true,
  );
}

// Both API responses and realtime may deliver a row. Read state only advances.
List<ChatMessage> mergeMessages(
  Iterable<ChatMessage> old,
  Iterable<ChatMessage> incoming,
) {
  final rows = {for (final row in old) row.id: row};
  for (final row in incoming) {
    rows[row.id] = rows[row.id]?.isRead == true ? row.read() : row;
  }
  return rows.values.toList()..sort((a, b) {
    final time = b.createdAt.compareTo(a.createdAt);
    return time == 0 ? b.id.compareTo(a.id) : time;
  });
}

class MessageChange {
  const MessageChange({
    this.message,
    this.resync = false,
    this.isInsert = false,
  });
  final ChatMessage? message;
  final bool resync, isInsert;
}
