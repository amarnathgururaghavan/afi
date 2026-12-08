import 'package:flutter/material.dart';

import 'user_management_view.dart';

/// Admin Menu containing User & Tab Permissions Management.
/// Per-user site setup has moved into Settings > Sites.
class AdminMenuView extends StatelessWidget {
  final int initialTabIndex;
  const AdminMenuView({super.key, this.initialTabIndex = 0});

  @override
  Widget build(BuildContext context) {
    return const UserManagementView();
  }
}
