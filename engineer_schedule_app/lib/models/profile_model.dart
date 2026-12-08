import 'user_permissions_model.dart';

class ProfileModel {
  final String id;
  final String email;
  final String fullName;
  final String role;
  final UserPermissions? permissions;
  final String? preferredTheme;
  final String? defaultOpeningTab;
  final DateTime? createdAt;

  const ProfileModel({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    this.permissions,
    this.preferredTheme,
    this.defaultOpeningTab,
    this.createdAt,
  });

  /// Whether this user has the legacy admin role.
  bool get isAdmin => role == 'admin';

  /// Effective tab & action permissions (falls back to role defaults if unset).
  UserPermissions get effectivePermissions =>
      permissions ?? UserPermissions.defaultForRole(role);

  bool canView(AppTab tab) => effectivePermissions.canView(tab);
  bool canEdit(AppTab tab) => effectivePermissions.canEdit(tab);
  bool canDelete(AppTab tab) => effectivePermissions.canDelete(tab);

  /// Creates a [ProfileModel] from a Supabase JSON row.
  factory ProfileModel.fromJson(Map<String, dynamic> json) {
    final role = json['role'] as String? ?? 'user';
    final rawPerms = json['permissions'];
    return ProfileModel(
      id: json['id'] as String,
      email: json['email'] as String? ?? '',
      fullName: json['full_name'] as String? ?? '',
      role: role,
      permissions: rawPerms is Map && rawPerms.isNotEmpty
          ? UserPermissions.fromJson(rawPerms, fallbackRole: role)
          : null,
      preferredTheme: json['preferred_theme']?.toString(),
      defaultOpeningTab: json['default_opening_tab']?.toString(),
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : null,
    );
  }

  /// Converts this model to a JSON map suitable for Supabase insert/update.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'full_name': fullName,
      'role': role,
      if (permissions != null) 'permissions': permissions!.toJson(),
      if (preferredTheme != null) 'preferred_theme': preferredTheme,
      if (defaultOpeningTab != null) 'default_opening_tab': defaultOpeningTab,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
    };
  }

  /// Returns a copy of this model with the given fields replaced.
  ProfileModel copyWith({
    String? id,
    String? email,
    String? fullName,
    String? role,
    UserPermissions? permissions,
    String? preferredTheme,
    String? defaultOpeningTab,
    DateTime? createdAt,
  }) {
    return ProfileModel(
      id: id ?? this.id,
      email: email ?? this.email,
      fullName: fullName ?? this.fullName,
      role: role ?? this.role,
      permissions: permissions ?? this.permissions,
      preferredTheme: preferredTheme ?? this.preferredTheme,
      defaultOpeningTab: defaultOpeningTab ?? this.defaultOpeningTab,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ProfileModel &&
        other.id == id &&
        other.email == email &&
        other.fullName == fullName &&
        other.role == role &&
        other.permissions == permissions &&
        other.preferredTheme == preferredTheme &&
        other.defaultOpeningTab == defaultOpeningTab &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode {
    return Object.hash(
      id,
      email,
      fullName,
      role,
      permissions,
      preferredTheme,
      defaultOpeningTab,
      createdAt,
    );
  }

  @override
  String toString() {
    return 'ProfileModel(id: $id, email: $email, fullName: $fullName, '
        'role: $role, preferredTheme: $preferredTheme, '
        'defaultOpeningTab: $defaultOpeningTab, createdAt: $createdAt)';
  }
}
