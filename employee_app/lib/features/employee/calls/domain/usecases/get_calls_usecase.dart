import '../repositories/calls_repository.dart';

class GetCallsUseCase {
  const GetCallsUseCase(this._repository);

  final CallsRepository _repository;

  Future<PaginatedCallsResult> call([
    GetCallsParams params = const GetCallsParams(),
  ]) {
    return _repository.getCalls(params);
  }
}
