import 'dart:async';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import '../models/request.dart';
import '../models/user.dart';

/// WebSocket service for real-time updates
class WebSocketService {
  static WebSocketService? _instance;
  static WebSocketService get instance {
    _instance ??= WebSocketService._internal();
    return _instance!;
  }

  WebSocketService._internal();

  // Socket.IO client instance
  IO.Socket? _socket;
  
  // Connection status
  bool _isConnected = false;
  bool get isConnected => _isConnected;

  // Stream controllers for different events
  final StreamController<Request> _requestCreatedController = StreamController<Request>.broadcast();
  final StreamController<Request> _requestUpdatedController = StreamController<Request>.broadcast();
  final StreamController<Request> _itemUpdatedController = StreamController<Request>.broadcast();
  final StreamController<Request> _newRequestController = StreamController<Request>.broadcast();
  final StreamController<bool> _connectionController = StreamController<bool>.broadcast();

  // Public streams
  Stream<Request> get requestCreatedStream => _requestCreatedController.stream;
  Stream<Request> get requestUpdatedStream => _requestUpdatedController.stream;
  Stream<Request> get itemUpdatedStream => _itemUpdatedController.stream;
  Stream<Request> get newRequestStream => _newRequestController.stream;
  Stream<bool> get connectionStream => _connectionController.stream;

  // Backend URL - Update this to match your backend
  static const String _serverUrl = 'http://10.0.2.2:3000';

  /// Connect to WebSocket server
  Future<void> connect() async {
    if (_socket != null && _isConnected) {
      print('🔌 WebSocket already connected');
      return;
    }

    try {
      print('🔌 Connecting to WebSocket server...');
      
      _socket = IO.io(_serverUrl, 
        IO.OptionBuilder()
            .setTransports(['websocket'])
            .disableAutoConnect()
            .setTimeout(5000)
            .setReconnectionAttempts(3)
            .setReconnectionDelay(1000)
            .build()
      );

      _setupEventListeners();
      _socket!.connect();
      
    } catch (e) {
      print('❌ WebSocket connection error: $e');
      _isConnected = false;
      _connectionController.add(false);
    }
  }

  /// Setup event listeners for socket events
  void _setupEventListeners() {
    if (_socket == null) return;

    // Connection events
    _socket!.onConnect((_) {
      print('✅ WebSocket connected successfully');
      _isConnected = true;
      _connectionController.add(true);
    });

    _socket!.onDisconnect((_) {
      print('🔌 WebSocket disconnected');
      _isConnected = false;
      _connectionController.add(false);
    });

    _socket!.onConnectError((error) {
      print('❌ WebSocket connection error: $error');
      _isConnected = false;
      _connectionController.add(false);
    });

    _socket!.onError((error) {
      print('❌ WebSocket error: $error');
    });

    // Request-related events
    _socket!.on('request_created', (data) {
      print('🔔 Request created event received: $data');
      try {
        final request = Request.fromJson(data);
        _requestCreatedController.add(request);
      } catch (e) {
        print('Error parsing request_created data: $e');
      }
    });

    _socket!.on('request_updated', (data) {
      print('🔔 Request updated event received: $data');
      try {
        final request = Request.fromJson(data);
        _requestUpdatedController.add(request);
      } catch (e) {
        print('Error parsing request_updated data: $e');
      }
    });

    _socket!.on('item_updated', (data) {
      print('🔔 Item updated event received: $data');
      try {
        final request = Request.fromJson(data);
        _itemUpdatedController.add(request);
      } catch (e) {
        print('Error parsing item_updated data: $e');
      }
    });

    _socket!.on('new_request', (data) {
      print('🔔 New request event received: $data');
      try {
        final request = Request.fromJson(data);
        _newRequestController.add(request);
      } catch (e) {
        print('Error parsing new_request data: $e');
      }
    });

    // Reconnection events
    _socket!.onReconnect((_) {
      print('🔄 WebSocket reconnected');
      _isConnected = true;
      _connectionController.add(true);
    });

    _socket!.onReconnectError((error) {
      print('❌ WebSocket reconnection error: $error');
    });

    _socket!.onReconnectAttempt((attempt) {
      print('🔄 WebSocket reconnection attempt: $attempt');
    });
  }

