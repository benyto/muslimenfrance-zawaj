import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers.dart';
import '../../core/widgets/common.dart';
import 'profile_detail_screen.dart';
import 'profile_screen.dart';

class MyProfileScreen extends ConsumerWidget {
  const MyProfileScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(myProfileProvider)
      .when(
        loading: () => Scaffold(
          body: Center(
            child: CircularProgressIndicator(
              semanticsLabel: context.l10n.loading,
            ),
          ),
        ),
        error: (error, _) => Scaffold(
          appBar: AppBar(title: Text(context.l10n.profileTitle)),
          body: FailureView(
            error: error,
            onRetry: () => ref.invalidate(myProfileProvider),
          ),
        ),
        data: (profile) => profile == null
            ? const ProfileScreen()
            : ProfileDetailScreen(profileId: profile.id),
      );
}
