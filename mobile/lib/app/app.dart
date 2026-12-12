import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../features/discovery/discovery_controller.dart';
import '../features/photos/photo_repository.dart';
import '../features/settings/account_controller.dart';
import '../features/settings/account_export.dart';
import '../features/relationships/relationship_controller.dart';
import '../features/photos/photo_access_controller.dart';
import '../features/messaging/messaging_controller.dart';
import '../features/messaging/message_notifications.dart';
import 'l10n/generated/app_localizations.dart';
import 'preferences/app_preferences.dart';
import 'preferences/preferences_controller.dart';
import 'providers.dart';
import 'router.dart';
import 'theme/app_theme.dart';

class RencontreApp extends ConsumerStatefulWidget {
  const RencontreApp({super.key});
  @override
  ConsumerState<RencontreApp> createState() => _RencontreAppState();
}

class _RencontreAppState extends ConsumerState<RencontreApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        ref.read(authStateProvider).asData?.value != null) {
      ref.invalidate(memberSettingsProvider);
      ref.invalidate(myProfileProvider);
      ref.invalidate(discoveryProvider);
      ref.invalidate(profileDetailProvider);
      ref.invalidate(photoUrlsProvider);
      ref.invalidate(ownedPhotosProvider);
      ref.invalidate(myPhotoAccessProvider);
      ref.invalidate(savedProfilesProvider);
      ref.invalidate(relationshipActionProvider);
      ref.invalidate(photoAccessActionProvider);
      ref.invalidate(conversationsProvider);
      ref.invalidate(threadProvider);
      PaintingBinding.instance.imageCache.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final preferences = ref.watch(preferencesProvider);
    ref.listen(authStateProvider, (previous, next) {
      final oldId = previous?.asData?.value?.id;
      final newId = next.asData?.value?.id;
      if (oldId != null && oldId != newId) {
        unawaited(
          ref.read(accountExportProvider).clear().catchError((Object _) {}),
        );
        PaintingBinding.instance.imageCache.clear();
        PaintingBinding.instance.imageCache.clearLiveImages();
        ref.invalidate(memberSettingsProvider);
        ref.invalidate(myProfileProvider);
        ref.invalidate(profileDetailProvider);
        ref.invalidate(discoveryProvider);
        ref.invalidate(photoUrlsProvider);
        ref.invalidate(ownedPhotosProvider);
        ref.invalidate(myPhotoAccessProvider);
        ref.invalidate(savedProfilesProvider);
        ref.invalidate(relationshipActionProvider);
        ref.invalidate(photoAccessActionProvider);
        ref.invalidate(conversationsProvider);
        ref.invalidate(threadProvider);
      }
    });
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (context) => AppLocalizations.of(context).appName,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: preferences.themeMode,
      locale: preferences.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      localeListResolutionCallback: resolveAppLocale,
      routerConfig: ref.watch(routerProvider),
      builder: (_, child) =>
          MessageNotificationHost(child: child ?? const SizedBox.shrink()),
    );
  }
}
