import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../core/widgets/common.dart';
import '../../core/network/app_failure.dart';
import 'relationship_controller.dart';
import 'relationship_repository.dart';

class RelationshipControls extends ConsumerWidget {
  const RelationshipControls({
    super.key,
    required this.peerId,
    this.showFavorite = true,
    this.onRefresh,
  });
  final String peerId;
  final bool showFavorite;
  final VoidCallback? onRefresh;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final own = ref.watch(myProfileProvider).value;
    if (own?.isApproved != true || own?.id == peerId) {
      return const SizedBox.shrink();
    }
    final favorites = showFavorite
        ? ref.watch(savedProfilesProvider(false))
        : null;
    final ignored = ref.watch(savedProfilesProvider(true));
    final action = ref.watch(relationshipActionProvider(peerId));
    final isFavorite =
        favorites?.asData?.value.any((r) => r.id == peerId) == true;
    final isIgnored = ignored.asData?.value.any((r) => r.id == peerId) == true;
    final l = context.l10n;
    ref.listen(relationshipActionProvider(peerId), (_, next) {
      if (next.error != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(next.error!.message(context.l10n))),
        );
      }
    });
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showFavorite)
          IconButton(
            key: const ValueKey('toggle-favorite'),
            tooltip: isFavorite ? l.removeFavorite : l.addFavorite,
            onPressed: action.busy || favorites?.asData == null
                ? null
                : () => ref
                      .read(relationshipActionProvider(peerId).notifier)
                      .set(ignored: false, value: !isFavorite),
            icon: Icon(isFavorite ? Icons.favorite : Icons.favorite_border),
          ),
        PopupMenuButton<String>(
          key: const ValueKey('profile-actions'),
          enabled: !action.busy,
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'ignore',
              enabled: ignored.asData != null,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.person_off_outlined),
                title: Text(isIgnored ? l.unignoreProfile : l.ignoreProfile),
              ),
            ),
            PopupMenuItem(
              value: 'report',
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.flag_outlined),
                title: Text(l.reportProfile),
              ),
            ),
            if (onRefresh != null)
              PopupMenuItem(value: 'refresh', child: Text(l.refresh)),
            if (ignored.hasError || favorites?.hasError == true)
              PopupMenuItem(value: 'retry', child: Text(l.refresh)),
          ],
          onSelected: (value) async {
            if (value == 'refresh') {
              onRefresh?.call();
              return;
            }
            if (value == 'retry') {
              ref.invalidate(savedProfilesProvider);
              return;
            }
            if (value == 'report') {
              await showReportDialog(context, type: 'profile', id: peerId);
              return;
            }
            final confirmed = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: Text(
                  isIgnored
                      ? context.l10n.unignoreProfile
                      : context.l10n.ignoreProfile,
                ),
                content: Text(
                  isIgnored
                      ? context.l10n.unignoreHint
                      : context.l10n.ignoreHint,
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(context.l10n.cancel),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(
                      isIgnored
                          ? context.l10n.unignoreProfile
                          : context.l10n.ignoreProfile,
                    ),
                  ),
                ],
              ),
            );
            if (confirmed != true || !context.mounted) return;
            final success = await ref
                .read(relationshipActionProvider(peerId).notifier)
                .set(ignored: true, value: !isIgnored);
            if (success && !isIgnored && context.mounted) {
              context.go('/discover');
            }
          },
        ),
      ],
    );
  }
}

const reportReasons = [
  'spam',
  'inappropriate',
  'harassment',
  'fake',
  'violence',
  'hate_speech',
  'other',
];
Future<void> showReportDialog(
  BuildContext context, {
  required String type,
  required String id,
}) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _ReportDialog(type: type, id: id),
);

class _ReportDialog extends ConsumerStatefulWidget {
  const _ReportDialog({required this.type, required this.id});
  final String type, id;
  @override
  ConsumerState<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends ConsumerState<_ReportDialog> {
  final description = TextEditingController();
  String reason = 'spam';
  bool busy = false;
  AppFailure? error;
  @override
  void dispose() {
    description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final labels = [
      l.reasonSpam,
      l.reasonInappropriate,
      l.reasonHarassment,
      l.reasonFake,
      l.reasonViolence,
      l.reasonHate,
      l.reasonOther,
    ];
    return PopScope(
      canPop: !busy,
      child: AlertDialog(
        title: Text(
          widget.type == 'message' ? l.reportMessage : l.reportProfile,
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: reason,
                isExpanded: true,
                decoration: InputDecoration(labelText: l.reportReason),
                items: [
                  for (var i = 0; i < reportReasons.length; i++)
                    DropdownMenuItem(
                      value: reportReasons[i],
                      child: Text(labels[i]),
                    ),
                ],
                onChanged: busy ? null : (v) => setState(() => reason = v!),
              ),
              const SizedBox(height: 16),
              TextField(
                key: const ValueKey('report-description'),
                controller: description,
                enabled: !busy,
                maxLength: 1000,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(labelText: l.reportDescription),
              ),
              if (error != null) InlineError(message: error!.message(l)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: busy ? null : () => Navigator.pop(context),
            child: Text(l.cancel),
          ),
          FilledButton(
            key: const ValueKey('submit-report'),
            onPressed: busy ? null : _submit,
            child: busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(l.sendReport),
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    final userId = ref.read(authStateProvider).asData?.value?.id;
    final own = ref.read(myProfileProvider).value;
    if (userId == null ||
        own?.userId != userId ||
        own?.isApproved != true ||
        (widget.type == 'profile' && own?.id == widget.id)) {
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ref
          .read(relationshipRepositoryProvider)
          .report(widget.type, widget.id, reason, description.text);
      if (!mounted || ref.read(authStateProvider).asData?.value?.id != userId) {
        return;
      }
      final messenger = ScaffoldMessenger.of(context);
      final text = context.l10n.reportSent;
      Navigator.pop(context);
      messenger.showSnackBar(SnackBar(content: Text(text)));
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = AppFailure.from(e);
        });
      }
    }
  }
}
