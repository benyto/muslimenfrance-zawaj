import 'dart:convert';
import 'package:flutter/services.dart';

class CatalogOption {
  const CatalogOption(this.code, this.labels);
  factory CatalogOption.fromJson(Map<String, dynamic> json) => CatalogOption(
    json['code'] as String,
    Map<String, String>.from(json['labels'] as Map),
  );
  final String code;
  final Map<String, String> labels;
  String label(String locale) => labels[locale] ?? labels['fr'] ?? code;
}

class ReferenceCatalog {
  const ReferenceCatalog({
    required this.countries,
    required this.languages,
    required this.consentVersion,
    required this.consentText,
    this.profileOptions = const {},
  });
  static Future<ReferenceCatalog> load() async {
    final json =
        jsonDecode(
              await rootBundle.loadString(
                'assets/catalogs/reference_catalog.json',
              ),
            )
            as Map<String, dynamic>;
    List<CatalogOption> options(String name) => (json[name] as List)
        .map(
          (value) =>
              CatalogOption.fromJson(Map<String, dynamic>.from(value as Map)),
        )
        .toList();
    final consent = json['consent'] as Map;
    return ReferenceCatalog(
      profileOptions: {
        for (final entry in (json['profile'] as Map<String, dynamic>).entries)
          entry.key: (entry.value as List)
              .map(
                (value) => CatalogOption.fromJson(
                  Map<String, dynamic>.from(value as Map),
                ),
              )
              .toList(),
      },
      countries: options('countries'),
      languages: options('languages'),
      consentVersion: consent['version'] as String,
      consentText: consent['text'] as String,
    );
  }

  final List<CatalogOption> countries, languages;
  final Map<String, List<CatalogOption>> profileOptions;
  final String consentVersion, consentText;
  String countryLabel(String code, String locale) =>
      countries.where((item) => item.code == code).firstOrNull?.label(locale) ??
      code;
  String languageLabel(String code, String locale) =>
      languages.where((item) => item.code == code).firstOrNull?.label(locale) ??
      code;
}
