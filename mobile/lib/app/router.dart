import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/widgets/common.dart';
import '../features/authentication/login_screen.dart';
import '../features/relationships/saved_profiles_screen.dart';
import '../features/photos/photos_editor_screen.dart';
import '../features/photos/photo_access_screen.dart';
import '../features/discovery/discovery_screen.dart';
import '../features/profiles/profile_detail_screen.dart';
import '../features/profiles/profile_gallery_screen.dart';
import '../features/profiles/profile_screen.dart';
import '../features/profiles/my_profile_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/messaging/inbox_screen.dart';
import '../features/messaging/chat_screen.dart';
import '../features/messaging/messaging_controller.dart';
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
      if (profile.hasError) {
        return location == '/profile' || location == '/profile/edit'
            ? null
            : '/profile';
      }
      final own = profile.asData?.value;
      if (own == null) {
        return location == '/profile/edit' ? null : '/profile/edit';
      }
      if (!own.isApproved) {
        final ownRoute =
            location == '/profile' ||
            location == '/profile/edit' ||
            location == '/profile/photos/edit' ||
            location == '/photo-access' ||
            location == '/profile/${own.id}' ||
            location == '/profile/${own.id}/photos';
        return ownRoute ? null : '/profile';
      }
      if (location == '/messages/${own.id}') return '/messages';
      if (location == '/login' || location == '/loading') return '/discover';
      return null;
    },
    routes: [
      GoRoute(
        path: '/favorites',
        builder: (_, _) => const SavedProfilesScreen(),
      ),
      GoRoute(
        path: '/ignored',
        builder: (_, _) => const SavedProfilesScreen(ignored: true),
      ),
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
      ShellRoute(
        builder: (context, state, child) =>
            _MemberShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(
            path: '/discover',
            builder: (_, _) => const DiscoveryScreen(),
          ),
          GoRoute(path: '/messages', builder: (_, _) => const InboxScreen()),
          GoRoute(path: '/profile', builder: (_, _) => const MyProfileScreen()),
          GoRoute(
            path: '/profile/edit',
            builder: (_, _) => const ProfileScreen(),
            onExit: (_, _) async =>
                await ref
                    .read(profileDraftGuardProvider)
                    .confirmLeave
                    ?.call() ??
                true,
          ),
          GoRoute(
            path: '/profile/photos/edit',
            builder: (_, _) => const PhotosEditorScreen(),
          ),
          GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
        ],
      ),
      // Member detail can be pushed from chat/gallery/root routes. Keep it on
      // the root navigator so returning to a member page never mounts a second
      // instance of the tab navigator already retained beneath the chat.
      GoRoute(
        path: '/profile/:id',
        builder: (_, state) => _MemberShell(
          location: state.uri.path,
          child: ProfileDetailScreen(profileId: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/photo-access',
        builder: (_, _) => const PhotoAccessScreen(),
      ),
      GoRoute(
        path: '/messages/:profileId',
        builder: (_, state) => ChatScreen(
          key: ValueKey(state.pathParameters['profileId']),
          peerId: state.pathParameters['profileId']!,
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
    if (ref.watch(authStateProvider).asData?.value == null ||
        (location == '/profile/edit' || location == '/profile/photos/edit')) {
      return child;
    }
    final l10n = context.l10n;
    final myProfile = ref.watch(myProfileProvider).asData?.value;
    final approved = myProfile?.isApproved == true;
    final unread = approved
        ? (ref.watch(conversationsProvider).asData?.value ?? []).fold<int>(
            0,
            (total, row) => total + row.unread,
          )
        : 0;
    final paths = [
      if (approved) ...['/discover', '/messages'],
      '/profile',
      '/settings',
    ];
    final selectedPath =
        location == '/profile/edit' ||
            location == '/profile/photos/edit' ||
            location == '/profile/${myProfile?.id}'
        ? '/profile'
        : location.startsWith('/profile/')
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
          if (approved)
            NavigationDestination(
              icon: Badge(
                isLabelVisible: unread > 0,
                label: Text(unread > 99 ? '99+' : '$unread'),
                child: const Icon(Icons.forum_outlined),
              ),
              selectedIcon: Badge(
                isLabelVisible: unread > 0,
                label: Text(unread > 99 ? '99+' : '$unread'),
                child: const Icon(Icons.forum),
              ),
              label: l10n.messages,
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
