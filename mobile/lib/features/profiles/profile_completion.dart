import 'profile_models.dart';

const profileCompletionThreshold = 90;

// Same optional criteria as the web score. Required identity fields do not
// inflate completion; a deliberate "no children" answer still counts.
int computeProfileCompletion(MemberProfile? profile, int photoCount) {
  if (profile == null) return 0;
  final row = profile.attributes.toRow();
  final values = <Object?>[
    profile.bioPending ?? profile.bio,
    profile.lookingForPending ?? profile.lookingFor,
    for (final field in [
      'height',
      'weight',
      'eye_color',
      'hair_color',
      'body_type',
      'education_level',
      'occupation',
      'employment_status',
      'income_range',
      'ethnicity',
      'religion',
      'religiosity_level',
      'relationship_goal',
      'smoker',
      'drinker',
      'wants_children',
      'commune_insee_code',
    ])
      row[field],
  ];
  var filled = values
      .where(
        (value) =>
            value != null && (value is! String || value.trim().isNotEmpty),
      )
      .length;
  if (profile.origins.isNotEmpty) filled++;
  if (profile.languages.isNotEmpty) filled++;
  if (profile.attributes.interests.isNotEmpty) filled++;
  if (profile.attributes.hasChildren != null) filled++;
  if (photoCount > 0) filled++;
  return (filled / (values.length + 5) * 100).round();
}
