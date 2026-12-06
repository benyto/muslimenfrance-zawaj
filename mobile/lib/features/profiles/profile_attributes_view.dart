import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import 'profile_models.dart';
import 'profile_section.dart';

// Only display fields returned by get_profile_detail; never fetch raw member rows.
class ProfileAttributesView extends ConsumerWidget {
  const ProfileAttributesView({
    super.key,
    required this.value,
    this.origins = const [],
    this.languages = const [],
  });
  final ProfileAttributes value;
  final List<String> origins, languages;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).languageCode;
    final catalog = ref.watch(catalogProvider);
    String? label(String group, String? code) => code == null
        ? null
        : catalog.profileOptions[group]
                  ?.where((option) => option.code == code)
                  .firstOrNull
                  ?.label(locale) ??
              code;
    List<(String, String)> present(List<(String, String?)> rows) => [
      for (final (name, text) in rows)
        if (text?.trim().isNotEmpty == true) (name, text!),
    ];
    final family = present([
      (l10n.goalLabel, label('relationshipGoal', value.relationshipGoal)),
      (
        l10n.hasChildrenLabel,
        value.hasChildren == null
            ? null
            : value.hasChildren!
            ? l10n.yesLabel
            : l10n.noLabel,
      ),
      (l10n.wantsChildrenLabel, label('wantsChildren', value.wantsChildren)),
      (l10n.smokerLabel, label('smoker', value.smoker)),
      (l10n.drinkerLabel, label('drinker', value.drinker)),
    ]);
    final culture = present([
      (l10n.ethnicityLabel, value.ethnicity),
      (l10n.religionLabel, label('religion', value.religion)),
      (
        l10n.religiosityLabel,
        label('religiosityLevel', value.religiosityLevel),
      ),
    ]);
    final appearance = present([
      (l10n.heightLabel, value.height?.toString()),
      (l10n.weightLabel, value.weight?.toString()),
      (l10n.eyeColorLabel, label('eyeColor', value.eyeColor)),
      (l10n.hairColorLabel, label('hairColor', value.hairColor)),
      (l10n.bodyTypeLabel, label('bodyType', value.bodyType)),
    ]);
    final work = present([
      (l10n.educationLabel, label('educationLevel', value.educationLevel)),
      (l10n.occupationLabel, value.occupation),
      (l10n.employmentLabel, label('employmentStatus', value.employmentStatus)),
      (l10n.incomeLabel, value.incomeRange),
    ]);
    Widget tags(String title, List<String> labels) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: context.appColors.muted),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final text in labels) Chip(label: Text(text))],
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (value.interests.isNotEmpty)
          ProfileSection(
            title: l10n.interestsLabel,
            icon: Icons.interests_outlined,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final text in value.interests) Chip(label: Text(text)),
              ],
            ),
          ),
        if (family.isNotEmpty)
          ProfileSection(
            title: l10n.familyLifestyle,
            icon: Icons.favorite_border,
            child: ProfileFacts(values: family),
          ),
        if (culture.isNotEmpty || origins.isNotEmpty || languages.isNotEmpty)
          ProfileSection(
            title: l10n.cultureFaith,
            icon: Icons.public,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (origins.isNotEmpty)
                  tags(
                    l10n.origins,
                    origins
                        .map((code) => catalog.countryLabel(code, locale))
                        .toList(),
                  ),
                if (origins.isNotEmpty && languages.isNotEmpty)
                  const SizedBox(height: 20),
                if (languages.isNotEmpty)
                  tags(
                    l10n.spokenLanguages,
                    languages
                        .map((code) => catalog.languageLabel(code, locale))
                        .toList(),
                  ),
                if (culture.isNotEmpty) ...[
                  if (origins.isNotEmpty || languages.isNotEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Divider(),
                    ),
                  ProfileFacts(values: culture),
                ],
              ],
            ),
          ),
        if (appearance.isNotEmpty)
          ProfileSection(
            title: l10n.physicalDetails,
            icon: Icons.person_outline,
            child: ProfileFacts(values: appearance),
          ),
        if (work.isNotEmpty)
          ProfileSection(
            title: l10n.workEducation,
            icon: Icons.work_outline,
            child: ProfileFacts(values: work),
          ),
      ],
    );
  }
}
