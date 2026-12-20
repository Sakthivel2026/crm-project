enum CallOutcome {
  connected('CONNECTED', 'Connected'),
  noAnswer('NO_ANSWER', 'No Answer'),
  busy('BUSY', 'Busy'),
  interested('INTERESTED', 'Interested'),
  notInterested('NOT_INTERESTED', 'Not Interested'),
  callbackRequested('CALLBACK_REQUESTED', 'Callback Requested');

  const CallOutcome(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static CallOutcome fromApiValue(String value) {
    final parsed = tryParse(value);
    if (parsed == null) {
      throw FormatException('Unsupported call outcome: $value');
    }
    return parsed;
  }

  static CallOutcome? tryParse(String? value) {
    if (value == null) return null;
    for (final outcome in CallOutcome.values) {
      if (outcome.apiValue == value) {
        return outcome;
      }
    }
    return null;
  }
}
