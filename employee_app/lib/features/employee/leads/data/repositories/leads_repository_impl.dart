import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/lead_entity.dart';
import '../../domain/entities/paginated_lead_history_result.dart';
import '../../domain/entities/paginated_leads_result.dart';
import '../../domain/repositories/leads_repository.dart';
import '../datasources/leads_remote_datasource.dart';

final leadsRepositoryProvider = Provider<LeadsRepository>((ref) {
  return LeadsRepositoryImpl(
    remoteDataSource: ref.watch(leadsRemoteDataSourceProvider),
  );
});

class LeadsRepositoryImpl implements LeadsRepository {
  LeadsRepositoryImpl({required this._remoteDataSource});

  final LeadsRemoteDataSource _remoteDataSource;

  @override
  Future<PaginatedLeadsResult> getLeads(GetLeadsParams params) async {
    final response = await _remoteDataSource.getLeads(params);
    return PaginatedLeadsResult(
      leads: response.leads.map((m) => m.toEntity()).toList(),
      pagination: response.pagination.toEntity(),
    );
  }

  @override
  Future<LeadEntity> getLeadById(String id) async {
    final model = await _remoteDataSource.getLeadById(id);
    return model.toEntity();
  }

  @override
  Future<PaginatedLeadHistoryResult> getLeadHistory(
    GetLeadHistoryParams params,
  ) async {
    final response = await _remoteDataSource.getLeadHistory(params);
    return PaginatedLeadHistoryResult(
      lead: response.lead.toEntity(),
      history: response.history.map((m) => m.toEntity()).toList(),
      pagination: response.pagination.toEntity(),
    );
  }

  @override
  Future<LeadEntity> updateLead(UpdateLeadParams params) async {
    final model = await _remoteDataSource.updateLead(params);
    return model.toEntity();
  }
}
