import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../core/network/app_failure.dart';
import '../../core/widgets/catalog_picker.dart';
import '../../core/widgets/common.dart';
import 'profile_models.dart';
import 'profile_attributes_form.dart';

class ProfileDraftGuard {
  Future<bool> Function()? confirmLeave;
}

final profileDraftGuardProvider = Provider<ProfileDraftGuard>(
  (ref) => ProfileDraftGuard(),
);

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(myProfileProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.editProfile),
        actions: [
          IconButton(
            tooltip: context.l10n.settings,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
          IconButton(
            tooltip: context.l10n.refresh,
            icon: const Icon(Icons.refresh),
            onPressed: () async {
              final canLeave =
                  await ref
                      .read(profileDraftGuardProvider)
                      .confirmLeave
                      ?.call() ??
                  true;
              if (canLeave && context.mounted) {
                ref.invalidate(myProfileProvider);
              }
            },
          ),
        ],
      ),
      body: profile.hasValue
          ? Column(
              children: [
                if (profile.hasError)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: InlineError(
                      message: AppFailure.from(
                        profile.error!,
                      ).message(context.l10n),
                    ),
                  ),
                Expanded(
                  child: _ProfileForm(
                    key: ValueKey(profile.value?.id ?? 'new'),
                    profile: profile.value,
                  ),
                ),
              ],
            )
          : profile.when(
              loading: () => Center(
                child: CircularProgressIndicator(
                  semanticsLabel: context.l10n.loading,
                ),
              ),
              error: (error, _) => FailureView(
                error: error,
                onRetry: () => ref.invalidate(myProfileProvider),
              ),
              data: (value) => _ProfileForm(
                key: ValueKey(value?.id ?? 'new'),
                profile: value,
              ),
            ),
    );
  }
}

class _ProfileForm extends ConsumerStatefulWidget {
  const _ProfileForm({super.key, required this.profile});
  final MemberProfile? profile;
  @override
  ConsumerState<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<_ProfileForm> {
  final _form = GlobalKey<FormState>();
  final _nickname = TextEditingController();
  final _bio = TextEditingController();
  final _lookingFor = TextEditingController();
  final _dateText = TextEditingController();
  late final ProfileDraftGuard _guard;
  ProfileAttributes _attributes = const ProfileAttributes();
  String? _gender;
  DateTime? _birthdate;
  List<String> _origins = [], _languages = [];
  bool _consent = false, _dirty = false, _saving = false;
  AppFailure? _error;

  @override
  void initState() {
    super.initState();
    _fill();
    _guard = ref.read(profileDraftGuardProvider);
    _guard.confirmLeave = _confirmLeave;
  }

  @override
  void didUpdateWidget(covariant _ProfileForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_dirty) _fill();
  }

  void _fill() {
    final profile = widget.profile;
    _nickname.text = profile?.nickname ?? '';
    _bio.text = profile?.bioPending ?? profile?.bio ?? '';
    _lookingFor.text = profile?.lookingForPending ?? profile?.lookingFor ?? '';
    _attributes = profile?.attributes ?? const ProfileAttributes();
    _gender = profile?.gender;
    _birthdate = profile?.birthdate;
    _origins = [...?profile?.origins];
    _languages = [...?profile?.languages];
    _consent =
        profile?.consentVersion == ref.read(catalogProvider).consentVersion;
  }

