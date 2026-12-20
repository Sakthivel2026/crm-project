import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../config/env_config.dart';
import '../network/dio_client.dart';

enum SocketConnectionStatus { disconnected, connecting, connected, reconnected }

typedef SocketEventHandler = void Function(dynamic payload);

final socketServiceProvider = Provider<SocketService>((ref) {
  final env = ref.watch(envConfigProvider);
  final service = SocketService(env: env);
  ref.onDispose(service.dispose);
  return service;
});

class SocketService {
  SocketService({required this._env});

  final EnvConfig _env;
  io.Socket? _socket;
  String? _accessToken;
  bool _isDisposed = false;
  bool _hasEverConnected = false;
  bool _needsReconnectSync = false;

  SocketConnectionStatus _connectionStatus =
      SocketConnectionStatus.disconnected;

  final StreamController<SocketConnectionStatus> _connectionController =
      StreamController<SocketConnectionStatus>.broadcast();

  final Map<String, Set<SocketEventHandler>> _eventListeners = {};
  final Set<String> _attachedBridgeEvents = {};

  bool get isConnected => _socket?.connected ?? false;
  String? get currentAccessToken => _accessToken;
  SocketConnectionStatus get connectionStatus => _connectionStatus;

  Stream<SocketConnectionStatus> get connectionStatusStream =>
      _connectionController.stream;

  @visibleForTesting
  int get attachedEventCount => _attachedBridgeEvents.length;

  @visibleForTesting
  int listenerCountForEvent(String event) =>
      _eventListeners[event]?.length ?? 0;

  void connect({String? accessToken}) {
    if (_isDisposed) {
      return;
    }

    if (accessToken != null && accessToken.isNotEmpty) {
      _accessToken = accessToken;
    }

    if (_accessToken == null || _accessToken!.isEmpty) {
      return;
    }

    if (_socket != null && _socket!.connected) {
      return;
    }

    // Ensure there is never more than one active underlying Socket.IO client.
    if (_socket != null) {
      _socket!.dispose();
      _socket = null;
      _attachedBridgeEvents.clear();
    }

    _setConnectionStatus(SocketConnectionStatus.connecting);

    final builder = io.OptionBuilder()
        .setTransports(['websocket'])
        .disableAutoConnect()
        .enableReconnection()
        .setAuth({'token': _accessToken});

    final socket = io.io(_env.socketUrl, builder.build());

    socket.onConnect((_) {
      if (kDebugMode) {
        debugPrint('[Socket.IO] Connected to ${_env.socketUrl}');
      }
      final isReconnect = _hasEverConnected && _needsReconnectSync;
      _hasEverConnected = true;
      _needsReconnectSync = false;
      _setConnectionStatus(
        isReconnect
            ? SocketConnectionStatus.reconnected
            : SocketConnectionStatus.connected,
      );
    });

    socket.onReconnect((_) {
      if (kDebugMode) {
        debugPrint('[Socket.IO] Reconnected to ${_env.socketUrl}');
      }
      if (_hasEverConnected && _needsReconnectSync) {
        _needsReconnectSync = false;
        _setConnectionStatus(SocketConnectionStatus.reconnected);
      }
    });

    socket.onDisconnect((reason) {
      if (kDebugMode) {
        debugPrint('[Socket.IO] Disconnected: $reason');
      }
      if (_accessToken != null && _accessToken!.isNotEmpty) {
        _needsReconnectSync = true;
      }
      _setConnectionStatus(SocketConnectionStatus.disconnected);
    });

    socket.onConnectError((error) {
      if (kDebugMode) {
        debugPrint('[Socket.IO] Connection error: $error');
      }
      if (_hasEverConnected &&
          _accessToken != null &&
          _accessToken!.isNotEmpty) {
        _needsReconnectSync = true;
      }
      _setConnectionStatus(SocketConnectionStatus.disconnected);
    });

    _socket = socket;
    _attachRegisteredBridges(socket);
    socket.connect();
  }

  /// Reconnects when returning to the foreground if an authenticated session token
  /// is still present and the socket became disconnected.
  void ensureConnected() {
    if (_isDisposed) {
      return;
    }
    if (_accessToken == null || _accessToken!.isEmpty) {
      return;
    }
    if (!isConnected) {
      if (_hasEverConnected) {
        _needsReconnectSync = true;
      }
      connect(accessToken: _accessToken);
    }
  }

  /// Updates the handshake token when access tokens rotate and reconnects
  /// if a socket instance is currently active, preserving active listeners.
  void updateAccessToken(String accessToken) {
    if (_isDisposed || accessToken.isEmpty) {
      return;
    }
    _accessToken = accessToken;
    if (_socket != null) {
      _socket!.dispose();
      _socket = null;
      _attachedBridgeEvents.clear();
      connect(accessToken: accessToken);
    }
  }

  /// Registers a single deduplicated bridge listener on the Socket.IO client
  /// for [event] and returns a disposer function for cleanup.
  VoidCallback subscribe(String event, SocketEventHandler handler) {
    final handlers = _eventListeners.putIfAbsent(
      event,
      () => <SocketEventHandler>{},
    );
    handlers.add(handler);

    final socket = _socket;
    if (socket != null) {
      _attachBridgeForEvent(socket, event);
    }

    return () {
      final current = _eventListeners[event];
      if (current == null) {
        return;
      }
      current.remove(handler);
      if (current.isEmpty) {
        _eventListeners.remove(event);
        _attachedBridgeEvents.remove(event);
        _socket?.off(event);
      }
    };
  }

  void _attachRegisteredBridges(io.Socket socket) {
    for (final event in _eventListeners.keys) {
      _attachBridgeForEvent(socket, event);
    }
  }

  void _attachBridgeForEvent(io.Socket socket, String event) {
    if (!_attachedBridgeEvents.add(event)) {
      return;
    }
    socket.on(event, (data) => _dispatchEvent(event, data));
  }

  void _dispatchEvent(String event, dynamic data) {
    final listeners = _eventListeners[event];
    if (listeners == null || listeners.isEmpty) {
      return;
    }
    final snapshot = List<SocketEventHandler>.of(listeners);
    for (final handler in snapshot) {
      try {
        handler(data);
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[Socket.IO] Error handling event "$event": $e');
        }
      }
    }
  }

  void _setConnectionStatus(SocketConnectionStatus status) {
    _connectionStatus = status;
    if (!_isDisposed && !_connectionController.isClosed) {
      _connectionController.add(status);
    }
  }

  @visibleForTesting
  void debugEmitEvent(String event, dynamic payload) {
    _dispatchEvent(event, payload);
  }

  @visibleForTesting
  void debugEmitConnectionStatus(SocketConnectionStatus status) {
    _setConnectionStatus(status);
  }

  void disconnect() {
    _accessToken = null;
    _hasEverConnected = false;
    _needsReconnectSync = false;
    _attachedBridgeEvents.clear();
    _socket?.dispose();
    _socket = null;
    _setConnectionStatus(SocketConnectionStatus.disconnected);
  }

  void dispose() {
    if (_isDisposed) {
      return;
    }
    _isDisposed = true;
    _accessToken = null;
    _hasEverConnected = false;
    _needsReconnectSync = false;
    _attachedBridgeEvents.clear();
    _eventListeners.clear();
    _socket?.dispose();
    _socket = null;
    _connectionController.close();
  }
}
