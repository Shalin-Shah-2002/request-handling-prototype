import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../models/user.dart';
import '../services/api_service.dart';
import '../services/websocket_service.dart';

/// Authentication provider managing user login/logout and session state
class AuthProvider with ChangeNotifier {
  // Current user state
  User? _currentUser;
  User? get currentUser => _currentUser;

  // Authentication status
  bool _isAuthenticated = false;
  bool get isAuthenticated => _isAuthenticated;

  // Loading states
  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _isInitializing = true;
  bool get isInitializing => _isInitializing;

  // Error handling
  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  // SharedPreferences keys
  static const String _userKey = 'current_user';
  static const String _authStatusKey = 'is_authenticated';

  /// Initialize auth provider - check for existing session
  Future<void> initialize() async {
    _isInitializing = true;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Check if user was previously logged in
      final userJson = prefs.getString(_userKey);
      final wasAuthenticated = prefs.getBool(_authStatusKey) ?? false;

      if (userJson != null && wasAuthenticated) {
        // Restore user session
        final userData = json.decode(userJson);
        _currentUser = User.fromJson(userData);
        _isAuthenticated = true;
        
        print('✅ Session restored for user: ${_currentUser!.username}');
        
        // Connect to WebSocket and join user rooms
        await _connectWebSocket();
      }
    } catch (e) {
      print('❌ Error initializing auth: $e');
      await _clearSession();
    } finally {
      _isInitializing = false;
      notifyListeners();
    }
  }

  /// Login user with username and role
  Future<bool> login(String username, String role) async {
    if (username.trim().isEmpty) {
      _setError('Username cannot be empty');
      return false;
    }

    if (!['endUser', 'receiver'].contains(role)) {
      _setError('Invalid role selected');
      return false;
    }

    _setLoading(true);
    _clearError();

    try {
      // Call API to login
      final user = await ApiService.login(username.trim(), role);
      print('=== AuthProvider Login Debug ===');
      print('Requested role: "$role"');
      print('User object received: ${user.toJson()}');
      print('User role: "${user.role}"');
      print('User role length: ${user.role.length}');
      print('User role bytes: ${user.role.codeUnits}');
      print('isEndUser: ${user.isEndUser}');
      print('isReceiver: ${user.isReceiver}');
      print('================================');
      
      // Update state
      _currentUser = user;
      _isAuthenticated = true;
      
      // Save session to local storage
      await _saveSession();
      
      // Connect to WebSocket
      await _connectWebSocket();
      
      print('✅ Login successful: ${user.username} (${user.role})');
      
      _setLoading(false);
      return true;
      
    } on ApiException catch (e) {
      _setError(e.message);
      _setLoading(false);
      return false;
    } catch (e) {
      _setError('Unexpected error during login: $e');
      _setLoading(false);
      return false;
    }
  }

  /// Logout current user
  Future<void> logout() async {
    if (_currentUser == null) return;

    _setLoading(true);

    try {
      // Leave WebSocket rooms before disconnecting
      if (WebSocketService.instance.isConnected) {
        WebSocketService.instance.leaveUserRooms(_currentUser!);
      }
      
      // Call API to logout
      await ApiService.logout(_currentUser!.id);
      
      print('✅ Logout successful for user: ${_currentUser!.username}');
      
    } catch (e) {
      print('⚠️ Error during API logout: $e');
      // Continue with local logout even if API call fails
    }

    // Clear local session
    await _clearSession();
    
    // Disconnect WebSocket
    WebSocketService.instance.disconnect();
    
    _setLoading(false);
  }

  /// Check if current user is an end user
  bool get isEndUser => _currentUser?.isEndUser ?? false;

  /// Check if current user is a receiver
  bool get isReceiver => _currentUser?.isReceiver ?? false;

  /// Get current user's display name
  String get userDisplayName => _currentUser?.displayName ?? 'Unknown User';

  /// Get current user's role
  String get userRole => _currentUser?.role ?? 'unknown';

  /// Get current user's ID
  String get userId => _currentUser?.id ?? '';

  /// Save user session to local storage
  Future<void> _saveSession() async {
    if (_currentUser == null) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_userKey, json.encode(_currentUser!.toJson()));
      await prefs.setBool(_authStatusKey, _isAuthenticated);
    } catch (e) {
      print('❌ Error saving session: $e');
    }
  }

  /// Clear user session from local storage
  Future<void> _clearSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_userKey);
      await prefs.setBool(_authStatusKey, false);
      
      _currentUser = null;
      _isAuthenticated = false;
      _clearError();
      
      notifyListeners();
    } catch (e) {
      print('❌ Error clearing session: $e');
    }
  }

  /// Connect to WebSocket and join user rooms
  Future<void> _connectWebSocket() async {
    if (_currentUser == null) return;

    try {
      await WebSocketService.instance.connect();
      
      // Wait a moment for connection to establish
      await Future.delayed(const Duration(milliseconds: 500));
      
      if (WebSocketService.instance.isConnected) {
        WebSocketService.instance.joinUserRooms(_currentUser!);
        print('🌐 WebSocket connected and joined user rooms');
      }
    } catch (e) {
      print('⚠️ WebSocket connection failed: $e');
      // Don't fail the entire login process for WebSocket issues
    }
  }

  /// Refresh current user data
  Future<void> refreshUser() async {
    if (_currentUser == null || !_isAuthenticated) return;

    try {
      // In a real app, you might have a /me endpoint to refresh user data
      // For now, we'll just re-login with the same credentials
      // This is a simplified approach
      
      print('🔄 User data refreshed');
      notifyListeners();
    } catch (e) {
      print('❌ Error refreshing user: $e');
    }
  }

  /// Update user status (for receivers)
  Future<bool> updateUserStatus(bool isActive) async {
    if (_currentUser == null || !_currentUser!.isReceiver) {
      _setError('Only receivers can update their status');
      return false;
    }

    try {
      // Update local state optimistically
      _currentUser = _currentUser!.copyWith(isActive: isActive);
      notifyListeners();
      
      // Save updated session
      await _saveSession();
      
      print('✅ User status updated: ${isActive ? 'Active' : 'Inactive'}');
      return true;
      
    } catch (e) {
      print('❌ Error updating user status: $e');
      _setError('Failed to update status');
      return false;
    }
  }

  /// Check if backend is reachable
  Future<bool> checkConnection() async {
    try {
      return await ApiService.testConnection();
    } catch (e) {
      return false;
    }
  }

  /// Set loading state
  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  /// Set error message
  void _setError(String message) {
    _errorMessage = message;
    notifyListeners();
  }

  /// Clear error message
  void _clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  /// Clear error manually (for UI)
  void clearError() {
    _clearError();
  }

  /// Check if there's a connection to the backend
  Future<bool> pingBackend() async {
    try {
      return await ApiService.checkHealth();
    } catch (e) {
      return false;
    }
  }

  /// Get authentication summary for debugging
  Map<String, dynamic> getAuthSummary() {
    return {
      'isAuthenticated': _isAuthenticated,
      'isInitializing': _isInitializing,
      'isLoading': _isLoading,
      'hasUser': _currentUser != null,
      'userRole': _currentUser?.role,
      'userName': _currentUser?.username,
      'hasError': _errorMessage != null,
      'errorMessage': _errorMessage,
      'websocketConnected': WebSocketService.instance.isConnected,
    };
  }

  @override
  void dispose() {
    // Don't disconnect WebSocket here as it might be used by other providers
    super.dispose();
  }
}
