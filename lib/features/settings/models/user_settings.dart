/// Number notation style for result formatting.
enum Notation {
  automatic('Automatic'),
  scientific('Scientific'),
  engineering('Engineering');

  final String label;
  const Notation(this.label);
}

/// When expression evaluation is triggered.
enum EvaluationMode {
  realtime('Real-time'),
  onSubmit('On submit');

  final String label;
  const EvaluationMode(this.label);
}

/// The user's stored dark-mode preference.
///
/// Distinct from Flutter's [ThemeMode]: this is the persisted model-layer
/// value, kept free of any Flutter dependency.  It is mapped to [ThemeMode]
/// at the single UI consumption point in `lib/app.dart`.
enum ThemePreference { system, dark, light }

/// Immutable user settings model.
class UserSettings {
  final int precision;
  final Notation notation;
  final ThemePreference themeMode;
  final EvaluationMode evaluationMode;

  /// Whether the app fetches currency rates on its own at launch when the
  /// stored rates are out of date.  Manual refresh does not depend on this.
  final bool autoUpdateRates;

  UserSettings({
    this.precision = 8,
    this.notation = Notation.automatic,
    this.themeMode = ThemePreference.system,
    this.evaluationMode = EvaluationMode.realtime,
    this.autoUpdateRates = true,
  }) {
    if (precision < 2 || precision > 10) {
      throw ArgumentError.value(
        precision,
        'precision',
        'Must be between 2 and 10',
      );
    }
  }

  factory UserSettings.defaults() => UserSettings();

  /// Creates a copy with the given fields replaced.
  UserSettings copyWith({
    int? precision,
    Notation? notation,
    ThemePreference? themeMode,
    EvaluationMode? evaluationMode,
    bool? autoUpdateRates,
  }) {
    return UserSettings(
      precision: precision ?? this.precision,
      notation: notation ?? this.notation,
      themeMode: themeMode ?? this.themeMode,
      evaluationMode: evaluationMode ?? this.evaluationMode,
      autoUpdateRates: autoUpdateRates ?? this.autoUpdateRates,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UserSettings &&
          precision == other.precision &&
          notation == other.notation &&
          themeMode == other.themeMode &&
          evaluationMode == other.evaluationMode &&
          autoUpdateRates == other.autoUpdateRates;

  @override
  int get hashCode => Object.hash(
    precision,
    notation,
    themeMode,
    evaluationMode,
    autoUpdateRates,
  );

  @override
  String toString() =>
      'UserSettings(precision: $precision, notation: $notation, '
      'themeMode: $themeMode, evaluationMode: $evaluationMode, '
      'autoUpdateRates: $autoUpdateRates)';
}
