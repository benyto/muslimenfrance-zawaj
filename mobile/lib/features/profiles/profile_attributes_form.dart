import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers.dart';
import '../../core/validation/input_validation.dart';
import '../../core/widgets/common.dart';
import 'commune_picker.dart';
import 'profile_models.dart';

class ProfileAttributesForm extends ConsumerStatefulWidget {
  const ProfileAttributesForm({
    super.key,
    required this.value,
    required this.onChanged,
    required this.enabled,
    this.commune,
  });
  final ProfileAttributes value;
  final ValueChanged<ProfileAttributes> onChanged;
  final bool enabled;
  final Commune? commune;
  @override
  ConsumerState<ProfileAttributesForm> createState() =>
      _ProfileAttributesFormState();
}

class _ProfileAttributesFormState extends ConsumerState<ProfileAttributesForm> {
  late ProfileAttributes _value;
  Commune? _commune;
  final _controllers = <String, TextEditingController>{};
  final _interest = TextEditingController();
  String? _interestError;

  @override
  void initState() {
    super.initState();
    _fill();
  }

  @override
  void didUpdateWidget(covariant ProfileAttributesForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.value, _value)) _fill();
  }

  void _fill() {
    _value = widget.value;
    _commune = widget.commune;
    final row = _value.toRow();
    final previous = _controllers.values.toList();
    for (final key in [
      'height',
      'weight',
      'occupation',
      'income_range',
      'ethnicity',
    ]) {
      _controllers[key] = TextEditingController(
        text: row[key]?.toString() ?? '',
      );
    }
    if (previous.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final controller in previous) {
          controller.dispose();
        }
      });
    }
  }

  void _change(String key, Object? value) {
    setState(() => _value = _value.withValue(key, value));
    widget.onChanged(_value);
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _interest.dispose();
    super.dispose();
  }

  Widget _text(String key, String label, int maxLength) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      key: ValueKey('profile-$key'),
      controller: _controllers[key],
      enabled: widget.enabled,
      maxLength: maxLength,
      decoration: InputDecoration(labelText: label),
      onChanged: (value) => _change(key, value),
    ),
  );
  Widget _number(String key, String label, int min, int max, String error) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: TextFormField(
          key: ValueKey('profile-$key'),
          controller: _controllers[key],
          enabled: widget.enabled,
          keyboardType: TextInputType.number,
          inputFormatters: [
            TextInputFormatter.withFunction(
              (old, next) => next.copyWith(text: normalizeDigits(next.text)),
            ),
          ],
          decoration: InputDecoration(labelText: label),
          validator: (value) {
            if (value == null || value.trim().isEmpty) return null;
            final number = int.tryParse(value.trim());
            return number == null || number < min || number > max
                ? error
                : null;
          },
          onChanged: (value) => _change(key, int.tryParse(value.trim())),
        ),
      );
  Widget _choice(String key, String label, String group) {
    final locale = Localizations.localeOf(context).languageCode;
    final options = ref.watch(catalogProvider).profileOptions[group] ?? [];
    final current = _value.toRow()[key] as String?;
    return _select(key, label, current, {
      for (final option in options) option.code: option.label(locale),
      // Preserve historical values instead of overwriting them on an unrelated edit.
      if (current != null && !options.any((option) => option.code == current))
        current: current,
    }, (value) => _change(key, value));
  }

  Widget _select(
    String key,
    String label,
    String? current,
    Map<String, String> options,
    ValueChanged<String?> onChanged,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: DropdownButtonFormField<String>(
      key: ValueKey('profile-$key-$current'),
      initialValue: current ?? '',
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        DropdownMenuItem(value: '', child: Text(context.l10n.clearValue)),
        for (final entry in options.entries)
          DropdownMenuItem(
            value: entry.key,
            child: Text(entry.value, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: widget.enabled
          ? (value) => onChanged(value == '' ? null : value)
          : null,
    ),
  );
  Widget _section(String title, List<Widget> children) => Card(
    margin: const EdgeInsets.only(bottom: 16),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 20),
          ...children,
        ],
      ),
    ),
  );
  void _addInterest() {
    final text = _interest.text.trim();
    if (text.isEmpty || text.length > 30 || _value.interests.length >= 20) {
      setState(() => _interestError = context.l10n.interestInvalid);
      return;
    }
    if (!_value.interests.contains(text)) {
      _change('interests', [..._value.interests, text]);
    }
    _interest.clear();
    setState(() => _interestError = null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _section(l10n.profileLocation, [
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              _commune?.label ?? _value.communeInseeCode ?? l10n.clearValue,
            ),
            leading: const Icon(Icons.location_on_outlined),
            trailing: _value.communeInseeCode == null
                ? null
                : IconButton(
                    tooltip: l10n.clearValue,
                    onPressed: widget.enabled
                        ? () {
                            _commune = null;
                            _change('commune_insee_code', null);
                          }
                        : null,
                    icon: const Icon(Icons.clear),
                  ),
          ),
          OutlinedButton.icon(
            key: const ValueKey('choose-city'),
            icon: const Icon(Icons.search),
            label: Text(l10n.chooseCity),
            onPressed: !widget.enabled
                ? null
                : () async {
                    final city = await pickCommune(context);
                    if (city != null && mounted) {
                      _commune = city;
                      _change('commune_insee_code', city.code);
                    }
                  },
          ),
        ]),
        _section(l10n.physicalDetails, [
          _number('height', l10n.heightLabel, 100, 250, l10n.heightInvalid),
          _number('weight', l10n.weightLabel, 30, 300, l10n.weightInvalid),
          _choice('eye_color', l10n.eyeColorLabel, 'eyeColor'),
          _choice('hair_color', l10n.hairColorLabel, 'hairColor'),
          _choice('body_type', l10n.bodyTypeLabel, 'bodyType'),
        ]),
        _section(l10n.workEducation, [
          _choice('education_level', l10n.educationLabel, 'educationLevel'),
          _text('occupation', l10n.occupationLabel, 100),
          _choice(
            'employment_status',
            l10n.employmentLabel,
            'employmentStatus',
          ),
          _text('income_range', l10n.incomeLabel, 30),
        ]),
        _section(l10n.cultureFaith, [
          _text('ethnicity', l10n.ethnicityLabel, 50),
          _choice('religion', l10n.religionLabel, 'religion'),
          _choice(
            'religiosity_level',
            l10n.religiosityLabel,
            'religiosityLevel',
          ),
        ]),
        _section(l10n.familyLifestyle, [
          _choice('relationship_goal', l10n.goalLabel, 'relationshipGoal'),
          _choice('smoker', l10n.smokerLabel, 'smoker'),
          _choice('drinker', l10n.drinkerLabel, 'drinker'),
          _select(
            'has_children',
            l10n.hasChildrenLabel,
            _value.hasChildren?.toString(),
            {'true': l10n.yesLabel, 'false': l10n.noLabel},
            (value) =>
                _change('has_children', value == null ? null : value == 'true'),
          ),
          _choice('wants_children', l10n.wantsChildrenLabel, 'wantsChildren'),
        ]),
        _section(l10n.interestsLabel, [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final text in _value.interests)
                InputChip(
                  label: Text(text),
                  deleteButtonTooltipMessage: l10n.removeSelection(text),
                  onDeleted: !widget.enabled
                      ? null
                      : () => _change(
                          'interests',
                          _value.interests
                              .where((item) => item != text)
                              .toList(),
                        ),
                ),
            ],
          ),
          TextFormField(
            key: const ValueKey('profile-interest'),
            controller: _interest,
            enabled: widget.enabled,
            maxLength: 30,
            decoration: InputDecoration(
              labelText: l10n.addInterest,
              errorText: _interestError,
            ),
            onFieldSubmitted: (_) => _addInterest(),
          ),
          OutlinedButton.icon(
            onPressed: widget.enabled ? _addInterest : null,
            icon: const Icon(Icons.add),
            label: Text(l10n.addInterest),
          ),
        ]),
      ],
    );
  }
}
