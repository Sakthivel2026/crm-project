import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/leads_repository_impl.dart';
import '../../domain/usecases/get_lead_detail_usecase.dart';
import '../../domain/usecases/get_lead_history_usecase.dart';
import '../../domain/usecases/get_leads_usecase.dart';
import '../../domain/usecases/update_lead_usecase.dart';

final getLeadsUseCaseProvider = Provider<GetLeadsUseCase>((ref) {
  return GetLeadsUseCase(ref.watch(leadsRepositoryProvider));
});

final getLeadDetailUseCaseProvider = Provider<GetLeadDetailUseCase>((ref) {
  return GetLeadDetailUseCase(ref.watch(leadsRepositoryProvider));
});

final getLeadHistoryUseCaseProvider = Provider<GetLeadHistoryUseCase>((ref) {
  return GetLeadHistoryUseCase(ref.watch(leadsRepositoryProvider));
});

final updateLeadUseCaseProvider = Provider<UpdateLeadUseCase>((ref) {
  return UpdateLeadUseCase(ref.watch(leadsRepositoryProvider));
});
