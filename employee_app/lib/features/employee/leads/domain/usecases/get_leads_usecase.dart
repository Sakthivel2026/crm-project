import '../entities/paginated_leads_result.dart';
import '../repositories/leads_repository.dart';

class GetLeadsUseCase {
  const GetLeadsUseCase(this._repository);

  final LeadsRepository _repository;

  Future<PaginatedLeadsResult> call([
    GetLeadsParams params = const GetLeadsParams(),
  ]) {
    return _repository.getLeads(params);
  }
}
