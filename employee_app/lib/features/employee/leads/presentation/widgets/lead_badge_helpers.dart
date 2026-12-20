import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/widgets/status_badge.dart';
import '../../domain/entities/lead_enums.dart';

CrmStatusType mapLeadStatusToBadge(LeadStatus status) {
  switch (status) {
    case LeadStatus.pending:
      return CrmStatusType.pending;
    case LeadStatus.called:
      return CrmStatusType.called;
    case LeadStatus.followUp:
      return CrmStatusType.followUp;
    case LeadStatus.completed:
      return CrmStatusType.completed;
    case LeadStatus.overdue:
      return CrmStatusType.overdue;
    case LeadStatus.notInterested:
      return CrmStatusType.notInterested;
  }
}

Color colorForLeadPriority(LeadPriority priority) {
  switch (priority) {
    case LeadPriority.low:
      return AppColors.slate600;
    case LeadPriority.medium:
      return AppColors.info;
    case LeadPriority.high:
      return AppColors.statusPending;
    case LeadPriority.urgent:
      return AppColors.statusOverdue;
  }
}
