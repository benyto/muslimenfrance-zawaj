import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/network/api_client.dart';
import '../../core/network/app_failure.dart';
import 'message_models.dart';

const messagePageSize = 30;
final messagingRepositoryProvider = Provider<MessagingRepository>(
  (ref) => throw const AppFailure(FailureKind.unavailable),
);

abstract interface class MessagingRepository {
  Future<List<ConversationSummary>> conversations();
  Future<String?> conversationWith(String myId, String peerId);
  Future<List<ChatMessage>> messages(
    String conversationId, {
    ChatMessage? before,
  });
  Future<ChatMessage> send(String peerId, String content);
  Future<void> markRead(String conversationId, String myId, List<String> ids);
  Stream<MessageChange> watchInbox(String myId);
  Stream<MessageChange> watchConversation(String conversationId);
}

class SupabaseMessagingRepository implements MessagingRepository {
  SupabaseMessagingRepository(this.client, this.api);
  final SupabaseClient client;
  final ApiClient api;
  int _channelId = 0;
  @override
  Future<List<ConversationSummary>> conversations() async {
    final rows = await client.rpc('get_my_conversations');
    return (rows as List)
        .map(
          (row) => ConversationSummary.fromJson(
            Map<String, dynamic>.from(row as Map),
          ),
        )
        .toList();
  }

  @override
  Future<String?> conversationWith(String myId, String peerId) async {
    _uuid(myId);
    _uuid(peerId);
    final row = await client
        .from('conversations')
        .select('id')
        .or(
          'and(profile1_id.eq.$myId,profile2_id.eq.$peerId),and(profile1_id.eq.$peerId,profile2_id.eq.$myId)',
        )
        .maybeSingle();
    return row?['id'] as String?;
  }

  @override
  Future<List<ChatMessage>> messages(
    String conversationId, {
    ChatMessage? before,
  }) async {
    var query = client
        .from('messages')
        .select(
          'id,conversation_id,sender_profile_id,recipient_profile_id,content,is_read,created_at',
        )
        .eq('conversation_id', conversationId);
    if (before != null) {
      _uuid(before.id);
      final timestamp = before.createdAt.toUtc().toIso8601String();
      query = query.or(
        'created_at.lt.$timestamp,and(created_at.eq.$timestamp,id.lt.${before.id})',
      );
    }
    final rows = await query
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .limit(messagePageSize);
    return rows.map(ChatMessage.fromJson).toList();
  }

  @override
  Future<ChatMessage> send(String peerId, String content) async {
    final text = content.trim();
    if (text.isEmpty || text.length > 1000) {
      throw const AppFailure(FailureKind.invalidMessage);
    }
    return ChatMessage.fromJson(
      await api.post('/messages', {
        'recipientProfileId': peerId,
        'content': text,
      }),
    );
  }

  @override
  Future<void> markRead(
    String conversationId,
    String myId,
    List<String> ids,
  ) async {
    if (ids.isEmpty) return;
    await client
        .from('messages')
        .update({'is_read': true})
        .eq('conversation_id', conversationId)
        .eq('recipient_profile_id', myId)
        .eq('is_read', false)
        .inFilter('id', ids);
  }

  @override
  Stream<MessageChange> watchInbox(String myId) => _watch([
    PostgresChangeFilter(
      type: PostgresChangeFilterType.eq,
      column: 'recipient_profile_id',
      value: myId,
    ),
    PostgresChangeFilter(
      type: PostgresChangeFilterType.eq,
      column: 'sender_profile_id',
      value: myId,
    ),
  ]);
  @override
  Stream<MessageChange> watchConversation(String conversationId) => _watch([
    PostgresChangeFilter(
      type: PostgresChangeFilterType.eq,
      column: 'conversation_id',
      value: conversationId,
    ),
  ]);
  Stream<MessageChange> _watch(List<PostgresChangeFilter> filters) {
    late StreamController<MessageChange> stream;
    RealtimeChannel? channel;
    stream = StreamController<MessageChange>(
      onListen: () {
        final subscription = client.channel('mobile-messages:${++_channelId}');
        channel = subscription;
        for (final filter in filters) {
          subscription.onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'messages',
            filter: filter,
            callback: (payload) {
              if (stream.isClosed) return;
              if (payload.newRecord.isEmpty) {
                stream.add(const MessageChange(resync: true));
              } else {
                try {
                  stream.add(
                    MessageChange(
                      message: ChatMessage.fromJson(payload.newRecord),
                      isInsert: payload.eventType == PostgresChangeEvent.insert,
                    ),
                  );
                } catch (_) {
                  stream.add(const MessageChange(resync: true));
                }
              }
            },
          );
        }
        subscription.subscribe((status, error) {
          if (stream.isClosed) return;
          if (status == RealtimeSubscribeStatus.subscribed) {
            stream.add(const MessageChange(resync: true));
          }
        });
      },
      onCancel: () async {
        final current = channel;
        if (current != null) await client.removeChannel(current);
      },
    );
    return stream.stream;
  }

  void _uuid(String value) {
    if (!RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    ).hasMatch(value)) {
      throw const AppFailure(FailureKind.notFound);
    }
  }
}
