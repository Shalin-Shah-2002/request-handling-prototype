import 'package:flutter/foundation.dart';
import 'dart:async';
import '../models/request.dart';
import '../models/user.dart';
import '../services/api_service.dart';
import '../services/websocket_service.dart';

/// Request provider managing all request-related state and operations
class RequestProvider with ChangeNotifier {
  // Requests lists
  List<Request> _userRequests = [];
  List<Request> _assignedRequests = [];
  Request? _currentRequest;

  // Getters
  List<Request> get userRequests => _userRequests;
  List<Request> get assignedRequests => _assignedRequests;
  Request? get currentRequest => _currentRequest;

  // Loading states
  bool _isLoading = false;
  bool _isCreatingRequest = false;
  bool _isUpdatingItem = false;
  bool _isRefreshing = false;

  bool get isLoading => _isLoading;
  bool get isCreatingRequest => _isCreatingRequest;
  bool get isUpdatingItem => _isUpdatingItem;
  bool get isRefreshing => _isRefreshing;

  // Error handling
  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  // User statistics
  Map<String, dynamic>? _userStats;
  Map<String, dynamic>? get userStats => _userStats;

  // Real-time updates
  StreamSubscription<Request>? _requestUpdatedSub;
  StreamSubscription<Request>? _itemUpdatedSub;
  StreamSubscription<Request>? _newRequestSub;

  // Polling timer for fallback updates
  Timer? _pollingTimer;
  static const Duration _pollingInterval = Duration(seconds: 30);

  /// Initialize the provider and set up real-time subscriptions
  void initialize(User user) {
    _setupRealTimeSubscriptions();
    _startPolling(user);
    print('✅ RequestProvider initialized for ${user.username}');
  }

  /// Set up WebSocket subscriptions for real-time updates
  void _setupRealTimeSubscriptions() {
    final wsService = WebSocketService.instance;

    // Listen for request updates
    _requestUpdatedSub = wsService.requestUpdatedStream.listen((request) {
      _handleRequestUpdate(request);
    });

    // Listen for item updates
    _itemUpdatedSub = wsService.itemUpdatedStream.listen((request) {
      _handleRequestUpdate(request);
    });

    // Listen for new requests (for receivers)
    _newRequestSub = wsService.newRequestStream.listen((request) {
      _handleNewRequest(request);
    });
  }

  /// Handle incoming request updates from WebSocket
  void _handleRequestUpdate(Request updatedRequest) {
    // Update in user requests list
    final userIndex = _userRequests.indexWhere((r) => r.id == updatedRequest.id);
    if (userIndex != -1) {
      _userRequests[userIndex] = updatedRequest;
    }

    // Update in assigned requests list
    final assignedIndex = _assignedRequests.indexWhere((r) => r.id == updatedRequest.id);
    if (assignedIndex != -1) {
      _assignedRequests[assignedIndex] = updatedRequest;
    }

    // Update current request if it matches
    if (_currentRequest?.id == updatedRequest.id) {
      _currentRequest = updatedRequest;
    }

    notifyListeners();
    print('🔔 Request updated via WebSocket: ${updatedRequest.id}');
  }

  /// Handle new request notification (for receivers)
  void _handleNewRequest(Request newRequest) {
    // Add to assigned requests if current user is the assigned receiver
    if (_assignedRequests.any((r) => r.id == newRequest.id) == false) {
      _assignedRequests.insert(0, newRequest);
      notifyListeners();
      print('🔔 New request received via WebSocket: ${newRequest.id}');
    }
  }

  /// Start periodic polling as fallback for real-time updates
  void _startPolling(User user) {
    _pollingTimer = Timer.periodic(_pollingInterval, (timer) {
      if (!WebSocketService.instance.isConnected) {
        _refreshRequests(user, silent: true);
      }
    });
  }

  /// Stop periodic polling
  void _stopPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  // ==================== REQUEST OPERATIONS ====================

  /// Create a new request
  Future<bool> createRequest({
    required String userId,
    required String title,
    String? description,
    required List<Map<String, dynamic>> items,
    String priority = 'medium',
    DateTime? dueDate,
  }) async {
    if (title.trim().isEmpty) {
      _setError('Request title cannot be empty');
      return false;
    }

    if (items.isEmpty) {
      _setError('Request must have at least one item');
      return false;
    }

    _setCreatingRequest(true);
    _clearError();

    try {
      final newRequest = await ApiService.createRequest(
        userId: userId,
        title: title.trim(),
        description: description?.trim(),
        items: items,
        priority: priority,
        dueDate: dueDate,
      );

      // Add to user requests list
      _userRequests.insert(0, newRequest);
      
      print('✅ Request created successfully: ${newRequest.id}');
      
      _setCreatingRequest(false);
      return true;
      
    } on ApiException catch (e) {
      _setError(e.message);
      _setCreatingRequest(false);
      return false;
    } catch (e) {
      _setError('Unexpected error creating request: $e');
      _setCreatingRequest(false);
      return false;
    }
  }

