import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/errors.dart';
import '../../../core/domain/models/quantity.dart';
import '../../../core/domain/models/unit.dart';
import '../../../core/domain/models/unit_list.dart';
import '../../../core/domain/parser/ast.dart';
import '../../../core/domain/parser/expression_parser.dart';
import '../../../core/domain/services/unit_list_breakdown.dart';
import '../../../shared/utils/quantity_formatter.dart';
import '../../settings/state/settings_provider.dart';
import '../data/idle_examples.dart';
import 'freeform_history_provider.dart';
import 'freeform_state.dart';
import 'parser_provider.dart';

/// Provides the current freeform evaluation state.
final freeformProvider = NotifierProvider<FreeformNotifier, EvaluationResult>(
  FreeformNotifier.new,
);

/// Manages freeform expression evaluation state.
class FreeformNotifier extends Notifier<EvaluationResult> {
  /// The example shown in the most recent idle state, used to avoid
  /// repeating the same example on consecutive idle transitions.
  FreeformExample? _lastExample;

  @override
  EvaluationResult build() => _idle();

  /// Returns a fresh [EvaluationIdle] with an example different from the
  /// previous one, then records it as [_lastExample].
  EvaluationIdle _idle() {
    final example = _pickExample();
    _lastExample = example;
    return EvaluationIdle(example: example);
  }

  /// Picks a random entry from [idleExamples] that differs from [_lastExample].
  FreeformExample _pickExample() {
    if (idleExamples.length <= 1) {
      return idleExamples.first;
    }
    FreeformExample pick;
    do {
      pick = idleExamples[Random().nextInt(idleExamples.length)];
    } while (pick == _lastExample);
    return pick;
  }

  /// Evaluates the input and output fields and updates state accordingly.
  ///
  /// Calls [ExpressionParser.parseQuery] on each non-empty field and
  /// dispatches based on the resulting AST node types:
  ///
  /// - Input is [FunctionNameNode] (forward) + empty output → show definition.
  /// - Input is [FunctionNameNode] (inverse) + empty output → show inverse expr.
  /// - Expression input + [FunctionNameNode] (forward) output → apply inverse.
  /// - Expression input + [FunctionNameNode] (inverse) output → error.
  /// - Input is a plain unit list alias ([UnitListNode]) + empty output →
  ///   show the alias's definition; any other [UnitListNode] input → error.
  /// - Expression input + [UnitListNode] output → unit list breakdown.
  /// - Expression input + empty or expression output → existing paths.
  void evaluate(String input, String output) {
    if (input.trim().isEmpty) {
      state = _idle();
      return;
    }

    try {
      final parser = ref.read(parserProvider);

      final inputNode = output.trim().isEmpty
          ? parser.parseQuery(input)
          : parser.parseExpression(input);
      final outputNode = output.trim().isEmpty
          ? null
          : parser.parseQuery(output);

      // Unit list in input field (only reachable with empty output, since
      // parseExpression rejects semicolons and alias names).
      if (inputNode is UnitListNode) {
        state = _handleUnitListInput(parser, inputNode);
        _recordHistory(input, output);
        return;
      }

      // Unit list in output field.
      if (outputNode is UnitListNode) {
        state = _handleUnitListOutput(
          parser,
          inputNode as ExpressionNode,
          outputNode,
        );
        _recordHistory(input, output);
        return;
      }

      // Function name in input field with empty output.
      if (inputNode is FunctionNameNode && outputNode == null) {
        state = _handleFunctionNameInput(parser, inputNode);
        _recordHistory(input, output);
        return;
      }

      // Unit/prefix definition request in input field with empty output.
      if (inputNode is DefinitionRequestNode && outputNode == null) {
        state = _handleUnitNameInput(parser, inputNode);
        _recordHistory(input, output);
        return;
      }

      // Function name in output field.
      if (outputNode is FunctionNameNode) {
        state = _handleFunctionNameOutput(
          parser,
          inputNode as ExpressionNode,
          outputNode,
        );
        _recordHistory(input, output);
        return;
      }

      final ASTNode? resolvedOutput = outputNode is DefinitionRequestNode
          ? parser.parseExpression(outputNode.unitName)
          : outputNode;

      // Both sides are expressions.
      if (resolvedOutput == null) {
        _evaluateSingle(parser, inputNode as ExpressionNode);
        _recordHistory(input, output);
      } else {
        if (resolvedOutput is! ExpressionNode) {
          state = const EvaluationError(
            message: 'Output must be an expression',
          );
          return;
        }
        _evaluateConversion(
          parser,
          inputNode as ExpressionNode,
          resolvedOutput,
          input,
          output,
        );
        _recordHistory(input, output);
      }
    } on UnitaryException catch (e) {
      state = EvaluationError(message: e.message);
    }
  }

  void _recordHistory(String input, String output) {
    if (state is! EvaluationIdle && state is! EvaluationError) {
      ref
          .read(freeformHistoryProvider.notifier)
          .record(input, output, _extractResult(state));
    }
  }

