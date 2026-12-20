import 'lead_entity.dart';

class PaginationMeta {
  const PaginationMeta({
    required this.page,
    required this.limit,
    required this.total,
    required this.totalPages,
    required this.hasNextPage,
    required this.hasPreviousPage,
  });

  final int page;
  final int limit;
  final int total;
  final int totalPages;
  final bool hasNextPage;
  final bool hasPreviousPage;
}

class PaginatedLeadsResult {
  const PaginatedLeadsResult({required this.leads, required this.pagination});

  final List<LeadEntity> leads;
  final PaginationMeta pagination;
}
