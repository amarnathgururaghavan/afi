import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/division_tracker_models.dart';
import '../models/managed_site_model.dart';
import '../models/user_permissions_model.dart';
import '../providers/auth_provider.dart';
import '../providers/division_provider.dart';
import '../providers/schedule_provider.dart';
import '../providers/zonal_provider.dart';
import '../utils/constants.dart';
import 'division_complaint_dialogs.dart';

/// Unified "Site Masters" view hosted under `Admin Menu > Site Masters`.
/// Serves as the common base for Schedule sites, Cash Checking outlets, and
/// Divisional Maintenance Tracker. Every site shows Division Name & Zonal Name
/// tags. Only Administrators can add, edit, or remove sites.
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

  void _syncOtherProviders(
    BuildContext context,
    DivisionProvider division,
    AuthProvider auth,
  ) {
    final masters = division.masterSites;
    if (masters.isEmpty) return;
    try {
      Provider.of<ScheduleProvider>(context, listen: false)
          .applyMasterScheduleSites(
        masters
            .where((e) => e.isActive && e.isSchedule)
            .map((e) => e.scheduleName),
      );
    } on ProviderNotFoundException {
      // Optional in isolated widget tests.
    }
    try {
      Provider.of<ZonalProvider>(context, listen: false).applyMasterSites(
        masterSites: masters,
        isAdmin: auth.isAdmin,
        allowedDivisions: auth.profile?.allowedDivisions ?? const [],
        allowedDivisionSites: auth.profile?.allowedDivisionSites ?? const [],
      );
    } on ProviderNotFoundException {
      // Optional in isolated widget tests.
    }
  }

  Future<void> _openSiteFormDialog(
    BuildContext context,
    DivisionProvider division,
    AuthProvider auth, {
    TrackerSite? existingSite,
  }) async {
    final extraZones = <String>{
      ...division.masterSites
          .map((e) => e.zonalName)
          .where((z) => z.isNotEmpty),
      ...?division.snapshot?.sites
          .map((s) => s.zonalName)
          .where((z) => z.isNotEmpty),
      ...?division.snapshot?.zonalDirectory
          .map((z) => z.zone)
          .where((z) => z.isNotEmpty),
    };
    final zoneOptions = allZonalOptions(extraZones);

    final leadByDiv = <String, String>{};
    for (final d in division.snapshot?.divisionsMeta ?? const []) {
      if (d.division.isNotEmpty && d.inCharge.isNotEmpty) {
        leadByDiv[d.division] = d.inCharge;
      }
    }

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _SiteMasterFormDialog(
        division: division,
        existingSite: existingSite,
        zoneOptions: zoneOptions,
        leadByDivision: leadByDiv,
      ),
    );
    if (result == true && context.mounted) {
      _syncOtherProviders(context, division, auth);
    }
  }

  List<TrackerSite> _buildCombinedSites(
    TrackerSnapshot snap,
    DivisionProvider division,
    bool isAdmin,
  ) {
    final combined = List<TrackerSite>.from(snap.sites);
    final seen = combined.map((s) => s.site.trim().toLowerCase()).toSet();
    if (isAdmin) {
      for (final m in division.masterSites) {
        final key = m.name.trim().toLowerCase();
        if (m.isActive && key.isNotEmpty && seen.add(key)) {
          combined.add(m.toTrackerSite());
        }
      }
    }
    return combined;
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

        final allSites = _buildCombinedSites(snap, division, auth.isAdmin);
        final dd = snap.dropdowns;
        final zoneOptions = allZonalOptions([
          ...allSites.map((s) => s.zonalName).where((z) => z.isNotEmpty),
          ...snap.zonalDirectory.map((z) => z.zone).where((z) => z.isNotEmpty),
        ]);
        final divOptions = [
          'All',
          ...{...kAllMaintenanceDivisions, ...dd.divisions},
        ];

        final q = division.masterSearchQuery.trim().toLowerCase();
        final filtered = allSites.where((s) {
          if (division.masterRegionFilter != 'All' &&
              s.region != division.masterRegionFilter) {
            return false;
          }
          if (division.masterDivisionFilter != 'All' &&
              s.division != division.masterDivisionFilter) {
            return false;
          }
          if (division.masterZoneFilter != 'All' &&
              s.zonalName != division.masterZoneFilter) {
            return false;
          }
          if (q.isNotEmpty) {
            return s.site.toLowerCase().contains(q) ||
                s.siteCode.toLowerCase().contains(q) ||
                s.division.toLowerCase().contains(q) ||
                s.zonalName.toLowerCase().contains(q) ||
                s.region.toLowerCase().contains(q) ||
                s.inCharge.toLowerCase().contains(q) ||
                s.area.toLowerCase().contains(q);
          }
          return true;
        }).toList();

        return RefreshIndicator(
          onRefresh: () async {
            await division.initialize(forceRefresh: true);
            if (!context.mounted) return;
            _syncOtherProviders(context, division, auth);
          },
          color: AppColors.primary,
          child: ListView.builder(
            key: const PageStorageKey('settings_site_master'),
            padding: const EdgeInsets.all(14),
            itemCount: 1 + filtered.length,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Admin Add Site Header Bar (visible to Admin ONLY)
                    if (auth.isAdmin) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.silverLight),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.hub_rounded,
                              color: AppColors.primary,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Common base for Schedule, Cash Checking & Maintenance Tracker',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton.icon(
                              onPressed: () =>
                                  _openSiteFormDialog(context, division, auth),
                              icon: const Icon(Icons.add_location_alt_rounded,
                                  size: 16),
                              label: const Text('Add Site'),
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: const BorderSide(color: AppColors.silverLight),
                      ),
                      child: ExpansionTile(
                        key: const PageStorageKey('settings_site_master_refs'),
                        title: const Text(
                          'GSheet Dropdown Reference Lists',
                          style: TextStyle(
                              fontSize: 13.5, fontWeight: FontWeight.w700),
                        ),
                        subtitle: const Text(
                          'Dropdown reference lists for sites and complaints',
                          style: TextStyle(fontSize: 11.5),
                        ),
                        childrenPadding:
                            const EdgeInsets.fromLTRB(14, 0, 14, 14),
                        children: [
                          _RefListRow('Regions', dd.regions),
                          const _RefListRow(
                            'Divisions (8)',
                            kAllMaintenanceDivisions,
                          ),
                          _RefListRow('Zones (7 TN + KA)', zoneOptions),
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
                      onChanged: (v) =>
                          division.setMasterFilters(searchQuery: v),
                      decoration: InputDecoration(
                        hintText:
                            'Search site, code, division, zone, region, in-charge...',
                        prefixIcon: const Icon(Icons.search_rounded, size: 18),
                        filled: true,
                        fillColor: Colors.white,
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide:
                              const BorderSide(color: AppColors.silverLight),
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
                          onChanged: (v) =>
                              division.setMasterFilters(region: v),
                        ),
                        _SiteMasterDropdown(
                          value: division.masterDivisionFilter,
                          items: divOptions,
                          prefix: 'Div',
                          onChanged: (v) =>
                              division.setMasterFilters(division: v),
                        ),
                        _SiteMasterDropdown(
                          value: division.masterZoneFilter,
                          items: ['All', ...zoneOptions],
                          prefix: 'Zone',
                          onChanged: (v) => division.setMasterFilters(zone: v),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'SITE MASTER (${filtered.length} OF ${allSites.length})',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDark,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                );
              }
              return _buildSiteTile(
                context,
                division,
                auth,
                filtered[index - 1],
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildSiteTile(
    BuildContext context,
    DivisionProvider division,
    AuthProvider auth,
    TrackerSite s,
  ) {
    final divLabel = s.division.isNotEmpty ? s.division : 'No Division';
    final zoneLabel = s.zonalName.isNotEmpty ? s.zonalName : 'No Zone';
    final metaParts = <String>[
      if (s.region.isNotEmpty) s.region,
      if (s.area.isNotEmpty) s.area,
      if (s.inCharge.isNotEmpty) s.inCharge,
    ];

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: AppColors.silverLight),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        child: Row(
          children: [
            CircleAvatar(
              radius: 16,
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
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          s.site,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (s.siteCode.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Text(
                          s.siteCode,
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.silverDark,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _SiteTagPill(
                        icon: Icons.domain_rounded,
                        label: divLabel,
                        color: s.division.isNotEmpty
                            ? AppColors.primary
                            : AppColors.silverDark,
                      ),
                      _SiteTagPill(
                        icon: Icons.map_outlined,
                        label: zoneLabel,
                        color: s.zonalName.isNotEmpty
                            ? const Color(0xFF0F766E)
                            : AppColors.silverDark,
                      ),
                      if (!s.isMaintenance && !s.isCashChecking)
                        const _SiteTagPill(
                          icon: Icons.calendar_today_rounded,
                          label: 'Schedule Only',
                          color: Color(0xFFB45309),
                        ),
                    ],
                  ),
                  if (metaParts.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      metaParts.join(' • '),
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            if (auth.isAdmin)
              IconButton(
                icon: Icon(
                  Icons.edit_outlined,
                  size: 18,
                  color: AppColors.primary,
                ),
                tooltip: 'Edit Site',
                visualDensity: VisualDensity.compact,
                onPressed: () => _openSiteFormDialog(
                  context,
                  division,
                  auth,
                  existingSite: s,
                ),
              ),
            if (s.isMaintenance)
              IconButton(
                icon: Icon(Icons.visibility_outlined,
                    size: 18, color: AppColors.primary),
                tooltip: 'Open Site View',
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  division.openSiteView(site: s.site);
                  widget.onOpenSiteView?.call(s.site);
                },
              ),
            if (s.isMaintenance &&
                auth.canEdit(AppTab.divisionComplaints) &&
                division.canMutateDivision(s.division))
              IconButton(
                icon: const Icon(Icons.add_circle_outline_rounded,
                    size: 19, color: AppColors.success),
                tooltip: 'Log Complaint',
                visualDensity: VisualDensity.compact,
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

class _SiteTagPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _SiteTagPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11.5, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _SiteMasterFormDialog extends StatefulWidget {
  final DivisionProvider division;
  final TrackerSite? existingSite;
  final List<String> zoneOptions;
  final Map<String, String> leadByDivision;

  const _SiteMasterFormDialog({
    required this.division,
    this.existingSite,
    required this.zoneOptions,
    required this.leadByDivision,
  });

  @override
  State<_SiteMasterFormDialog> createState() => _SiteMasterFormDialogState();
}

class _SiteMasterFormDialogState extends State<_SiteMasterFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _codeCtrl;
  late final TextEditingController _areaCtrl;
  late final TextEditingController _inChargeCtrl;

  late String _divisionName;
  late String _zonalName;
  late String _region;
  late bool _isSchedule;
  late bool _isCashChecking;
  late bool _isMaintenance;
  bool _codeManuallyEdited = false;
  bool _saving = false;
  String? _error;

  bool get _isEditing => widget.existingSite != null;

  @override
  void initState() {
    super.initState();
    final ex = widget.existingSite;
    _nameCtrl = TextEditingController(text: ex?.site ?? '');
    _codeCtrl = TextEditingController(
      text: ex != null && ex.siteCode.isNotEmpty
          ? ex.siteCode
          : (ex != null ? ManagedSite.suggestCode(ex.site) : ''),
    );
    _areaCtrl = TextEditingController(text: ex?.area ?? '');
    _inChargeCtrl = TextEditingController(text: ex?.inCharge ?? '');
    _divisionName = ex?.division.isNotEmpty == true
        ? ex!.division
        : kAllMaintenanceDivisions.first;
    _zonalName = ex?.zonalName.isNotEmpty == true
        ? ex!.zonalName
        : kAllZonalNames.first;
    _region = ex?.region.isNotEmpty == true
        ? ex!.region
        : inferRegionFromDivisionOrZone(
            division: _divisionName,
            zone: _zonalName,
          );
    _isSchedule = ex?.isSchedule ?? true;
    _isCashChecking = ex?.isCashChecking ?? true;
    _isMaintenance = ex?.isMaintenance ?? true;
    _codeManuallyEdited = _isEditing;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _areaCtrl.dispose();
    _inChargeCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    final name = _nameCtrl.text.trim();
    final div = _divisionName == 'Unassigned' ? '' : _divisionName;
    final zone = _zonalName == 'None' ? '' : _zonalName;
    final code = _codeCtrl.text.trim().isNotEmpty
        ? _codeCtrl.text.trim().toUpperCase()
        : ManagedSite.suggestCode(name);

    try {
      if (_isEditing) {
        await widget.division.updateMasterSite(
          id: widget.existingSite!.dbId,
          name: name,
          divisionName: div,
          zonalName: zone,
          siteCode: code,
          scheduleName: widget.existingSite!.scheduleName.isNotEmpty
              ? widget.existingSite!.scheduleName
              : name.toUpperCase(),
          region: _region,
          area: _areaCtrl.text.trim(),
          inCharge: _inChargeCtrl.text.trim(),
          isSchedule: _isSchedule,
          isCashChecking: _isCashChecking,
          isMaintenance: _isMaintenance,
        );
      } else {
        await widget.division.addMasterSite(
          name: name,
          divisionName: div,
          zonalName: zone,
          siteCode: code,
          scheduleName: name.toUpperCase(),
          region: _region,
          area: _areaCtrl.text.trim(),
          inCharge: _inChargeCtrl.text.trim(),
          isSchedule: _isSchedule,
          isCashChecking: _isCashChecking,
          isMaintenance: _isMaintenance,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  Future<void> _confirmRemove() async {
    final ex = widget.existingSite;
    if (ex == null || ex.dbId.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Site?'),
        content: Text(
          'Deactivate "${ex.site}" from Site Master? Existing cash verification and complaint history will be preserved.',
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
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.division.deleteMasterSite(ex.dbId);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final divisionChoices = [
      ...kAllMaintenanceDivisions,
      'Unassigned',
    ];
    final zoneChoices = [
      ...widget.zoneOptions,
      'None',
    ];
    final safeDiv =
        divisionChoices.contains(_divisionName) ? _divisionName : 'Unassigned';
    final safeZone =
        zoneChoices.contains(_zonalName) ? _zonalName : 'None';

    return AlertDialog(
      title: Text(_isEditing ? 'Edit Site' : 'Add New Site'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.errorLight,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _error!,
                      style: const TextStyle(
                        color: AppColors.error,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                TextFormField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Site Name *',
                    hintText: 'e.g. Tambaram East',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Site Name is required' : null,
                  onChanged: (v) {
                    if (!_codeManuallyEdited) {
                      _codeCtrl.text = ManagedSite.suggestCode(v);
                    }
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey('sm_div_$safeDiv'),
                  initialValue: safeDiv,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Division Name *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: divisionChoices
                      .map(
                        (d) => DropdownMenuItem<String>(
                          value: d,
                          child: Text(d),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val == null) return;
                    setState(() {
                      _divisionName = val;
                      if (val != 'Unassigned') {
                        _region = inferRegionFromDivisionOrZone(
                          division: val,
                          zone: _zonalName == 'None' ? '' : _zonalName,
                        );
                        if (_inChargeCtrl.text.trim().isEmpty &&
                            widget.leadByDivision[val] != null) {
                          _inChargeCtrl.text = widget.leadByDivision[val]!;
                        }
                      }
                    });
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey('sm_zone_$safeZone'),
                  initialValue: safeZone,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Zonal Name *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: zoneChoices
                      .map(
                        (z) => DropdownMenuItem<String>(
                          value: z,
                          child: Text(z),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val == null) return;
                    setState(() {
                      _zonalName = val;
                      if (val != 'None' && _divisionName == 'Unassigned') {
                        _region = inferRegionFromDivisionOrZone(
                          division: '',
                          zone: val,
                        );
                      }
                    });
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _codeCtrl,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          labelText: 'Site Code',
                          hintText: 'Auto',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (_) => _codeManuallyEdited = true,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: ValueKey('sm_reg_$_region'),
                        isExpanded: true,
                        initialValue: const [
                          'Tamil Nadu',
                          'Karnataka',
                          'Telangana',
                        ].contains(_region)
                            ? _region
                            : 'Tamil Nadu',
                        decoration: const InputDecoration(
                          labelText: 'Region',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: const [
                          'Tamil Nadu',
                          'Karnataka',
                          'Telangana',
                        ]
                            .map(
                              (r) => DropdownMenuItem<String>(
                                value: r,
                                child: Text(
                                  r,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _region = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _areaCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Area',
                          hintText: 'e.g. Chennai',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _inChargeCtrl,
                        decoration: const InputDecoration(
                          labelText: 'In-Charge',
                          hintText: 'Optional',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'Show this site in:',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
                Wrap(
                  spacing: 6,
                  children: [
                    FilterChip(
                      label: const Text('Schedule', style: TextStyle(fontSize: 11.5)),
                      selected: _isSchedule,
                      onSelected: (v) => setState(() => _isSchedule = v),
                      visualDensity: VisualDensity.compact,
                    ),
                    FilterChip(
                      label: const Text('Cash Checking',
                          style: TextStyle(fontSize: 11.5)),
                      selected: _isCashChecking,
                      onSelected: (v) => setState(() => _isCashChecking = v),
                      visualDensity: VisualDensity.compact,
                    ),
                    FilterChip(
                      label: const Text('Maintenance Tracker',
                          style: TextStyle(fontSize: 11.5)),
                      selected: _isMaintenance,
                      onSelected: (v) => setState(() => _isMaintenance = v),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        if (_isEditing && widget.existingSite!.dbId.isNotEmpty)
          TextButton(
            onPressed: _saving ? null : _confirmRemove,
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Remove'),
          ),
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(_isEditing ? 'Save Changes' : 'Add Site'),
        ),
      ],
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
