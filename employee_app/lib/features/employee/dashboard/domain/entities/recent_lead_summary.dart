import '../../../../../core/widgets/status_badge.dart';

enum LeadPriority {
  low,
  medium,
  high,
  urgent;

  String get label {
    switch (this) {
      case LeadPriority.low:
        return 'Low';
      case LeadPriority.medium:
        return 'Medium';
      case LeadPriority.high:
        return 'High';
      case LeadPriority.urgent:
        return 'Urgent';
    }
  }
}

class RecentLeadSummary {
  const RecentLeadSummary({
    required this.id,
    required this.customerName,
    this.companyName,
    this.phoneNumber,
    required this.status,
    required this.priority,
    this.assignedAt,
  });

  final String id;
  final String customerName;
  final String? companyName;
  final String? phoneNumber;
  final CrmStatusType status;
  final LeadPriority priority;
  final DateTime? assignedAt;
}
