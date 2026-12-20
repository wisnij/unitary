import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unitary/core/domain/models/unit_repository.dart';
import 'package:unitary/core/domain/parser/expression_parser.dart';
import 'package:unitary/features/freeform/data/idle_examples.dart';
import 'package:unitary/features/freeform/state/freeform_provider.dart';
import 'package:unitary/features/freeform/state/freeform_state.dart';

import '../../../helpers/repository_overrides.dart';

void main() {
  late UnitRepository repo;

  setUp(() {
    repo = UnitRepository.withPredefinedUnits();
  });

  group('idleExamples', () {
    test('list has at least 10 entries', () {
      expect(idleExamples.length, greaterThanOrEqualTo(10));
    });

    test('at least one example has an output expression', () {
      expect(idleExamples.any((e) => e.outputExpression != null), isTrue);
    });

    test('all examples evaluate without error', () {
      final parser = ExpressionParser(repo: repo);
      final failures = <String>[];
      for (final example in idleExamples) {
        try {
          parser.evaluate(example.inputExpression);
        } catch (e) {
          failures.add('${example.inputExpression}: $e');
        }
      }
      expect(failures, isEmpty, reason: 'Failing examples: $failures');
    });

    test('all examples convert without error in freeform mode', () async {
      final repos = await TestRepositories.create();
      final container = ProviderContainer(overrides: repos.overrides);
      addTearDown(container.dispose);
      final notifier = container.read(freeformProvider.notifier);
      final failures = <String>[];
      for (final example in idleExamples) {
        notifier.evaluate(
          example.inputExpression,
          example.outputExpression ?? '',
        );
        final state = container.read(freeformProvider);
        if (state is EvaluationError) {
          failures.add(
            '${example.inputExpression} → ${example.outputExpression}: '
            '${state.message}',
          );
        }
      }
      expect(failures, isEmpty, reason: 'Failing examples: $failures');
    });

    test('includes the unit list examples', () {
      for (final (input, output) in [
        ('2035 ft', 'smoot;ft;in'),
        ('marsday', 'time'),
        ('radian', 'dms'),
        ('5 km', 'miles;ft;;'),
      ]) {
        expect(
          idleExamples,
          contains(
            FreeformExample(inputExpression: input, outputExpression: output),
          ),
        );
      }
    });

    test('has no 5 km to miles example', () {
      expect(
        idleExamples,
        isNot(
          contains(
            const FreeformExample(
              inputExpression: '5 km',
              outputExpression: 'miles',
            ),
          ),
        ),
      );
    });
  });
}
