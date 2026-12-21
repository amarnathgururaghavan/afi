import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/division_tracker_models.dart';
import '../models/user_permissions_model.dart';
import '../providers/auth_provider.dart';
import '../providers/division_provider.dart';
import '../utils/constants.dart';
import 'division_complaint_dialogs.dart';

/// "My Division" view — powered live by Google Sheet
/// "Thenpandian Group - Maintenance Complaint Tracker" (`D:\Maintenance`).
/// Includes Region overview, Divisions (TN/KA/TG + KA Rotation),
/// Site View, Complaint Log, Site Master, and Zonal & Contacts directory.
class MyDivisionView extends StatefulWidget {
  const MyDivisionView({super.key});

  @override
  State<MyDivisionView> createState() => _MyDivisionViewState();
}

class _MyDivisionViewState extends State<MyDivisionView> {
  final TextEditingController _logSearchCtrl = TextEditingController();
  final TextEditingController _masterSearchCtrl = TextEditingController();
  final TextEditingController _contactsSearchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final division = Provider.of<DivisionProvider>(context, listen: false);
      division.applyAccessScope(
        isAdmin: auth.isAdmin,
        allowedDivisions: auth.profile?.allowedDivisions ?? const [],
        notify: false,
      );
      division.initialize();
    });
  }

  @override
  void dispose() {
    _logSearchCtrl.dispose();
    _masterSearchCtrl.dispose();
    _contactsSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmDeleteComplaint(
    BuildContext context,
    DivisionProvider provider,
    TrackerComplaint complaint,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: AppColors.error),
            SizedBox(width: 8),
            Text('Delete Complaint?'),
          ],
        ),
        content: Text(
          'Remove complaint ${complaint.id} (${complaint.site}) from Google Sheet Complaint Log?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await provider.deleteComplaint(complaint);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Deleted ${complaint.id} from Google Sheet.'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Delete failed: ${e.toString().replaceAll('Exception: ', '')}'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final canEdit = auth.canEdit(AppTab.divisionComplaints);
    final canDelete = auth.canDelete(AppTab.divisionComplaints);
    final allowedDivisions = auth.profile?.allowedDivisions ?? const [];
    final isAdmin = auth.isAdmin;

    return Consumer<DivisionProvider>(
      builder: (context, division, _) {
        // Keep provider division scope synced with authenticated user profile
        // without calling notifyListeners synchronously during build.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          division.applyAccessScope(
            isAdmin: isAdmin,
            allowedDivisions: allowedDivisions,
          );
        });

        if (!isAdmin && allowedDivisions.isEmpty) {
          return _buildNoDivisionsAssignedView();
        }

        if (division.isLoading && division.snapshot == null) {
          return const Center(child: CircularProgressIndicator());
        }

        if (division.needsSetup && division.snapshot == null) {
          return _buildNeedsSetupView(context, division, isAdmin);
        }

        if (division.error != null && division.snapshot == null) {
          return _buildErrorView(context, division, isAdmin);
        }

        final snap = division.snapshot;
        if (snap == null) {
          return const Center(child: CircularProgressIndicator());
        }

        return Column(
          children: [
            _buildTrackerHeaderBar(
              context,
              division: division,
              snap: snap,
              canEdit: canEdit,
              isAdmin: isAdmin,
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => division.initialize(forceRefresh: true),
                color: AppColors.primary,
                child: _buildActiveSectionBody(
                  context,
                  division: division,
                  snap: snap,
                  canEdit: canEdit,
                  canDelete: canDelete,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildNoDivisionsAssignedView() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Card(
          margin: const EdgeInsets.all(20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppColors.silverLight),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.forestMint,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.lock_outline_rounded,
                    size: 36,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'No Divisions Assigned',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryDark,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Your account currently has no maintenance divisions assigned (Division 1–8). Contact an administrator to assign your division access.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNeedsSetupView(
    BuildContext context,
    DivisionProvider division,
    bool isAdmin,
  ) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Card(
          margin: const EdgeInsets.all(20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppColors.silverLight),
          ),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.forestMint,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.table_view_rounded,
                    size: 36,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Connect Maintenance Google Sheet',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryDark,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  division.setupMessage ??
                      'Connect "Thenpandian Group - Maintenance Complaint Tracker" Google Sheet to load live Region, Divisions, Site Master, Zonal & Contacts, and Complaint Log data.',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    if (isAdmin)
                      FilledButton.icon(
                        onPressed: () =>
                            showConnectGSheetDialog(context, division),
                        icon: const Icon(Icons.link_rounded, size: 18),
                        label: const Text('Connect Apps Script URL'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    OutlinedButton.icon(
                      onPressed: () =>
                          division.initialize(forceRefresh: true),
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Retry Sync'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorView(
    BuildContext context,
    DivisionProvider division,
    bool isAdmin,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.cloud_off_rounded,
                size: 52, color: AppColors.error),
            const SizedBox(height: 12),
            const Text(
              'Unable to Sync Maintenance Google Sheet',
              style: AppTextStyles.heading3,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              division.error ?? 'Unknown error',
              style: AppTextStyles.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: () => division.initialize(forceRefresh: true),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Retry'),
                ),
                if (isAdmin)
                  OutlinedButton.icon(
                    onPressed: () =>
                        showConnectGSheetDialog(context, division),
                    icon: const Icon(Icons.settings_ethernet_rounded, size: 18),
                    label: const Text('Update Web App URL'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTrackerHeaderBar(
    BuildContext context, {
    required DivisionProvider division,
    required TrackerSnapshot snap,
    required bool canEdit,
    required bool isAdmin,
  }) {
    final counts = snap.overallCounts;
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: AppColors.silverLight, width: 1),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.domain_rounded, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      snap.spreadsheetTitle.isEmpty
                          ? 'Maintenance Complaint Tracker'
                          : snap.spreadsheetTitle,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDark,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Live GSheet • ${counts.siteCount} Sites • ${counts.total} Complaints (${counts.open} Open)',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (division.isLoading || division.isSaving)
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              if (isAdmin)
                IconButton(
                  icon: const Icon(Icons.link_rounded, size: 20),
                  tooltip: 'Google Sheet Connection',
                  visualDensity: VisualDensity.compact,
                  color: AppColors.silverDark,
                  onPressed: () => showConnectGSheetDialog(context, division),
                ),
              if (canEdit)
                FilledButton.icon(
                  onPressed: () => showLogComplaintDialog(context, division),
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: const Text('Log Complaint'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: DivisionTrackerSection.values.map((section) {
                final selected = division.activeSection == section;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(section.label),
                    selected: selected,
                    onSelected: (_) => division.setActiveSection(section),
                    selectedColor: AppColors.primary,
                    backgroundColor: AppColors.surfaceSilver,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: selected ? Colors.white : AppColors.textPrimary,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(
                        color: selected
                            ? AppColors.primary
                            : AppColors.silverLight,
                      ),
                    ),
                    showCheckmark: false,
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveSectionBody(
    BuildContext context, {
    required DivisionProvider division,
    required TrackerSnapshot snap,
    required bool canEdit,
    required bool canDelete,
  }) {
    switch (division.activeSection) {
      case DivisionTrackerSection.region:
        return _buildRegionTab(context, division, snap, canEdit);
      case DivisionTrackerSection.divisions:
        return _buildDivisionsTab(context, division, snap, canEdit);
      case DivisionTrackerSection.siteView:
        return _buildSiteViewTab(
            context, division, snap, canEdit, canDelete);
      case DivisionTrackerSection.complaintLog:
        return _buildComplaintLogTab(
            context, division, snap, canEdit, canDelete);
      case DivisionTrackerSection.siteMaster:
        return _buildSiteMasterTab(context, division, snap, canEdit);
      case DivisionTrackerSection.zonalContacts:
        return _buildZonalContactsTab(context, division, snap);
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 1. REGION OVERVIEW TAB
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildRegionTab(
    BuildContext context,
    DivisionProvider division,
    TrackerSnapshot snap,
    bool canEdit,
  ) {
    final overall = snap.overallCounts;
    final regionSummaries = division.regionSummaries;
    final divSummaries = snap.computeDivisionSummaries();

    return ListView(
      key: const PageStorageKey('div_tab_region'),
      padding: const EdgeInsets.all(14),
      children: [
        _SectionLabel('OVERALL MAINTENANCE COMPLAINT STATUS'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _KpiTile(label: 'Total Sites', value: '${overall.siteCount}', color: AppColors.primary),
            _KpiTile(label: 'Total Complaints', value: '${overall.total}', color: const Color(0xFF0F172A)),
            _KpiTile(label: 'Open', value: '${overall.open}', color: AppColors.error),
            _KpiTile(label: 'In Progress', value: '${overall.inProgress}', color: AppColors.warning),
            _KpiTile(label: 'Spare Pending', value: '${overall.sparePending}', color: const Color(0xFF7C3AED)),
            _KpiTile(label: 'Closed', value: '${overall.closed}', color: AppColors.success),
            _KpiTile(
              label: 'Closure %',
              value: '${overall.closurePct.toStringAsFixed(1)}%',
              color: AppColors.primaryDark,
            ),
            _KpiTile(
              label: 'Total Cost',
              value: '₹${overall.totalCost.toStringAsFixed(0)}',
              color: const Color(0xFF0F766E),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (canEdit)
              FilledButton.icon(
                onPressed: () => showLogComplaintDialog(context, division),
                icon: const Icon(Icons.add_circle_outline_rounded, size: 16),
                label: const Text('New Complaint'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
              ),
            OutlinedButton.icon(
              onPressed: () => division.openSiteView(),
              icon: const Icon(Icons.manage_search_rounded, size: 16),
              label: const Text('Site View'),
            ),
            OutlinedButton.icon(
              onPressed: division.openActiveComplaints,
              icon: const Icon(Icons.pending_actions_rounded, size: 16),
              label: const Text('Active Complaints'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        _SectionLabel('1. SELECT REGION'),
        const SizedBox(height: 8),
        for (final r in regionSummaries) ...[
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: AppColors.silverLight),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => division.openRegion(r.region),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                r.region,
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (r.divisionsCovered.isNotEmpty)
                                Text(
                                  r.divisionsCovered,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: () => division.openRegion(r.region),
                          icon: const Icon(Icons.arrow_forward_rounded, size: 15),
                          label: Text('${r.counts.siteCount} Sites'),
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            backgroundColor: AppColors.forestMint,
                            foregroundColor: AppColors.primaryDark,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _CountsPillRow(counts: r.counts, includeClosure: true),
                  ],
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        _SectionLabel('2. DIVISION-WISE COMPLAINT STATUS'),
        const SizedBox(height: 8),
        for (final d in divSummaries) ...[
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: AppColors.silverLight),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          d.division,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          [
                            if (d.region.isNotEmpty) d.region,
                            if (d.area.isNotEmpty) d.area,
                            if (d.inCharge.isNotEmpty) d.inCharge,
                          ].join(' • '),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        '${d.counts.siteCount} Sites',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _CountsPillRow(counts: d.counts),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => division.openDivisionSites(
                          d.division,
                          region: d.region,
                        ),
                        icon: const Icon(Icons.location_on_outlined, size: 15),
                        label: const Text('Go to Sites'),
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.tonalIcon(
                        onPressed: () => division.openDivisionLog(
                          d.division,
                          region: d.region,
                        ),
                        icon: const Icon(Icons.list_alt_rounded, size: 15),
                        label: const Text('Division Log'),
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: AppColors.forestMint,
                          foregroundColor: AppColors.primaryDark,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 2. DIVISIONS TAB (TN / KA / TG + KA ROTATION)
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildDivisionsTab(
    BuildContext context,
    DivisionProvider division,
    TrackerSnapshot snap,
    bool canEdit,
  ) {
    final regionChoices = [
      'ALL',
      ...snap.regionsMeta.map((r) => r.region),
      ...snap.dropdowns.regions,
    ].where((r) => r.isNotEmpty).toSet().toList();

    final selectedReg = division.selectedDivisionRegion;
    final divisions = division.divisionSummariesForSelectedRegion();
    final showKaRotation =
        (selectedReg == 'ALL' || selectedReg == 'Karnataka') &&
            snap.kaRotation.isNotEmpty;
    final showTgNote =
        (selectedReg == 'ALL' || selectedReg == 'Telangana') &&
            snap.tgNote.isNotEmpty;

    return ListView(
      key: const PageStorageKey('div_tab_divisions'),
      padding: const EdgeInsets.all(14),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: regionChoices.map((reg) {
              final active = selectedReg == reg;
              final label = reg == 'ALL' ? 'All Regions' : reg;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(label),
                  selected: active,
                  onSelected: (_) => division.setSelectedDivisionRegion(reg),
                  selectedColor: AppColors.primary,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: active ? Colors.white : AppColors.textPrimary,
                  ),
                  showCheckmark: false,
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
        if (showTgNote)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFEEF2FF),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFC7D2FE)),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline_rounded,
                    color: Color(0xFF4338CA), size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    snap.tgNote,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF312E81),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        for (final div in divisions) ...[
          _buildDivisionSitesBlock(context, division, snap, div, canEdit),
        ],
        if (showKaRotation) ...[
          const SizedBox(height: 8),
          _SectionLabel(
            'KARNATAKA MONTHLY VISIT ROTATION (UNTIL NEW ENGINEER IS ASSIGNED)',
          ),
          const SizedBox(height: 8),
          Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: AppColors.silverLight),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  for (int i = 0; i < snap.kaRotation.length; i++) ...[
                    if (i > 0) const Divider(height: 12),
                    Row(
                      children: [
                        SizedBox(
                          width: 78,
                          child: Text(
                            snap.kaRotation[i].month,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.forestMint,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            snap.kaRotation[i].division,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            snap.kaRotation[i].area,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          snap.kaRotation[i].visitedBy,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDivisionSitesBlock(
    BuildContext context,
    DivisionProvider division,
    TrackerSnapshot snap,
    TrackerDivisionSummary div,
    bool canEdit,
  ) {
    final siteSummaries = snap.computeSiteSummaries(div.division);
    final isHighlighted = division.focusedDivision == div.division;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isHighlighted ? AppColors.primary : AppColors.silverLight,
          width: isHighlighted ? 1.8 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(11)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${div.division.toUpperCase()}  ·  ${div.inCharge.isEmpty ? "Unassigned" : div.inCharge}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        '${div.region}${div.area.isNotEmpty ? " · ${div.area}" : ""} (${div.counts.siteCount} Sites) · Total: ${div.counts.total}, Open: ${div.counts.open}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () => division.openDivisionLog(
                    div.division,
                    region: div.region,
                  ),
                  icon: const Icon(Icons.list_alt_rounded,
                      color: Colors.white, size: 15),
                  label: const Text(
                    'Div Log',
                    style: TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          if (siteSummaries.isEmpty)
            const Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'No sites yet in Site Master for this division.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                ),
              ),
            )
          else
            for (int i = 0; i < siteSummaries.length; i++) ...[
              if (i > 0) const Divider(height: 1, color: AppColors.silverLight),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 26,
                      child: Text(
                        '${i + 1}.',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.silverDark,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            siteSummaries[i].site.site,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          _CountsPillRow(counts: siteSummaries[i].counts),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.visibility_outlined,
                        color: AppColors.primary,
                        size: 19,
                      ),
                      tooltip: 'Open Site View',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => division.openSiteView(
                        site: siteSummaries[i].site.site,
                      ),
                    ),
                    if (canEdit)
                      IconButton(
                        icon: Icon(
                          Icons.add_circle_outline_rounded,
                          color: AppColors.success,
                          size: 20,
                        ),
                        tooltip: 'Add Complaint',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => showLogComplaintDialog(
                          context,
                          division,
                          initialSite: siteSummaries[i].site.site,
                        ),
                      ),
                  ],
                ),
              ),
            ],
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 3. SITE VIEW TAB
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildSiteViewTab(
    BuildContext context,
    DivisionProvider division,
    TrackerSnapshot snap,
    bool canEdit,
    bool canDelete,
  ) {
    final regOptions = ['All', ...snap.dropdowns.regions];
    final divSource = division.svRegion == 'All'
        ? snap.sites.map((s) => s.division).where((d) => d.isNotEmpty).toSet()
        : snap.sites
            .where((s) => s.region == division.svRegion)
            .map((s) => s.division)
            .where((d) => d.isNotEmpty)
            .toSet();
    final divOptions = ['All', ...divSource];

    final siteSource = snap.sites.where((s) {
      if (division.svRegion != 'All' && s.region != division.svRegion) {
        return false;
      }
      if (division.svDivision != 'All' && s.division != division.svDivision) {
        return false;
      }
      return true;
    }).map((s) => s.site);
    final siteOptions = ['All', ...siteSource];
    final statusOptions = ['All', ...snap.dropdowns.statuses];

    final matching = division.siteViewComplaints;
    final counts = division.siteViewCounts;

    return ListView(
      key: const PageStorageKey('div_tab_site_view'),
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: AppColors.silverLight),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'SITE VIEW FILTERS',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.silverDark,
                          letterSpacing: 0.7,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: division.clearSiteViewFilters,
                      child: const Text('Clear Filters'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: ValueKey('sv_reg_${division.svRegion}'),
                        initialValue: regOptions.contains(division.svRegion)
                            ? division.svRegion
                            : 'All',
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Region',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        items: regOptions
                            .map((r) => DropdownMenuItem(
                                value: r,
                                child: Text(r, overflow: TextOverflow.ellipsis)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            division.setSiteViewFilters(region: v);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: ValueKey('sv_div_${division.svDivision}'),
                        initialValue: divOptions.contains(division.svDivision)
                            ? division.svDivision
                            : 'All',
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Division',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        items: divOptions
                            .map((d) => DropdownMenuItem(
                                value: d,
                                child: Text(d, overflow: TextOverflow.ellipsis)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            division.setSiteViewFilters(division: v);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: ValueKey('sv_site_${division.svSite}'),
                        initialValue: siteOptions.contains(division.svSite)
                            ? division.svSite
                            : 'All',
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Site',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        items: siteOptions
                            .map((s) => DropdownMenuItem(
                                value: s,
                                child: Text(s, overflow: TextOverflow.ellipsis)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            division.setSiteViewFilters(site: v);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: ValueKey('sv_st_${division.svStatus}'),
                        initialValue: statusOptions.contains(division.svStatus)
                            ? division.svStatus
                            : 'All',
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Status',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        items: statusOptions
                            .map((s) => DropdownMenuItem(
                                value: s,
                                child: Text(s, overflow: TextOverflow.ellipsis)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            division.setSiteViewFilters(status: v);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: _CountsPillRow(counts: counts)),
                    if (canEdit)
                      FilledButton.icon(
                        onPressed: () => showLogComplaintDialog(
                          context,
                          division,
                          initialSite: division.svSite != 'All'
                              ? division.svSite
                              : null,
                        ),
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: const Text('Add'),
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (matching.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 36),
            child: Center(
              child: Text(
                'No complaints match the selected filter.',
                style: AppTextStyles.bodyMedium,
              ),
            ),
          )
        else
          for (final c in matching) ...[
            TrackerComplaintCard(
              complaint: c,
              canEdit: canEdit && division.canAccessDivision(c.division),
              canDelete: canDelete && division.canAccessDivision(c.division),
              onUpdate: () => showUpdateComplaintDialog(context, division, c),
              onDelete: () => _confirmDeleteComplaint(context, division, c),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 4. COMPLAINT LOG TAB
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildComplaintLogTab(
    BuildContext context,
    DivisionProvider division,
    TrackerSnapshot snap,
    bool canEdit,
    bool canDelete,
  ) {
    final matching = division.filteredLogComplaints;
    final counts = division.filteredLogCounts;
    final regOptions = ['All', ...snap.dropdowns.regions];
    final divOptions = ['All', ...snap.dropdowns.divisions];
    final statusOptions = ['All', ...snap.dropdowns.statuses];

    return ListView(
      key: const PageStorageKey('div_tab_complaint_log'),
      padding: const EdgeInsets.all(14),
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.silverLight),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.forestMint,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'Next ID: ${snap.nextId}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Cost: ₹${counts.totalCost.toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  FilterChip(
                    label: const Text('Active Only'),
                    selected: division.logActiveOnly,
                    onSelected: (val) => division.setLogFilters(activeOnly: val),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _CountsPillRow(counts: counts),
              const SizedBox(height: 10),
              TextField(
                controller: _logSearchCtrl,
                onChanged: division.setLogSearchQuery,
                decoration: InputDecoration(
                  hintText:
                      'Search ID, site, department, brand, description...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 18),
                  suffixIcon: division.logSearchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 16),
                          onPressed: () {
                            _logSearchCtrl.clear();
                            division.setLogSearchQuery('');
                          },
                        )
                      : null,
                  isDense: true,
                  filled: true,
                  fillColor: AppColors.surfaceSilver,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: AppColors.silverLight),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _CompactDropdown(
                    value: regOptions.contains(division.logRegionFilter)
                        ? division.logRegionFilter
                        : 'All',
                    items: regOptions,
                    prefix: 'Region',
                    onChanged: (v) => division.setLogFilters(region: v),
                  ),
                  _CompactDropdown(
                    value: divOptions.contains(division.logDivisionFilter)
                        ? division.logDivisionFilter
                        : 'All',
                    items: divOptions,
                    prefix: 'Div',
                    onChanged: (v) => division.setLogFilters(division: v),
                  ),
                  _CompactDropdown(
                    value: statusOptions.contains(division.logStatusFilter)
                        ? division.logStatusFilter
                        : 'All',
                    items: statusOptions,
                    prefix: 'Status',
                    onChanged: (v) => division.setLogFilters(status: v),
                  ),
                  TextButton(
                    onPressed: () {
                      _logSearchCtrl.clear();
                      division.clearLogFilters();
                    },
                    child: const Text('Show All'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (matching.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 36),
            child: Center(
              child: Text(
                'No complaints found in Complaint Log.',
                style: AppTextStyles.bodyMedium,
              ),
            ),
          )
        else
          for (final c in matching) ...[
            TrackerComplaintCard(
              complaint: c,
              canEdit: canEdit && division.canAccessDivision(c.division),
              canDelete: canDelete && division.canAccessDivision(c.division),
              onUpdate: () => showUpdateComplaintDialog(context, division, c),
              onDelete: () => _confirmDeleteComplaint(context, division, c),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 5. SITE MASTER TAB
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildSiteMasterTab(
    BuildContext context,
    DivisionProvider division,
    TrackerSnapshot snap,
    bool canEdit,
  ) {
    final q = division.masterSearchQuery.trim().toLowerCase();
    final filtered = snap.sites.where((s) {
      if (division.masterRegionFilter != 'All' &&
          s.region != division.masterRegionFilter) {
        return false;
      }
      if (division.masterDivisionFilter != 'All' &&
          s.division != division.masterDivisionFilter) {
        return false;
      }
      if (q.isNotEmpty) {
        return s.site.toLowerCase().contains(q) ||
            s.division.toLowerCase().contains(q) ||
            s.region.toLowerCase().contains(q) ||
            s.inCharge.toLowerCase().contains(q) ||
            s.area.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    final dd = snap.dropdowns;

    return ListView(
      key: const PageStorageKey('div_tab_site_master'),
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: AppColors.silverLight),
          ),
          child: ExpansionTile(
            title: const Text(
              'GSheet Dropdown Reference Lists',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
            ),
            subtitle: const Text(
              'Live reference lists synced from Site Master sheet',
              style: TextStyle(fontSize: 11.5),
            ),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            children: [
              _ReferenceListRow('Regions', dd.regions),
              _ReferenceListRow('Divisions', dd.divisions),
              _ReferenceListRow('Statuses', dd.statuses),
              _ReferenceListRow('Departments', dd.departments),
              _ReferenceListRow('Priorities', dd.priorities),
              _ReferenceListRow('Brands', dd.brands),
              _ReferenceListRow('Attended By', dd.attendedByList),
            ],
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _masterSearchCtrl,
          onChanged: (v) => division.setMasterFilters(searchQuery: v),
          decoration: InputDecoration(
            hintText: 'Search Site Master by site, region, division, in-charge...',
            prefixIcon: const Icon(Icons.search_rounded, size: 18),
            filled: true,
            fillColor: Colors.white,
            isDense: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppColors.silverLight),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _CompactDropdown(
              value: division.masterRegionFilter,
              items: ['All', ...dd.regions],
              prefix: 'Region',
              onChanged: (v) => division.setMasterFilters(region: v),
            ),
            _CompactDropdown(
              value: division.masterDivisionFilter,
              items: ['All', ...dd.divisions],
              prefix: 'Div',
              onChanged: (v) => division.setMasterFilters(division: v),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _SectionLabel('SITE MASTER (${filtered.length} OF ${snap.sites.length})'),
        const SizedBox(height: 8),
        for (final s in filtered)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: const BorderSide(color: AppColors.silverLight),
            ),
            child: ListTile(
              dense: true,
              leading: CircleAvatar(
                radius: 15,
                backgroundColor: AppColors.forestMint,
                child: Text(
                  s.sNo.isEmpty ? '•' : s.sNo,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryDark,
                  ),
                ),
              ),
              title: Text(
                s.site,
                style: const TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 13.5),
              ),
              subtitle: Text(
                '${s.region} • ${s.division} (${s.area}) • ${s.inCharge}',
                style: const TextStyle(fontSize: 11.5),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(Icons.visibility_outlined,
                        size: 18, color: AppColors.primary),
                    tooltip: 'Open Site View',
                    onPressed: () => division.openSiteView(site: s.site),
                  ),
                  if (canEdit)
                    IconButton(
                      icon: Icon(Icons.add_circle_outline_rounded,
                          size: 19, color: AppColors.success),
                      tooltip: 'Log Complaint',
                      onPressed: () => showLogComplaintDialog(
                        context,
                        division,
                        initialSite: s.site,
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 6. ZONAL & CONTACTS DIRECTORY TAB
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildZonalContactsTab(
    BuildContext context,
    DivisionProvider division,
    TrackerSnapshot snap,
  ) {
    final q = division.contactsSearchQuery.trim().toLowerCase();
    final sub = division.contactsSubView;

    final zones = snap.zonalDirectory.where((z) {
      if (q.isEmpty) return true;
      return z.zone.toLowerCase().contains(q) ||
          z.state.toLowerCase().contains(q) ||
          z.zonalHead.toLowerCase().contains(q) ||
          z.sitesCovered.toLowerCase().contains(q) ||
          z.maintenanceDivisions.toLowerCase().contains(q);
    }).toList();

    final leads = snap.divisionLeads.where((l) {
      if (q.isEmpty) return true;
      return l.division.toLowerCase().contains(q) ||
          l.divisionLead.toLowerCase().contains(q) ||
          l.region.toLowerCase().contains(q) ||
          l.areaScope.toLowerCase().contains(q) ||
          l.remarks.toLowerCase().contains(q);
    }).toList();

    final matrix = snap.siteContactMatrix.where((m) {
      if (q.isEmpty) return true;
      return m.trackerSite.toLowerCase().contains(q) ||
          m.aldsRoSite.toLowerCase().contains(q) ||
          m.zone.toLowerCase().contains(q) ||
          m.zonalHead.toLowerCase().contains(q) ||
          m.division.toLowerCase().contains(q) ||
          m.divisionLead.toLowerCase().contains(q);
    }).toList();

    return ListView(
      key: const PageStorageKey('div_tab_zonal_contacts'),
      padding: const EdgeInsets.all(14),
      children: [
        TextField(
          controller: _contactsSearchCtrl,
          onChanged: (v) => division.setContactsFilters(searchQuery: v),
          decoration: InputDecoration(
            hintText: 'Search Zonal Heads, Division Leads, Zones, or Sites...',
            prefixIcon: const Icon(Icons.search_rounded, size: 18),
            filled: true,
            fillColor: Colors.white,
            isDense: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppColors.silverLight),
            ),
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final entry in const [
                (0, 'All Directory'),
                (1, 'Zonal Heads'),
                (2, 'Division Leads'),
                (3, 'Site Matrix'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(entry.$2),
                    selected: sub == entry.$1,
                    onSelected: (_) =>
                        division.setContactsFilters(subView: entry.$1),
                    selectedColor: AppColors.primary,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: sub == entry.$1 ? Colors.white : AppColors.textPrimary,
                    ),
                    showCheckmark: false,
                  ),
                ),
            ],
          ),
        ),
        if (sub == 0 || sub == 1) ...[
          const SizedBox(height: 12),
          _SectionLabel('1. ZONAL HEADS & COORDINATOR DIRECTORY (${zones.length})'),
          const SizedBox(height: 8),
          for (final z in zones)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: const BorderSide(color: AppColors.silverLight),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            z.zone,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${z.zonalHead}  (${z.state})',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Sites: ${z.sitesCovered}',
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.textPrimary),
                    ),
                    if (z.maintenanceDivisions.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        'Maint: ${z.maintenanceDivisions}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
        if (sub == 0 || sub == 2) ...[
          const SizedBox(height: 14),
          _SectionLabel('2. MAINTENANCE DIVISION LEADS DIRECTORY (${leads.length})'),
          const SizedBox(height: 8),
          for (final l in leads)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: const BorderSide(color: AppColors.silverLight),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.forestMint,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            l.division,
                            style: TextStyle(
                              color: AppColors.primaryDark,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${l.divisionLead} (${l.region})',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                        if (l.statusMode.isNotEmpty)
                          Text(
                            l.statusMode,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                      ],
                    ),
                    if (l.areaScope.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        l.areaScope,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                    if (l.remarks.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Zones: ${l.remarks}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
        if (sub == 0 || sub == 3) ...[
          const SizedBox(height: 14),
          _SectionLabel('3. SITE-WISE CONTACT, ZONAL HEAD & DIVISION HEAD MATRIX (${matrix.length})'),
          const SizedBox(height: 8),
          for (final m in matrix)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: const BorderSide(color: AppColors.silverLight),
              ),
              child: ListTile(
                dense: true,
                title: Text(
                  '${m.trackerSite.isNotEmpty ? m.trackerSite : m.aldsRoSite}'
                  '${m.aldsRoSite.isNotEmpty && m.aldsRoSite != m.trackerSite ? " (RO: ${m.aldsRoSite})" : ""}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 13),
                ),
                subtitle: Text(
                  'Zone: ${m.zone} (${m.zonalHead}) • ${m.division} (${m.divisionLead})',
                  style: const TextStyle(fontSize: 11.5),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w800,
        color: AppColors.silverDark,
        letterSpacing: 0.8,
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _KpiTile({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 96),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.silverLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _CountsPillRow extends StatelessWidget {
  final TrackerStatusCounts counts;
  final bool includeClosure;

  const _CountsPillRow({
    required this.counts,
    this.includeClosure = false,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        _miniBadge('Total ${counts.total}', const Color(0xFF334155)),
        _miniBadge('Open ${counts.open}', AppColors.error),
        _miniBadge('In Prog ${counts.inProgress}', AppColors.warning),
        _miniBadge('Spare ${counts.sparePending}', const Color(0xFF7C3AED)),
        _miniBadge('Closed ${counts.closed}', AppColors.success),
        if (includeClosure)
          _miniBadge(
            '${counts.closurePct.toStringAsFixed(0)}%',
            AppColors.primaryDark,
          ),
      ],
    );
  }

  Widget _miniBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _CompactDropdown extends StatelessWidget {
  final String value;
  final List<String> items;
  final String prefix;
  final ValueChanged<String> onChanged;

  const _CompactDropdown({
    required this.value,
    required this.items,
    required this.prefix,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final safeVal = items.contains(value) ? value : items.first;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.surfaceSilver,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.silverLight),
      ),
      child: DropdownButton<String>(
        value: safeVal,
        isDense: true,
        underline: const SizedBox.shrink(),
        items: items
            .map(
              (it) => DropdownMenuItem(
                value: it,
                child: Text(
                  '$prefix: $it',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            )
            .toList(),
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      ),
    );
  }
}

class _ReferenceListRow extends StatelessWidget {
  final String title;
  final List<String> values;
  const _ReferenceListRow(this.title, this.values);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: values
                .map(
                  (v) => Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSilver,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppColors.silverLight),
                    ),
                    child: Text(
                      v,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }
}
