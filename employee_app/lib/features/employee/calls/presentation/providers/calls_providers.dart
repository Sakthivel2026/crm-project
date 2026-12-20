import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/calls_repository_impl.dart';
import '../../domain/usecases/create_call_usecase.dart';
import '../../domain/usecases/get_calls_usecase.dart';

final createCallUseCaseProvider = Provider<CreateCallUseCase>((ref) {
  return CreateCallUseCase(ref.watch(callsRepositoryProvider));
});

final getCallsUseCaseProvider = Provider<GetCallsUseCase>((ref) {
  return GetCallsUseCase(ref.watch(callsRepositoryProvider));
});
