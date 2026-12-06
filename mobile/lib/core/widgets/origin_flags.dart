import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers.dart';
import 'common.dart';

String countryFlag(String code) => String.fromCharCodes(
  code.codeUnits.map((letter) => 0x1f1e6 + letter - 0x41),
);

/// Passive overlay: keeps photo taps/swipes available beneath the badge.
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
    final max = compact ? 1 : 3;
    final extra = countries.length - max;
    final label =
        '${context.l10n.origins}: ${countries.map((code) => catalog.countryLabel(code, locale)).join(', ')}';
    return IgnorePointer(
      child: Semantics(
        label: label,
        child: ExcludeSemantics(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 5 : 8,
                vertical: compact ? 3 : 5,
              ),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: .65),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final code in countries.take(max))
                    Padding(
                      padding: EdgeInsetsDirectional.only(
                        end: countries.length > 1 ? 3 : 0,
                      ),
                      child: Text(
                        countryFlag(code),
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          fontSize: compact ? 16 : 22,
                          height: 1.2,
                        ),
                      ),
                    ),
                  if (extra > 0)
                    Text(
                      '+$extra',
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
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