  Future<bool> _confirmLeave() async {
    if (_saving) return false;
    if (!_dirty || !mounted) return true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.unsavedTitle),
        content: Text(context.l10n.unsavedBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.keepEditing),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.discard),
          ),
        ],
      ),
    );
    if (leave == true && mounted) {
      setState(() {
        _dirty = false;
        _fill();
      });
    }
    return leave == true;
  }

  void _changed() {
    _dirty = true;
  }

  Future<void> _save() async {
    if (_saving) return;
    final invalid = _form.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      await Scrollable.ensureVisible(
        invalid.first.context,
        duration: const Duration(milliseconds: 250),
        alignment: .2,
      );
      return;
    }
    final identity = ref.read(authStateProvider).asData?.value;
    if (identity == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final catalog = ref.read(catalogProvider);
    try {
      await ref
          .read(memberRepositoryProvider)
          .saveProfile(
            identity.id,
            ProfileEdit(
              attributes: _attributes,
              nickname: _nickname.text,
              gender: _gender!,
              birthdate: _birthdate!,
              origins: _origins,
              languages: _languages,
              bio: _bio.text,
              lookingFor: _lookingFor.text,
            ),
            recordConsent:
                widget.profile?.consentVersion != catalog.consentVersion,
            consentVersion: catalog.consentVersion,
          );
      if (!mounted) return;
      setState(() => _dirty = false);
      ref.invalidate(myProfileProvider);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.saved)));
    } catch (error) {
      if (mounted) setState(() => _error = AppFailure.from(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _guard.confirmLeave = null;
    _nickname.dispose();
    _bio.dispose();
    _lookingFor.dispose();
    _dateText.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final catalog = ref.watch(catalogProvider);
    final profile = widget.profile;
    final now = DateTime.now();
    final oldest = DateTime(now.year - 120, now.month, now.day);
    final latest = DateTime(now.year - 18, now.month, now.day);
    _dateText.text = _birthdate == null
        ? ''
        : DateFormat.yMMMd(
            Localizations.localeOf(context).toLanguageTag(),
          ).format(_birthdate!);
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: SingleChildScrollView(
          child: PageBody(
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (profile == null) ...[
                    Text(
                      l10n.createProfile,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(l10n.profileIntro),
                    const SizedBox(height: 24),
                  ],
                  if (profile != null && !profile.isApproved) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.verified_user_outlined),
                            const SizedBox(height: 12),
                            Text(switch (profile.status) {
                              'pending' => l10n.pendingTitle,
                              'rejected' => l10n.rejectedTitle,
                              'disabled' => l10n.disabledTitle,
                              _ => l10n.unknownStatus,
                            }, style: Theme.of(context).textTheme.titleMedium),
                            const SizedBox(height: 8),
                            Text(switch (profile.status) {
                              'pending' => l10n.pendingBody,
                              'rejected' => l10n.rejectedBody,
                              'disabled' => l10n.disabledBody,
                              _ => l10n.unknownStatus,
                            }),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                  if (profile?.hasPendingTexts == true) ...[
                    Text(l10n.pendingTexts),
                    const SizedBox(height: 20),
                  ],
                  if (_error != null) ...[
                    InlineError(message: _error!.message(l10n)),
                    const SizedBox(height: 20),
                  ],
                  TextFormField(
                    key: const ValueKey('profile-nickname'),
                    controller: _nickname,
                    enabled: !_saving,
                    maxLength: 50,
                    decoration: InputDecoration(labelText: l10n.nickname),
                    onChanged: (_) => _changed(),
                    validator: (value) => (value?.trim().length ?? 0) >= 2
                        ? null
                        : l10n.nicknameInvalid,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    key: ValueKey(_gender),
                    initialValue: _gender == 'male' || _gender == 'female'
                        ? _gender
                        : null,
                    decoration: InputDecoration(labelText: l10n.gender),
                    items: [
                      DropdownMenuItem(value: 'male', child: Text(l10n.male)),
                      DropdownMenuItem(
                        value: 'female',
                        child: Text(l10n.female),
                      ),
                    ],
                    onChanged: _saving
                        ? null
                        : (value) => setState(() {
                            _gender = value;
                            _changed();
                          }),
                    validator: (value) =>
                        value == null ? l10n.requiredField : null,
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _dateText,
                    readOnly: true,
                    enabled: !_saving,
                    decoration: InputDecoration(
                      labelText: l10n.birthdate,
                      helperText: l10n.birthdateHint,
                      suffixIcon: const Icon(Icons.calendar_today_outlined),
                    ),
                    validator: (_) =>
                        _birthdate == null ||
                            _birthdate!.isAfter(latest) ||
                            _birthdate!.isBefore(oldest)
                        ? l10n.birthdateHint
                        : null,
                    onTap: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate:
                            _birthdate != null &&
                                !_birthdate!.isAfter(latest) &&
                                !_birthdate!.isBefore(oldest)
                            ? _birthdate
                            : latest,
                        firstDate: oldest,
                        lastDate: latest,
                        initialDatePickerMode: DatePickerMode.year,
                      );
                      if (date != null && mounted) {
                        setState(() {
                          _birthdate = date;
                          _changed();
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    key: const ValueKey('profile-bio'),
                    controller: _bio,
                    enabled: !_saving,
                    maxLength: 1000,
                    minLines: 3,
                    maxLines: 6,
                    decoration: InputDecoration(
                      labelText: l10n.aboutYou,
                      alignLabelWithHint: true,
                    ),
                    onChanged: (_) => _changed(),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _lookingFor,
                    enabled: !_saving,
                    maxLength: 1000,
                    minLines: 3,
                    maxLines: 6,
                    decoration: InputDecoration(
                      labelText: l10n.lookingFor,
                      alignLabelWithHint: true,
                    ),
                    onChanged: (_) => _changed(),
                  ),
                  const SizedBox(height: 20),
                  AbsorbPointer(
                    absorbing: _saving,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.origins,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        CatalogField(
                          title: l10n.addOrigins,
                          options: catalog.countries,
                          value: _origins,
                          onChanged: (value) => setState(() {
                            _origins = value;
                            _changed();
                          }),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          l10n.spokenLanguages,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        CatalogField(
                          title: l10n.addLanguages,
                          options: catalog.languages,
                          value: _languages,
                          onChanged: (value) => setState(() {
                            _languages = value;
                            _changed();
                          }),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  ProfileAttributesForm(
                    value: _attributes,
                    commune: profile?.commune,
                    enabled: !_saving,
                    onChanged: (value) {
                      _attributes = value;
                      _changed();
                    },
                  ),
                  const SizedBox(height: 28),
                  if (profile?.consentVersion != catalog.consentVersion) ...[
                    Text(
                      l10n.sensitiveData,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.consentHint,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        catalog.consentText,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  FormField<bool>(
                    key: ValueKey(_consent),
                    initialValue: _consent,
                    validator: (_) => _consent ? null : l10n.consentRequired,
                    builder: (field) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CheckboxListTile(
                          value: _consent,
                          contentPadding: EdgeInsets.zero,
                          title: Text(l10n.consentAgree),
                          controlAffinity: ListTileControlAffinity.leading,
                          onChanged: _saving
                              ? null
                              : (value) => setState(() {
                                  _consent = value == true;
                                  _changed();
                                }),
                        ),
                        if (field.hasError)
                          Text(
                            field.errorText!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
          child: BusyButton(label: l10n.save, busy: _saving, onPressed: _save),
        ),
      ),
    );
  }
}
