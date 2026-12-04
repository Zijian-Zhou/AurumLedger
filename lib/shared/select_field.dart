import 'package:accounting_app/app/theme.dart';
import 'package:accounting_app/shared/money_format.dart';
import 'package:accounting_app/shared/widgets.dart';
import 'package:flutter/material.dart';

/// One choice of a [SelectField].
class SelectOption<T> {
  const SelectOption(
    this.value,
    this.label, {
    this.subtitle,
    this.leading,
    this.muted = false,
    this.searchText,
  });

  final T value;
  final String label;
  final String? subtitle;
  final Widget? leading;

  /// Rendered de-emphasised (e.g. "Not used").
  final bool muted;

  /// Extra text matched by the search box.
  final String? searchText;
}

/// A form field that looks like the app's filled inputs and opens a bottom
/// sheet of choices (with a check on the current one, and search for long
/// lists) instead of the platform drop-down menu.
class SelectField<T> extends StatelessWidget {
  const SelectField({
    required this.value,
    required this.options,
    required this.onChanged,
    this.label,
    this.sheetTitle,
    this.searchable = false,
    this.dense = false,
    super.key,
  });

  final T value;
  final List<SelectOption<T>> options;
  final ValueChanged<T> onChanged;
  final String? label;
  final String? sheetTitle;
  final bool searchable;

  /// Compact variant for table-like rows (no floating label).
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    final current = options.where((o) => o.value == value).firstOrNull;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () async {
        final picked = await showSelectSheet<T>(
          context,
          title: sheetTitle ?? label,
          options: options,
          selected: value,
          searchable: searchable,
        );
        if (picked != null) onChanged(picked.$1);
      },
      child: InputDecorator(
        isEmpty: current == null,
        decoration: InputDecoration(
          labelText: label,
          isDense: dense,
          contentPadding: dense
              ? const EdgeInsets.symmetric(horizontal: 12, vertical: 10)
              : null,
          suffixIcon: Icon(Icons.expand_more_rounded, color: palette.muted),
          suffixIconConstraints: const BoxConstraints(minWidth: 40),
        ),
        child: current == null
            ? const SizedBox.shrink()
            : Row(
                children: <Widget>[
                  if (current.leading != null) ...<Widget>[
                    current.leading!,
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Text(
                      current.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          (dense
                                  ? theme.textTheme.bodyMedium
                                  : theme.textTheme.bodyLarge)
                              ?.copyWith(
                                color: current.muted ? palette.muted : null,
                              ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Shows the choices; returns the picked value wrapped in a record so a
/// nullable `T` can be chosen, or null when dismissed.
Future<(T,)?> showSelectSheet<T>(
  BuildContext context, {
  required List<SelectOption<T>> options,
  required T selected,
  String? title,
  bool searchable = false,
}) {
  return showModalBottomSheet<(T,)>(
    useRootNavigator: true,
    context: context,
    isScrollControlled: true,
    builder: (_) => _SelectSheet<T>(
      title: title,
      options: options,
      selected: selected,
      searchable: searchable,
    ),
  );
}

class _SelectSheet<T> extends StatefulWidget {
  const _SelectSheet({
    required this.options,
    required this.selected,
    required this.searchable,
    this.title,
  });

  final String? title;
  final List<SelectOption<T>> options;
  final T selected;
  final bool searchable;

  @override
  State<_SelectSheet<T>> createState() => _SelectSheetState<T>();
}

class _SelectSheetState<T> extends State<_SelectSheet<T>> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    final query = _query.trim().toLowerCase();
    final visible = query.isEmpty
        ? widget.options
        : widget.options
              .where(
                (o) => <String?>[
                  o.label,
                  o.subtitle,
                  o.searchText,
                ].any((t) => t != null && t.toLowerCase().contains(query)),
              )
              .toList();
    final height = MediaQuery.sizeOf(context).height;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: height * 0.75),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (widget.title != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text(
                  widget.title!,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            if (widget.searchable)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: TextField(
                  key: const Key('select-search'),
                  onChanged: (value) => setState(() => _query = value),
                  decoration: InputDecoration(
                    hintText: MaterialLocalizations.of(context)
                        .searchFieldLabel,
                    prefixIcon: const Icon(Icons.search_rounded),
                    isDense: true,
                  ),
                ),
              ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
                itemCount: visible.length,
                itemBuilder: (context, index) {
                  final option = visible[index];
                  final isSelected = option.value == widget.selected;
                  return ListTile(
                    key: ValueKey<String>('select-${option.label}'),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    selected: isSelected,
                    selectedTileColor: palette.goldSoft,
                    selectedColor: theme.colorScheme.onSurface,
                    leading: option.leading,
                    title: Text(
                      option.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: option.muted ? palette.muted : null,
                        fontWeight: isSelected ? FontWeight.w600 : null,
                      ),
                    ),
                    subtitle: option.subtitle == null
                        ? null
                        : Text(
                            option.subtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: palette.muted),
                          ),
                    trailing: isSelected
                        ? Icon(Icons.check_rounded, color: palette.gold)
                        : null,
                    onTap: () => Navigator.of(context).pop((option.value,)),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Symbol badge used in currency pickers.
class CurrencyBadge extends StatelessWidget {
  const CurrencyBadge(this.code, {super.key});

  final String code;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final symbol = MoneyFormat.symbol(code).trim();
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.goldSoft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            symbol == code ? code.substring(0, 1) : symbol,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(color: palette.gold, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}

/// Currency choices: badge, code and localized name; searchable by name.
List<SelectOption<String>> currencyOptions(
  BuildContext context,
  Iterable<String> codes,
) {
  final chinese = context.isChinese;
  return <SelectOption<String>>[
    for (final code in codes)
      SelectOption<String>(
        code,
        code,
        subtitle: MoneyFormat.name(code, chinese: chinese),
        leading: CurrencyBadge(code),
        searchText: MoneyFormat.name(code, chinese: !chinese),
      ),
  ];
}

/// A currency [SelectField] over every supported currency.
class CurrencyField extends StatelessWidget {
  const CurrencyField({
    required this.value,
    required this.onChanged,
    required this.label,
    this.codes,
    super.key,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final String label;

  /// Defaults to [MoneyFormat.all] plus [value].
  final Iterable<String>? codes;

  @override
  Widget build(BuildContext context) {
    return SelectField<String>(
      label: label,
      value: value,
      searchable: true,
      options: currencyOptions(
        context,
        codes ?? <String>{value, ...MoneyFormat.all},
      ),
      onChanged: onChanged,
    );
  }
}
