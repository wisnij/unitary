/// Core library for the import_gnu_units script.
///
/// Parses GNU Units definitions files and serializes the results to a
/// units-parsed.json map containing only importer-owned fields.
library;

/// Callback that returns the content of a file by path, or null if not found.
typedef FileReader = String? Function(String path);

/// Fixed settings used when evaluating conditionals.
const _unitsSystem = 'si';
const _unitsEnglish = 'US';
const _locale = 'en_US';

/// A single entry parsed from a GNU Units definitions file.
class GnuEntry {
  /// Primary unit identifier (e.g., 'm', 'kilo', 'foot').
  final String id;

  /// Entry type: 'primitive', 'derived', 'alias', 'prefix', 'piecewise',
  /// 'defined_function', 'function_alias', 'unit_list', or 'unsupported'.
  final String type;

  /// The expression text for the unit definition.
  final String definition;

  /// Full original source line before comment stripping.
  final String gnuUnitsSource;

  /// Source filename.
  final String filename;

  /// 1-based line number of the first line of this entry.
  final int lineNumber;

  /// True for dimensionless primitive units (e.g., radian).
  final bool isDimensionless;

  /// True if this entry belongs in the prefix namespace (source name ended with '-').
  final bool isPrefix;

  /// For alias entries and function_alias entries: the target id this aliases.
  final String? target;

  /// For unsupported entries: reason code.
  final String? reason;

  /// For piecewise entries: the output unit expression (e.g., 'degR', 'K').
  final String? outputUnit;

  /// For piecewise entries and defined_function entries: true if the GNU Units
  /// noerror flag was present.
  final bool noerror;

  /// For piecewise entries: control points as (x, y) pairs.
  final List<(double, double)>? points;

  // --- Fields for defined_function entries ---

  /// Formal parameter names; one element per parameter.
  final List<String>? params;

  /// Forward expression string for the function body.
  final String? forward;

  /// Inverse expression string; null if no inverse.
  final String? inverse;

  /// Domain unit expressions, one per parameter (from `units=[u1,u2,...;...]`).
  final List<String>? domainUnits;

  /// Domain bound strings, one per parameter (from `domain=...`).
  final List<String>? domainBounds;

  /// Range unit expression (from `units=[...;rangeUnit]`).
  final String? rangeUnit;

  /// Range bound strings (from `range=...`).
  final List<String>? rangeBounds;

  const GnuEntry({
    required this.id,
    required this.type,
    required this.definition,
    required this.gnuUnitsSource,
    required this.filename,
    required this.lineNumber,
    required this.isDimensionless,
    this.isPrefix = false,
    required this.target,
    required this.reason,
    this.outputUnit,
    this.noerror = false,
    this.points,
    this.params,
    this.forward,
    this.inverse,
    this.domainUnits,
    this.domainBounds,
    this.rangeUnit,
    this.rangeBounds,
  });
}

/// Parses a GNU Units definitions file and returns a list of entries.
///
/// Two-pass approach:
/// 1. First pass: collect all unit IDs and prefix IDs (respecting conditionals)
///    for alias detection.
/// 2. Second pass: classify entries using the first-pass ID sets.
///
/// [readFile] is an optional callback used to resolve `!include` directives.
/// It receives an absolute-or-relative path and should return the file content,
/// or null if the file cannot be read.  When omitted, `!include` directives are
/// silently ignored.
List<GnuEntry> parseGnuUnitsFile(
  String content,
  String filename, {
  FileReader? readFile,
}) {
  // Split into raw lines and process continuations.
  final rawLines = content.split('\n');

  // First pass: collect joined logical lines (with their start line numbers),
  // respecting conditionals, for ID collection.
  // Pass the root filename as the initial visited set so the root file cannot
  // be transitively re-included and cause a cycle.
  final logicalLines = _joinContinuations(
    rawLines,
    filename,
    readFile: readFile,
    visited: {filename},
  );
  final firstPassIds = _collectIds(logicalLines);
  final firstPassPrefixIds = _collectPrefixIds(logicalLines);
  final unitListIds = {
    for (final line in logicalLines)
      if (line.text.startsWith('$_unitListDirective ')) line.text.split(' ')[1],
  };

  // Second pass: classify entries.
  final entries = <GnuEntry>[];
  for (final logical in logicalLines) {
    if (logical.text.startsWith(_unitListDirective)) {
      entries.add(_parseUnitList(logical, unitListIds));
      continue;
    }
    final entry = _classifyLine(
      logical.text,
      logical.filename,
      logical.lineNumber,
      firstPassIds,
      firstPassPrefixIds,
    );
    if (entry != null) {
      entries.add(entry);
    }
  }

  return entries;
}

