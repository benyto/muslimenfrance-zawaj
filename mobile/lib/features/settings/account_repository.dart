import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/network/api_client.dart';
import '../../core/network/app_failure.dart';

class MemberSettings {
  const MemberSettings({
    this.online = true,
    this.email = true,
    this.cooldown = 15,
  });
  final bool online, email;
  final int cooldown;
  factory MemberSettings.fromJson(Map<String, dynamic> row) => MemberSettings(
    online: row['show_online_status'] as bool? ?? true,
    email: row['email_new_message_notifications'] as bool? ?? true,
    cooldown:
        (row['email_new_message_cooldown_minutes'] as num?)?.toInt() ?? 15,
  );
}

abstract interface class AccountRepository {
  Future<MemberSettings> settings(String userId);
  Future<void> save(String userId, {bool? online, bool? email, int? cooldown});
  Future<Map<String, dynamic>> export();
  Future<void> delete();
}

final accountRepositoryProvider = Provider<AccountRepository>(
  (ref) => throw StateError('Backend unavailable'),
);

class SupabaseAccountRepository implements AccountRepository {
  SupabaseAccountRepository(this.client, this.api);
  final SupabaseClient client;
  final ApiClient api;
  @override
  Future<MemberSettings> settings(
    String userId,
  ) async => MemberSettings.fromJson(
    await client
        .from('profiles')
        .select(
          'show_online_status,email_new_message_notifications,email_new_message_cooldown_minutes',
        )
        .eq('user_id', userId)
        .single(),
  );
  @override
  Future<void> save(
    String userId, {
    bool? online,
    bool? email,
    int? cooldown,
  }) async {
    if (cooldown != null && (cooldown < 0 || cooldown > 1440)) {
      throw ArgumentError.value(cooldown);
    }
    await client
        .from('profiles')
        .update({
          'show_online_status': ?online,
          'email_new_message_notifications': ?email,
          'email_new_message_cooldown_minutes': ?cooldown,
        })
        .eq('user_id', userId)
        .select('user_id')
        .single();
  }

  @override
  Future<Map<String, dynamic>> export() async {
    final data = await api.post('/gdpr/export', {});
    if (data['exportedAt'] is! String || data['account'] is! Map) {
      throw const AppFailure(FailureKind.unknown);
    }
    return data;
  }

  @override
  Future<void> delete() async {
    final result = await api.post('/gdpr/delete', {});
    if (result['success'] != true) throw const AppFailure(FailureKind.unknown);
  }
}
