import 'user.dart';

/// Individual item within a request
class RequestItem {
  final String id;
  final String name;
  final int quantity;
  final String status; // 'pending', 'available', 'not_available'
  final String notes;
  final DateTime lastUpdated;
  final User? updatedBy;

  RequestItem({
    required this.id,
    required this.name,
    required this.quantity,
    required this.status,
    this.notes = '',
    required this.lastUpdated,
    this.updatedBy,
  });

  /// Create RequestItem from JSON
  factory RequestItem.fromJson(Map<String, dynamic> json) {
    User? updatedByUser;
    final updatedByData = json['updatedBy'];
    if (updatedByData is Map<String, dynamic>) {
      updatedByUser = User.fromJson(updatedByData);
    } else if (updatedByData is String) {
      updatedByUser = User(id: updatedByData, username: "loading", role: "", displayName: "Loading...");
    }

    return RequestItem(
      id: json['_id'] ?? json['id'] ?? '',
      name: json['name'] ?? '',
      quantity: json['quantity'] ?? 1,
      status: json['status'] ?? 'pending',
      notes: json['notes'] ?? '',
      lastUpdated: json['lastUpdated'] != null
          ? DateTime.parse(json['lastUpdated'])
          : DateTime.now(),
      updatedBy: updatedByUser,
    );
  }

  /// Convert RequestItem to JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'quantity': quantity,
      'status': status,
      'notes': notes,
      'lastUpdated': lastUpdated.toIso8601String(),
      'updatedBy': updatedBy?.toJson(),
    };
  }

  /// Check if item is pending
  bool get isPending => status == 'pending';

  /// Check if item is available
  bool get isAvailable => status == 'available';

  /// Check if item is not available
  bool get isNotAvailable => status == 'not_available';

  /// Get status display text
  String get statusDisplayText {
    switch (status) {
      case 'pending':
        return 'Pending';
      case 'available':
        return 'Available';
      case 'not_available':
        return 'Not Available';
      default:
        return 'Unknown';
    }
  }

  /// Get status color
  String get statusColor {
    switch (status) {
      case 'pending':
        return 'orange';
      case 'available':
        return 'green';
      case 'not_available':
        return 'red';
      default:
        return 'gray';
    }
  }

  /// Create copy with updated fields
  RequestItem copyWith({
    String? id,
    String? name,
    int? quantity,
    String? status,
    String? notes,
    DateTime? lastUpdated,
    User? updatedBy,
  }) {
    return RequestItem(
      id: id ?? this.id,
      name: name ?? this.name,
      quantity: quantity ?? this.quantity,
      status: status ?? this.status,
      notes: notes ?? this.notes,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      updatedBy: updatedBy ?? this.updatedBy,
    );
  }

  @override
  String toString() {
    return 'RequestItem(id: $id, name: $name, status: $status)';
  }
}

/// Status history entry for tracking request changes
class StatusHistory {
  final String status;
  final DateTime changedAt;
  final User? changedBy;
  final String reason;

  StatusHistory({
    required this.status,
    required this.changedAt,
    this.changedBy,
    this.reason = '',
  });

  factory StatusHistory.fromJson(Map<String, dynamic> json) {
    User? changedByUser;
    final changedByData = json['changedBy'];
    if (changedByData is Map<String, dynamic>) {
      changedByUser = User.fromJson(changedByData);
    } else if (changedByData is String) {
      changedByUser = User(id: changedByData, username: "loading", role: "", displayName: "Loading...");
    }

    return StatusHistory(
      status: json['status'] ?? '',
      changedAt: DateTime.parse(json['changedAt']),
      changedBy: changedByUser,
      reason: json['reason'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'status': status,
      'changedAt': changedAt.toIso8601String(),
      'changedBy': changedBy?.toJson(),
      'reason': reason,
    };
  }
}

/// Main request model
class Request {
  final String id;
  final User user; // Request creator
  final User? assignedTo; // Assigned receiver
  final String title;
  final String description;
  final String status; // 'pending', 'confirmed', 'partially_fulfilled', 'cancelled'
  final String priority; // 'low', 'medium', 'high', 'urgent'
  final List<RequestItem> items;
  final List<StatusHistory> statusHistory;
  final DateTime? dueDate;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? completedAt;

  Request({
    required this.id,
    required this.user,
    this.assignedTo,
    required this.title,
    this.description = '',
    required this.status,
    this.priority = 'medium',
    required this.items,
    this.statusHistory = const [],
    this.dueDate,
    required this.createdAt,
    required this.updatedAt,
    this.completedAt,
  });