/// The directive that defines a unit list alias.
const _unitListDirective = '!unitlist';

/// Parses a `!unitlist <name> <definition>` line into a `unit_list` entry.
///
/// Whitespace around each `;` is removed from the definition, so a
/// definition continued onto a second line reads the same as one written on
/// a single line.  Throws [FormatException] for a definition with no `;`,
/// one ending in `;`, an empty member, or a member that names a unit list
/// in [unitListIds].
GnuEntry _parseUnitList(_LogicalLine line, Set<String> unitListIds) {
  final location = '${line.filename}:${line.lineNumber}';
  final parts = line.text.split(' ');
  if (parts.length < 3) {
    throw FormatException(
      '$location: $_unitListDirective needs a name and a definition',
    );
  }
  final id = parts[1];
  final definition = parts
      .sublist(2)
      .join(' ')
      .replaceAll(RegExp(r'\s*;\s*'), ';');

  String? problem;
  final members = definition.split(';');
  if (members.length < 2) {
    problem = 'has no ";"';
  } else if (definition.endsWith(';')) {
    problem = 'ends with ";"';
  } else if (members.any((m) => m.trim().isEmpty)) {
    problem = 'has an empty member';
  } else {
    final nested = members.map((m) => m.trim()).where(unitListIds.contains);
    if (nested.isNotEmpty) {
      problem = 'refers to unit list "${nested.first}"';
    }
  }
  if (problem != null) {
    throw FormatException(
      '$location: unit list "$id" definition "$definition" $problem',
    );
  }

  return GnuEntry(
    id: id,
    type: 'unit_list',
    definition: definition,
    gnuUnitsSource: line.text,
    filename: line.filename,
    lineNumber: line.lineNumber,
    isDimensionless: false,
    target: null,
    reason: null,
  );
}

/// Represents a single logical (continuation-joined) line with metadata.
class _LogicalLine {
  /// The text ready for classification and use as gnuUnitsSource: inline
  /// comments stripped, leading/trailing whitespace trimmed, and all
  /// remaining whitespace runs normalized to a single space.
  final String text;

  /// 1-based line number of the first physical line.
  final int lineNumber;

  /// The file this line came from (may differ from the root file when lines
  /// are spliced in via `!include`).
  final String filename;

  _LogicalLine({
    required this.text,
    required this.lineNumber,
    required this.filename,
  });
}

/// Resolves an included filename relative to the directory of the base file.
///
/// If [includedFilename] is absolute (starts with '/') it is returned as-is.
/// Otherwise it is resolved relative to the directory part of [baseFilename].
String _resolveIncludePath(String baseFilename, String includedFilename) {
  if (includedFilename.startsWith('/')) {
    return includedFilename;
  }
  final lastSlash = baseFilename.lastIndexOf('/');
  if (lastSlash < 0) {
    return includedFilename;
  }
  return '${baseFilename.substring(0, lastSlash + 1)}$includedFilename';
}

