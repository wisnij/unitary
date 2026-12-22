import 'package:flutter/semantics.dart'
    show OrdinalSortKey, SemanticsValidationResult;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/readable_width.dart';
import '../../../shared/top_level_page.dart';
import '../../../shared/two_pane_layout.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/window_size_class.dart';
import '../../currency/presentation/currency_refresh_button.dart';
import '../data/predefined_worksheets.dart';
import '../models/worksheet.dart';
import '../services/worksheet_engine.dart';
import '../state/worksheet_provider.dart';
import '../state/worksheet_state.dart';
import 'widgets/copy_value_gesture.dart';
import 'widgets/unit_list_field.dart';
import 'widgets/worksheet_banner.dart';

/// Worksheet mode screen.
///
/// Owns its own [Scaffold] and [AppBar].  Navigation to other top-level pages
/// is delegated to [onNavigate], which is called by [AppDrawer] when the user
/// taps a navigation tile.
class WorksheetScreen extends ConsumerStatefulWidget {
  const WorksheetScreen({super.key, required this.onNavigate});

  /// Called when the user navigates to another top-level page via the drawer.
  final void Function(TopLevelPage) onNavigate;

  @override
  ConsumerState<WorksheetScreen> createState() => _WorksheetScreenState();
}

class _WorksheetScreenState extends ConsumerState<WorksheetScreen> {
  // Controllers keyed by worksheetId + rowIndex, created lazily and retained.
  final Map<String, List<TextEditingController>> _controllers = {};

  @override
  void dispose() {
    for (final list in _controllers.values) {
      for (final c in list) {
        c.dispose();
      }
    }
    super.dispose();
  }

  List<TextEditingController> _controllersFor(WorksheetTemplate template) {
    return _controllers.putIfAbsent(
      template.id,
      () => List.generate(
        template.rows.length,
        (_) => TextEditingController(),
      ),
    );
  }

  /// Syncs controller text from state for non-active rows, avoiding
  /// overwriting what the user is currently typing.
  void _syncControllers(
    WorksheetTemplate template,
    List<WorksheetCellResult> values,
    int? activeIndex,
  ) {
    final controllers = _controllersFor(template);
    for (var i = 0; i < controllers.length; i++) {
      if (i == activeIndex) {
        continue; // let the user's raw text stand
      }
      final newText = values[i].text;
      if (controllers[i].text != newText) {
        controllers[i].text = newText;
      }
    }
  }

  void _onRowChanged(String worksheetId, int rowIndex, String text) {
    ref
        .read(worksheetProvider.notifier)
        .onRowChanged(worksheetId, rowIndex, text);
  }

  void _onRowFocused(String worksheetId, int rowIndex) {
    ref.read(worksheetProvider.notifier).onRowFocused(worksheetId, rowIndex);
  }

  @override
  Widget build(BuildContext context) {
    final worksheetState = ref.watch(worksheetProvider);
    final activeId = worksheetState.worksheetId;
    // A null active id means no worksheet has been selected yet.  In that case
    // there is no template to render: the screen presents the template list
    // (compact) or a "Select a worksheet" placeholder (medium/expanded).
    final template = activeId == null
        ? null
        : predefinedWorksheets.firstWhere((t) => t.id == activeId);

    final banner = template?.banner;
    final sizeClass = WindowSizeClass.of(context);
    final usesRail = sizeClass.usesRail;
    // At medium/expanded the templates are selected from a left-pane list and
    // the AppBar shows the active template's name; at compact the AppBar hosts
    // a dropdown selector.
    final twoPane = sizeClass.showsTwoPanes;

    final sortedTemplates = [...predefinedWorksheets]
      ..sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );

    void selectTemplate(String id) =>
        ref.read(worksheetProvider.notifier).selectWorksheet(id);

    final Widget worksheetContent = template == null
        ? const _EmptyWorksheetPane()
        : _buildWorksheetContent(context, template, worksheetState, activeId!);