  String _extractResult(EvaluationResult result) {
    return switch (result) {
      EvaluationSuccess(:final formattedResult) => formattedResult,
      ConversionSuccess(:final formattedResult) => formattedResult.replaceFirst(
        '= ',
        '',
      ),
      UnitDefinitionResult(:final formattedResult) =>
        formattedResult.replaceFirst('= ', ''),
      ReciprocalConversionSuccess(:final formattedResult) =>
        formattedResult.replaceFirst('= ', ''),
      FunctionConversionResult(:final functionName, :final formattedValue) =>
        '$functionName($formattedValue)',
      UnitListConversionResult(:final formattedResult) =>
        formattedResult.replaceFirst('= ', ''),
      FunctionDefinitionResult() => '',
      UnitListDefinitionResult() => '',
      EvaluationIdle() => '',
      EvaluationError() => '',
    };
  }

  EvaluationResult _handleUnitListInput(
    ExpressionParser parser,
    UnitListNode node,
  ) {
    final alias = node.aliasName == null
        ? null
        : parser.repo.findUnitList(node.aliasName!);
    if (alias == null || node.mode != UnitListMode.plain) {
      return const EvaluationError(
        message: 'Unit lists are only allowed as a conversion target',
      );
    }
    return UnitListDefinitionResult(
      label: '${alias.id} =',
      definition: alias.definition,
    );
  }

  EvaluationResult _handleUnitListOutput(
    ExpressionParser parser,
    ExpressionNode inputNode,
    UnitListNode outputNode,
  ) {
    final settings = ref.read(settingsProvider);
    final inputQty = parser.evaluateNode(inputNode);
    final members = [
      for (final member in outputNode.members)
        (text: member.text, value: parser.evaluateNode(member.expression)),
    ];
    final breakdown = breakDownUnitList(
      input: inputQty,
      members: members,
      mode: outputNode.mode,
      precision: settings.precision,
      dimensionlessIds: parser.repo.dimensionlessIds,
    );
    final memberTexts = [for (final m in members) m.text];
    return UnitListConversionResult(
      formattedResult: formatUnitListResult(
        breakdown,
        memberTexts,
        precision: settings.precision,
        notation: settings.notation,
      ),
      roundingNote: breakdown.rounded
          ? formatUnitListRoundingNote(memberTexts.last)
          : null,
    );
  }

  EvaluationResult _handleFunctionNameInput(
    ExpressionParser parser,
    FunctionNameNode node,
  ) {
    final func = parser.repo.findFunction(node.name);
    if (func == null) {
      return EvaluationError(message: 'Unknown function: "${node.name}"');
    }
    final label = node.inverse
        ? '~${node.name} ='
        : '${node.name}(${func.params.join(', ')}) =';
    final expression = node.inverse
        ? func.inverseDisplay
        : func.definitionDisplay;
    return FunctionDefinitionResult(label: label, expression: expression);
  }

  EvaluationResult _handleUnitNameInput(
    ExpressionParser parser,
    DefinitionRequestNode node,
  ) {
    final repo = parser.repo;
    final settings = ref.read(settingsProvider);
    final result = parser.evaluate(node.unitName);
    final formatted = formatQuantity(
      result,
      precision: settings.precision,
      notation: settings.notation,
    );
    final formattedResult = '= $formatted';

    final match = repo.findUnitWithPrefix(node.unitName);

    // Prefix + unit case (e.g. "km", "kmeters").
    if (match.prefix != null) {
      return UnitDefinitionResult(
        aliasLine: '= ${match.prefix!.id} ${match.unit!.id}',
        definitionLine: null,
        formattedResult: formattedResult,
      );
    }

    // Plain unit case (e.g. "m", "meter", "cal", "calorie_th").
    if (match.unit != null && match.unit is! PrefixUnit) {
      final unit = match.unit!;
      final aliasLine = node.unitName == unit.id ? null : '= ${unit.id}';
      final rawDefinitionLine = unit is DerivedUnit
          ? '= ${unit.expression}'
          : null;
      final definitionLine =
          _normalizeWhitespace(rawDefinitionLine) ==
              _normalizeWhitespace(formattedResult)
          ? null
          : rawDefinitionLine;
      return UnitDefinitionResult(
        aliasLine: aliasLine,
        definitionLine: definitionLine,
        formattedResult: formattedResult,
      );
    }

    // Bare prefix case (e.g. "kilo", "k").
    final prefix = repo.findPrefix(node.unitName);
    if (prefix != null) {
      final aliasLine = node.unitName == prefix.id ? null : '= ${prefix.id}';
      return UnitDefinitionResult(
        aliasLine: aliasLine,
        definitionLine: null,
        formattedResult: formattedResult,
      );
    }

    return EvaluationError(
      message: 'Unknown unit or prefix: "${node.unitName}"',
    );
  }

