import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/user_permissions_model.dart';
import '../providers/auth_provider.dart';
import '../providers/division_provider.dart';
import 'maintenance_complaints_dashboard.dart';

/// The "My Division" module view featuring Maintenance Complaints with
/// Division site breakdown cards, search/filters, Add/Edit/Delete,
/// 1-click status cycling, and real-time sync.
class MyDivisionView extends StatefulWidget {
  const MyDivisionView({super.key});

  @override
  State<MyDivisionView> createState() => _MyDivisionViewState();
}

class _MyDivisionViewState extends State<MyDivisionView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = Provider.of<AuthProvider>(context, listen: false);
      Provider.of<DivisionProvider>(context, listen: false)
          .initialize(userId: auth.currentUserId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final canEdit = auth.canEdit(AppTab.divisionComplaints);
    final canDelete = auth.canDelete(AppTab.divisionComplaints);

    return Consumer<DivisionProvider>(
      builder: (context, division, _) {
        return MaintenanceComplaintsDashboard(
          provider: division,
          sectionTitle: 'DIVISION SITES',
          emptySitesMessage:
              'No division sites added yet. Go to Settings > Sites and enable Division to add one.',
          siteOutletLabel: 'Division Site',
          allowAdd: canEdit,
          allowEdit: canEdit,
          allowDelete: canDelete,
        );
      },
    );
  }
}
