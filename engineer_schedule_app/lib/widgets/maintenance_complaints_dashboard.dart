import 'package:flutter/material.dart';

import '../models/zonal_models.dart';
import '../providers/zonal_provider.dart';
import '../utils/constants.dart';

/// Reusable Maintenance Complaints dashboard shared across "My Zonal" and "My Division".
class MaintenanceComplaintsDashboard extends StatefulWidget {
  final ZonalProvider provider;
  final String sectionTitle;
  final String emptySitesMessage;
  final String siteOutletLabel;
  final bool allowAdd;
  final bool allowEdit;
  final bool allowDelete;

  const MaintenanceComplaintsDashboard({
    super.key,
    required this.provider,
    this.sectionTitle = 'RETAIL OUTLETS (ZONE TN-V)',
    this.emptySitesMessage =
        'No sites added yet. Go to Admin Menu > Sites to add one.',
    this.siteOutletLabel = 'Site Outlet',
    this.allowAdd = true,
    this.allowEdit = true,
    this.allowDelete = false,
  });

  @override
  State<MaintenanceComplaintsDashboard> createState() =>
      _MaintenanceComplaintsDashboardState();
}

class _MaintenanceComplaintsDashboardState
    extends State<MaintenanceComplaintsDashboard> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchCtrl.text = widget.provider.searchQuery;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final zonal = widget.provider;
    final filtered = zonal.filteredComplaints;

    return RefreshIndicator(
      onRefresh: () => zonal.initialize(forceRefresh: true),
      color: AppColors.primary,
      child: CustomScrollView(
        slivers: [
          // ─── Site Cards Header ─────────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        widget.sectionTitle,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.silverDark,
                          letterSpacing: 1.0,
                        ),
                      ),
                      Text(
                        'Total Complaints: ${filtered.length}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth > 700;
                      final sites = zonal.sites;
                      if (sites.isEmpty) {
                        return Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.silverLight),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.info_outline_rounded,
                                color: AppColors.primary,
                                size: 22,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  widget.emptySitesMessage,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }
                      if (isWide) {
                        final cardWidth = (constraints.maxWidth - 20) / 3;
                        return Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: sites
                              .map(
                                (s) => SizedBox(
                                  width: cardWidth,
                                  child: _buildSiteCard(s.id, s.name, zonal),
                                ),
                              )
                              .toList(),
                        );
                      }
                      return Column(
                        children: [
                          for (int i = 0; i < sites.length; i++) ...[
                            if (i > 0) const SizedBox(height: 8),
                            _buildSiteCard(sites[i].id, sites[i].name, zonal),
                          ],
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),

          // ─── Search & Filters Bar ──────────────────────────────────────────
          SliverToBoxAdapter(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.silverLight),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x0A000000),
                    blurRadius: 4,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
              child: Column(
                children: [
                  TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      hintText: 'Search equipment, problem, category...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      suffixIcon: _searchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                _searchCtrl.clear();
                                zonal.setSearchQuery('');
                              },
                            )
                          : null,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      filled: true,
                      fillColor: AppColors.surfaceSilver,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide:
                            const BorderSide(color: AppColors.silverLight),
                      ),
                    ),
                    onChanged: (val) => zonal.setSearchQuery(val),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _buildFilterChip(
                            'ALL',
                            'All Sites',
                            zonal.filterSiteId == 'ALL',
                            () => zonal.setFilterSite('ALL'),
                          ),
                          ...zonal.sites.map(
                            (site) => _buildFilterChip(
                              site.id,
                              site.id,
                              zonal.filterSiteId == site.id,
                              () => zonal.setFilterSite(site.id),
                            ),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          DropdownButton<String>(
                            value: zonal.filterPriority,
                            isDense: true,
                            underline: const SizedBox.shrink(),
                            borderRadius: BorderRadius.circular(8),
                            items: const [
                              DropdownMenuItem(
                                value: 'ALL',
                                child: Text('Priority: All',
                                    style: TextStyle(fontSize: 12)),
                              ),
                              DropdownMenuItem(
                                value: 'P1 - Critical',
                                child: Text('🔴 P1 - Critical',
                                    style: TextStyle(fontSize: 12)),
                              ),
                              DropdownMenuItem(
                                value: 'P2 - High',
                                child: Text('🟠 P2 - High',
                                    style: TextStyle(fontSize: 12)),
                              ),
                              DropdownMenuItem(
                                value: 'P3 - Medium',
                                child: Text('🟡 P3 - Medium',
                                    style: TextStyle(fontSize: 12)),
                              ),
                              DropdownMenuItem(
                                value: 'P4 - Low',
                                child: Text('⚪ P4 - Low',
                                    style: TextStyle(fontSize: 12)),
                              ),
                            ],
                            onChanged: (val) {
                              if (val != null) zonal.setFilterPriority(val);
                            },
                          ),
                          const SizedBox(width: 8),
                          DropdownButton<String>(
                            value: zonal.filterStatus,
                            isDense: true,
                            underline: const SizedBox.shrink(),
                            borderRadius: BorderRadius.circular(8),
                            items: const [
                              DropdownMenuItem(
                                value: 'ALL',
                                child: Text('Status: All',
                                    style: TextStyle(fontSize: 12)),
                              ),
                              DropdownMenuItem(
                                value: 'Pending',
                                child: Text('⏳ Pending',
                                    style: TextStyle(fontSize: 12)),
                              ),
                              DropdownMenuItem(
                                value: 'In Progress',
                                child: Text('🔧 In Progress',
                                    style: TextStyle(fontSize: 12)),
                              ),
                              DropdownMenuItem(
                                value: 'Completed',
                                child: Text('✅ Completed',
                                    style: TextStyle(fontSize: 12)),
                              ),
                            ],
                            onChanged: (val) {
                              if (val != null) zonal.setFilterStatus(val);
                            },
                          ),
                          if (widget.allowAdd) ...[
                            const SizedBox(width: 6),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 8),
                                visualDensity: VisualDensity.compact,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              icon: const Icon(Icons.add, size: 16),
                              label: const Text(
                                'Add Complaint',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              onPressed: () {
                                if (zonal.sites.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(widget.emptySitesMessage),
                                      backgroundColor: AppColors.warning,
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                  return;
                                }
                                _showAddComplaintDialog(context, zonal);
                              },
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // ─── Complaints List ───────────────────────────────────────────────
          if (zonal.isLoading)
            const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()),
            )
          else if (filtered.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.assignment_turned_in_outlined,
                        size: 54,
                        color: AppColors.silverDark,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'No maintenance complaints match the selected filter.',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 10),
                      TextButton.icon(
                        icon: const Icon(Icons.filter_alt_off),
                        label: const Text('Clear Filters'),
                        onPressed: () {
                          _searchCtrl.clear();
                          zonal.clearFilters();
                        },
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final item = filtered[index];
                    return _buildComplaintCard(item, zonal);
                  },
                  childCount: filtered.length,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(
    String key,
    String label,
    bool isSelected,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : AppColors.surfaceSilver,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.silverLight,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? Colors.white : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }

  Widget _buildSiteCard(String siteId, String siteName, ZonalProvider zonal) {
    final breakdown = zonal.getSiteBreakdown(siteId, siteName);
    final isSelected = zonal.filterSiteId == siteId;

    return InkWell(
      onTap: () {
        if (isSelected) {
          zonal.setFilterSite('ALL');
        } else {
          zonal.setFilterSite(siteId);
        }
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.forestMint.withValues(alpha: 0.3)
              : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.silverLight,
            width: isSelected ? 2 : 1,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x08000000),
              blurRadius: 4,
              offset: Offset(0, 1),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.primaryDark,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    siteId,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                Text(
                  '${breakdown.total} Items',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              siteName,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryDark,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                _buildMiniBadge('Pending', breakdown.pending,
                    const Color(0xFFFEF3C7), const Color(0xFFB45309)),
                _buildMiniBadge('In Progress', breakdown.inProgress,
                    const Color(0xFFE0F2FE), const Color(0xFF0369A1)),
                _buildMiniBadge('Done', breakdown.completed,
                    const Color(0xFFDCFCE7), const Color(0xFF15803D)),
                if (breakdown.critical > 0)
                  _buildMiniBadge('Critical', breakdown.critical,
                      const Color(0xFFFEE2E2), const Color(0xFFB91C1C)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMiniBadge(String label, int count, Color bg, Color text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        '$label: $count',
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          color: text,
        ),
      ),
    );
  }

  Widget _buildComplaintCard(MaintenanceComplaint item, ZonalProvider zonal) {
    Color priorityBg;
    Color priorityColor;
    if (item.isCritical) {
      priorityBg = const Color(0xFFFEE2E2);
      priorityColor = const Color(0xFFB91C1C);
    } else if (item.isHigh) {
      priorityBg = const Color(0xFFFFEDD5);
      priorityColor = const Color(0xFFC2410C);
    } else if (item.isMedium) {
      priorityBg = const Color(0xFFFEF3C7);
      priorityColor = const Color(0xFFB45309);
    } else {
      priorityBg = const Color(0xFFF1F5F9);
      priorityColor = const Color(0xFF475569);
    }

    Color statusBg;
    Color statusColor;
    IconData statusIcon;
    if (item.status == 'Completed') {
      statusBg = const Color(0xFFDCFCE7);
      statusColor = const Color(0xFF15803D);
      statusIcon = Icons.check_circle_rounded;
    } else if (item.status == 'In Progress') {
      statusBg = const Color(0xFFE0F2FE);
      statusColor = const Color(0xFF0369A1);
      statusIcon = Icons.autorenew_rounded;
    } else {
      statusBg = const Color(0xFFFEF3C7);
      statusColor = const Color(0xFFB45309);
      statusIcon = Icons.pending_actions_rounded;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: item.isCritical && item.status != 'Completed'
              ? const Color(0xFFFCA5A5)
              : AppColors.silverLight,
          width: item.isCritical && item.status != 'Completed' ? 1.5 : 1,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  item.siteId,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '#${item.sNo ?? item.id}',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.silverDark,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: priorityBg,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  item.priority,
                  style: TextStyle(
                    color: priorityColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.surfaceSilver,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  item.category,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            item.equipment,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            item.problem,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w400,
              color: AppColors.textSecondary,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 8),
          const Divider(height: 1, color: AppColors.silverLight),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.allowEdit)
                    InkWell(
                      onTap: () =>
                          _showEditComplaintDialog(context, item, zonal),
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceSilver,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.silverLight),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.edit_outlined,
                                size: 14, color: AppColors.primary),
                            SizedBox(width: 5),
                            Text(
                              'Edit',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (widget.allowDelete) ...[
                    if (widget.allowEdit) const SizedBox(width: 8),
                    InkWell(
                      onTap: () =>
                          _confirmDeleteComplaint(context, item, zonal),
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.errorLight,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: AppColors.error.withValues(alpha: 0.35),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.delete_outline_rounded,
                                size: 14, color: AppColors.error),
                            SizedBox(width: 4),
                            Text(
                              'Delete',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.error,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              InkWell(
                onTap: widget.allowEdit
                    ? () => zonal.cycleComplaintStatus(item)
                    : null,
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(6),
                    border:
                        Border.all(color: statusColor.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(statusIcon, size: 14, color: statusColor),
                      const SizedBox(width: 5),
                      Text(
                        item.status,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                        ),
                      ),
                      if (widget.allowEdit) ...[
                        const SizedBox(width: 3),
                        Icon(
                          Icons.sync_alt,
                          size: 12,
                          color: statusColor.withValues(alpha: 0.6),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteComplaint(
    BuildContext context,
    MaintenanceComplaint item,
    ZonalProvider zonal,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 22),
            SizedBox(width: 8),
            Text('Delete Complaint?'),
          ],
        ),
        content: Text(
          'Delete complaint "${item.equipment}" (${item.siteId})?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    try {
      await zonal.deleteComplaint(item.id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Complaint deleted'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to delete: $e'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _showEditComplaintDialog(
    BuildContext context,
    MaintenanceComplaint item,
    ZonalProvider zonal,
  ) {
    final formKey = GlobalKey<FormState>();
    String selectedSite = item.siteId;
    String selectedPriority = item.priority;
    String selectedStatus = item.status;
    final equipCtrl = TextEditingController(text: item.equipment);
    final catCtrl = TextEditingController(text: item.category);
    final probCtrl = TextEditingController(text: item.problem);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.edit_note_rounded,
                  color: AppColors.primary, size: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Edit Complaint #${item.sNo ?? item.id}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 16),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: zonal.sites.any((s) => s.id == selectedSite)
                          ? selectedSite
                          : (zonal.sites.isNotEmpty
                              ? zonal.sites.first.id
                              : null),
                      decoration:
                          InputDecoration(labelText: widget.siteOutletLabel),
                      items: zonal.sites
                          .map(
                            (s) => DropdownMenuItem(
                              value: s.id,
                              child: Text('${s.name} (${s.id})'),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setDialogState(() => selectedSite = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: equipCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Equipment Name *',
                        hintText: 'e.g. 3 HP Air Compressor',
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: catCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Category *',
                        hintText: 'e.g. Electrical & Lighting',
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: selectedPriority,
                      decoration:
                          const InputDecoration(labelText: 'Priority *'),
                      items: const [
                        DropdownMenuItem(
                            value: 'P1 - Critical',
                            child: Text('🔴 P1 - Critical')),
                        DropdownMenuItem(
                            value: 'P2 - High', child: Text('🟠 P2 - High')),
                        DropdownMenuItem(
                            value: 'P3 - Medium',
                            child: Text('🟡 P3 - Medium')),
                        DropdownMenuItem(
                            value: 'P4 - Low', child: Text('⚪ P4 - Low')),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setDialogState(() => selectedPriority = v);
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: selectedStatus,
                      decoration: const InputDecoration(labelText: 'Status *'),
                      items: const [
                        DropdownMenuItem(
                            value: 'Pending', child: Text('⏳ Pending')),
                        DropdownMenuItem(
                            value: 'In Progress',
                            child: Text('🔄 In Progress')),
                        DropdownMenuItem(
                            value: 'Completed', child: Text('✅ Completed')),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setDialogState(() => selectedStatus = v);
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: probCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Problem Description *'),
                      maxLines: 3,
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style:
                  FilledButton.styleFrom(backgroundColor: AppColors.primary),
              onPressed: () async {
                if (formKey.currentState?.validate() != true) return;
                try {
                  await zonal.editComplaint(item.id, {
                    'site_id': selectedSite,
                    'equipment': equipCtrl.text.trim(),
                    'category': catCtrl.text.trim(),
                    'problem': probCtrl.text.trim(),
                    'priority': selectedPriority,
                    'status': selectedStatus,
                  });
                  if (context.mounted) {
                    Navigator.of(ctx).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Complaint updated successfully'),
                        backgroundColor: AppColors.success,
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                          content: Text('Failed: $e'),
                          backgroundColor: AppColors.error),
                    );
                  }
                }
              },
              child: const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddComplaintDialog(BuildContext context, ZonalProvider zonal) {
    final formKey = GlobalKey<FormState>();
    final defaultSiteId = zonal.sites.isNotEmpty ? zonal.sites.first.id : '';
    String selectedSite = zonal.filterSiteId != 'ALL' &&
            zonal.sites.any((s) => s.id == zonal.filterSiteId)
        ? zonal.filterSiteId
        : defaultSiteId;
    String selectedPriority = 'P2 - High';
    final equipCtrl = TextEditingController();
    final catCtrl = TextEditingController(text: 'Forecourt & Dispensing');
    final probCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Add Maintenance Complaint',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        content: SizedBox(
          width: 450,
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: zonal.sites.any((s) => s.id == selectedSite)
                        ? selectedSite
                        : (zonal.sites.isNotEmpty ? zonal.sites.first.id : null),
                    decoration:
                        InputDecoration(labelText: widget.siteOutletLabel),
                    items: zonal.sites
                        .map(
                          (s) => DropdownMenuItem(
                            value: s.id,
                            child: Text('${s.name} (${s.id})'),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => selectedSite = v ?? defaultSiteId,
                    validator: (v) =>
                        v == null || v.isEmpty ? 'Please select a site' : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: equipCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Equipment Name *',
                      hintText: 'e.g. 3 HP Air Compressor',
                    ),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: catCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Category *',
                      hintText: 'e.g. Electrical & Lighting',
                    ),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: selectedPriority,
                    decoration: const InputDecoration(labelText: 'Priority *'),
                    items: const [
                      DropdownMenuItem(
                          value: 'P1 - Critical',
                          child: Text('🔴 P1 - Critical')),
                      DropdownMenuItem(
                          value: 'P2 - High', child: Text('🟠 P2 - High')),
                      DropdownMenuItem(
                          value: 'P3 - Medium', child: Text('🟡 P3 - Medium')),
                      DropdownMenuItem(
                          value: 'P4 - Low', child: Text('⚪ P4 - Low')),
                    ],
                    onChanged: (v) => selectedPriority = v ?? 'P2 - High',
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: probCtrl,
                    decoration: const InputDecoration(
                        labelText: 'Problem Description *'),
                    maxLines: 2,
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () async {
              if (formKey.currentState?.validate() != true) return;
              try {
                await zonal.addComplaint({
                  'site_id': selectedSite,
                  'equipment': equipCtrl.text.trim(),
                  'category': catCtrl.text.trim(),
                  'problem': probCtrl.text.trim(),
                  'priority': selectedPriority,
                  'status': 'Pending',
                });
                if (context.mounted) Navigator.of(ctx).pop();
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content: Text('Failed: $e'),
                        backgroundColor: AppColors.error),
                  );
                }
              }
            },
            child: const Text('Save Complaint'),
          ),
        ],
      ),
    );
  }
}
