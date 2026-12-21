import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/division_tracker_models.dart';
import '../models/user_permissions_model.dart';
import '../providers/auth_provider.dart';
import '../providers/division_provider.dart';
import '../utils/constants.dart';
import 'division_complaint_dialogs.dart';

/// Google Sheet "Site Masters" view hosted under `Admin Menu > Site Masters`.
/// Displays dropdown reference lists and the full searchable/filterable Site Master list.
class MaintenanceSiteMasterView extends StatefulWidget {
  final ValueChanged<String>? onOpenSiteView;

  const MaintenanceSiteMasterView({
    super.key,
    this.onOpenSiteView,
  });

  @override
  State<MaintenanceSiteMasterView> createState() =>
      _MaintenanceSiteMasterViewState();
}

class _MaintenanceSiteMasterViewState extends State<MaintenanceSiteMasterView> {
  final TextEditingController _searchCtrl = TextEditingController();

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
        allowedDivisionSites: auth.profile?.allowedDivisionSites ?? const [],
        notify: false,
      );
      division.initialize();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (!auth.canView(AppTab.adminSites)) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Site Masters is not enabled for your account.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return Consumer<DivisionProvider>(
      builder: (context, division, _) {
        if (division.isLoading && division.snapshot == null) {
          return const Center(child: CircularProgressIndicator());
        }

        if (division.needsSetup && division.snapshot == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.table_view_rounded,
                      size: 40, color: AppColors.primary),
                  const SizedBox(height: 12),
                  const Text(
                    'Google Sheet is not connected yet.',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  if (auth.isAdmin)
                    FilledButton.icon(
                      onPressed: () => showConnectGSheetDialog(context, division),
                      icon: const Icon(Icons.link_rounded, size: 18),
                      label: const Text('Connect Apps Script URL'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                      ),
                    ),
                ],
              ),
            ),
          );
        }

        if (division.error != null && division.snapshot == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline_rounded,
                      size: 40, color: AppColors.error),
                  const SizedBox(height: 10),
                  Text(
                    division.error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () => division.initialize(forceRefresh: true),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        }

        final snap = division.snapshot;
        if (snap == null) {
          return const Center(child: CircularProgressIndicator());
        }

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

        return RefreshIndicator(
          onRefresh: () => division.initialize(forceRefresh: true),
          color: AppColors.primary,
          child: ListView(
            key: const PageStorageKey('settings_site_master'),
            padding: const EdgeInsets.all(14),
            children: [
              Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: AppColors.silverLight),
                ),
                child: ExpansionTile(
                  key: const PageStorageKey('settings_site_master_refs'),
                  title: const Text(
                    'GSheet Dropdown Reference Lists',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Dropdown reference lists for sites and complaints',
                    style: TextStyle(fontSize: 11.5),
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                  children: [
                    _RefListRow('Regions', dd.regions),
                    _RefListRow('Divisions', dd.divisions),
                    _RefListRow('Statuses', dd.statuses),
                    _RefListRow('Departments', dd.departments),
                    _RefListRow('Priorities', dd.priorities),
                    _RefListRow('Brands', dd.brands),
                    _RefListRow('Attended By', dd.attendedByList),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _searchCtrl,
                onChanged: (v) => division.setMasterFilters(searchQuery: v),
                decoration: InputDecoration(
                  hintText:
                      'Search Site Master by site, region, division, in-charge...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 18),
                  filled: true,
                  fillColor: Colors.white,
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppColors.silverLight),
                  ),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 16),
                          onPressed: () {
                            _searchCtrl.clear();
                            division.setMasterFilters(searchQuery: '');
                          },
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _SiteMasterDropdown(
                    value: division.masterRegionFilter,
                    items: ['All', ...dd.regions],
                    prefix: 'Region',
                    onChanged: (v) => division.setMasterFilters(region: v),
                  ),
                  _SiteMasterDropdown(
                    value: division.masterDivisionFilter,
                    items: ['All', ...dd.divisions],
                    prefix: 'Div',
                    onChanged: (v) => division.setMasterFilters(division: v),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'SITE MASTER (${filtered.length} OF ${snap.sites.length})',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryDark,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: 8),
              for (final s in filtered) _buildSiteTile(context, division, s),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSiteTile(
    BuildContext context,
    DivisionProvider division,
    TrackerSite s,
  ) {
    return Card(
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
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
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
              onPressed: () {
                division.openSiteView(site: s.site);
                widget.onOpenSiteView?.call(s.site);
              },
            ),
            IconButton(
              icon: const Icon(Icons.add_circle_outline_rounded,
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
    );
  }
}

class _SiteMasterDropdown extends StatelessWidget {
  final String value;
  final List<String> items;
  final String prefix;
  final ValueChanged<String> onChanged;

  const _SiteMasterDropdown({
    required this.value,
    required this.items,
    required this.prefix,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final safeValue = items.contains(value) ? value : items.first;
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.silverBorder),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: safeValue,
          isDense: true,
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
          items: items
              .map(
                (item) => DropdownMenuItem<String>(
                  value: item,
                  child: Text('$prefix: $item'),
                ),
              )
              .toList(),
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }
}

class _RefListRow extends StatelessWidget {
  final String label;
  final List<String> values;

  const _RefListRow(this.label, this.values);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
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
                  (v) => Chip(
                    label: Text(v, style: const TextStyle(fontSize: 11)),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    backgroundColor: AppColors.surfaceSilver,
                    side: const BorderSide(color: AppColors.silverLight),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }
}