  /// Create Request from JSON response
  factory Request.fromJson(Map<String, dynamic> json) {
    User? assignedToUser;
    final assignedToData = json['assignedTo'];
    if (assignedToData is Map<String, dynamic>) {
      assignedToUser = User.fromJson(assignedToData);
    } else if (assignedToData is String) {
      assignedToUser = User(id: assignedToData, username: "loading", role: "", displayName: "Loading...");
    }

    User user;
    final userData = json['userId'] ?? json['user'];
    if (userData is Map<String, dynamic>) {
      user = User.fromJson(userData);
    } else if (userData is String) {
      user = User(id: userData, username: "loading", role: "", displayName: "Loading...");
    } else {
      user = User(id: 'unknown', username: 'Unknown', role: 'endUser', displayName: 'Unknown');
    }

    return Request(
      id: json['_id'] ?? json['id'] ?? '',
      user: user,
      assignedTo: assignedToUser,
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      status: json['status'] ?? 'pending',
      priority: json['priority'] ?? 'medium',
      items: (json['items'] as List<dynamic>?)
          ?.map((item) => RequestItem.fromJson(item as Map<String, dynamic>))
          .toList() ?? [],
      statusHistory: (json['statusHistory'] as List<dynamic>?)
          ?.map((history) => StatusHistory.fromJson(history as Map<String, dynamic>))
          .toList() ?? [],
      dueDate: json['dueDate'] != null 
          ? DateTime.parse(json['dueDate'])
          : null,
      createdAt: DateTime.parse(json['createdAt'] ?? DateTime.now().toIso8601String()),
      updatedAt: DateTime.parse(json['updatedAt'] ?? DateTime.now().toIso8601String()),
      completedAt: json['completedAt'] != null 
          ? DateTime.parse(json['completedAt'])
          : null,
    );
  }

  /// Convert Request to JSON for API calls
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': user.id,
      'assignedTo': assignedTo?.id,
      'title': title,
      'description': description,
      'status': status,
      'priority': priority,
      'items': items.map((item) => item.toJson()).toList(),
      'statusHistory': statusHistory.map((history) => history.toJson()).toList(),
      'dueDate': dueDate?.toIso8601String(),
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'completedAt': completedAt?.toIso8601String(),
    };
  }

  /// Check if request is pending
  bool get isPending => status == 'pending';

  /// Check if request is confirmed
  bool get isConfirmed => status == 'confirmed';

  /// Check if request is partially fulfilled
  bool get isPartiallyFulfilled => status == 'partially_fulfilled';

  /// Check if request is cancelled
  bool get isCancelled => status == 'cancelled';

  /// Get status display text
  String get statusDisplayText {
    switch (status) {
      case 'pending':
        return 'Pending';
      case 'confirmed':
        return 'Confirmed';
      case 'partially_fulfilled':
        return 'Partially Fulfilled';
      case 'cancelled':
        return 'Cancelled';
      default:
        return 'Unknown';
    }
  }

  /// Get priority display text
  String get priorityDisplayText {
    switch (priority) {
      case 'low':
        return 'Low';
      case 'medium':
        return 'Medium';
      case 'high':
        return 'High';
      case 'urgent':
        return 'Urgent';
      default:
        return 'Medium';
    }
  }

  /// Get counts for different item statuses
  int get pendingItemsCount => items.where((item) => item.isPending).length;
  int get availableItemsCount => items.where((item) => item.isAvailable).length;
  int get notAvailableItemsCount => items.where((item) => item.isNotAvailable).length;

  /// Get progress percentage (0.0 to 1.0)
  double get progressPercentage {
    if (items.isEmpty) return 0.0;
    final processedItems = items.where((item) => !item.isPending).length;
    return processedItems / items.length;
  }

  /// Check if request is assigned to a receiver
  bool get isAssigned => assignedTo != null;

  /// Check if request is completed (all items processed)
  bool get isCompleted => items.isNotEmpty && items.every((item) => !item.isPending);

  /// Create copy with updated fields
  Request copyWith({
    String? id,
    User? user,
    User? assignedTo,
    String? title,
    String? description,
    String? status,
    String? priority,
    List<RequestItem>? items,
    List<StatusHistory>? statusHistory,
    DateTime? dueDate,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? completedAt,
  }) {
    return Request(
      id: id ?? this.id,
      user: user ?? this.user,
      assignedTo: assignedTo ?? this.assignedTo,
      title: title ?? this.title,
      description: description ?? this.description,
      status: status ?? this.status,
      priority: priority ?? this.priority,
      items: items ?? this.items,
      statusHistory: statusHistory ?? this.statusHistory,
      dueDate: dueDate ?? this.dueDate,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      completedAt: completedAt ?? this.completedAt,
    );
  }

  @override
  String toString() {
    return 'Request(id: $id, title: $title, status: $status, items: ${items.length})';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Request && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
