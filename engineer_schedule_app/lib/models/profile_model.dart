import 'package:flutter/foundation.dart';

import 'division_tracker_models.dart';
import 'user_permissions_model.dart';

class ProfileModel {
  final String id;
  final String email;
  final String fullName;
  final String role;
  final UserPermissions? permissions;
  final List<String> allowedDivisions;
  final List<String> allowedDivisionSites;
  final String? preferredTheme;
  final String? defaultOpeningTab;
  final DateTime? createdAt;

  const ProfileModel({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    this.permissions,
    this.allowedDivisions = const [],
    this.allowedDivisionSites = const [],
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

  /// Whether this user can view/edit/delete records in [division].
  /// Admins always have access to all 8 divisions.
  bool canAccessDivision(String division) {
    if (isAdmin) return true;
    final clean = division.trim();
    if (clean.isEmpty) return false;
    return allowedDivisions.contains(clean);
  }

  /// Whether this user can view maintenance records matching [division] OR [site].
  bool canAccessMaintenance({required String division, String? site}) {
    if (isAdmin) return true;
    if (canAccessDivision(division)) return true;
    final targetSite = (site ?? '').trim().toLowerCase();
    if (targetSite.isEmpty) return false;
    return allowedDivisionSites.any((s) => s.trim().toLowerCase() == targetSite);
  }

  /// Whether this user can add/edit/delete complaints in [division].
  /// Only Admins and Division Leads (assigned via `allowedDivisions`) may mutate;
  /// Zonal Heads assigned only via `allowedDivisionSites` are view-only.
  bool canMutateMaintenanceDivision(String division) => canAccessDivision(division);

  /// Short summary badge label for User Management cards.
  String get divisionAccessSummary {
    if (isAdmin) return 'All ${kAllMaintenanceDivisions.length} Div';
    final hasDivs = allowedDivisions.isNotEmpty;
    final hasSites = allowedDivisionSites.isNotEmpty;
    if (hasDivs && hasSites) {
      return '${allowedDivisions.length}/${kAllMaintenanceDivisions.length} Div • ${allowedDivisionSites.length} Sites';
    }
    if (hasDivs) {
      return '${allowedDivisions.length}/${kAllMaintenanceDivisions.length} Div';
    }
    if (hasSites) {
      return '${allowedDivisionSites.length} ${allowedDivisionSites.length == 1 ? 'Site' : 'Sites'}';
    }
    return '0/${kAllMaintenanceDivisions.length} Div';
  }

  static List<String> normalizeSites(dynamic raw) {
    if (raw is! List) return const [];
    final seen = <String>{};
    final result = <String>[];
    for (final item in raw) {
      final clean = item?.toString().trim() ?? '';
      if (clean.isNotEmpty && seen.add(clean.toLowerCase())) {
        result.add(clean);
      }
    }
    result.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return List.unmodifiable(result);
  }

  static List<String> normalizeDivisions(dynamic raw) {
    if (raw is! List) return const [];
    final seen = <String>{};
    final result = <String>[];
    for (final item in raw) {
      final clean = item?.toString().trim() ?? '';
      if (clean.isNotEmpty && seen.add(clean)) {
        result.add(clean);
      }
    }
    result.sort((a, b) {
      final ai = kAllMaintenanceDivisions.indexOf(a);
      final bi = kAllMaintenanceDivisions.indexOf(b);
      if (ai != -1 && bi != -1) return ai.compareTo(bi);
      if (ai != -1) return -1;
      if (bi != -1) return 1;
      return a.compareTo(b);
    });
    return List.unmodifiable(result);
  }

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
      allowedDivisions: normalizeDivisions(json['allowed_divisions']),
      allowedDivisionSites: normalizeSites(json['allowed_division_sites']),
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
      'allowed_divisions': allowedDivisions,
      'allowed_division_sites': allowedDivisionSites,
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
    List<String>? allowedDivisions,
    List<String>? allowedDivisionSites,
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
      allowedDivisions: allowedDivisions != null
          ? normalizeDivisions(allowedDivisions)
          : this.allowedDivisions,
      allowedDivisionSites: allowedDivisionSites != null
          ? normalizeSites(allowedDivisionSites)
          : this.allowedDivisionSites,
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
        listEquals(other.allowedDivisions, allowedDivisions) &&
        listEquals(other.allowedDivisionSites, allowedDivisionSites) &&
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
      Object.hashAll(allowedDivisions),
      Object.hashAll(allowedDivisionSites),
      preferredTheme,
      defaultOpeningTab,
      createdAt,
    );
  }

  @override
  String toString() {
    return 'ProfileModel(id: $id, email: $email, fullName: $fullName, '
        'role: $role, allowedDivisions: $allowedDivisions, '
        'allowedDivisionSites: $allowedDivisionSites, '
        'preferredTheme: $preferredTheme, '
        'defaultOpeningTab: $defaultOpeningTab, createdAt: $createdAt)';
  }
}
