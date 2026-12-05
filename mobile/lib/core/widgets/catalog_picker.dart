import 'package:flutter/material.dart';
import '../config/reference_catalog.dart';
import 'common.dart';

Future<List<String>?> pickCatalog(
  BuildContext context, {
  required String title,
  required List<CatalogOption> options,
  required List<String> selected,
}) => showModalBottomSheet<List<String>>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) =>
      _CatalogPicker(title: title, options: options, selected: selected),
);

class _CatalogPicker extends StatefulWidget {
  const _CatalogPicker({
    required this.title,
    required this.options,
    required this.selected,
  });
  final String title;
  final List<CatalogOption> options;
  final List<String> selected;
  @override
  State<_CatalogPicker> createState() => _CatalogPickerState();
}

class _CatalogPickerState extends State<_CatalogPicker> {
  late final selection = widget.selected.toSet();
  String query = '';
  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    final options = [...widget.options]
      ..sort((a, b) => a.label(locale).compareTo(b.label(locale)));
    final filtered = options
        .where(
          (item) =>
              item.label(locale).toLowerCase().contains(query.toLowerCase()) ||
              item.code.toLowerCase().contains(query.toLowerCase()),
        )
        .toList();
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .85,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 16,
        ),
        child: Column(
          children: [
            Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            TextField(
              autofocus: false,
              decoration: InputDecoration(
                labelText: context.l10n.search,
                prefixIcon: const Icon(Icons.search),
              ),
              onChanged: (value) => setState(() => query = value),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                context.l10n.selectionLimit(10),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? Center(child: Text(context.l10n.noMatches))
                  : ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final item = filtered[index];
                        return CheckboxListTile(
                          value: selection.contains(item.code),
                          title: Text(item.label(locale)),
                          onChanged:
                              selection.length >= 10 &&
                                  !selection.contains(item.code)
                              ? null
                              : (checked) => setState(() {
                                  checked == true
                                      ? selection.add(item.code)
                                      : selection.remove(item.code);
                                }),
                        );
                      },
                    ),
            ),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(context, selection.toList()),
                child: Text(context.l10n.save),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CatalogField extends StatelessWidget {
  const CatalogField({
    super.key,
    required this.title,
    required this.options,
    required this.value,
    required this.onChanged,
  });
  final String title;
  final List<CatalogOption> options;
  final List<String> value;
  final ValueChanged<List<String>> onChanged;
  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    String label(String code) =>
        options
            .where((option) => option.code == code)
            .firstOrNull
            ?.label(locale) ??
        code;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OutlinedButton.icon(
          onPressed: () async {
            final result = await pickCatalog(
              context,
              title: title,
              options: options,
              selected: value,
            );
            if (result != null && context.mounted) onChanged(result);
          },
          icon: const Icon(Icons.add),
          label: Text(title),
        ),
        if (value.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: value
                .map(
                  (code) => InputChip(
                    label: Text(label(code)),
                    deleteButtonTooltipMessage: context.l10n.removeSelection(
                      label(code),
                    ),
                    onDeleted: () =>
                        onChanged(value.where((item) => item != code).toList()),
                  ),
                )
                .toList(),
          ),
      ],
    );
  }
}
