import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers.dart';
import 'common.dart';

String countryFlag(String code) => String.fromCharCodes(
  code.codeUnits.map((letter) => 0x1f1e6 + letter - 0x41),
);

/// Accessible origin badge used beside member aliases.
class OriginFlags extends ConsumerWidget {
  const OriginFlags({super.key, required this.codes, this.compact = false});
  final List<String> codes;
  final bool compact;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(catalogProvider);
    final known = catalog.countries.map((country) => country.code).toSet();
    final countries = codes
        .map((code) => code.trim().toUpperCase())
        .where(
          (code) =>
              RegExp(r'^[A-Z]{2}$').hasMatch(code) && known.contains(code),
        )
        .toSet()
        .toList();
    if (countries.isEmpty) return const SizedBox.shrink();
    final locale = Localizations.localeOf(context).languageCode;
    final label =
        '${context.l10n.origins}: ${countries.map((code) => catalog.countryLabel(code, locale)).join(', ')}';
    return IgnorePointer(
      child: Semantics(
        label: label,
        child: ExcludeSemantics(
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 5 : 8,
              vertical: compact ? 3 : 5,
            ),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Wrap(
              spacing: 3,
              runSpacing: 3,
              children: [
                for (final code in countries)
                  Text(
                    countryFlag(code),
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(fontSize: compact ? 24 : 28, height: 1.2),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class PhotoWithOrigins extends StatelessWidget {
  const PhotoWithOrigins({
    super.key,
    required this.child,
    required this.origins,
    this.compact = false,
  });
  final Widget child;
  final List<String> origins;
  final bool compact;
  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      child,
      PositionedDirectional(
        bottom: compact ? 4 : 8,
        start: compact ? 4 : 8,
        end: compact ? 4 : 8,
        child: Align(
          alignment: AlignmentDirectional.bottomStart,
          child: OriginFlags(codes: origins, compact: compact),
        ),
      ),
    ],
  );
}

/// Alias and origins stay together, independent of gallery/photo availability.
class ProfileAlias extends StatelessWidget {
  const ProfileAlias({
    super.key,
    required this.nickname,
    required this.origins,
    this.style,
    this.compact = false,
  });
  final String nickname;
  final List<String> origins;
  final TextStyle? style;
  final bool compact;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 4,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(
        nickname,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
      if (origins.isNotEmpty) OriginFlags(codes: origins, compact: compact),
    ],
  );
}