  /// Fetch user's own requests
  Future<void> fetchUserRequests(String userId, {bool silent = false}) async {
    if (!silent) _setLoading(true);
    _clearError();

    try {
      final requests = await ApiService.getRequests(
        role: 'endUser',
        userId: userId,
        limit: 50, // Fetch more requests
      );

      _userRequests = requests;
      
      if (!silent) {
        print('✅ Fetched ${requests.length} user requests');
      }
      
    } on ApiException catch (e) {
      _setError(e.message);
    } catch (e) {
      _setError('Error fetching requests: $e');
    } finally {
      if (!silent) _setLoading(false);
    }
  }

  /// Fetch requests assigned to receiver
  Future<void> fetchAssignedRequests(String receiverId, {bool silent = false}) async {
    if (!silent) _setLoading(true);
    _clearError();

    try {
      final requests = await ApiService.getRequests(
        role: 'receiver',
        userId: receiverId,
        limit: 50,
      );

      _assignedRequests = requests;
      
      if (!silent) {
        print('✅ Fetched ${requests.length} assigned requests');
      }
      
    } on ApiException catch (e) {
      _setError(e.message);
    } catch (e) {
      _setError('Error fetching assigned requests: $e');
    } finally {
      if (!silent) _setLoading(false);
    }
  }

  /// Refresh all requests for a user
  Future<void> refreshRequests(User user, {bool silent = false}) async {
    await _refreshRequests(user, silent: silent);
  }

  Future<void> _refreshRequests(User user, {bool silent = false}) async {
    if (!silent) _setRefreshing(true);

    try {
      if (user.isEndUser) {
        await fetchUserRequests(user.id, silent: true);
      } else if (user.isReceiver) {
        await fetchAssignedRequests(user.id, silent: true);
      }

      // Also refresh user stats
      await _fetchUserStats(user.id, user.role, silent: true);
      
    } catch (e) {
      if (!silent) _setError('Error refreshing requests: $e');
    } finally {
      if (!silent) _setRefreshing(false);
    }
  }

  /// Fetch a specific request by ID
  Future<void> fetchRequestById(String requestId) async {
    _setLoading(true);
    _clearError();

    try {
      final request = await ApiService.getRequestById(requestId);
      _currentRequest = request;
      
      print('✅ Fetched request: ${request.id}');
      
    } on ApiException catch (e) {
      _setError(e.message);
    } catch (e) {
      _setError('Error fetching request: $e');
    } finally {
      _setLoading(false);
    }
  }

  /// Update item status (for receivers)
  Future<bool> updateItemStatus({
    required String requestId,
    required String itemId,
    required String status,
    required String updatedBy,
    String? notes,
  }) async {
    _setUpdatingItem(true);
    _clearError();

    try {
      final updatedRequest = await ApiService.updateItemStatus(
        requestId: requestId,
        itemId: itemId,
        status: status,
        updatedBy: updatedBy,
        notes: notes,
      );

      // Update the request in our lists
      _handleRequestUpdate(updatedRequest);
      
      print('✅ Item status updated: $status');
      
      _setUpdatingItem(false);
      return true;
      
    } on ApiException catch (e) {
      _setError(e.message);
      _setUpdatingItem(false);
      return false;
    } catch (e) {
      _setError('Error updating item status: $e');
      _setUpdatingItem(false);
      return false;
    }
  }

  /// Update overall request status
  Future<bool> updateRequestStatus({
    required String requestId,
    required String status,
    required String updatedBy,
    String? reason,
  }) async {
    _setLoading(true);
    _clearError();

    try {
      final updatedRequest = await ApiService.updateRequestStatus(
        requestId: requestId,
        status: status,
        updatedBy: updatedBy,
        reason: reason,
      );

      _handleRequestUpdate(updatedRequest);
      
      print('✅ Request status updated: $status');
      
      _setLoading(false);
      return true;
      
    } on ApiException catch (e) {
      _setError(e.message);
      _setLoading(false);
      return false;
    } catch (e) {
      _setError('Error updating request status: $e');
      _setLoading(false);
      return false;
    }
  }

