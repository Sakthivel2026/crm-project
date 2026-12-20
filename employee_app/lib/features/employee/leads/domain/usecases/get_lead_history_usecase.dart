import '../entities/paginated_lead_history_result.dart';
import '../repositories/leads_repository.dart';

class GetLeadHistoryUseCase {
  const GetLeadHistoryUseCase(this._repository);

  final LeadsRepository _repository;

  Future<PaginatedLeadHistoryResult> call(GetLeadHistoryParams params) {
    return _repository.getLeadHistory(params);
  }
}
