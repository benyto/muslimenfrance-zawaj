List<String> strings(dynamic value) =>
    (value as List?)?.whereType<String>().toList(growable: false) ?? const [];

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
  });
  factory MemberProfile.fromJson(Map<String, dynamic> json) => MemberProfile(
    id: json['id'] as String,
    userId: json['user_id'] as String,
    nickname: json['nickname'] as String,
    gender: json['gender'] as String,
    birthdate: DateTime.parse(json['birthdate'] as String),
    status: json['moderation_status'] as String? ?? 'unknown',
    origins: strings(json['origin_country_codes']),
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
  });
  final String nickname, gender, bio, lookingFor;
  final DateTime birthdate;
  final List<String> origins, languages;
  Map<String, dynamic> toRow(String userId) => {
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
  });
  factory DiscoveryProfile.fromJson(Map<String, dynamic> json) =>
      DiscoveryProfile(
        id: json['id'] as String,
        nickname: json['nickname'] as String,
        age: (json['age'] as num).toInt(),
        city: json['commune_nom'] as String?,
        photoKey: json['primary_photo_key'] as String?,
      );
  final String id, nickname;
  final int age;
  final String? city, photoKey;
}

class ProfileDetail {
  ProfileDetail.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      nickname = json['nickname'] as String,
      age = (json['age'] as num).toInt(),
      city = json['commune_nom'] as String?,
      bio = json['bio'] as String?,
      lookingFor = json['looking_for'] as String?,
      origins = strings(json['origin_country_codes']),
      languages = strings(json['languages_spoken']),
      photoKeys = strings(json['photo_keys']),
      privatePhotoCount = (json['private_photo_count'] as num?)?.toInt() ?? 0;
  final String id, nickname;
  final int age, privatePhotoCount;
  final String? city, bio, lookingFor;
  final List<String> origins, languages, photoKeys;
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
