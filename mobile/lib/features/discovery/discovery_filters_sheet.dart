import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers.dart';
import '../../core/widgets/catalog_picker.dart';
import '../../core/widgets/common.dart';
import '../../core/validation/input_validation.dart';
import '../profiles/profile_models.dart';

class DiscoveryFiltersSheet extends ConsumerStatefulWidget {
  const DiscoveryFiltersSheet({super.key, required this.filter});
  final DiscoveryFilter filter;
  @override
  ConsumerState<DiscoveryFiltersSheet> createState() =>
      _DiscoveryFiltersSheetState();
}

class _DiscoveryFiltersSheetState extends ConsumerState<DiscoveryFiltersSheet> {
  late List<String> origins = [...widget.filter.origins],
      languages = [...widget.filter.languages];
  late String? gender = widget.filter.gender;
  late final minAge = TextEditingController(
    text: widget.filter.minAge?.toString() ?? '',
  );
  late final maxAge = TextEditingController(
    text: widget.filter.maxAge?.toString() ?? '',
  );
  bool invalid = false;
  @override
  void dispose() {
    minAge.dispose();
    maxAge.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final catalog = ref.watch(catalogProvider);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          0,
          24,
          MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.filters,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              Text(l10n.filterHint),
              const SizedBox(height: 20),
              DropdownButtonFormField<String>(
                key: ValueKey(gender),
                initialValue: gender ?? '',
                decoration: InputDecoration(labelText: l10n.gender),
                items: [
                  DropdownMenuItem(value: '', child: Text(l10n.gender)),
                  DropdownMenuItem(value: 'male', child: Text(l10n.male)),
                  DropdownMenuItem(value: 'female', child: Text(l10n.female)),
                ],
                onChanged: (value) => setState(
                  () => gender = value?.isEmpty == true ? null : value,
                ),
              ),
              const SizedBox(height: 20),
              CatalogField(
                title: l10n.origins,
                options: catalog.countries,
                value: origins,
                onChanged: (value) => setState(() => origins = value),
              ),
              const SizedBox(height: 20),
              CatalogField(
                title: l10n.spokenLanguages,
                options: catalog.languages,
                value: languages,
                onChanged: (value) => setState(() => languages = value),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: minAge,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: l10n.minAge),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: maxAge,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: l10n.maxAge),
                    ),
                  ),
                ],
              ),
              if (invalid)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: InlineError(message: l10n.ageRangeInvalid),
                ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () {
                  final min = int.tryParse(normalizeDigits(minAge.text.trim())),
                      max = int.tryParse(normalizeDigits(maxAge.text.trim()));
                  bool valid(String text, int? number) =>
                      text.trim().isEmpty ||
                      (number != null && number >= 18 && number <= 120);
                  if (!valid(minAge.text, min) ||
                      !valid(maxAge.text, max) ||
                      (min != null && max != null && min > max)) {
                    setState(() => invalid = true);
                    return;
                  }
                  Navigator.pop(
                    context,
                    DiscoveryFilter(
                      origins: origins,
                      languages: languages,
                      gender: gender,
                      minAge: min,
                      maxAge: max,
                    ),
                  );
                },
                child: Text(l10n.applyFilters),
              ),
              TextButton(
                onPressed: () => setState(() {
                  origins = [];
                  languages = [];
                  gender = null;
                  minAge.clear();
                  maxAge.clear();
                  invalid = false;
                }),
                child: Text(l10n.resetFilters),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
