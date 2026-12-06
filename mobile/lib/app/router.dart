import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/widgets/common.dart';
import '../features/authentication/login_screen.dart';
import '../features/discovery/discovery_screen.dart';
import '../features/profiles/profile_detail_screen.dart';
import '../features/profiles/profile_gallery_screen.dart';
import '../features/profiles/profile_screen.dart';
import '../features/settings/settings_screen.dart';
import 'providers.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen(authStateProvider, (_, _) => refresh.value++);
  ref.listen(myProfileProvider, (_, _) => refresh.value++);
  final router = GoRouter(
    initialLocation: '/discover',
    refreshListenable: refresh,
    redirect: (context, state) {
      final location = state.uri.path;
      if (location == '/settings') return null;
      final auth = ref.read(authStateProvider);
      if (auth.isLoading && !auth.hasValue) {
        return location == '/loading' ? null : '/loading';
      }
      if (auth.asData?.value == null) {
        return location == '/login' ? null : '/login';
      }
      final profile = ref.read(myProfileProvider);
      if (profile.isLoading) {
        return profile.hasValue || location == '/loading' ? null : '/loading';
      }
      if (profile.hasError || profile.asData?.value?.isApproved != true) {
        return location == '/profile' ? null : '/profile';
      }
      if (location == '/login' || location == '/loading') return '/discover';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: '/loading',
        builder: (context, _) => Scaffold(
          body: Center(
            child: CircularProgressIndicator(
              semanticsLabel: context.l10n.loading,
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/profile/:id/photos',
        builder: (_, state) => ProfileGalleryScreen(
          profileId: state.pathParameters['id']!,
          initialIndex:
              int.tryParse(state.uri.queryParameters['index'] ?? '') ?? 0,
        ),
      ),
      ShellRoute(
        builder: (context, state, child) =>
            _MemberShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(
            path: '/discover',
            builder: (_, _) => const DiscoveryScreen(),
          ),
          GoRoute(
            path: '/profile',
            builder: (_, _) => const ProfileScreen(),
            onExit: (_, _) async =>
                await ref
                    .read(profileDraftGuardProvider)
                    .confirmLeave
                    ?.call() ??
                true,
          ),
          GoRoute(
            path: '/profile/:id',
            builder: (_, state) =>
                ProfileDetailScreen(profileId: state.pathParameters['id']!),
          ),
          GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
        ],
      ),
    ],
    errorBuilder: (context, _) => Scaffold(
      appBar: AppBar(),
      body: FailureView(
        error: StateError('Unknown route'),
        onRetry: () => context.go('/discover'),
      ),
    ),
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

class _MemberShell extends ConsumerWidget {
  const _MemberShell({required this.location, required this.child});
  final String location;
  final Widget child;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(authStateProvider).asData?.value == null) return child;
    final l10n = context.l10n;
    final approved =
        ref.watch(myProfileProvider).asData?.value?.isApproved == true;
    final paths = [if (approved) '/discover', '/profile', '/settings'];
    final selectedPath = location.startsWith('/profile/')
        ? '/discover'
        : location;
    final index = paths.indexOf(selectedPath);
    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: index < 0 ? 0 : index,
        onDestinationSelected: (index) => context.go(paths[index]),
        destinations: [
          if (approved)
            NavigationDestination(
              icon: const Icon(Icons.explore_outlined),
              selectedIcon: const Icon(Icons.explore),
              label: l10n.discover,
            ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline),
            selectedIcon: const Icon(Icons.person),
            label: l10n.profileTitle,
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_outlined),
            selectedIcon: const Icon(Icons.settings),
            label: l10n.settings,
          ),
        ],
      ),
    );
  }
}
