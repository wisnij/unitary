import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/readable_width.dart';
import '../../currency/presentation/currency_settings_section.dart';
import '../models/user_settings.dart';
import '../state/settings_provider.dart';

/// Settings screen with precision, notation, dark mode, evaluation mode, and
/// currency rate updates.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: ReadableWidth(
          child: ListView(
            children: [
              const _SectionHeader(title: 'Display'),
              ListTile(
                title: const Text('Decimal precision'),
                trailing: DropdownButton<int>(
                  value: settings.precision,
                  onChanged: (value) {
                    if (value != null) {
                      notifier.updatePrecision(value);
                    }
                  },
                  items: [
                    for (var i = 2; i <= 10; i++)
                      DropdownMenuItem(value: i, child: Text('$i')),
                  ],
                ),
              ),
              ListTile(
                title: const Text('Number notation'),
                trailing: DropdownButton<Notation>(
                  value: settings.notation,
                  onChanged: (value) {
                    if (value != null) {
                      notifier.updateNotation(value);
                    }
                  },
                  items: [
                    for (final n in Notation.values)
                      DropdownMenuItem(value: n, child: Text(n.label)),
                  ],
                ),
              ),
              const _SectionHeader(title: 'Appearance'),
              RadioGroup<ThemePreference>(
                groupValue: settings.themeMode,
                onChanged: (value) {
                  if (value != null) {
                    notifier.updateThemeMode(value);
                  }
                },
                child: const Column(
                  children: [
                    RadioListTile<ThemePreference>(
                      title: Text('Use system theme'),
                      value: ThemePreference.system,
                    ),
                    RadioListTile<ThemePreference>(
                      title: Text('Dark mode'),
                      value: ThemePreference.dark,
                    ),
                    RadioListTile<ThemePreference>(
                      title: Text('Light mode'),
                      value: ThemePreference.light,
                    ),
                  ],
                ),
              ),
              const _SectionHeader(title: 'Freeform behavior'),
              RadioGroup<EvaluationMode>(
                groupValue: settings.evaluationMode,
                onChanged: (value) {
                  if (value != null) {
                    notifier.updateEvaluationMode(value);
                  }
                },
                child: const Column(
                  children: [
                    RadioListTile<EvaluationMode>(
                      title: Text('Real-time'),
                      subtitle: Text('Evaluate as you type'),
                      value: EvaluationMode.realtime,
                    ),
                    RadioListTile<EvaluationMode>(
                      title: Text('On submit'),
                      subtitle: Text('Evaluate on Enter or button press'),
                      value: EvaluationMode.onSubmit,
                    ),
                  ],
                ),
              ),
              const _SectionHeader(title: 'Currency rates'),
              const CurrencySettingsSection(),
              SwitchListTile(
                title: const Text('Auto-refresh on startup'),
                subtitle: const Text(
                  'If rates are more than a day old',
                ),
                value: settings.autoUpdateRates,
                onChanged: notifier.updateAutoUpdateRates,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}
