import 'package:supabase_flutter/supabase_flutter.dart';
import '../network/app_failure.dart';

class AuthIdentity {
  const AuthIdentity(this.id, this.email);
  final String id;
  final String? email;
  @override
  bool operator ==(Object other) =>
      other is AuthIdentity && other.id == id && other.email == email;
  @override
  int get hashCode => Object.hash(id, email);
}

abstract interface class AuthRepository {
  bool get isAvailable;
  AuthIdentity? get currentIdentity;
  Stream<AuthIdentity?> get identities;
  Future<void> requestCode(String email);
  Future<void> verifyCode(String email, String code);
  Future<void> signOut();
}

class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this.client, {this.clearPersistedSession});
  final Future<void> Function()? clearPersistedSession;
  final SupabaseClient client;
  @override
  bool get isAvailable => true;
  @override
  AuthIdentity? get currentIdentity => _identity(client.auth.currentUser);
  AuthIdentity? _identity(User? user) =>
      user == null ? null : AuthIdentity(user.id, user.email);
  @override
  Stream<AuthIdentity?> get identities async* {
    yield currentIdentity;
    yield* client.auth.onAuthStateChange
        .map((event) => _identity(event.session?.user))
        .distinct();
  }

  @override
  Future<void> requestCode(String email) =>
      client.auth.signInWithOtp(email: email.trim(), shouldCreateUser: true);
  @override
  Future<void> verifyCode(String email, String code) async {
    final result = await client.auth.verifyOTP(
      email: email.trim(),
      token: code.trim(),
      type: OtpType.email,
    );
    if (result.session == null) throw const AppFailure(FailureKind.expiredCode);
  }

  @override
  Future<void> signOut() async {
    try {
      await client.auth.signOut(scope: SignOutScope.local);
    } finally {
      if (client.auth.currentSession == null) {
        await clearPersistedSession?.call();
      }
    }
  }
}

class UnavailableAuthRepository implements AuthRepository {
  @override
  bool get isAvailable => false;
  @override
  AuthIdentity? get currentIdentity => null;
  @override
  Stream<AuthIdentity?> get identities => Stream.value(null);
  @override
  Future<void> requestCode(String email) async =>
      throw const AppFailure(FailureKind.unavailable);
  @override
  Future<void> verifyCode(String email, String code) async =>
      throw const AppFailure(FailureKind.unavailable);
  @override
  Future<void> signOut() async {}
}