/// Joins continuation lines, evaluates conditional directives, and returns
/// logical lines with their metadata.
///
/// [filename] is the path of the file being parsed; used to resolve relative
/// `!include` paths.  [readFile] provides file content for `!include` directives.
/// [visited] is the set of already-open file paths, used to break include cycles.
List<_LogicalLine> _joinContinuations(
  List<String> rawLines,
  String filename, {
  FileReader? readFile,
  Set<String> visited = const <String>{},
}) {
  final result = <_LogicalLine>[];

  // Conditional stack: each entry is whether that level is active.
  // A line is active only when all stack levels are true.
  final condStack = <bool>[];

  bool isActive() => condStack.every((b) => b);

  var i = 0;
  while (i < rawLines.length) {
    final startLine = i + 1; // 1-based
    // Join continuation lines.
    final physicalParts = <String>[];
    while (i < rawLines.length) {
      final raw = rawLines[i];
      i++;
      if (raw.endsWith('\\')) {
        physicalParts.add(raw.substring(0, raw.length - 1));
      } else {
        physicalParts.add(raw);
        break;
      }
    }
    final joined = physicalParts.join('');

    // Strip inline comments, trim, and normalize all internal whitespace
    // to a single space.  This normalized form is used for both parsing
    // (classification) and as the gnuUnitsSource stored in units.json.
    final commentIdx = joined.indexOf('#');
    final afterComment = commentIdx >= 0
        ? joined.substring(0, commentIdx)
        : joined;
    final text = afterComment.trim().replaceAll(RegExp(r'\s+'), ' ');

    // Skip blank lines.
    if (text.isEmpty) {
      continue;
    }

    // Handle conditional and non-definition directives.
    if (text.startsWith('!')) {
      final parts = text.split(RegExp(r'\s+'));
      final directive = parts[0].toLowerCase();

      switch (directive) {
        case '!utf8':
          condStack.add(true); // UTF-8 is always enabled.
        case '!endutf8':
          if (condStack.isNotEmpty) {
            condStack.removeLast();
          }
        case '!locale':
          final localeArg = parts.length > 1 ? parts[1] : '';
          condStack.add(isActive() && localeArg == _locale);
        case '!endlocale':
          if (condStack.isNotEmpty) {
            condStack.removeLast();
          }
        case '!var':
          if (isActive() && parts.length >= 3) {
            final varName = parts[1].toUpperCase();
            final values = parts.sublist(2);
            final effectiveValue = _effectiveValue(varName);
            condStack.add(
              effectiveValue != null && values.contains(effectiveValue),
            );
          } else {
            condStack.add(false);
          }
        case '!varnot':
          if (isActive() && parts.length >= 3) {
            final varName = parts[1].toUpperCase();
            final values = parts.sublist(2);
            final effectiveValue = _effectiveValue(varName);
            condStack.add(
              effectiveValue != null && !values.contains(effectiveValue),
            );
          } else {
            condStack.add(false);
          }
        case '!endvar':
          if (condStack.isNotEmpty) {
            condStack.removeLast();
          }
        case '!include':
          // File inclusion: parse the named file and splice its logical lines
          // inline at this point, as if its contents appeared here.
          // Only processed when inside an active conditional block.
          if (isActive() && readFile != null && parts.length > 1) {
            final includePath = _resolveIncludePath(filename, parts[1]);
            if (!visited.contains(includePath)) {
              final includedContent = readFile(includePath);
              if (includedContent != null) {
                final includedLines = includedContent.split('\n');
                final includedLogical = _joinContinuations(
                  includedLines,
                  includePath,
                  readFile: readFile,
                  // Add includePath to visited so it cannot re-include itself or
                  // any ancestor file in the current include chain.
                  visited: {...visited, includePath},
                );
                result.addAll(includedLogical);
              }
            }
          }
        case _unitListDirective:
          // Unit list alias definitions are kept as logical lines and parsed
          // in the second pass, inside active blocks only.
          if (isActive()) {
            result.add(
              _LogicalLine(
                text: text,
                lineNumber: startLine,
                filename: filename,
              ),
            );
          }
        // Non-definition directives: !set, !message, !prompt, etc.
        // These produce no entries.
        default:
          break;
      }
      continue;
    }

    // Skip if not in an active conditional block.
    if (isActive()) {
      result.add(
        _LogicalLine(
          text: text,
          lineNumber: startLine,
          filename: filename,
        ),
      );
    }
  }

  return result;
}

/// Returns the effective value for a variable name.
String? _effectiveValue(String varName) {
  switch (varName) {
    case 'UNITS_SYSTEM':
      return _unitsSystem;
    case 'UNITS_ENGLISH':
      return _unitsEnglish;
    default:
      return null;
  }
}

