import '../entities/follow_up_entity.dart';
import '../repositories/follow_ups_repository.dart';

class UpdateFollowUpStatusUseCase {
  const UpdateFollowUpStatusUseCase(this._repository);

  final FollowUpsRepository _repository;

  Future<FollowUpEntity> call(UpdateFollowUpStatusParams params) {
    return _repository.updateFollowUpStatus(params);
  }
}
