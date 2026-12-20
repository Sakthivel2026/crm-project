import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/realtime/socket_service.dart';
import '../core/theme/app_theme.dart';
import '../features/auth/presentation/providers/auth_session_provider.dart';
import '../features/employee/leads/presentation/providers/leads_realtime_sync_provider.dart';
import 'router/app_router.dart';

class CrmApp extends ConsumerStatefulWidget {
  const CrmApp({super.key});

  @override
  ConsumerState<CrmApp> createState() => _CrmAppState();
}

class _CrmAppState extends ConsumerState<CrmApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() {
      if (!mounted) return;
      ref.read(authSessionProvider.notifier).initialize();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final session = ref.read(authSessionProvider);
      if (session.isAuthenticated) {
        ref.read(socketServiceProvider).ensureConnected();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final session = ref.watch(authSessionProvider);
    // Keep authenticated leads Socket.IO synchronization active app-wide.
    ref.watch(leadsRealtimeSyncProvider);

    return MaterialApp.router(
      title: 'CRM App',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.forRole(session.role),
      routerConfig: router,
    );
  }
}