/// First pass: collect unit IDs from logical lines, excluding prefix entries.
///
/// Prefix symbols (e.g., 'm' from 'm-') must not appear in the alias-target
/// set because they share symbols with units (e.g., 'm' = meter). Only
/// non-prefix entries contribute IDs that can be alias targets.
Set<String> _collectIds(List<_LogicalLine> logicalLines) {
  final ids = <String>{};
  for (final line in logicalLines) {
    final text = line.text;
    if (text.isEmpty) {
      continue;
    }
    final spaceIdx = text.indexOf(RegExp(r'\s'));
    final nameToken = spaceIdx >= 0 ? text.substring(0, spaceIdx) : text;
    // Skip prefix entries (name ends with '-'); their stripped symbol must
    // not be used as an alias target to avoid cross-namespace collisions.
    // Skip directives (`!unitlist`), which are not unit names.
    if (nameToken.isEmpty ||
        nameToken.endsWith('-') ||
        nameToken.startsWith('!')) {
      continue;
    }
    ids.add(nameToken);
  }
  return ids;
}

/// First pass: collect prefix IDs (stripped of trailing '-') from logical lines.
///
/// Used alongside [_collectIds] so that [_classifyLine] can detect prefix aliases:
/// a prefix-named entry (name ending in '-') whose definition is a single token
/// matching a known prefix ID is an alias rather than a new distinct prefix.
Set<String> _collectPrefixIds(List<_LogicalLine> logicalLines) {
  final ids = <String>{};
  for (final line in logicalLines) {
    final text = line.text;
    if (text.isEmpty) {
      continue;
    }
    final spaceIdx = text.indexOf(RegExp(r'\s'));
    final nameToken = spaceIdx >= 0 ? text.substring(0, spaceIdx) : text;
    if (nameToken.length <= 1 ||
        !nameToken.endsWith('-') ||
        nameToken.startsWith('!')) {
      continue;
    }
    ids.add(nameToken.substring(0, nameToken.length - 1));
  }
  return ids;
}

