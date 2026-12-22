import 'dart:math' as math;

import 'package:flutter/semantics.dart' show SemanticsValidationResult;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/utils/quantity_formatter.dart';
import 'copy_value_gesture.dart';

/// Writes a unit list row's [segments] as a sum, as freeform mode writes a
/// unit list result: `3 ft + 3 in`, `-5 ft - 3 in`, `45° + 30′`.
///
/// Empty segments and segments whose number is zero are left out.  Each
/// remaining segment is written as its text followed by its member from
/// [members] (see [formatCountWithUnit]).  A part after the first whose text
/// starts with `-` is joined with ` - ` instead of ` + `, without its sign.
/// If every segment with text is zero, the result is `0` and the last member.
/// Returns `null` if every segment is empty.
String? formatUnitListSegments(List<String> segments, List<String> members) {
  final texts = [for (final s in segments) s.trim()];
  if (texts.every((t) => t.isEmpty)) {
    return null;
  }

  final buffer = StringBuffer();
  for (var i = 0; i < texts.length && i < members.length; i++) {
    final text = texts[i];
    if (text.isEmpty || double.tryParse(text) == 0) {
      continue;
    }
    if (buffer.isEmpty) {
      buffer.write(formatCountWithUnit(text, members[i]));
    } else if (text.startsWith('-')) {
      buffer.write(' - ${formatCountWithUnit(text.substring(1), members[i])}');
    } else {
      buffer.write(' + ${formatCountWithUnit(text, members[i])}');
    }
  }
  if (buffer.isEmpty) {
    return formatCountWithUnit('0', members.last);
  }
  return buffer.toString();
}

/// The thin line between two segments of a [UnitListField].
class UnitListSegmentDivider extends StatelessWidget {
  const UnitListSegmentDivider({super.key});

  @override
  Widget build(BuildContext context) {
    // Decorative: each segment is identified by its unit, not by the line.
    return Container(
      width: UnitListField._dividerWidth,
      color: Theme.of(context).colorScheme.outlineVariant,
    );
  }
}

/// Fades the clipped edges of an overflowing [UnitListField], so a clipped
/// segment does not read as a short value.
class UnitListEdgeFade extends StatelessWidget {
  const UnitListEdgeFade({
    super.key,
    required this.fadeLeft,
    required this.fadeRight,
    required this.child,
  });

  /// Whether content is clipped at the left edge.
  final bool fadeLeft;

  /// Whether content is clipped at the right edge.
  final bool fadeRight;

  final Widget child;

  static const double _fadeWidth = 16;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) {
        final stop = (_fadeWidth / bounds.width).clamp(0.0, 0.5);
        const opaque = Color(0xFF000000);
        const clear = Color(0x00000000);
        return LinearGradient(
          colors: [
            fadeLeft ? clear : opaque,
            opaque,
            opaque,
            fadeRight ? clear : opaque,
          ],
          stops: [0, stop, 1 - stop, 1],
        ).createShader(bounds);
      },
      child: child,
    );
  }
}

/// The input of a worksheet unit list row: one outlined box divided into a
/// segment per member, each an editable number followed by its member unit.
///
/// [text] is the row's segment texts joined with `;`, and [onChanged] reports
/// the joined text after each keystroke.  Every segment but the first is as
/// wide as its contents; the first takes the remaining width.  When the
/// segments don't fit, the row scrolls horizontally and fades its clipped
/// edges.
///
/// When [isError] is true, [text] is an error message.  It is drawn over the
/// empty segments until one of them gains focus.
class UnitListField extends StatefulWidget {
  const UnitListField({
    super.key,
    required this.rowLabel,
    required this.members,
    this.memberNames,
    required this.text,
    required this.isError,
    required this.isSource,
    required this.onChanged,
    required this.onCopy,
    this.onFocused,
  });

  /// The row's label, used in each segment's semantics label.
  final String rowLabel;

  /// The member texts, in order (e.g. `['ft', 'in']`).  Must not be empty.
  final List<String> members;

  /// A name for each member, for a screen reader to speak in the segment's
  /// label (`foot` for `ft`).  When `null`, the label uses [members].
  final List<String>? memberNames;

  /// The segment texts joined with `;`, or an error message if [isError].
  final String text;

  /// Whether [text] is an error message.
  final bool isError;

  /// Whether this row is the worksheet's source row.
  final bool isSource;

  /// Called with the joined segment texts after each keystroke.
  final ValueChanged<String> onChanged;

  /// Called with the row written as a sum (see [formatUnitListSegments]) when
  /// the user asks to copy it.  Not called when every segment is empty.
  final ValueChanged<String> onCopy;

  /// Called when a segment gains focus.
  final VoidCallback? onFocused;

