import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/models/unit_repository_provider.dart';
import '../../../core/domain/parser/expression_parser.dart';
import '../../settings/state/settings_provider.dart';
import '../data/predefined_worksheets.dart';
import '../data/worksheet_repository.dart';
import '../models/worksheet.dart';
import '../services/worksheet_engine.dart';
import 'worksheet_state.dart';

/// Provides the [WorksheetRepository] instance.
///
/// Must be overridden in [ProviderScope] with an initialized repository.
final worksheetRepositoryProvider = Provider<WorksheetRepository>(
  (ref) => throw UnimplementedError(
    'worksheetRepositoryProvider must be overridden',
  ),
);

/// Singleton parser shared by the worksheet feature, backed by the shared
/// [unitRepositoryProvider] so worksheet conversions reflect live currency
/// rates.
final _worksheetParserProvider = Provider<ExpressionParser>((ref) {
  return ExpressionParser(repo: ref.read(unitRepositoryProvider));
});

/// The member texts of each row of the template with the given id: the
/// members of a [UnitListRow], or `null` for any other row (and for a unit
/// list row whose expression is not a valid unit list).
///
/// Computed once per template; unit list definitions do not change while the
/// app runs.
final worksheetRowMembersProvider =
    Provider.family<List<List<String>?>, String>((ref, templateId) {
      final parser = ref.read(_worksheetParserProvider);
      final template = predefinedWorksheets.firstWhere(
        (t) => t.id == templateId,
      );
      return [
        for (final row in template.rows)
          row.kind is UnitListRow
              ? unitListMemberTexts(parser, row.expression)
              : null,
      ];
    });

/// For each row of a template, the spoken names of its unit list members (see
/// [unitListMemberNames]), or `null` for a row that is not a unit list row.
///
/// Computed once per template, like [worksheetRowMembersProvider].
final worksheetRowMemberNamesProvider =
    Provider.family<List<List<String>?>, String>((ref, templateId) {
      final parser = ref.read(_worksheetParserProvider);
      final template = predefinedWorksheets.firstWhere(
        (t) => t.id == templateId,
      );
      return [
        for (final row in template.rows)
          row.kind is UnitListRow
              ? unitListMemberNames(parser, row.expression)
              : null,
      ];
    });

/// Non-autoDispose provider: worksheet values persist across navigation.
final worksheetProvider = NotifierProvider<WorksheetNotifier, WorksheetState>(
  WorksheetNotifier.new,
);

/// Manages worksheet evaluation state.
class WorksheetNotifier extends Notifier<WorksheetState> {
  @override
  WorksheetState build() {
    final persist = ref.watch(worksheetRepositoryProvider).load();

    // Recompute every persisted-source template's display values whenever
    // dynamic units change (e.g. after a currency rate refresh), so values
    // already on screen reflect the new rates.
    ref.listen<int>(unitRepositoryVersionProvider, (_, _) {
      final updatedPersist = ref.read(worksheetRepositoryProvider).load();
      state = state.copyWith(
        worksheetValues: _computeAllFromSources(updatedPersist),
      );
    });

    return WorksheetState(
      worksheetId: persist.activeWorksheetId,
      activeRowIndex: null,
      worksheetValues: _computeAllFromSources(persist),
    );
  }

  /// Computes display values for every template with a persisted source
  /// entry in [persist], by re-running the engine for each.
  ///
  /// Templates with no persisted source are omitted (left blank). A
  /// template whose computation fails is also omitted rather than crashing
  /// the whole recompute.
  Map<String, List<WorksheetCellResult>> _computeAllFromSources(
    WorksheetPersistState persist,
  ) {
    final parser = ref.read(_worksheetParserProvider);
    final settings = ref.read(settingsProvider);

    final seededValues = <String, List<WorksheetCellResult>>{};
    for (final entry in persist.sources.entries) {
      final templateId = entry.key;
      final source = entry.value;
      final template = predefinedWorksheets
          .where((t) => t.id == templateId)
          .firstOrNull;
      if (template == null) {
        continue;
      }
      if (!_fitsRow(parser, template.rows, source)) {
        continue;
      }

      try {
        final result = computeWorksheet(
          rows: template.rows,
          sourceIndex: source.rowIndex,
          sourceText: source.text,
          parser: parser,
          settings: settings,
        );

        final cells = List<WorksheetCellResult>.filled(
          template.rows.length,
          const WorksheetCellResult.value(''),
        );
        cells[source.rowIndex] = WorksheetCellResult.value(source.text);
        for (var i = 0; i < result.values.length; i++) {
          if (i == source.rowIndex) {
            continue;
          }
          cells[i] = result.values[i] ?? const WorksheetCellResult.value('');
        }
        seededValues[templateId] = cells;
      } catch (_) {
        // Leave this template blank rather than crashing on restore.
      }
    }

    return seededValues;
  }

