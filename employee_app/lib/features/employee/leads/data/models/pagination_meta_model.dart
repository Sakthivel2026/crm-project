import '../../domain/entities/paginated_leads_result.dart';

class PaginationMetaModel {
  const PaginationMetaModel({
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

  factory PaginationMetaModel.fromJson(Map<String, dynamic> json) {
    final page = json['page'];
    final limit = json['limit'];
    final total = json['total'];
    final totalPages = json['totalPages'];
    final hasNextPage = json['hasNextPage'];
    final hasPreviousPage = json['hasPreviousPage'];

    if (page is! int ||
        limit is! int ||
        total is! int ||
        totalPages is! int ||
        hasNextPage is! bool ||
        hasPreviousPage is! bool) {
      throw const FormatException('Invalid pagination metadata structure');
    }

    return PaginationMetaModel(
      page: page,
      limit: limit,
      total: total,
      totalPages: totalPages,
      hasNextPage: hasNextPage,
      hasPreviousPage: hasPreviousPage,
    );
  }

  PaginationMeta toEntity() {
    return PaginationMeta(
      page: page,
      limit: limit,
      total: total,
      totalPages: totalPages,
      hasNextPage: hasNextPage,
      hasPreviousPage: hasPreviousPage,
    );
  }
}