  static const double _dividerWidth = 1;
  static const double _minSegmentWidth = 48;
  static const double _horizontalPadding = 10;

  /// Extra width for the cursor at the end of the text.
  static const double _cursorAllowance = 6;

  @override
  State<UnitListField> createState() => _UnitListFieldState();
}

class _UnitListFieldState extends State<UnitListField> {
  final List<TextEditingController> _controllers = [];
  final List<FocusNode> _focusNodes = [];
  final List<GlobalKey> _segmentKeys = [];
  final ScrollController _scrollController = ScrollController();

  bool _fadeLeft = false;
  bool _fadeRight = true;

  bool get _anyFocused => _focusNodes.any((n) => n.hasFocus);

  /// Whether the error message is drawn over the segments.
  bool get _showsError => widget.isError && !_anyFocused;

  @override
  void initState() {
    super.initState();
    _createSegments();
    _syncControllers();
  }

  @override
  void didUpdateWidget(UnitListField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.members.length != widget.members.length) {
      _disposeSegments();
      _createSegments();
    }
    _syncControllers();
  }

  @override
  void dispose() {
    _disposeSegments();
    _scrollController.dispose();
    super.dispose();
  }

  void _createSegments() {
    for (var i = 0; i < widget.members.length; i++) {
      final node = FocusNode();
      node.addListener(() => _onFocusChanged(node));
      _focusNodes.add(node);
      _controllers.add(TextEditingController());
      _segmentKeys.add(GlobalKey());
    }
  }

  void _disposeSegments() {
    for (final c in _controllers) {
      c.dispose();
    }
    for (final n in _focusNodes) {
      n.dispose();
    }
    _controllers.clear();
    _focusNodes.clear();
    _segmentKeys.clear();
  }

  /// Sets the segments from [UnitListField.text], leaving any segment that
  /// already shows the right text alone so the cursor of a segment being
  /// edited does not move.
  void _syncControllers() {
    final count = widget.members.length;
    final List<String> texts;
    if (widget.isError) {
      texts = List.filled(count, '');
    } else {
      final parts = widget.text.split(';');
      texts = [
        for (var i = 0; i < count; i++) i < parts.length ? parts[i] : '',
      ];
    }
    for (var i = 0; i < count; i++) {
      if (_controllers[i].text != texts[i]) {
        _controllers[i].text = texts[i];
      }
    }
  }

  void _onFocusChanged(FocusNode node) {
    if (!mounted) {
      return;
    }
    setState(() {});
    if (!node.hasFocus) {
      return;
    }
    widget.onFocused?.call();
    // The text field scrolls its caret into view in a post-frame callback of
    // its own, which would cancel an earlier scroll.  Revealing the whole
    // segment (with its unit) one frame later keeps that from cutting it off.
    final index = _focusNodes.indexOf(node);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _revealSegment(index);
        }
      });
      WidgetsBinding.instance.scheduleFrame();
    });
  }

  /// Scrolls the segment at [index] fully into view.
  Future<void> _revealSegment(int index) async {
    final context = index < 0 || index >= _segmentKeys.length
        ? null
        : _segmentKeys[index].currentContext;
    if (context == null) {
      return;
    }
    const duration = Duration(milliseconds: 150);
    await Scrollable.ensureVisible(
      context,
      duration: duration,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
    if (!context.mounted) {
      return;
    }
    await Scrollable.ensureVisible(
      context,
      duration: duration,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    );
  }

  void _onSegmentChanged() {
    widget.onChanged(_controllers.map((c) => c.text).join(';'));
  }

  void _copy() {
    final text = formatUnitListSegments(
      [for (final c in _controllers) c.text],
      widget.members,
    );
    if (text != null) {
      widget.onCopy(text);
    }
  }

  bool _onScrollMetrics(ScrollMetrics metrics) {
    final left = metrics.pixels > metrics.minScrollExtent + 0.5;
    final right = metrics.pixels < metrics.maxScrollExtent - 0.5;
    if (left != _fadeLeft || right != _fadeRight) {
      setState(() {
        _fadeLeft = left;
        _fadeRight = right;
      });
    }
    return false;
  }

  String? _suffixFor(int index) {
    if (_showsError) {
      return null;
    }
    // The count itself is empty: this keeps only the separator and unit.
    return formatCountWithUnit('', widget.members[index]);
  }

  double _contentWidth(
    BuildContext context,
    String text,
    String? suffix,
    TextStyle? style,
  ) {
    final scaler = MediaQuery.textScalerOf(context);
    double measure(String value) {
      if (value.isEmpty) {
        return 0;
      }
      final painter = TextPainter(
        text: TextSpan(text: value, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    final width =
        UnitListField._horizontalPadding * 2 +
        measure(text) +
        measure(suffix ?? '') +
        UnitListField._cursorAllowance;
    return math.max(UnitListField._minSegmentWidth, width.ceilToDouble());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final style = theme.textTheme.bodyLarge;
    final count = widget.members.length;
    final suffixes = [for (var i = 0; i < count; i++) _suffixFor(i)];

    final field = LayoutBuilder(
      builder: (context, constraints) {
        final widths = [
          for (var i = 0; i < count; i++)
            _contentWidth(context, _controllers[i].text, suffixes[i], style),
        ];
        // The first segment takes any spare width, so the numbers, which are
        // right-aligned, sit together at the right of the box.
        final dividers = (count - 1) * UnitListField._dividerWidth;
        final trailing = widths.skip(1).fold(0.0, (a, b) => a + b);
        final fits = widths.first + trailing + dividers <= constraints.maxWidth;
        if (fits) {
          widths[0] = constraints.maxWidth - trailing - dividers;
        }

        Widget row = IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < count; i++) ...[
                if (i > 0)
                  _showsError
                      ? const SizedBox(width: UnitListField._dividerWidth)
                      : const UnitListSegmentDivider(),
                SizedBox(
                  key: _segmentKeys[i],
                  width: widths[i],
                  child: _buildSegment(context, i, suffixes[i]),
                ),
              ],
            ],
          ),
        );

        if (!fits) {
          row = NotificationListener<ScrollMetricsNotification>(
            onNotification: (n) => _onScrollMetrics(n.metrics),
            child: NotificationListener<ScrollUpdateNotification>(
              onNotification: (n) => _onScrollMetrics(n.metrics),
              child: SingleChildScrollView(
                controller: _scrollController,
                scrollDirection: Axis.horizontal,
                child: row,
              ),
            ),
          );
          row = UnitListEdgeFade(
            fadeLeft: _fadeLeft,
            fadeRight: _fadeRight,
            child: row,
          );
        }

        if (_showsError) {
          row = Stack(
            children: [
              row,
              Positioned.fill(
                child: IgnorePointer(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Row(
                      children: [
                        Icon(
                          Icons.error_outline,
                          color: colorScheme.error,
                          size: 20,
                          semanticLabel: 'Error',
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            widget.text,
                            style: style?.copyWith(color: colorScheme.error),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        }
        return row;
      },
    );

    // The outer box matches a plain row's field: the same border, padding,
    // and source-row indicator, drawn once around all the segments.
    return InputDecorator(
      isFocused: _anyFocused,
      decoration: InputDecoration(
        border: const OutlineInputBorder(),
        enabledBorder: widget.isSource
            ? OutlineInputBorder(
                borderSide: BorderSide(color: colorScheme.primary, width: 2),
              )
            : null,
        isDense: true,
        contentPadding: EdgeInsets.zero,
        fillColor: widget.isSource
            ? colorScheme.primaryContainer.withValues(alpha: 0.3)
            : null,
        filled: widget.isSource,
      ),
      child: field,
    );
  }

  Widget _buildSegment(BuildContext context, int index, String? suffix) {
    final isLast = index == widget.members.length - 1;
    return CopyValueGesture(
      onCopy: _copy,
      // This inner Semantics wraps the TextField directly, so its label and
      // validation result merge into the text field's own semantics node.
      child: Semantics(
        label:
            '${widget.rowLabel}, '
            '${(widget.memberNames ?? widget.members)[index]}',
        validationResult: widget.isError
            ? SemanticsValidationResult.invalid
            : SemanticsValidationResult.none,
        child: TextField(
          controller: _controllers[index],
          focusNode: _focusNodes[index],
          textAlign: TextAlign.right,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
          textInputAction: isLast ? null : TextInputAction.next,
          onSubmitted: isLast
              ? null
              : (_) => _focusNodes[index + 1].requestFocus(),
          inputFormatters: [
            FilteringTextInputFormatter.allow(
              RegExp(r'^-?[0-9]*\.?[0-9]*(?:[eE][+-]?[0-9]*)?$'),
            ),
          ],
          decoration: InputDecoration(
            border: InputBorder.none,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: UnitListField._horizontalPadding,
              vertical: 10,
            ),
            // The segment's semantics label already names the unit, so the
            // screen reader skips the unit text instead of reading it as an
            // item of its own.  The decorator gives the widget the same
            // style it would give suffix text.
            suffix: suffix == null
                ? null
                : ExcludeSemantics(child: Text(suffix)),
            // The segments have no label, so this only keeps the unit
            // visible while the segment is empty and unfocused.
            floatingLabelBehavior: FloatingLabelBehavior.always,
          ),
          onChanged: (_) => _onSegmentChanged(),
        ),
      ),
    );
  }
}
