import '../entities/lead_entity.dart';
import '../repositories/leads_repository.dart';

class UpdateLeadUseCase {
  const UpdateLeadUseCase(this._repository);

  final LeadsRepository _repository;

  Future<LeadEntity> call(UpdateLeadParams params) {
    return _repository.updateLead(params);
  }
}
