import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/realtime/socket_events.dart';
import '../../../../../core/realtime/socket_service.dart';
import '../../../../auth/presentation/providers/auth_session_provider.dart';
import '../../data/models/lead_socket_event.dart';

final leadsRealtimeSyncProvider = Provider<LeadsRealtimeSyncService>((ref) {
  final socketService = ref.watch(socketServiceProvider);
  final service = LeadsRealtimeSyncService(socketService: socketService);

  final initialAuth = ref.read(authSessionProvider);
  service.setAuthenticated(initialAuth.isAuthenticated);

  ref.listen<AuthSessionState>(authSessionProvider, (_, next) {
    service.setAuthenticated(next.isAuthenticated);
  });

  ref.onDispose(service.dispose);
  return service;
});

/// Coordinates confirmed backend Socket.IO events (`lead:assigned`,
/// `leads:assigned`, `follow_up:updated`) and reconnection notifications into
/// a single deduplicated broadcast stream tied to authentication lifecycle.
class LeadsRealtimeSyncService {
  LeadsRealtimeSyncService({
    required this._socketService,
    this.reconnectSyncCooldown = const Duration(seconds: 2),
  });

  final SocketService _socketService;
  final Duration reconnectSyncCooldown;

  final StreamController<LeadsRealtimeSignal> _signalController =
      StreamController<LeadsRealtimeSignal>.broadcast();

  final List<VoidCallback> _socketUnsubscribers = [];
  StreamSubscription<SocketConnectionStatus>? _connectionSubscription;

  bool _isDisposed = false;
  bool _isSubscribed = false;
  DateTime? _lastReconnectEmittedAt;

  Stream<LeadsRealtimeSignal> get signals => _signalController.stream;

  @visibleForTesting
  bool get isSubscribed => _isSubscribed;

  void setAuthenticated(bool isAuthenticated) {
    if (_isDisposed) {
      return;
    }
    if (isAuthenticated) {
      _attachListeners();
    } else {
      _detachListeners();
    }
  }

  void _attachListeners() {
    if (_isSubscribed || _isDisposed) {
      return;
    }
    _isSubscribed = true;

    _socketUnsubscribers.addAll([
      _socketService.subscribe(SocketEvents.leadAssigned, _handleLeadAssigned),
      _socketService.subscribe(
        SocketEvents.leadsAssigned,
        _handleBulkLeadsAssigned,
      ),
      _socketService.subscribe(
        SocketEvents.followUpUpdated,
        _handleFollowUpUpdated,
      ),
    ]);

    _connectionSubscription = _socketService.connectionStatusStream.listen(
      _handleConnectionStatus,
    );
  }

  void _detachListeners() {
    if (!_isSubscribed &&
        _socketUnsubscribers.isEmpty &&
        _connectionSubscription == null) {
      return;
    }
    _isSubscribed = false;

    for (final unsubscribe in _socketUnsubscribers) {
      unsubscribe();
    }
    _socketUnsubscribers.clear();

    unawaited(_connectionSubscription?.cancel());
    _connectionSubscription = null;
    _lastReconnectEmittedAt = null;
  }

  void _handleLeadAssigned(dynamic payload) {
    if (_isDisposed || !_isSubscribed) return;
    final signal = LeadSocketEventParser.parseLeadAssigned(payload);
    if (signal == null) return;
    _emitSignal(signal);
  }

  void _handleBulkLeadsAssigned(dynamic payload) {
    if (_isDisposed || !_isSubscribed) return;
    final signal = LeadSocketEventParser.parseBulkLeadsAssigned(payload);
    if (signal == null) return;
    _emitSignal(signal);
  }

  void _handleFollowUpUpdated(dynamic payload) {
    if (_isDisposed || !_isSubscribed) return;
    final signal = LeadSocketEventParser.parseFollowUpUpdated(payload);
    if (signal == null) return;
    _emitSignal(signal);
  }

  void _handleConnectionStatus(SocketConnectionStatus status) {
    if (_isDisposed || !_isSubscribed) return;
    if (status == SocketConnectionStatus.reconnected) {
      final now = DateTime.now();
      if (_lastReconnectEmittedAt != null &&
          now.difference(_lastReconnectEmittedAt!) < reconnectSyncCooldown) {
        return;
      }
      _lastReconnectEmittedAt = now;
      _emitSignal(const SocketReconnectedSignal());
    }
  }

  void _emitSignal(LeadsRealtimeSignal signal) {
    if (!_isDisposed && !_signalController.isClosed) {
      _signalController.add(signal);
    }
  }

  void dispose() {
    if (_isDisposed) {
      return;
    }
    _isDisposed = true;
    _detachListeners();
    unawaited(_signalController.close());
  }
}
