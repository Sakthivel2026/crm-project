import 'lead_history_entry.dart';
import 'paginated_leads_result.dart';

class PaginatedLeadHistoryResult {
  const PaginatedLeadHistoryResult({
    required this.lead,
    required this.history,
    required this.pagination,
  });

  final LeadHistoryLeadSnapshot lead;
  final List<LeadHistoryEntry> history;
  final PaginationMeta pagination;
}