/// Parses a nonlinear (function) definition from a name token containing '('.
///
/// If the definition is a zero-arg alias (empty params + single identifier
/// definition with no spaces or special chars), returns a `function_alias`
/// entry.  Otherwise parses and returns a `defined_function` entry.
GnuEntry _parseNonlinearDefinition(
  String nameToken,
  String definition,
  String gnuUnitsSource,
  String filename,
  int lineNumber,
) {
  // Split nameToken into id and params.
  final parenStart = nameToken.indexOf('(');
  final parenEnd = nameToken.lastIndexOf(')');
  final id = nameToken.substring(0, parenStart);
  final paramsRaw = parenEnd > parenStart
      ? nameToken.substring(parenStart + 1, parenEnd)
      : '';
  final params = paramsRaw.trim().isEmpty
      ? <String>[]
      : paramsRaw.split(',').map((p) => p.trim()).toList();

  // Zero-arg alias: `funcname()` with a single-token identifier definition.
  if (params.isEmpty) {
    final trimmed = definition.trim();
    // Single identifier: no spaces, no special chars (no +,-,*,/,^,(,),=,[,])
    final isSingleIdentifier =
        trimmed.isNotEmpty &&
        !trimmed.contains(' ') &&
        !RegExp(r'[+\-*/^()\[\]=;,]').hasMatch(trimmed);
    if (isSingleIdentifier) {
      return GnuEntry(
        id: id,
        type: 'function_alias',
        definition: definition,
        gnuUnitsSource: gnuUnitsSource,
        filename: filename,
        lineNumber: lineNumber,
        isDimensionless: false,
        target: trimmed,
        reason: null,
      );
    }
  }

  // Parse optional fields from the definition string.
  var remaining = definition.trim();

  // Extract units=[...] token.
  List<String> domainUnits = [];
  String? rangeUnit;
  final unitsMatch = RegExp(r'^units=\[([^\]]*)\]').firstMatch(remaining);
  if (unitsMatch != null) {
    final unitsContent = unitsMatch.group(1)!;
    // Split on ';' to get domain units (before) and range unit (after).
    final semiIdx = unitsContent.indexOf(';');
    if (semiIdx >= 0) {
      final domainPart = unitsContent.substring(0, semiIdx);
      final rangePart = unitsContent.substring(semiIdx + 1).trim();
      domainUnits = domainPart.isEmpty
          ? []
          : domainPart.split(',').map((u) => u.trim()).toList();
      rangeUnit = rangePart.isEmpty ? null : rangePart;
    } else {
      // No semicolon: everything is domain units.
      domainUnits = unitsContent.isEmpty
          ? []
          : unitsContent.split(',').map((u) => u.trim()).toList();
    }
    remaining = remaining.substring(unitsMatch.end).trim();
  }

  // Extract domain=... token (bracket-pairs with no spaces between pairs).
  // The entire domain= token is space-delimited, so we first extract the
  // space-delimited token value, then parse bracket-pairs from it.
  List<String>? domainBounds;
  if (remaining.startsWith('domain=')) {
    final tokenValue = _extractSpaceToken(
      remaining.substring('domain='.length),
    );
    final parsed = _parseBoundsList(tokenValue);
    domainBounds = parsed.bounds.isEmpty ? null : parsed.bounds;
    remaining = remaining
        .substring('domain='.length + tokenValue.length)
        .trim();
  }

  // Extract range=... token.
  List<String>? rangeBounds;
  if (remaining.startsWith('range=')) {
    final tokenValue = _extractSpaceToken(remaining.substring('range='.length));
    final parsed = _parseBoundsList(tokenValue);
    rangeBounds = parsed.bounds.isEmpty ? null : parsed.bounds;
    remaining = remaining.substring('range='.length + tokenValue.length).trim();
  }

  // Extract noerror flag.
  var noerror = false;
  if (remaining.startsWith('noerror')) {
    final afterNoerror = remaining.substring('noerror'.length);
    if (afterNoerror.isEmpty || afterNoerror.startsWith(' ')) {
      noerror = true;
      remaining = afterNoerror.trim();
    }
  }

  // Split remaining on ';' for forward/inverse.
  final semiIdx = remaining.indexOf(';');
  final String forward;
  final String? inverse;
  if (semiIdx >= 0) {
    forward = remaining.substring(0, semiIdx).trim();
    inverse = remaining.substring(semiIdx + 1).trim();
  } else {
    forward = remaining;
    inverse = null;
  }

  return GnuEntry(
    id: id,
    type: 'defined_function',
    definition: definition,
    gnuUnitsSource: gnuUnitsSource,
    filename: filename,
    lineNumber: lineNumber,
    isDimensionless: false,
    target: null,
    reason: null,
    noerror: noerror,
    params: params,
    forward: forward,
    inverse: inverse,
    domainUnits: domainUnits.isEmpty ? null : domainUnits,
    domainBounds: domainBounds,
    rangeUnit: rangeUnit,
    rangeBounds: rangeBounds,
  );
}

/// Extracts the first space-delimited token from [input].
///
/// Returns everything up to (but not including) the first space, or the
/// entire string if there is no space.
String _extractSpaceToken(String input) {
  final spaceIdx = input.indexOf(' ');
  return spaceIdx < 0 ? input : input.substring(0, spaceIdx);
}

/// Result of parsing a list of interval bounds.
class _BoundsParseResult {
  /// Parsed interval strings (e.g., '[170,283.15]', '(0,)').
  final List<String> bounds;

  /// Number of characters consumed from the input.
  final int consumed;

  _BoundsParseResult(this.bounds, this.consumed);
}

/// Parses a list of bracket-pair intervals from the start of [input].
///
/// Each interval is delimited by `[` or `(` and closed by `]` or `)` (they
/// can mix, as in `[3,)` meaning 3 inclusive to infinity).  Commas and
/// whitespace between pairs are skipped.  Parsing stops at the first
/// character that does not begin a new bracket-pair.
_BoundsParseResult _parseBoundsList(String input) {
  final bounds = <String>[];
  var i = 0;

  while (i < input.length) {
    // Skip any commas and whitespace between bracket-pairs, but only if
    // we are about to start a new bracket-pair (lookahead for '[' or '(').
    var j = i;
    while (j < input.length && (input[j] == ',' || input[j] == ' ')) {
      j++;
    }
    if (j >= input.length || (input[j] != '[' && input[j] != '(')) {
      break;
    }
    i = j;
    final bracketStart = i;

    // Read one bracket-pair: scan to the first ']' or ')'.
    i++; // consume opening bracket
    while (i < input.length && input[i] != ']' && input[i] != ')') {
      i++;
    }
    if (i < input.length) {
      i++; // consume closing bracket
    }
    bounds.add(input.substring(bracketStart, i));
  }

  return _BoundsParseResult(bounds, i);
}

