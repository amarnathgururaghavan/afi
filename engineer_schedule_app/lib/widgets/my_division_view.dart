import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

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
      Provider.of<DivisionProvider>(context, listen: false).initialize();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<DivisionProvider>(
      builder: (context, division, _) {
        return MaintenanceComplaintsDashboard(
          provider: division,
          sectionTitle: 'DIVISION SITES',
          emptySitesMessage:
              'No division sites added yet. Go to Admin Menu > Sites > Division Sites to add one.',
          siteOutletLabel: 'Division Site',
          allowDelete: true,
        );
      },
    );
  }
}
