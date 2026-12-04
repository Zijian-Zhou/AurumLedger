import 'package:accounting_app/app/providers.dart';
import 'package:accounting_app/app/theme.dart';
import 'package:accounting_app/core/domain/bookkeeping_models.dart';
import 'package:accounting_app/l10n/app_localizations.dart';
import 'package:accounting_app/shared/category_style.dart';
import 'package:accounting_app/shared/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Add, edit, archive and drag-reorder categories for the current ledger.
/// Each top-level category can hold subcategories (one level deep).
class CategoriesPage extends ConsumerStatefulWidget {
  const CategoriesPage({this.initialKind = EventKind.expense, super.key});

  final EventKind initialKind;

  @override
  ConsumerState<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends ConsumerState<CategoriesPage> {
  late EventKind _kind = widget.initialKind;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = Palette.of(context);
    final all = ref.watch(categoriesProvider(_kind));
    final ids = all.map((c) => c.id).toSet();
    // Subcategories whose parent was archived are shown at the top level.
    final categories = all
        .where((c) => c.parentId == null || !ids.contains(c.parentId))
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.categories),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SegmentedButton<EventKind>(
              showSelectedIcon: false,
              segments: <ButtonSegment<EventKind>>[
                ButtonSegment(
                  value: EventKind.expense,
                  label: Text(l10n.expense),
                ),
                ButtonSegment(
                  value: EventKind.income,
                  label: Text(l10n.income),
                ),
              ],
              selected: <EventKind>{_kind},
              onSelectionChanged: (value) =>
                  setState(() => _kind = value.single),
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('new-category'),
        onPressed: () => _edit(context, null),
        icon: const Icon(Icons.add_rounded),
        label: Text(l10n.newCategory),
      ),
      body: ReorderableListView.builder(
        // Our own handle only (desktop/web would add a second one).
        buildDefaultDragHandles: false,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        itemCount: categories.length,
        onReorderItem: (from, to) {
          final ids = categories.map((c) => c.id).toList();
          final moved = ids.removeAt(from);
          ids.insert(to, moved);
          ref.read(storeProvider).reorderCategories(ids);
        },
        itemBuilder: (context, index) {
          final category = categories[index];
          final children = all.where((c) => c.parentId == category.id).toList();
          final color = CategoryPalette.of(
            category.color,
            fallbackIndex: index,
          );
          return Card(
            key: ValueKey<String>(category.id),
            margin: const EdgeInsets.only(bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                ListTile(
                  leading: CategoryAvatar(
                    icon: CategoryIcons.of(category.icon),
                    color: color,
                  ),
                  title: Text(category.name),
                  onTap: () => _edit(context, category),
                  trailing: ReorderableDragStartListener(
                    index: index,
                    child: Icon(
                      Icons.drag_handle_rounded,
                      color: palette.muted,
                    ),
                  ),
                ),
                if (category.parentId == null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(68, 0, 12, 12),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: <Widget>[
                        for (final child in children)
                          ActionChip(
                            key: Key('subcategory-${child.name}'),
                            avatar: Icon(
                              CategoryIcons.of(child.icon),
                              size: 16,
                              color: CategoryPalette.of(
                                child.color,
                                fallbackIndex: index,
                              ),
                            ),
                            label: Text(child.name),
                            onPressed: () => _edit(context, child),
                          ),
                        ActionChip(
                          key: Key('add-subcategory-${category.name}'),
                          avatar: Icon(
                            Icons.add_rounded,
                            size: 16,
                            color: palette.muted,
                          ),
                          label: Text(l10n.addSubcategory),
                          onPressed: () =>
                              _edit(context, null, parent: category),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _edit(
    BuildContext context,
    CategoryView? category, {
    CategoryView? parent,
  }) {
    return showModalBottomSheet<void>(
      useRootNavigator: true,
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          _CategoryEditor(kind: _kind, category: category, parent: parent),
    );
  }
}

class _CategoryEditor extends ConsumerStatefulWidget {
  const _CategoryEditor({required this.kind, this.category, this.parent});

  final EventKind kind;
  final CategoryView? category;

  /// Set when creating a subcategory.
  final CategoryView? parent;

  @override
  ConsumerState<_CategoryEditor> createState() => _CategoryEditorState();
}

class _CategoryEditorState extends ConsumerState<_CategoryEditor> {
  late final _name = TextEditingController(text: widget.category?.name);
  late String _icon = widget.category?.icon ?? widget.parent?.icon ?? 'other';

  /// Icon group shown in the picker: the one holding the current icon.
  late String _group = CategoryIcons.groups.entries
      .firstWhere(
        (group) => group.value.containsKey(_icon),
        orElse: () => CategoryIcons.groups.entries.first,
      )
      .key;
  late int _color =
      widget.category?.color ??
      widget.parent?.color ??
      CategoryPalette.colors.first;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final store = ref.read(storeProvider);
    try {
      if (widget.category == null) {
        store.createCategory(
          ledgerId: ref.read(currentLedgerProvider)!.id,
          name: name,
          kind: widget.kind,
          icon: _icon,
          color: _color,
          parentId: widget.parent?.id,
        );
      } else {
        store.updateCategory(
          id: widget.category!.id,
          name: name,
          icon: _icon,
          color: _color,
        );
      }
      Navigator.of(context).pop();
    } on Object catch (error) {
      showError(context, error);
    }
  }

  Future<void> _archive() async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.archiveCategory),
        content: Text(l10n.archiveCategoryBody),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    ref.read(storeProvider).archiveCategory(widget.category!.id);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (widget.parent != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    l10n.subcategoryOf(widget.parent!.name),
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: palette.muted,
                    ),
                  ),
                ),
              Row(
                children: <Widget>[
                  CategoryAvatar(
                    icon: CategoryIcons.of(_icon),
                    color: Color(_color),
                    size: 52,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextField(
                      key: const Key('category-name'),
                      controller: _name,
                      autofocus: widget.category == null,
                      decoration: InputDecoration(labelText: l10n.categoryName),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(l10n.color, style: theme.textTheme.labelLarge),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: <Widget>[
                  for (final color in CategoryPalette.colors)
                    GestureDetector(
                      onTap: () => setState(() => _color = color),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: Color(color),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: color == _color
                                ? theme.colorScheme.onSurface
                                : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              Text(l10n.icon, style: theme.textTheme.labelLarge),
              const SizedBox(height: 10),
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: <Widget>[
                    for (final group in CategoryIcons.groups.keys)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          key: Key('icon-group-$group'),
                          showCheckmark: false,
                          label: Text(iconGroupLabel(l10n, group)),
                          selected: group == _group,
                          onSelected: (_) => setState(() => _group = group),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              AnimatedSize(
                duration: const Duration(milliseconds: 160),
                alignment: Alignment.topCenter,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = (constraints.maxWidth / 52).floor().clamp(
                      5,
                      10,
                    );
                    final size = constraints.maxWidth / columns;
                    return Wrap(
                      children: <Widget>[
                        for (final entry
                            in CategoryIcons.groups[_group]!.entries)
                          SizedBox(
                            width: size,
                            height: size,
                            child: Center(
                              child: InkResponse(
                                key: Key('icon-${entry.key}'),
                                onTap: () => setState(() => _icon = entry.key),
                                radius: 24,
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 140),
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: entry.key == _icon
                                        ? Color(_color)
                                        : palette.cardHigh,
                                  ),
                                  child: Icon(
                                    entry.value,
                                    size: 22,
                                    color: entry.key == _icon
                                        ? Colors.white
                                        : null,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: <Widget>[
                  if (widget.category != null) ...<Widget>[
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 52),
                          foregroundColor: palette.expense,
                        ),
                        onPressed: _archive,
                        child: Text(l10n.archiveCategory),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: FilledButton(
                      key: const Key('category-save'),
                      onPressed: _save,
                      child: Text(l10n.save),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String iconGroupLabel(AppLocalizations l10n, String group) => switch (group) {
  'food' => l10n.iconGroupFood,
  'transport' => l10n.iconGroupTransport,
  'shopping' => l10n.iconGroupShopping,
  'home' => l10n.iconGroupHome,
  'fun' => l10n.iconGroupFun,
  'travel' => l10n.iconGroupTravel,
  'health' => l10n.iconGroupHealth,
  'family' => l10n.iconGroupFamily,
  'learning' => l10n.iconGroupLearning,
  'finance' => l10n.iconGroupFinance,
  _ => l10n.iconGroupOther,
};