    final Widget appBarTitle;
    if (template == null) {
      appBarTitle = const Text('Worksheet');
    } else if (twoPane) {
      appBarTitle = Text(template.name);
    } else {
      appBarTitle = WorksheetDropdown(
        templates: sortedTemplates,
        selectedId: activeId!,
        onChanged: selectTemplate,
      );
    }

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !usesRail,
        title: appBarTitle,
        actions: [
          if (banner is CurrencyRatesBanner) const CurrencyRefreshButton(),
        ],
      ),
      drawer: usesRail
          ? null
          : AppDrawer(
              currentPage: TopLevelPage.worksheet,
              onNavigate: widget.onNavigate,
            ),
      body: SafeArea(
        child: TwoPaneLayout(
          // With no worksheet selected, compact width shows the template list;
          // once one is selected it shows that worksheet.
          compactPrimary: template == null ? PaneSide.left : PaneSide.right,
          leftSize: const PaneSize.fixed(220),
          rightSize: const PaneSize.fill(),
          left: _TemplateList(
            templates: sortedTemplates,
            selectedId: activeId,
            onSelect: selectTemplate,
          ),
          right: worksheetContent,
        ),
      ),
    );
  }

  /// Builds the scrollable row table for the active [template].
  Widget _buildWorksheetContent(
    BuildContext context,
    WorksheetTemplate template,
    WorksheetState worksheetState,
    String activeId,
  ) {
    final values = worksheetState.valuesFor(activeId, template.rows.length);
    final activeIndex = worksheetState.activeRowIndex;

    // Sync non-active controller texts from state after each rebuild.
    _syncControllers(template, values, activeIndex);

    final banner = template.banner;

    return Column(
      children: [
        if (banner != null) WorksheetBannerWidget(banner: banner),
        Expanded(
          child: ReadableWidth(
            child: LayoutBuilder(
              builder: (context, constraints) {
                // Cap the label column so the input never shrinks below 12 em.
                // IntrinsicColumnWidth then sizes the column to the widest rendered
                // label up to this cap — no TextPainter pre-measurement needed.
                const minInputEm = 12.0;
                const labelAbsoluteMax = 200.0;
                const listPadding = 16.0;
                const columnSpacing = 8.0;
                final inputFontSize =
                    Theme.of(context).textTheme.bodyLarge?.fontSize ?? 16.0;
                final maxLabelWidth =
                    (constraints.maxWidth -
                            listPadding * 2 -
                            columnSpacing -
                            minInputEm * inputFontSize)
                        .clamp(0.0, labelAbsoluteMax);

                final controllers = _controllersFor(template);
                final rowMembers = ref.watch(
                  worksheetRowMembersProvider(template.id),
                );
                final rowMemberNames = ref.watch(
                  worksheetRowMemberNamesProvider(template.id),
                );

                return SingleChildScrollView(
                  padding: const EdgeInsets.all(listPadding),
                  child: Table(
                    // The value comes first and the label after it, so each
                    // right-aligned number sits next to the label that names it.
                    columnWidths: const {
                      0: FlexColumnWidth(),
                      1: FixedColumnWidth(columnSpacing),
                      2: IntrinsicColumnWidth(),
                    },
                    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                    children: [
                      for (var i = 0; i < template.rows.length; i++)
                        _buildTableRow(
                          context,
                          template,
                          values,
                          controllers,
                          activeIndex,
                          activeId,
                          i,
                          maxLabelWidth,
                          rowMembers[i],
                          rowMemberNames[i],
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  TableRow _buildTableRow(
    BuildContext context,
    WorksheetTemplate template,
    List<WorksheetCellResult> values,
    List<TextEditingController> controllers,
    int? activeIndex,
    String activeId,
    int i,
    double maxLabelWidth,
    List<String>? members,
    List<String>? memberNames,
  ) {
    final row = template.rows[i];
    final isActive = activeIndex == i;
    // The label long-press copies the source row's text into this row.  The
    // texts of a unit list row and a plain row have different shapes, so the
    // transfer is only offered between plain rows.
    final canTransfer =
        activeIndex != null &&
        activeIndex != i &&
        row.kind is! UnitListRow &&
        template.rows[activeIndex].kind is! UnitListRow;

    // Every cell is wrapped in TableCell: besides vertical alignment, it
    // gives the cell's semantics node the `cell` role, which RenderTable
    // needs to position descendant semantics correctly.  Without it the
    // table adds a cell-offset transform on top of the child's own offset,
    // shifting assistive-technology focus rectangles sideways off the
    // rendered fields.
    //
    // The label is drawn after the field, but the sort keys make a screen
    // reader read it first: a plain field has no label of its own, so the
    // label read just before it is what names it.
    return TableRow(
      key: ValueKey('${template.id}_row_$i'),
      children: [
        // Input cell — fills the space the label leaves via FlexColumnWidth.
        TableCell(
          child: Semantics(
            sortKey: const OrdinalSortKey(1),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              // A unit list row shows a segment per member; any other row (and
              // a unit list row whose expression is not a valid list) shows a
              // single field.
              child: members != null
                  ? UnitListField(
                      rowLabel: row.label,
                      members: members,
                      memberNames: memberNames,
                      text: values[i].text,
                      isError: values[i].isError,
                      isSource: isActive,
                      onChanged: (text) => _onRowChanged(activeId, i, text),
                      onCopy: (text) => _copyText(context, text),
                      onFocused: () => _onRowFocused(activeId, i),
                    )
                  : CopyValueGesture(
                      onCopy: () => _copyText(context, controllers[i].text),
                      child: Focus(
                        onFocusChange: (focused) {
                          if (focused) {
                            _onRowFocused(activeId, i);
                          }
                        },
                        // This inner Semantics must wrap the TextField directly: its
                        // validationResult then merges into the text field's own
                        // semantics node, so assistive technology announces the error
                        // state as first-class field state.  (On the outer wrapper
                        // above it would stay on the wrapper's node instead.)
                        child: Semantics(
                          validationResult: values[i].isError
                              ? SemanticsValidationResult.invalid
                              : SemanticsValidationResult.none,
                          child: TextField(
                            controller: controllers[i],
                            style: values[i].isError
                                ? TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                  )
                                : null,
                            // Numbers are right-aligned; an error message reads
                            // from its icon on the left.
                            textAlign: values[i].isError
                                ? TextAlign.left
                                : TextAlign.right,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                              signed: true,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(
                                  r'^-?[0-9]*\.?[0-9]*(?:[eE][+-]?[0-9]*)?$',
                                ),
                              ),
                            ],
                            decoration: InputDecoration(
                              border: const OutlineInputBorder(),
                              // Source-row indicator: the fill tint below is far too
                              // low-contrast to satisfy WCAG 1.4.11 (≈1.1:1), so the
                              // source row gets a primary border at double width —
                              // the color clears 3:1 against the surface and the
                              // width difference is the non-color cue (WCAG 1.4.1).
                              // The border draws inward, leaving field geometry
                              // unchanged.
                              enabledBorder: isActive
                                  ? OutlineInputBorder(
                                      borderSide: BorderSide(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.primary,
                                        width: 2,
                                      ),
                                    )
                                  : null,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 10,
                              ),
                              // Non-color error indicator, matching the freeform error
                              // display; the semantic label conveys the error state to
                              // assistive technology alongside the message text.
                              prefixIcon: values[i].isError
                                  ? Icon(
                                      Icons.error_outline,
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.error,
                                      size: 20,
                                      semanticLabel: 'Error',
                                    )
                                  : null,
                              // The default prefix-icon minimum (48 dp) would make
                              // erroring fields taller than normal ones.
                              prefixIconConstraints: const BoxConstraints(
                                minWidth: 32,
                                minHeight: 0,
                              ),
                              fillColor: isActive
                                  ? Theme.of(
                                      context,
                                    ).colorScheme.primaryContainer.withValues(
                                      alpha: 0.3,
                                    )
                                  : null,
                              filled: isActive,
                            ),
                            onChanged: (text) =>
                                _onRowChanged(activeId, i, text),
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ),
        // Spacer cell (FixedColumnWidth(8) provides the gap).
        const TableCell(child: SizedBox.shrink()),
        // Label cell — intrinsic width, capped at maxLabelWidth.  The cell
        // is as tall as its row, and the whole of it takes the transfer long
        // press, so a short label is still easy to hit.
        TableCell(
          verticalAlignment: TableCellVerticalAlignment.intrinsicHeight,
          child: Semantics(
            sortKey: const OrdinalSortKey(0),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onLongPress: canTransfer
                  ? () {
                      final sourceText = values[activeIndex].text;
                      if (sourceText.isEmpty) {
                        return;
                      }
                      controllers[i].text = sourceText;
                      _onRowChanged(activeId, i, sourceText);
                    }
                  : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxLabelWidth),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        row.label,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      // A screen reader reads only the label, which names
                      // the unit in words.  Read aloud, the expression's
                      // abbreviations and symbols come out wrong ("ft" as
                      // "fort", "″" as "quote").
                      ExcludeSemantics(
                        child: Text(
                          row.expression,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(context).colorScheme.primary,
                                fontWeight: FontWeight.w500,
                              ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Copies [text] to the clipboard with a confirmation snackbar; a no-op
  /// when [text] is empty.  Shared by the long-press gesture and its custom
  /// semantics action, for plain and unit list rows.
  void _copyText(BuildContext context, String text) {
    if (text.isEmpty) {
      return;
    }
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Copied $text'),
        duration: const Duration(seconds: 1),
      ),
    );
  }
}

/// Dropdown widget for selecting a worksheet template.
///
/// Used as the AppBar title in [WorksheetScreen].
class WorksheetDropdown extends StatelessWidget {
  final List<WorksheetTemplate> templates;
  final String selectedId;
  final ValueChanged<String> onChanged;

  const WorksheetDropdown({
    super.key,
    required this.templates,
    required this.selectedId,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return DropdownButton<String>(
      value: selectedId,
      underline: const SizedBox.shrink(),
      style: textTheme.bodyLarge?.copyWith(color: colorScheme.onSurface),
      icon: const Icon(Icons.arrow_drop_down),
      selectedItemBuilder: (context) => [
        for (final t in templates)
          DropdownMenuItem(
            value: t.id,
            child: Text(
              t.name,
              style: textTheme.titleLarge?.copyWith(
                color: colorScheme.onSurface,
              ),
            ),
          ),
      ],
      items: [
        for (final t in templates)
          DropdownMenuItem(value: t.id, child: Text(t.name)),
      ],
      onChanged: (id) {
        if (id != null) {
          onChanged(id);
        }
      },
    );
  }
}

/// Left-pane list of worksheet templates shown at medium and expanded widths,
/// and the full-screen selection list shown at compact width when no worksheet
/// is selected.
///
/// Lists [templates] (expected pre-sorted) with the active template
/// highlighted; tapping one invokes [onSelect].  [selectedId] is `null` when no
/// worksheet is selected, in which case no tile is highlighted.
class _TemplateList extends StatelessWidget {
  const _TemplateList({
    required this.templates,
    required this.selectedId,
    required this.onSelect,
  });

  final List<WorksheetTemplate> templates;
  final String? selectedId;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        for (final t in templates)
          ListTile(
            title: Text(t.name),
            selected: t.id == selectedId,
            onTap: () => onSelect(t.id),
          ),
      ],
    );
  }
}

/// Placeholder shown in the worksheet's content pane when no worksheet is
/// selected (medium and expanded widths only; at compact width the template
/// list occupies the whole screen instead).
class _EmptyWorksheetPane extends StatelessWidget {
  const _EmptyWorksheetPane();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Text(
        'Select a worksheet',
        style: theme.textTheme.bodyLarge?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