/// Classifies a single logical line into a GnuEntry or null.
GnuEntry? _classifyLine(
  String text,
  String filename,
  int lineNumber,
  Set<String> knownIds,
  Set<String> knownPrefixIds,
) {
  if (text.isEmpty) {
    return null;
  }

  // Split into name token and the rest.
  final spaceIdx = text.indexOf(RegExp(r'\s'));
  if (spaceIdx < 0) {
    // Only a name token with no definition — skip.
    return null;
  }

  final nameToken = text.substring(0, spaceIdx);
  final definitionText = text.substring(spaceIdx).trim();

  if (nameToken.isEmpty || definitionText.isEmpty) {
    return null;
  }

  // Check for piecewise functions before nonlinear definitions: a piecewise
  // name token contains '[', and may also contain '(' in the output unit
  // expression (e.g. plategauge[(oz/ft^2)/(480*lb/ft^3)]).  '[' is an
  // unambiguous marker for piecewise entries, so check it first.
  if (nameToken.contains('[')) {
    // Piecewise-linear function: parse id, outputUnit, noerror, and control points.
    final bracketStart = nameToken.indexOf('[');
    final bracketEnd = nameToken.indexOf(']');
    final id = nameToken.substring(0, bracketStart);
    final outputUnit = bracketEnd > bracketStart
        ? nameToken.substring(bracketStart + 1, bracketEnd)
        : '';

    final tokens = definitionText.split(RegExp(r'\s+'));
    var tokenStart = 0;
    var noerror = false;
    if (tokens.isNotEmpty && tokens[0] == 'noerror') {
      noerror = true;
      tokenStart = 1;
    }

    final points = <(double, double)>[];
    for (var i = tokenStart; i + 1 < tokens.length; i += 2) {
      final x = double.tryParse(tokens[i]);
      final y = double.tryParse(tokens[i + 1]);
      if (x != null && y != null) {
        points.add((x, y));
      }
    }

    return GnuEntry(
      id: id,
      type: 'piecewise',
      definition: definitionText,
      gnuUnitsSource: text,
      filename: filename,
      lineNumber: lineNumber,
      isDimensionless: false,
      target: null,
      reason: null,
      outputUnit: outputUnit,
      noerror: noerror,
      points: points,
    );
  }

  // Nonlinear (function) definition: name contains '(' but not '['.
  if (nameToken.contains('(')) {
    return _parseNonlinearDefinition(
      nameToken,
      definitionText,
      text,
      filename,
      lineNumber,
    );
  }

  // Prefix: name ends with '-'.
  if (nameToken.endsWith('-')) {
    final id = nameToken.substring(0, nameToken.length - 1);
    // If the definition matches a known prefix id but NOT a known unit, it's a
    // prefix alias (e.g., 'k- kilo' where kilo is a known prefix).
    if (knownPrefixIds.contains(definitionText) &&
        !knownIds.contains(definitionText)) {
      return GnuEntry(
        id: id,
        type: 'alias',
        definition: definitionText,
        gnuUnitsSource: text,
        filename: filename,
        lineNumber: lineNumber,
        isDimensionless: false,
        isPrefix: true,
        target: definitionText,
        reason: null,
      );
    }
    return GnuEntry(
      id: id,
      type: 'prefix',
      definition: definitionText,
      gnuUnitsSource: text,
      filename: filename,
      lineNumber: lineNumber,
      isDimensionless: false,
      isPrefix: true,
      target: null,
      reason: null,
    );
  }

  // Primitive: definition is '!'.
  if (definitionText == '!') {
    return GnuEntry(
      id: nameToken,
      type: 'primitive',
      definition: '!',
      gnuUnitsSource: text,
      filename: filename,
      lineNumber: lineNumber,
      isDimensionless: false,
      target: null,
      reason: null,
    );
  }

  // Dimensionless primitive: definition is '!dimensionless'.
  if (definitionText == '!dimensionless') {
    return GnuEntry(
      id: nameToken,
      type: 'primitive',
      definition: '!dimensionless',
      gnuUnitsSource: text,
      filename: filename,
      lineNumber: lineNumber,
      isDimensionless: true,
      target: null,
      reason: null,
    );
  }

  // Alias detection: definition is a single bare identifier in known IDs.
  if (knownIds.contains(definitionText)) {
    return GnuEntry(
      id: nameToken,
      type: 'alias',
      definition: definitionText,
      gnuUnitsSource: text,
      filename: filename,
      lineNumber: lineNumber,
      isDimensionless: false,
      target: definitionText,
      reason: null,
    );
  }

  // Derived: everything else.
  return GnuEntry(
    id: nameToken,
    type: 'derived',
    definition: definitionText,
    gnuUnitsSource: text,
    filename: filename,
    lineNumber: lineNumber,
    isDimensionless: false,
    target: null,
    reason: null,
  );
}

