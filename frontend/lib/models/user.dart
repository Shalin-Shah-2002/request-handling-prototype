/// User model representing app users (EndUser or Receiver)
class User {
  final String id;
  final String username;
  final String role; // 'endUser' or 'receiver'
  final String displayName;
  final bool isActive;
  final DateTime? lastLogin;
  final DateTime? createdAt;

  User({
    required this.id,
    required this.username,
    required this.role,
    required this.displayName,
    this.isActive = true,
    this.lastLogin,
    this.createdAt,
  });

  /// Create User from JSON response
  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] ?? json['_id'] ?? '',
      username: json['username'] ?? '',
      role: json['role'] ?? 'endUser',
      displayName: json['displayName'] ?? '',
      isActive: json['isActive'] ?? true,
      lastLogin: json['lastLogin'] != null 
          ? DateTime.parse(json['lastLogin'])
          : null,
      createdAt: json['createdAt'] != null 
          ? DateTime.parse(json['createdAt'])
          : null,
    );
  }

  /// Convert User to JSON for API requests
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'username': username,
      'role': role,
      'displayName': displayName,
      'isActive': isActive,
      'lastLogin': lastLogin?.toIso8601String(),
      'createdAt': createdAt?.toIso8601String(),
    };
  }

  /// Check if user is an end user
  bool get isEndUser => role == 'endUser';

  /// Check if user is a receiver
  bool get isReceiver => role == 'receiver';

  /// Create a copy of user with updated fields
  User copyWith({
    String? id,
    String? username,
    String? role,
    String? displayName,
    bool? isActive,
    DateTime? lastLogin,
    DateTime? createdAt,
  }) {
    return User(
      id: id ?? this.id,
      username: username ?? this.username,
      role: role ?? this.role,
      displayName: displayName ?? this.displayName,
      isActive: isActive ?? this.isActive,
      lastLogin: lastLogin ?? this.lastLogin,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  String toString() {
    return 'User(id: $id, username: $username, role: $role, displayName: $displayName)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is User && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
