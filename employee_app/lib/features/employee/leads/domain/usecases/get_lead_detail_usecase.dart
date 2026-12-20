import '../entities/lead_entity.dart';
import '../repositories/leads_repository.dart';

class GetLeadDetailUseCase {
  const GetLeadDetailUseCase(this._repository);

  final LeadsRepository _repository;

  Future<LeadEntity> call(String id) {
    return _repository.getLeadById(id);
  }
}
