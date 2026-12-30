import 'package:flutter/material.dart';

import 'eeprom_tool_view.dart';
import 'maintenance_site_master_view.dart';
import 'user_management_view.dart';

/// Admin Menu containing Users & Tab Permissions, Site Masters, and
/// the admin-only EEPROM Tool.
class AdminMenuView extends StatelessWidget {
  final int initialTabIndex;
  final ValueChanged<String>? onOpenSiteView;
  final int eepromRefreshTick;

  const AdminMenuView({
    super.key,
    this.initialTabIndex = 0,
    this.onOpenSiteView,
    this.eepromRefreshTick = 0,
  });

  @override
  Widget build(BuildContext context) {
    if (initialTabIndex == 1) {
      return MaintenanceSiteMasterView(onOpenSiteView: onOpenSiteView);
    }
    if (initialTabIndex == 2) {
      return EepromToolView(refreshTick: eepromRefreshTick);
    }
    return const UserManagementView();
  }
}