  EvaluationResult _handleFunctionNameOutput(
    ExpressionParser parser,
    ExpressionNode inputNode,
    FunctionNameNode outputNode,
  ) {
    if (outputNode.inverse) {
      return EvaluationError(
        message: '"~${outputNode.name}" is not valid as a conversion target',
      );
    }

    final func = parser.repo.findFunction(outputNode.name);
    if (func == null) {
      return EvaluationError(
        message: 'Unknown function: "${outputNode.name}"',
      );
    }
    if (!func.hasInverse) {
      return EvaluationError(
        message: 'No inverse defined for "${outputNode.name}"',
      );
    }

    final inputQty = parser.evaluateNode(inputNode);
    final settings = ref.read(settingsProvider);
    final result = func.callInverse(
      [inputQty],
      EvalContext(repo: parser.repo, visited: parser.visited),
    );
    final formatted = formatQuantity(
      result,
      precision: settings.precision,
      notation: settings.notation,
    );
    return FunctionConversionResult(
      functionName: outputNode.name,
      formattedValue: formatted,
    );
  }

  void _evaluateSingle(ExpressionParser parser, ExpressionNode inputNode) {
    final settings = ref.read(settingsProvider);
    final result = parser.evaluateNode(inputNode);
    final formatted = formatQuantity(
      result,
      precision: settings.precision,
      notation: settings.notation,
    );
    state = EvaluationSuccess(result: result, formattedResult: formatted);
  }

  void _evaluateConversion(
    ExpressionParser parser,
    ExpressionNode inputNode,
    ExpressionNode outputNode,
    String input,
    String output,
  ) {
    final settings = ref.read(settingsProvider);
    final inputQty = parser.evaluateNode(inputNode);
    final outputQty = parser.evaluateNode(outputNode);

    if (!_isConversionConformable(parser, inputQty, outputQty)) {
      if (_isReciprocalConversion(parser, inputQty, outputQty)) {
        final outputUnit = output.trim();
        final formattedUnit = formatOutputUnit(outputUnit);
        final convertedValue = 1.0 / (inputQty.value * outputQty.value);
        final reciprocalValue = inputQty.value * outputQty.value;
        final formatted = formatValue(
          convertedValue,
          precision: settings.precision,
          notation: settings.notation,
        );
        final formattedReciprocal = formatValue(
          reciprocalValue,
          precision: settings.precision,
          notation: settings.notation,
        );
        state = ReciprocalConversionSuccess(
          reciprocalInputLabel: _buildReciprocalInputLabel(input),
          formattedResult: '= $formatted $formattedUnit',
          formattedReciprocal: '= (1 / $formattedReciprocal) $formattedUnit',
          outputUnit: outputUnit,
        );
      } else {
        state = EvaluationError(
          message:
              'Cannot convert ${inputQty.dimension.canonicalRepresentation()} '
              'to ${outputQty.dimension.canonicalRepresentation()}',
        );
      }
      return;
    }

    final convertedValue = inputQty.value / outputQty.value;
    final reciprocalValue = 1.0 / convertedValue;
    final outputUnit = output.trim();
    final formattedUnit = formatOutputUnit(outputUnit);
    final formatted = formatValue(
      convertedValue,
      precision: settings.precision,
      notation: settings.notation,
    );
    final formattedReciprocal = formatValue(
      reciprocalValue,
      precision: settings.precision,
      notation: settings.notation,
    );
    state = ConversionSuccess(
      convertedValue: convertedValue,
      formattedResult: '= $formatted $formattedUnit',
      formattedReciprocal: '= (1 / $formattedReciprocal) $formattedUnit',
      outputUnit: outputUnit,
    );
  }

  /// Returns `"1 / <expr>"`, wrapping [input] in parentheses when it contains
  /// a `/` character to keep the label syntactically unambiguous.
  String _buildReciprocalInputLabel(String input) {
    final trimmed = input.trim();
    final expr = trimmed.contains('/') ? '($trimmed)' : trimmed;
    return '1 / $expr';
  }

  /// Checks whether two quantities have reciprocal dimensions (all exponents
  /// flipped), applying the same dimensionless-unit stripping used by
  /// [_isConversionConformable].
  bool _isReciprocalConversion(
    ExpressionParser parser,
    Quantity inputQty,
    Quantity outputQty,
  ) {
    final dimensionlessIds = parser.repo.dimensionlessIds;
    if (dimensionlessIds.isNotEmpty) {
      final strippedInput = inputQty.dimension.removeDimensions(
        dimensionlessIds,
      );
      final strippedOutput = outputQty.dimension.removeDimensions(
        dimensionlessIds,
      );
      return strippedInput.isReciprocalOf(strippedOutput);
    }
    return inputQty.dimension.isReciprocalOf(outputQty.dimension);
  }

  /// Checks whether two quantities are conformable for conversion, stripping
  /// dimensionless units (like radian and steradian) before comparing.
  bool _isConversionConformable(
    ExpressionParser parser,
    Quantity inputQty,
    Quantity outputQty,
  ) => inputQty.dimension.isConformableIgnoring(
    outputQty.dimension,
    parser.repo.dimensionlessIds,
  );

  /// Resets to idle state.
  void clear() {
    state = _idle();
  }

  /// Strips all whitespace so that strings differing only in spacing compare
  /// as equal (e.g. `"= m/s"` and `"= m / s"` both become `"=m/s"`).
  String? _normalizeWhitespace(String? s) => s?.replaceAll(RegExp(r'\s+'), '');
}
