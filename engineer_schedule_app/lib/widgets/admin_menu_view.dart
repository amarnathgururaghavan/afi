import 'package:flutter/material.dart';

import 'maintenance_site_master_view.dart';
import 'user_management_view.dart';

/// Admin Menu containing Users & Tab Permissions and Site Masters.
class AdminMenuView extends StatelessWidget {
  final int initialTabIndex;
  final ValueChanged<String>? onOpenSiteView;

  const AdminMenuView({
    super.key,
    this.initialTabIndex = 0,
    this.onOpenSiteView,
  });

  @override
  Widget build(BuildContext context) {
    if (initialTabIndex == 1) {
      return MaintenanceSiteMasterView(onOpenSiteView: onOpenSiteView);
    }
    return const UserManagementView();
  }
}
