import '../entities/follow_up_entity.dart';
import '../repositories/follow_ups_repository.dart';

class CreateFollowUpUseCase {
  const CreateFollowUpUseCase(this._repository);

  final FollowUpsRepository _repository;

  Future<FollowUpEntity> call(CreateFollowUpParams params) {
    return _repository.createFollowUp(params);
  }
}
