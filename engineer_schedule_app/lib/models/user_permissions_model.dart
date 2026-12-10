import 'package:flutter/material.dart';

/// All controllable application tabs / modules for per-user access configuration.
enum AppTab {
  maintenanceNotes,
  keepNotes,
  schedule,
  zonalComplaints,
  zonalCash,
  divisionComplaints,
  adminUsers,
  adminSites,
}

extension AppTabMetadata on AppTab {
  String get key {
    switch (this) {
      case AppTab.maintenanceNotes:
        return 'maintenance_notes';
      case AppTab.keepNotes:
        return 'keep_notes';
      case AppTab.schedule:
        return 'schedule';
      case AppTab.zonalComplaints:
        return 'zonal_complaints';
      case AppTab.zonalCash:
        return 'zonal_cash';
      case AppTab.divisionComplaints:
        return 'division_complaints';
      case AppTab.adminUsers:
        return 'admin_users';
      case AppTab.adminSites:
        return 'admin_sites';
    }
  }

  String get label {
    switch (this) {
      case AppTab.maintenanceNotes:
        return 'Maintenance Notes';
      case AppTab.keepNotes:
        return 'Keep Notes';
      case AppTab.schedule:
        return 'Schedule';
      case AppTab.zonalComplaints:
        return 'Zonal Complaints';
      case AppTab.zonalCash:
        return 'Zonal Cash Checking';
      case AppTab.divisionComplaints:
        return 'My Division';
      case AppTab.adminUsers:
        return 'Admin • Users';
      case AppTab.adminSites:
        return 'Admin • Sites';
    }
  }

  String get groupLabel {
    switch (this) {
      case AppTab.maintenanceNotes:
      case AppTab.keepNotes:
        return 'Notes';
      case AppTab.schedule:
        return 'Schedule';
      case AppTab.zonalComplaints:
      case AppTab.zonalCash:
        return 'My Zonal';
      case AppTab.divisionComplaints:
        return 'My Division';
      case AppTab.adminUsers:
      case AppTab.adminSites:
        return 'Admin Menu';
    }
  }

  IconData get icon {
    switch (this) {
      case AppTab.maintenanceNotes:
        return Icons.assignment_outlined;
      case AppTab.keepNotes:
        return Icons.sticky_note_2_outlined;
      case AppTab.schedule:
        return Icons.calendar_today_rounded;
      case AppTab.zonalComplaints:
        return Icons.build_circle_outlined;
      case AppTab.zonalCash:
        return Icons.point_of_sale_rounded;
      case AppTab.divisionComplaints:
        return Icons.domain_rounded;
      case AppTab.adminUsers:
        return Icons.manage_accounts_rounded;
      case AppTab.adminSites:
        return Icons.location_city_rounded;
    }
  }
}

/// Multi-select action permissions (`view`, `edit`, `delete`) for a single tab.
class TabPermission {
  final bool view;
  final bool edit;
  final bool delete;

  const TabPermission({
    this.view = false,
    this.edit = false,
    this.delete = false,
  });

  static const TabPermission none = TabPermission(
    view: false,
    edit: false,
    delete: false,
  );

  static const TabPermission all = TabPermission(
    view: true,
    edit: true,
    delete: true,
  );

  static const TabPermission viewOnly = TabPermission(
    view: true,
    edit: false,
    delete: false,
  );

  factory TabPermission.fromJson(
    dynamic raw, {
    TabPermission fallback = TabPermission.none,
  }) {
    if (raw is! Map) return fallback;
    final view = raw['view'] == true;
    final edit = raw['edit'] == true;
    final delete = raw['delete'] == true;
    // Ensure invariants: edit/delete require view
    return TabPermission(
      view: view || edit || delete,
      edit: edit,
      delete: delete,
    );
  }

  Map<String, dynamic> toJson() => {
        'view': view,
        'edit': edit,
        'delete': delete,
      };