  /// Join user-specific rooms for targeted updates
  void joinUserRooms(User user) {
    if (_socket == null || !_isConnected) {
      print('⚠️ Cannot join rooms: WebSocket not connected');
      return;
    }

    print('👤 Joining rooms for user: ${user.username} (${user.role})');
    
    _socket!.emit('join', {
      'userId': user.id,
      'role': user.role,
    });
  }

  /// Leave user-specific rooms
  void leaveUserRooms(User user) {
    if (_socket == null || !_isConnected) {
      print('⚠️ Cannot leave rooms: WebSocket not connected');
      return;
    }

    print('👋 Leaving rooms for user: ${user.username} (${user.role})');
    
    _socket!.emit('leave', {
      'userId': user.id,
      'role': user.role,
    });
  }

  /// Disconnect from WebSocket server
  void disconnect() {
    if (_socket != null) {
      print('🔌 Disconnecting WebSocket...');
      _socket!.disconnect();
      _socket!.dispose();
      _socket = null;
      _isConnected = false;
      _connectionController.add(false);
    }
  }

  /// Reconnect to WebSocket server
  Future<void> reconnect() async {
    disconnect();
    await Future.delayed(const Duration(seconds: 1));
    await connect();
  }

  /// Send a custom event (for future use)
  void emit(String event, dynamic data) {
    if (_socket != null && _isConnected) {
      _socket!.emit(event, data);
    } else {
      print('⚠️ Cannot emit event: WebSocket not connected');
    }
  }

  /// Dispose of all resources
  void dispose() {
    disconnect();
    _requestCreatedController.close();
    _requestUpdatedController.close();
    _itemUpdatedController.close();
    _newRequestController.close();
    _connectionController.close();
    _instance = null;
  }

  /// Test WebSocket connection
  Future<bool> testConnection() async {
    try {
      if (_socket != null && _isConnected) {
        return true;
      }
      
      await connect();
      
      // Wait a bit for connection to establish
      await Future.delayed(const Duration(seconds: 2));
      
      return _isConnected;
    } catch (e) {
      print('❌ WebSocket test connection failed: $e');
      return false;
    }
  }

  /// Get connection status info
  Map<String, dynamic> getConnectionInfo() {
    return {
      'isConnected': _isConnected,
      'hasSocket': _socket != null,
      'socketConnected': _socket?.connected ?? false,
      'serverUrl': _serverUrl,
    };
  }
}

/// Mixin for widgets that need real-time updates
mixin RealTimeUpdatesMixin {
  late StreamSubscription<Request>? _requestCreatedSub;
  late StreamSubscription<Request>? _requestUpdatedSub;
  late StreamSubscription<Request>? _itemUpdatedSub;
  late StreamSubscription<Request>? _newRequestSub;
  late StreamSubscription<bool>? _connectionSub;

  /// Initialize real-time subscriptions
  void initRealTimeUpdates({
    Function(Request)? onRequestCreated,
    Function(Request)? onRequestUpdated,
    Function(Request)? onItemUpdated,
    Function(Request)? onNewRequest,
    Function(bool)? onConnectionChanged,
  }) {
    final wsService = WebSocketService.instance;

    // Subscribe to request created events
    if (onRequestCreated != null) {
      _requestCreatedSub = wsService.requestCreatedStream.listen(onRequestCreated);
    }

    // Subscribe to request updated events
    if (onRequestUpdated != null) {
      _requestUpdatedSub = wsService.requestUpdatedStream.listen(onRequestUpdated);
    }

    // Subscribe to item updated events
    if (onItemUpdated != null) {
      _itemUpdatedSub = wsService.itemUpdatedStream.listen(onItemUpdated);
    }

    // Subscribe to new request events (for receivers)
    if (onNewRequest != null) {
      _newRequestSub = wsService.newRequestStream.listen(onNewRequest);
    }

    // Subscribe to connection status changes
    if (onConnectionChanged != null) {
      _connectionSub = wsService.connectionStream.listen(onConnectionChanged);
    }
  }

  /// Dispose real-time subscriptions
  void disposeRealTimeUpdates() {
    _requestCreatedSub?.cancel();
    _requestUpdatedSub?.cancel();
    _itemUpdatedSub?.cancel();
    _newRequestSub?.cancel();
    _connectionSub?.cancel();
  }
}
