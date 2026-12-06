import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/auth/auth_repository.dart';
import '../core/config/app_config.dart';
import '../core/config/reference_catalog.dart';
import '../features/profiles/member_repository.dart';
import '../features/profiles/profile_models.dart';

final configProvider = Provider<AppConfig>((ref) => const AppConfig());
final catalogProvider = Provider<ReferenceCatalog>(
  (ref) => throw StateError('Bootstrap required'),
);
final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => UnavailableAuthRepository(),
);
final memberRepositoryProvider = Provider<MemberRepository>(
  (ref) => throw StateError('Backend unavailable'),
);
final authStateProvider = StreamProvider<AuthIdentity?>(
  (ref) => ref.watch(authRepositoryProvider).identities,
);
final myProfileProvider = FutureProvider.autoDispose<MemberProfile?>((
  ref,
) async {
  final identity = ref.watch(authStateProvider).asData?.value;
  if (identity == null) return null;
  return ref.watch(memberRepositoryProvider).myProfile(identity.id);
});
final profileDetailProvider = FutureProvider.autoDispose
    .family<ProfileDetail, String>((ref, id) async {
      final identity = ref.watch(authStateProvider).asData?.value;
      if (identity == null) throw StateError('Authentication required');
      final repository = ref.watch(memberRepositoryProvider);
      final ownProfile = await ref.watch(myProfileProvider.future);
      if (ownProfile?.id == id) {
        final photos = await repository.ownPhotoKeys(id);
        return ProfileDetail.fromOwner(ownProfile!, photos);
      }
      return repository.profileDetail(id);
    });