  /// Whether a saved [source] has the right shape for the row it names.
  ///
  /// Saved values are stored by row index, so a value saved before rows were
  /// added can come back on a different row.  A value whose text has the
  /// wrong number of `;`-separated parts for that row is not restored: on a
  /// unit list row it would be invalid input and clear the whole worksheet.
  static bool _fitsRow(
    ExpressionParser parser,
    List<WorksheetRow> rows,
    WorksheetSourceEntry source,
  ) {
    if (source.rowIndex < 0 || source.rowIndex >= rows.length) {
      return false;
    }
    final row = rows[source.rowIndex];
    final parts = source.text.split(';').length;
    if (row.kind is! UnitListRow) {
      return parts == 1;
    }
    final members = unitListMemberTexts(parser, row.expression);
    return members != null && parts == members.length;
  }

  /// Switches to a different worksheet template.
  ///
  /// Preserves display values for all worksheets; each template has its own
  /// independent set of values.  Does not trigger recalculation.
  void selectWorksheet(String id) {
    if (id == state.worksheetId) {
      return;
    }
    state = state.copyWith(worksheetId: id, clearActiveRow: true);
    _persist();
  }

  /// Records that the user focused [rowIndex] in [worksheetId].
  ///
  /// Mere focus does NOT transfer source ownership or trigger recalculation.
  /// Only a keystroke (via [onRowChanged]) does that.
  void onRowFocused(String worksheetId, int rowIndex) {
    // Intentionally a no-op for recalculation purposes.
    // Retained as an explicit hook in case the UI needs focus tracking later.
  }

  /// Called when the user types in [rowIndex] of [worksheetId].
  ///
  /// Immediately updates the active row's raw text, then runs the engine
  /// synchronously to recompute all other rows.
  void onRowChanged(String worksheetId, int rowIndex, String text) {
    final template = predefinedWorksheets.firstWhere(
      (t) => t.id == worksheetId,
    );
    final current = state.valuesFor(worksheetId, template.rows.length);

    // Update source row immediately with raw text; mark it active.
    final updated = List<WorksheetCellResult>.from(current);
    updated[rowIndex] = WorksheetCellResult.value(text);

    state = state.copyWith(
      activeRowIndex: rowIndex,
      worksheetValues: {
        ...state.worksheetValues,
        worksheetId: updated,
      },
    );

    _runEngine(worksheetId, template, rowIndex, text);
    _persist(
      sourceWorksheetId: worksheetId,
      sourceRowIndex: rowIndex,
      sourceText: text,
    );
  }

  void _runEngine(
    String worksheetId,
    WorksheetTemplate template,
    int sourceIndex,
    String sourceText,
  ) {
    final parser = ref.read(_worksheetParserProvider);
    final settings = ref.read(settingsProvider);

    final result = computeWorksheet(
      rows: template.rows,
      sourceIndex: sourceIndex,
      sourceText: sourceText,
      parser: parser,
      settings: settings,
    );

    final current = state.valuesFor(worksheetId, template.rows.length);
    final updated = List<WorksheetCellResult>.from(current);

    for (var i = 0; i < result.values.length; i++) {
      if (i == sourceIndex) {
        continue; // preserve raw text
      }
      updated[i] = result.values[i] ?? const WorksheetCellResult.value('');
    }

    state = state.copyWith(
      worksheetValues: {
        ...state.worksheetValues,
        worksheetId: updated,
      },
    );
  }

  /// Persists the current active worksheet ID and optionally updates the
  /// sources map with a new source entry.
  void _persist({
    String? sourceWorksheetId,
    int? sourceRowIndex,
    String? sourceText,
  }) {
    final repo = ref.read(worksheetRepositoryProvider);
    final current = repo.load();

    final sources = Map<String, WorksheetSourceEntry>.from(current.sources);
    if (sourceWorksheetId != null &&
        sourceRowIndex != null &&
        sourceText != null) {
      sources[sourceWorksheetId] = WorksheetSourceEntry(
        rowIndex: sourceRowIndex,
        text: sourceText,
      );
    }

    repo.save(
      WorksheetPersistState(
        activeWorksheetId: state.worksheetId,
        sources: sources,
      ),
    );
  }
}
