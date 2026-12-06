import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers.dart';
import '../../core/widgets/common.dart';
import 'profile_models.dart';

Future<Commune?> pickCommune(BuildContext context) =>
    showModalBottomSheet<Commune>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _CommunePicker(),
    );

class _CommunePicker extends ConsumerStatefulWidget {
  const _CommunePicker();
  @override
  ConsumerState<_CommunePicker> createState() => _CommunePickerState();
}

class _CommunePickerState extends ConsumerState<_CommunePicker> {
  Timer? _debounce;
  int _request = 0;
  String _query = '';
  List<Commune> _items = [];
  Object? _error;
  bool _loading = false;

  void _search(String value) {
    _debounce?.cancel();
    final request = ++_request;
    setState(() {
      _query = value.trim();
      _items = [];
      _error = null;
      _loading = _query.length >= 2;
    });
    if (!_loading) return;
    _debounce = Timer(
      const Duration(milliseconds: 350),
      () => _load(request, _query),
    );
  }

  Future<void> _load(int request, String query) async {
    try {
      final items = await ref
          .read(memberRepositoryProvider)
          .searchCommunes(query);
      if (mounted && request == _request) {
        setState(() {
          _items = items;
          _loading = false;
        });
      }
    } catch (error) {
      if (mounted && request == _request) {
        setState(() {
          _error = error;
          _loading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: MediaQuery.sizeOf(context).height * .85,
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: ListView(
        key: const ValueKey('commune-results'),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.l10n.chooseCity,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: context.l10n.close,
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('commune-search'),
            decoration: InputDecoration(
              labelText: context.l10n.search,
              helperText: context.l10n.citySearchHint,
              helperMaxLines: 3,
            ),
            onChanged: _search,
          ),
          const SizedBox(height: 12),
          if (_loading)
            Center(
              child: CircularProgressIndicator(
                semanticsLabel: context.l10n.loading,
              ),
            )
          else if (_error != null)
            FailureView(error: _error!, onRetry: () => _search(_query))
          else if (_query.length >= 2 && _items.isEmpty)
            Center(child: Text(context.l10n.noMatches))
          else
            for (final item in _items)
              ListTile(
                title: Text(item.label),
                subtitle: item.department == null
                    ? null
                    : Text(item.department!),
                onTap: () => Navigator.pop(context, item),
              ),
        ],
      ),
    ),
  );
}
