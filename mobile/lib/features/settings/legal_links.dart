import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../app/providers.dart';
import '../../core/widgets/common.dart';

class LegalLinks extends ConsumerWidget {
  const LegalLinks({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(configProvider);
    Future<void> open(String path) async {
      try {
        final uri = config.legalUri(path);
        if (uri != null &&
            await launchUrl(uri, mode: LaunchMode.externalApplication)) {
          return;
        }
      } catch (_) {
        /* Show the same localized fallback for unsupported links. */
      }
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.linkUnavailable)));
      }
    }

    return Wrap(
      spacing: 4,
      children: [
        TextButton(
          onPressed: () => open('cgu'),
          child: Text(context.l10n.terms),
        ),
        TextButton(
          onPressed: () => open('confidentialite'),
          child: Text(context.l10n.privacy),
        ),
        TextButton(
          onPressed: () => open('mentions-legales'),
          child: Text(context.l10n.legal),
        ),
      ],
    );
  }
}
