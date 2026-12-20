import '../entities/follow_up_entity.dart';
import '../repositories/follow_ups_repository.dart';

class UpdateFollowUpUseCase {
  const UpdateFollowUpUseCase(this._repository);

  final FollowUpsRepository _repository;

  Future<FollowUpEntity> call(UpdateFollowUpParams params) {
    return _repository.updateFollowUp(params);
  }
}
