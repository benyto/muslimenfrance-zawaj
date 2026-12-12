List<String> strings(dynamic value) =>
    (value as List?)?.whereType<String>().toList(growable: false) ?? const [];

// Prefer the current array, including an explicit empty array. Older deployed
// RPCs may still return only the legacy scalar country field.
List<String> profileOrigins(Map<String, dynamic> json) {
  if (json['origin_country_codes'] is List) {
    return strings(json['origin_country_codes']);
  }
  final legacy = json['origin_country_code'];
  return legacy is String && legacy.trim().isNotEmpty ? [legacy] : const [];
}

class ProfileAttributes {
  const ProfileAttributes({
    this.height,
    this.weight,
    this.eyeColor,
    this.hairColor,
    this.bodyType,
    this.educationLevel,
    this.occupation,
    this.employmentStatus,
    this.incomeRange,
    this.ethnicity,
    this.religion,
    this.religiosityLevel,
    this.relationshipGoal,
    this.smoker,
    this.drinker,
    this.hasChildren,
    this.wantsChildren,
    this.communeInseeCode,
    this.interests = const [],
  });
  factory ProfileAttributes.fromJson(Map<String, dynamic> json) =>
      ProfileAttributes(
        height: (json['height'] as num?)?.toInt(),
        weight: (json['weight'] as num?)?.toInt(),
        eyeColor: json['eye_color'] as String?,
        hairColor: json['hair_color'] as String?,
        bodyType: json['body_type'] as String?,
        educationLevel: json['education_level'] as String?,
        occupation: json['occupation'] as String?,
        employmentStatus: json['employment_status'] as String?,
        incomeRange: json['income_range'] as String?,
        ethnicity: json['ethnicity'] as String?,
        religion: json['religion'] as String?,
        religiosityLevel: json['religiosity_level'] as String?,
        relationshipGoal: json['relationship_goal'] as String?,
        smoker: json['smoker'] as String?,
        drinker: json['drinker'] as String?,
        hasChildren: json['has_children'] as bool?,
        wantsChildren: json['wants_children'] as String?,
        communeInseeCode: json['commune_insee_code'] as String?,
        interests: strings(json['interests']),
      );
  final int? height, weight;
  final String? eyeColor,
      hairColor,
      bodyType,
      educationLevel,
      occupation,
      employmentStatus,
      incomeRange,
      ethnicity,
      religion,
      religiosityLevel,
      relationshipGoal,
      smoker,
      drinker,
      wantsChildren,
      communeInseeCode;
  final bool? hasChildren;
  final List<String> interests;
  static String? _text(String? value) =>
      value?.trim().isEmpty == true ? null : value?.trim();
  Map<String, dynamic> toRow() => {
    'height': height,
    'weight': weight,
    'eye_color': _text(eyeColor),
    'hair_color': _text(hairColor),
    'body_type': _text(bodyType),
    'education_level': _text(educationLevel),
    'occupation': _text(occupation),
    'employment_status': _text(employmentStatus),
    'income_range': _text(incomeRange),
    'ethnicity': _text(ethnicity),
    'religion': _text(religion),
    'religiosity_level': _text(religiosityLevel),
    'relationship_goal': _text(relationshipGoal),
    'smoker': _text(smoker),
    'drinker': _text(drinker),
    'has_children': hasChildren,
    'wants_children': _text(wantsChildren),
    'commune_insee_code': communeInseeCode,
    'interests': interests.map((item) => item.trim()).toList(),
  };
  ProfileAttributes withValue(String key, Object? value) =>
      ProfileAttributes.fromJson({...toRow(), key: value});
}

class Commune {
  const Commune({
    required this.code,
    required this.name,
    this.postalCode,
    this.department,
  });
  factory Commune.fromJson(Map<String, dynamic> json) => Commune(
    code: json['code_insee'] as String,
    name: json['nom_standard'] as String? ?? json['code_insee'] as String,
    postalCode: json['code_postal'] as String?,
    department: json['dep_nom'] as String?,
  );
  final String code, name;
  final String? postalCode, department;
  String get label => [name, ?postalCode].join(' · ');
}

class MemberProfile {
  const MemberProfile({
    required this.id,
    required this.userId,
    required this.nickname,
    required this.gender,
    required this.birthdate,
    required this.status,
    this.origins = const [],
    this.languages = const [],
    this.bio = '',
    this.lookingFor = '',
    this.bioPending,
    this.lookingForPending,
    this.consentVersion,
    this.attributes = const ProfileAttributes(),
    this.commune,
  });
  factory MemberProfile.fromJson(Map<String, dynamic> json) => MemberProfile(
    attributes: ProfileAttributes.fromJson(json),
    commune: json['commune'] is Map
        ? Commune.fromJson(Map<String, dynamic>.from(json['commune'] as Map))
        : null,
    id: json['id'] as String,
    userId: json['user_id'] as String,
    nickname: json['nickname'] as String,
    gender: json['gender'] as String,
    birthdate: DateTime.parse(json['birthdate'] as String),
    status: json['moderation_status'] as String? ?? 'unknown',
    origins: profileOrigins(json),
    languages: strings(json['languages_spoken']),
    bio: json['bio'] as String? ?? '',
    lookingFor: json['looking_for'] as String? ?? '',
    bioPending: json['bio_pending'] as String?,
    lookingForPending: json['looking_for_pending'] as String?,
    consentVersion: json['special_category_consent'] == true
        ? json['special_category_consent_version'] as String?
        : null,
  );
  final String id, userId, nickname, gender, status, bio, lookingFor;
  final ProfileAttributes attributes;
  final Commune? commune;
  final DateTime birthdate;
  final List<String> origins, languages;
  final String? bioPending, lookingForPending, consentVersion;
  bool get isApproved => status == 'approved';
  bool get hasPendingTexts => bioPending != null || lookingForPending != null;
}