  /// Reassign unavailable items
  Future<bool> reassignUnavailableItems({
    required String requestId,
    required String updatedBy,
  }) async {
    _setLoading(true);
    _clearError();

    try {
      final newRequests = await ApiService.reassignUnavailableItems(
        requestId: requestId,
        updatedBy: updatedBy,
      );

      // Add new requests to assigned list
      for (final request in newRequests) {
        _assignedRequests.insert(0, request);
      }
      
      print('✅ Reassigned ${newRequests.length} unavailable items');
      
      _setLoading(false);
      return true;
      
    } on ApiException catch (e) {
      _setError(e.message);
      _setLoading(false);
      return false;
    } catch (e) {
      _setError('Error reassigning items: $e');
      _setLoading(false);
      return false;
    }
  }

  /// Fetch user statistics
  Future<void> fetchUserStats(String userId, String role) async {
    await _fetchUserStats(userId, role, silent: false);
  }

  Future<void> _fetchUserStats(String userId, String role, {bool silent = false}) async {
    try {
      final stats = await ApiService.getUserStats(userId: userId, role: role);
      _userStats = stats;
      
      if (!silent) {
        print('✅ Fetched user statistics');
        notifyListeners();
      }
      
    } catch (e) {
      if (!silent) {
        print('⚠️ Error fetching stats: $e');
      }
    }
  }

  // ==================== UTILITY METHODS ====================

  /// Get requests by status
  List<Request> getRequestsByStatus(String status, {bool isReceiver = false}) {
    final requests = isReceiver ? _assignedRequests : _userRequests;
    return requests.where((request) => request.status == status).toList();
  }

  /// Get pending requests count
  int getPendingRequestsCount({bool isReceiver = false}) {
    return getRequestsByStatus('pending', isReceiver: isReceiver).length;
  }

  /// Get confirmed requests count
  int getConfirmedRequestsCount({bool isReceiver = false}) {
    return getRequestsByStatus('confirmed', isReceiver: isReceiver).length;
  }

  /// Get partially fulfilled requests count
  int getPartiallyFulfilledRequestsCount({bool isReceiver = false}) {
    return getRequestsByStatus('partially_fulfilled', isReceiver: isReceiver).length;
  }

  /// Find request by ID in current lists
  Request? findRequestById(String requestId) {
    // Check user requests first
    try {
      return _userRequests.firstWhere((r) => r.id == requestId);
    } catch (e) {
      // Not found in user requests, check assigned requests
      try {
        return _assignedRequests.firstWhere((r) => r.id == requestId);
      } catch (e) {
        return null;
      }
    }
  }

  /// Clear current request
  void clearCurrentRequest() {
    _currentRequest = null;
    notifyListeners();
  }

  /// Clear all requests (for logout)
  void clearAllRequests() {
    _userRequests.clear();
    _assignedRequests.clear();
    _currentRequest = null;
    _userStats = null;
    _clearError();
    notifyListeners();
  }

  // ==================== STATE MANAGEMENT ====================

  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  void _setCreatingRequest(bool creating) {
    _isCreatingRequest = creating;
    notifyListeners();
  }

  void _setUpdatingItem(bool updating) {
    _isUpdatingItem = updating;
    notifyListeners();
  }

  void _setRefreshing(bool refreshing) {
    _isRefreshing = refreshing;
    notifyListeners();
  }

  void _setError(String message) {
    _errorMessage = message;
    notifyListeners();
  }

  void _clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  void clearError() {
    _clearError();
  }

  // ==================== PROVIDER LIFECYCLE ====================

  @override
  void dispose() {
    // Cancel subscriptions
    _requestUpdatedSub?.cancel();
    _itemUpdatedSub?.cancel();
    _newRequestSub?.cancel();
    
    // Stop polling
    _stopPolling();
    
    super.dispose();
  }

  /// Get provider summary for debugging
  Map<String, dynamic> getProviderSummary() {
    return {
      'userRequestsCount': _userRequests.length,
      'assignedRequestsCount': _assignedRequests.length,
      'hasCurrentRequest': _currentRequest != null,
      'isLoading': _isLoading,
      'isCreatingRequest': _isCreatingRequest,
      'isUpdatingItem': _isUpdatingItem,
      'isRefreshing': _isRefreshing,
      'hasError': _errorMessage != null,
      'errorMessage': _errorMessage,
      'hasStats': _userStats != null,
      'pollingActive': _pollingTimer?.isActive ?? false,
    };
  }
}
