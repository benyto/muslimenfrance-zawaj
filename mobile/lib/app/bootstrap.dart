import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/auth/auth_repository.dart';
import '../core/auth/secure_session_storage.dart';
import '../core/config/app_config.dart';
import '../core/config/reference_catalog.dart';
import '../core/network/api_client.dart';
import '../features/profiles/member_repository.dart';
import 'preferences/preferences_controller.dart';
import 'preferences/preferences_repository.dart';
import 'providers.dart';

Future<ProviderContainer> bootstrap() async {
  final config = AppConfig.environment();
  final preferences = PreferencesRepository(
    await SharedPreferences.getInstance(),
  );
  final catalog = await ReferenceCatalog.load();
  SupabaseClient? client;
  if (config.isConfigured) {
    await Supabase.initialize(
      url: config.supabaseUrl,
      publishableKey: config.publishableKey,
      debug: false,
      authOptions: FlutterAuthClientOptions(
        detectSessionInUri: false,
        localStorage: SecureSessionStorage(
          key: 'rencontre.session.${Uri.parse(config.supabaseUrl).authority}',
        ),
      ),
    );
    client = Supabase.instance.client;
  }
  final httpClient = http.Client();
  final backend = client;
  final container = ProviderContainer(
    overrides: [
      configProvider.overrideWithValue(config),
      catalogProvider.overrideWithValue(catalog),
      preferencesRepositoryProvider.overrideWithValue(preferences),
      authRepositoryProvider.overrideWithValue(
        backend == null
            ? UnavailableAuthRepository()
            : SupabaseAuthRepository(backend),
      ),
      if (backend != null)
        memberRepositoryProvider.overrideWithValue(
          SupabaseMemberRepository(
            backend,
            ApiClient(
              baseUrl: config.apiUrl,
              httpClient: httpClient,
              token: () async {
                final session = backend.auth.currentSession;
                if (session == null) return null;
                if (session.isExpired) {
                  return (await backend.auth.refreshSession())
                      .session
                      ?.accessToken;
                }
                return session.accessToken;
              },
            ),
          ),
        ),
    ],
  );
  // The application container lives for the process; sockets are owned by the SDK.
  return container;
}
