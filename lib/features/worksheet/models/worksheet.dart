/// Specifies the ordering policy for rows in a [WorksheetTemplate].
enum WorksheetOrdering {
  /// Rows are ordered by ascending unit magnitude (smallest to largest).
  magnitude,

  /// Rows are ordered alphabetically by their [WorksheetRow.label].
  alphabetical,

  /// No ordering contract — rows may appear in any order.
  none,
}

/// Determines how values are converted for a worksheet row.
sealed class WorksheetRowKind {
  const WorksheetRowKind();
}

/// A row whose expression is a unit or compound unit expression string
/// (e.g. `"ft"`, `"m/s"`, `"km^2"`).
///
/// Conversion is ratio-based: given source value `v` and source unit
/// quantity `U_src`, base = `v × U_src.value`.  Target value =
/// `base / U_target.value`.
class UnitRow extends WorksheetRowKind {
  const UnitRow();
}

/// A row whose expression is a bare registered function name
/// (e.g. `"tempC"`, `"tempF"`).
///
/// Forward conversion (row is source): base = `func.call([v])`.
/// Inverse conversion (row is target): display = `func.callInverse([base])`.
/// The function must have an inverse ([UnitaryFunction.hasInverse] == true).
class FunctionRow extends WorksheetRowKind {
  const FunctionRow();
}

/// A row whose expression is a unit list, written out (e.g. `"ft;in"`) or as a
/// unit list alias name (e.g. `"hms"`), with no trailing `;` or `;;`.
///
/// The row shows one segment per member.  As the source, the base quantity is
/// the sum of each segment's number times its member.  As a target, the base
/// quantity is broken down over the members, as freeform mode does for a
/// plain unit list.  The row's cell text is its segment texts joined with
/// `;` (e.g. `"3;3.3700787"`).
class UnitListRow extends WorksheetRowKind {
  const UnitListRow();
}

/// A single row in a worksheet template.
class WorksheetRow {
  /// Human-readable label displayed in the UI (e.g., `"feet"`).
  final String label;

  /// Expression string parsed by [ExpressionParser].
  ///
  /// For [UnitRow]: any valid unit expression (e.g. `"ft"`, `"m/s"`).
  /// For [FunctionRow]: a bare registered function name (e.g. `"tempC"`).
  /// For [UnitListRow]: a unit list or unit list alias (e.g. `"ft;in"`).
  final String expression;

  /// Determines the conversion strategy for this row.
  final WorksheetRowKind kind;

  const WorksheetRow({
    required this.label,
    required this.expression,
    required this.kind,
  });
}

/// A piece of contextually-useful information a [WorksheetTemplate] may declare
/// for display in a small, unobtrusive banner above its rows.
///
/// The content is resolved at render time by the worksheet UI, so dynamic values
/// (such as a live timestamp) can be shown.  New banner kinds are added as new
/// variants of this sealed class plus a corresponding render branch in the
/// worksheet banner widget.
sealed class WorksheetBanner {
  const WorksheetBanner();
}

/// Banner showing the currency exchange-rate sync status (the timestamp of the
/// most recent successful sync, or an indication that built-in rates are in
/// use).  Its presence also marks a worksheet as currency-aware, which the
/// worksheet AppBar uses to offer a rate-refresh action.
class CurrencyRatesBanner extends WorksheetBanner {
  const CurrencyRatesBanner();
}

/// A named collection of [WorksheetRow]s representing a single conversion topic.
class WorksheetTemplate {
  /// Unique identifier used in state management (e.g., `"length"`).
  final String id;

  /// Human-readable name displayed in the UI (e.g., `"Length"`).
  final String name;

  /// Ordered list of rows.  Must be non-empty.
  final List<WorksheetRow> rows;

  /// The ordering policy for [rows].
  final WorksheetOrdering ordering;

  /// Optional contextual banner displayed above the rows, or `null` for none.
  final WorksheetBanner? banner;

  const WorksheetTemplate({
    required this.id,
    required this.name,
    required this.rows,
    required this.ordering,
    this.banner,
  });
}
