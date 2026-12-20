enum LeadStatus {
  pending('PENDING', 'Pending'),
  called('CALLED', 'Called'),
  followUp('FOLLOW_UP', 'Follow-up'),
  completed('COMPLETED', 'Completed'),
  overdue('OVERDUE', 'Overdue'),
  notInterested('NOT_INTERESTED', 'Not Interested');

  const LeadStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static LeadStatus fromApiValue(String value) {
    final parsed = tryParse(value);
    if (parsed == null) {
      throw FormatException('Unsupported lead status: $value');
    }
    return parsed;
  }

  static LeadStatus? tryParse(String? value) {
    if (value == null) return null;
    for (final status in LeadStatus.values) {
      if (status.apiValue == value) {
        return status;
      }
    }
    return null;
  }
}

enum LeadPriority {
  low('LOW', 'Low'),
  medium('MEDIUM', 'Medium'),
  high('HIGH', 'High'),
  urgent('URGENT', 'Urgent');

  const LeadPriority(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static LeadPriority fromApiValue(String value) {
    final parsed = tryParse(value);
    if (parsed == null) {
      throw FormatException('Unsupported lead priority: $value');
    }
    return parsed;
  }

  static LeadPriority? tryParse(String? value) {
    if (value == null) return null;
    for (final priority in LeadPriority.values) {
      if (priority.apiValue == value) {
        return priority;
      }
    }
    return null;
  }
}

/// Server-supported sort orders for GET /api/v1/leads.
/// Currently the backend repository enforces createdAt DESC (newestFirst)
/// without query parameters for alternate sort fields.
enum LeadSortOption {
  newestFirst('Newest first');

  const LeadSortOption(this.label);

  final String label;
}
