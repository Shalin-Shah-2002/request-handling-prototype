import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models/user.dart';
import '../models/request.dart';

/// API Service for communicating with the Node.js backend
class ApiService {
  // Base URL for the API - Update this to match your backend URL
  static const String baseUrl = 'http://10.0.2.2:3000/api';
  
  // HTTP client with timeout configuration
  static final http.Client _client = http.Client();
  
  // Request timeout duration
  static const Duration _timeout = Duration(seconds: 30);

  /// Headers for API requests
  static Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  /// Handle HTTP responses and errors
  static Map<String, dynamic> _handleResponse(http.Response response) {
    try {
      final dynamic data = json.decode(response.body);

      if (data is! Map<String, dynamic>) {
        throw ApiException(
          message: 'Invalid response format from server. Expected a JSON object.',
          statusCode: response.statusCode,
        );
      }
      
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return data;
      } else {
        throw ApiException(
          message: data['message'] ?? 'Unknown error occurred',
          statusCode: response.statusCode,
          errors: data['errors'] != null ? List<String>.from(data['errors']) : null,
        );
      }
    } on FormatException {
      throw ApiException(
        message: 'Failed to decode server response. Body: ${response.body}',
        statusCode: response.statusCode,
      );
    }
  }

  /// Generic GET request
  static Future<Map<String, dynamic>> _get(String endpoint, {Map<String, String>? queryParams}) async {
    try {
      Uri uri = Uri.parse('$baseUrl$endpoint');
      if (queryParams != null) {
        uri = uri.replace(queryParameters: queryParams);
      }
      
      final response = await _client.get(uri, headers: _headers).timeout(_timeout);
      return _handleResponse(response);
    } on SocketException {
      throw ApiException(message: 'No internet connection', statusCode: 0);
    } on HttpException {
      throw ApiException(message: 'HTTP error occurred', statusCode: 0);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(message: 'Unexpected error: $e', statusCode: 0);
    }
  }

  /// Generic POST request
  static Future<Map<String, dynamic>> _post(String endpoint, Map<String, dynamic> data) async {
    try {
      final response = await _client.post(
        Uri.parse('$baseUrl$endpoint'),
        headers: _headers,
        body: json.encode(data),
      ).timeout(_timeout);
      
      return _handleResponse(response);
    } on SocketException {
      throw ApiException(message: 'No internet connection', statusCode: 0);
    } on HttpException {
      throw ApiException(message: 'HTTP error occurred', statusCode: 0);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(message: 'Unexpected error: $e', statusCode: 0);
    }
  }

  /// Generic PATCH request
  static Future<Map<String, dynamic>> _patch(String endpoint, Map<String, dynamic> data) async {
    try {
      final response = await _client.patch(
        Uri.parse('$baseUrl$endpoint'),
        headers: _headers,
        body: json.encode(data),
      ).timeout(_timeout);
      
      return _handleResponse(response);
    } on SocketException {
      throw ApiException(message: 'No internet connection', statusCode: 0);
    } on HttpException {
      throw ApiException(message: 'HTTP error occurred', statusCode: 0);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(message: 'Unexpected error: $e', statusCode: 0);
    }
  }

  // ==================== AUTH ENDPOINTS ====================

  /// Login user with username and role
  static Future<User> login(String username, String role) async {
    final response = await _post('/auth/login', {
      'username': username,
      'role': role,
    });

    if (response['success'] == true) {
      return User.fromJson(response['user']);
    } else {
      throw ApiException(message: response['message'] ?? 'Login failed');
    }
  }

  /// Logout user
  static Future<void> logout(String userId) async {
    await _post('/auth/logout', {'userId': userId});
  }

  /// Get all active receivers
  static Future<List<User>> getActiveReceivers() async {
    final response = await _get('/auth/receivers');
    
    if (response['success'] == true) {
      return (response['receivers'] as List)
          .map((receiverJson) => User.fromJson(receiverJson))
          .toList();
    } else {
      throw ApiException(message: response['message'] ?? 'Failed to fetch receivers');
    }
  }

  /// Get all users (optional filter by role)
  static Future<List<User>> getUsers({String? role}) async {
    Map<String, String>? queryParams;
    if (role != null) {
      queryParams = {'role': role};
    }
    
    final response = await _get('/auth/users', queryParams: queryParams);
    
    if (response['success'] == true) {
      return (response['users'] as List)
          .map((userJson) => User.fromJson(userJson))
          .toList();
    } else {
      throw ApiException(message: response['message'] ?? 'Failed to fetch users');
    }
  }

  // ==================== REQUEST ENDPOINTS ====================

  /// Create a new request
  static Future<Request> createRequest({
    required String userId,
    required String title,
    String? description,
    required List<Map<String, dynamic>> items,
    String priority = 'medium',
    DateTime? dueDate,
  }) async {
    final requestData = {
      'userId': userId,
      'title': title,
      'description': description ?? '',
      'items': items,
      'priority': priority,
      'dueDate': dueDate?.toIso8601String(),
    };

    final response = await _post('/requests', requestData);

    if (response['success'] == true) {
      return Request.fromJson(response['request']);
    } else {
      throw ApiException(message: response['message'] ?? 'Failed to create request');
    }
  }

  /// Get requests for a user based on their role
  static Future<List<Request>> getRequests({
    required String role,
    required String userId,
    String? status,
    int page = 1,
    int limit = 10,
  }) async {
    final queryParams = {
      'role': role,
      'id': userId,
      'page': page.toString(),
      'limit': limit.toString(),
    };
    
    if (status != null) {
      queryParams['status'] = status;
    }

    final response = await _get('/requests', queryParams: queryParams);

    if (response['success'] == true) {
      return (response['requests'] as List)
          .map((requestJson) => Request.fromJson(requestJson))
          .toList();
    } else {
      throw ApiException(message: response['message'] ?? 'Failed to fetch requests');
    }
  }

  /// Get a specific request by ID
  static Future<Request> getRequestById(String requestId) async {
    final response = await _get('/requests/$requestId');

    if (response['success'] == true) {
      return Request.fromJson(response['request']);
    } else {
      throw ApiException(message: response['message'] ?? 'Failed to fetch request');
    }
  }

  /// Update item status in a request
  static Future<Request> updateItemStatus({
    required String requestId,
    required String itemId,
    required String status, // 'available' or 'not_available'
    required String updatedBy,
    String? notes,
  }) async {
    final updateData = {
      'status': status,
      'updatedBy': updatedBy,
      'notes': notes ?? '',
    };

    final response = await _patch('/requests/$requestId/items/$itemId', updateData);

    if (response['success'] == true) {
      return Request.fromJson(response['request']);
    } else {
      throw ApiException(message: response['message'] ?? 'Failed to update item status');
    }
  }

  /// Update overall request status
  static Future<Request> updateRequestStatus({
    required String requestId,
    required String status,
    required String updatedBy,
    String? reason,
  }) async {
    final updateData = {
      'action': 'updateStatus',
      'status': status,
      'updatedBy': updatedBy,
      'reason': reason ?? '',
    };

    final response = await _patch('/requests/$requestId', updateData);

    if (response['success'] == true) {
      return Request.fromJson(response['request']);
    } else {
      throw ApiException(message: response['message'] ?? 'Failed to update request status');
    }
  }

  /// Assign request to a receiver
  static Future<Request> assignRequest({
    required String requestId,
    required String receiverId,
  }) async {
    final assignData = {
      'action': 'assign',
      'receiverId': receiverId,
    };

    final response = await _patch('/requests/$requestId', assignData);

    if (response['success'] == true) {
      return Request.fromJson(response['request']);
    } else {
      throw ApiException(message: response['message'] ?? 'Failed to assign request');
    }
  }

  /// Reassign unavailable items to new requests
  static Future<List<Request>> reassignUnavailableItems({
    required String requestId,
    required String updatedBy,
  }) async {
    final reassignData = {
      'updatedBy': updatedBy,
    };

    final response = await _post('/requests/$requestId/reassign-unavailable', reassignData);

    if (response['success'] == true) {
      return (response['newRequests'] as List)
          .map((requestJson) => Request.fromJson(requestJson))
          .toList();
    } else {
      throw ApiException(message: response['message'] ?? 'Failed to reassign items');
    }
  }

  /// Get user statistics
  static Future<Map<String, dynamic>> getUserStats({
    required String userId,
    required String role,
  }) async {
    final queryParams = {'role': role};
    final response = await _get('/requests/stats/$userId', queryParams: queryParams);

    if (response['success'] == true) {
      return response['stats'];
    } else {
      throw ApiException(message: response['message'] ?? 'Failed to fetch statistics');
    }
  }

  // ==================== UTILITY METHODS ====================

  /// Check API health
  static Future<bool> checkHealth() async {
    try {
      final response = await _get('/health');
      return response['success'] == true;
    } catch (e) {
      return false;
    }
  }

  /// Test connection to backend
  static Future<bool> testConnection() async {
    try {
      final response = await _client.get(
        Uri.parse('$baseUrl/health'),
        headers: _headers,
      ).timeout(const Duration(seconds: 5));
      
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  /// Dispose of the HTTP client
  static void dispose() {
    _client.close();
  }
}

/// Custom exception for API errors
class ApiException implements Exception {
  final String message;
  final int statusCode;
  final List<String>? errors;

  ApiException({
    required this.message,
    this.statusCode = 0,
    this.errors,
  });

  @override
  String toString() {
    if (errors != null && errors!.isNotEmpty) {
      return 'ApiException: $message (${errors!.join(', ')})';
    }
    return 'ApiException: $message';
  }

  /// Check if error is due to network issues
  bool get isNetworkError => statusCode == 0;

  /// Check if error is client-side (4xx)
  bool get isClientError => statusCode >= 400 && statusCode < 500;

  /// Check if error is server-side (5xx)
  bool get isServerError => statusCode >= 500;
}