class ProfileEdit {
  const ProfileEdit({
    required this.nickname,
    required this.gender,
    required this.birthdate,
    required this.origins,
    required this.languages,
    required this.bio,
    required this.lookingFor,
    this.attributes = const ProfileAttributes(),
  });
  final ProfileAttributes attributes;
  final String nickname, gender, bio, lookingFor;
  final DateTime birthdate;
  final List<String> origins, languages;
  Map<String, dynamic> toRow(String userId) => {
    ...attributes.toRow(),
    'user_id': userId,
    'nickname': nickname.trim(),
    'gender': gender,
    'birthdate':
        '${birthdate.year.toString().padLeft(4, '0')}-${birthdate.month.toString().padLeft(2, '0')}-${birthdate.day.toString().padLeft(2, '0')}',
    'origin_country_codes': origins,
    'languages_spoken': languages,
    'special_category_consent': true,
  };
}

class DiscoveryProfile {
  const DiscoveryProfile({
    required this.id,
    required this.nickname,
    required this.age,
    this.city,
    this.photoKey,
    this.origins = const [],
  });
  factory DiscoveryProfile.fromJson(Map<String, dynamic> json) =>
      DiscoveryProfile(
        origins: profileOrigins(json),
        id: json['id'] as String,
        nickname: json['nickname'] as String,
        age: (json['age'] as num).toInt(),
        city: json['commune_nom'] as String?,
        photoKey: json['primary_photo_key'] as String?,
      );
  final List<String> origins;
  final String id, nickname;
  final int age;
  final String? city, photoKey;
}

enum PhotoAccessStatus { unknown, none, pending, granted }

class ProfileDetail {
  ProfileDetail.fromJson(Map<String, dynamic> json)
    : attributes = ProfileAttributes.fromJson(json),
      id = json['id'] as String,
      nickname = json['nickname'] as String,
      age = (json['age'] as num).toInt(),
      city = json['commune_nom'] as String?,
      bio = json['bio'] as String?,
      lookingFor = json['looking_for'] as String?,
      origins = profileOrigins(json),
      languages = strings(json['languages_spoken']),
      photoKeys = strings(json['photo_keys']),
      privatePhotoCount = (json['private_photo_count'] as num?)?.toInt() ?? 0,
      photoAccessStatus = switch (json['photo_access_status']) {
        'none' => PhotoAccessStatus.none,
        'pending' || 'denied' => PhotoAccessStatus.pending,
        'granted' => PhotoAccessStatus.granted,
        _ => PhotoAccessStatus.unknown,
      };
  final String id, nickname;
  final ProfileAttributes attributes;
  final int age, privatePhotoCount;
  final PhotoAccessStatus photoAccessStatus;
  int get galleryPhotoCount => photoKeys.length + privatePhotoCount;
  final String? city, bio, lookingFor;
  final List<String> origins, languages, photoKeys;

  factory ProfileDetail.fromOwner(
    MemberProfile profile,
    List<String> photos, {
    DateTime? today,
  }) {
    final now = today ?? DateTime.now();
    final birthdayPassed =
        now.month > profile.birthdate.month ||
        (now.month == profile.birthdate.month &&
            now.day >= profile.birthdate.day);
    return ProfileDetail.fromJson({
      ...profile.attributes.toRow(),
      'id': profile.id,
      'nickname': profile.nickname,
      'age': now.year - profile.birthdate.year - (birthdayPassed ? 0 : 1),
      'commune_nom': profile.commune?.name,
      'bio': profile.bioPending ?? profile.bio,
      'looking_for': profile.lookingForPending ?? profile.lookingFor,
      'origin_country_codes': profile.origins,
      'languages_spoken': profile.languages,
      'photo_keys': photos,
    });
  }
}

class DiscoveryFilter {
  const DiscoveryFilter({
    this.origins = const [],
    this.languages = const [],
    this.gender,
    this.minAge,
    this.maxAge,
  });
  final List<String> origins, languages;
  final String? gender;
  final int? minAge, maxAge;
  int get count =>
      (origins.isEmpty ? 0 : 1) +
      (languages.isEmpty ? 0 : 1) +
      (gender == null ? 0 : 1) +
      (minAge == null ? 0 : 1) +
      (maxAge == null ? 0 : 1);
  Map<String, dynamic> toRpc({int offset = 0}) => {
    'p_limit': 24,
    'p_offset': offset,
    if (origins.isNotEmpty) 'p_origin_country_codes': origins,
    if (languages.isNotEmpty) 'p_languages_spoken': languages,
    if (gender != null) 'p_gender': gender,
    if (minAge != null) 'p_min_age': minAge,
    if (maxAge != null) 'p_max_age': maxAge,
  };
}