/// Converts a list of parsed GNU Units entries into a JSON map with four
/// sections: `'units'`, `'prefixes'`, `'unitLists'`, and `'unsupported'`.
///
/// Only importer-owned fields are included: `type`, `gnuUnitsSource`,
/// `source`, `definition` (for non-unsupported entries), `isDimensionless`
/// (for primitive entries), `target` (for alias entries), and `reason` (for
/// unsupported entries). No pass-through fields (description, aliases,
/// category) are included.
Map<String, dynamic> entriesToJson(
  List<GnuEntry> entries, {
  String? basePath,
}) {
  final units = <String, dynamic>{};
  final prefixes = <String, dynamic>{};
  final unitLists = <String, dynamic>{};
  final unsupported = <String, dynamic>{};

  for (final entry in entries) {
    final sourceFile = (basePath != null && entry.filename.startsWith(basePath))
        ? entry.filename.substring(basePath.length)
        : entry.filename;
    final map = <String, dynamic>{
      'type': entry.type,
      'gnuUnitsSource': entry.gnuUnitsSource,
      'source': {'file': sourceFile, 'line': entry.lineNumber},
    };
    if (entry.type != 'unsupported' &&
        entry.type != 'piecewise' &&
        entry.type != 'defined_function' &&
        entry.type != 'function_alias') {
      map['definition'] = entry.definition;
    }
    if (entry.type == 'primitive') {
      map['isDimensionless'] = entry.isDimensionless;
    }
    if (entry.type == 'alias') {
      map['target'] = entry.target;
    }
    if (entry.type == 'unsupported') {
      map['reason'] = entry.reason;
    }
    if (entry.type == 'piecewise') {
      map['outputUnit'] = entry.outputUnit;
      map['noerror'] = entry.noerror;
      map['points'] = entry.points?.map((p) => [p.$1, p.$2]).toList() ?? [];
    }
    if (entry.type == 'defined_function') {
      map['params'] = entry.params ?? [];
      map['forward'] = entry.forward ?? '';
      if (entry.inverse != null) {
        map['inverse'] = entry.inverse;
      }
      if (entry.domainUnits != null) {
        map['domainUnits'] = entry.domainUnits;
      }
      if (entry.domainBounds != null) {
        map['domainBounds'] = entry.domainBounds;
      }
      if (entry.rangeUnit != null) {
        map['rangeUnit'] = entry.rangeUnit;
      }
      if (entry.rangeBounds != null) {
        map['rangeBounds'] = entry.rangeBounds;
      }
      map['noerror'] = entry.noerror;
    }
    if (entry.type == 'function_alias') {
      map['target'] = entry.target;
    }

    // isPrefix is set by the parser for prefix-namespace entries (name ended
    // with '-'); fall back to type-based detection for hand-crafted GnuEntry
    // test fixtures that don't set isPrefix explicitly.
    final isPrefix = entry.isPrefix || entry.type == 'prefix';
    if (isPrefix) {
      prefixes[entry.id] = map;
    } else if (entry.type == 'unit_list') {
      unitLists[entry.id] = map;
    } else if (entry.type == 'unsupported') {
      unsupported[entry.id] = map;
    } else {
      units[entry.id] = map;
    }
  }

  return {
    'units': units,
    'prefixes': prefixes,
    'unitLists': unitLists,
    'unsupported': unsupported,
  };
}
