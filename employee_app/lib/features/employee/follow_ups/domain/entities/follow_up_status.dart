enum FollowUpStatus {
  pending('PENDING', 'Pending'),
  completed('COMPLETED', 'Completed'),
  missed('MISSED', 'Missed'),
  cancelled('CANCELLED', 'Cancelled');

  const FollowUpStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  bool get isTerminal => this == completed || this == cancelled;

  static FollowUpStatus fromApiValue(String value) {
    final parsed = tryParse(value);
    if (parsed == null) {
      throw FormatException('Unsupported follow-up status: $value');
    }
    return parsed;
  }

  static FollowUpStatus? tryParse(String? value) {
    if (value == null) return null;
    for (final status in FollowUpStatus.values) {
      if (status.apiValue == value) {
        return status;
      }
    }
    return null;
  }
}