  TabPermission copyWith({
    bool? view,
    bool? edit,
    bool? delete,
  }) {
    final nextEdit = edit ?? this.edit;
    final nextDelete = delete ?? this.delete;
    final nextView = view ?? this.view;

    // Turning off View disables Edit & Delete; enabling Edit/Delete turns View on.
    if (view == false) {
      return TabPermission.none;
    }
    return TabPermission(
      view: nextView || nextEdit || nextDelete,
      edit: nextEdit,
      delete: nextDelete,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TabPermission &&
        other.view == view &&
        other.edit == edit &&
        other.delete == delete;
  }

  @override
  int get hashCode => Object.hash(view, edit, delete);
}

/// Full tab permission map across every module in the application.
class UserPermissions {
  /// Tabs shown in Admin Menu > Users permission matrix (`Admin • Sites` moved
  /// to per-user `Settings > Sites` so every user configures their own sites).
  static const List<AppTab> configurableTabs = [
    AppTab.maintenanceNotes,
    AppTab.keepNotes,
    AppTab.schedule,
    AppTab.zonalComplaints,
    AppTab.zonalCash,
    AppTab.divisionComplaints,
    AppTab.adminUsers,
  ];

  static bool canManageZonalSites(bool Function(AppTab) canView) =>
      canView(AppTab.zonalComplaints) || canView(AppTab.zonalCash);

  static bool canManageDivisionSites(bool Function(AppTab) canView) =>
      canView(AppTab.divisionComplaints);

  static bool canAccessSettingsSites(bool Function(AppTab) canView) =>
      canManageZonalSites(canView) || canManageDivisionSites(canView);

  final Map<AppTab, TabPermission> _permissions;

  const UserPermissions(Map<AppTab, TabPermission> permissions)
      : _permissions = permissions;

  factory UserPermissions.allAccess() {
    return UserPermissions({
      for (final tab in AppTab.values) tab: TabPermission.all,
    });
  }

  factory UserPermissions.standardDefault() {
    return const UserPermissions({
      AppTab.maintenanceNotes: TabPermission.all,
      AppTab.keepNotes: TabPermission.all,
      AppTab.schedule: TabPermission.all,
      AppTab.zonalComplaints: TabPermission.none,
      AppTab.zonalCash: TabPermission.none,
      AppTab.divisionComplaints: TabPermission.none,
      AppTab.adminUsers: TabPermission.none,
      AppTab.adminSites: TabPermission.none,
    });
  }

  factory UserPermissions.defaultForRole(String role) {
    return role == 'admin'
        ? UserPermissions.allAccess()
        : UserPermissions.standardDefault();
  }

  factory UserPermissions.fromJson(
    dynamic raw, {
    String fallbackRole = 'user',
  }) {
    final defaults = UserPermissions.defaultForRole(fallbackRole);
    if (raw is! Map || raw.isEmpty) {
      return defaults;
    }

    final parsed = <AppTab, TabPermission>{};
    for (final tab in AppTab.values) {
      final rawTab = raw[tab.key];
      if (rawTab != null) {
        parsed[tab] = TabPermission.fromJson(
          rawTab,
          fallback: defaults.forTab(tab),
        );
      } else {
        parsed[tab] = defaults.forTab(tab);
      }
    }
    return UserPermissions(parsed);
  }

  Map<String, dynamic> toJson() {
    return {
      for (final tab in AppTab.values) tab.key: forTab(tab).toJson(),
    };
  }

  TabPermission forTab(AppTab tab) => _permissions[tab] ?? TabPermission.none;

  bool canView(AppTab tab) => forTab(tab).view;
  bool canEdit(AppTab tab) => forTab(tab).edit;
  bool canDelete(AppTab tab) => forTab(tab).delete;

  int get activeTabCount =>
      configurableTabs.where((t) => forTab(t).view).length;

  List<String> get activeTabLabels =>
      configurableTabs.where((t) => forTab(t).view).map((t) => t.label).toList();

  UserPermissions withTabPermission(AppTab tab, TabPermission permission) {
    final next = Map<AppTab, TabPermission>.from(_permissions);
    next[tab] = permission;
    return UserPermissions(next);
  }

  UserPermissions toggleAction(
    AppTab tab, {
    bool? view,
    bool? edit,
    bool? delete,
  }) {
    final current = forTab(tab);
    final updated = current.copyWith(
      view: view,
      edit: edit,
      delete: delete,
    );
    return withTabPermission(tab, updated);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! UserPermissions) return false;
    for (final tab in AppTab.values) {
      if (forTab(tab) != other.forTab(tab)) return false;
    }
    return true;
  }

  @override
  int get hashCode =>
      Object.hashAll(AppTab.values.map((t) => forTab(t)));
}
