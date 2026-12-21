import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/division_tracker_models.dart';
import '../providers/division_provider.dart';
import '../services/division_maintenance_service.dart';
import '../utils/constants.dart';

/// Shared complaint card used in both Site View and Complaint Log.
class TrackerComplaintCard extends StatelessWidget {
  final TrackerComplaint complaint;
  final bool canEdit;
  final bool canDelete;
  final bool readOnlyBadge;
  final VoidCallback? onUpdate;
  final VoidCallback? onDelete;

  const TrackerComplaintCard({
    super.key,
    required this.complaint,
    this.canEdit = false,
    this.canDelete = false,
    this.readOnlyBadge = false,
    this.onUpdate,
    this.onDelete,
  });

  Color _statusColor(String status) {
    switch (status) {
      case 'Open':
        return AppColors.error;
      case 'In Progress':
        return AppColors.warning;
      case 'Spare Pending':
        return const Color(0xFF7C3AED);
      case 'Closed':
        return AppColors.success;
      default:
        return AppColors.silverDark;
    }
  }

  Color _priorityColor(String priority) {
    switch (priority) {
      case 'Critical':
        return const Color(0xFFB91C1C);
      case 'High':
        return const Color(0xFFD97706);
      case 'Medium':
        return const Color(0xFF2563EB);
      case 'Low':
        return const Color(0xFF475569);
      default:
        return AppColors.silverDark;
    }
  }

  @override
  Widget build(BuildContext context) {
    final stColor = _statusColor(complaint.status);
    final prColor = _priorityColor(complaint.priority);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.silverLight),
        boxShadow: const [
          BoxShadow(
            color: Color(0x07000000),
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
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  complaint.id.isEmpty ? 'NO ID' : complaint.id,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: stColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: stColor.withValues(alpha: 0.35)),
                ),
                child: Text(
                  complaint.status,
                  style: TextStyle(
                    color: stColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: prColor.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  complaint.priority,
                  style: TextStyle(
                    color: prColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Spacer(),
              if (complaint.date.isNotEmpty)
                Text(
                  complaint.date,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            complaint.site,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            [
              if (complaint.region.isNotEmpty) complaint.region,
              if (complaint.division.isNotEmpty) complaint.division,
              if (complaint.inCharge.isNotEmpty)
                'In-Charge: ${complaint.inCharge}',
            ].join(' • '),
            style: const TextStyle(
              fontSize: 11.5,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            complaint.description,
            style: const TextStyle(
              fontSize: 13.5,
              color: AppColors.textPrimary,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (complaint.department.isNotEmpty)
                _MetaTag(icon: Icons.build_outlined, label: complaint.department),
              if (complaint.brand.isNotEmpty)
                _MetaTag(icon: Icons.label_outline, label: complaint.brand),
              if (complaint.attendedBy.isNotEmpty)
                _MetaTag(
                  icon: Icons.engineering_outlined,
                  label: 'Attended: ${complaint.attendedBy}',
                ),
              if (complaint.spareReq.isNotEmpty)
                _MetaTag(
                  icon: Icons.inventory_2_outlined,
                  label: 'Spare Req: ${complaint.spareReq}',
                ),
              if (complaint.spareUsed.isNotEmpty)
                _MetaTag(
                  icon: Icons.handyman_outlined,
                  label: 'Used: ${complaint.spareUsed}',
                ),
              if (complaint.completedDate.isNotEmpty)
                _MetaTag(
                  icon: Icons.event_available_outlined,
                  label: 'Completed: ${complaint.completedDate}',
                ),
              if (complaint.closedBy.isNotEmpty)
                _MetaTag(
                  icon: Icons.verified_user_outlined,
                  label: 'Closed by: ${complaint.closedBy}',
                ),
              if (complaint.amountSpent != null && complaint.amountSpent! > 0)
                _MetaTag(
                  icon: Icons.currency_rupee_rounded,
                  label: complaint.amountSpent!.toStringAsFixed(0),
                ),
            ],
          ),
          if (complaint.remarks.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Remarks: ${complaint.remarks}',
              style: const TextStyle(
                fontSize: 12,
                fontStyle: FontStyle.italic,
                color: AppColors.textSecondary,
              ),
            ),
          ],
          if (canEdit || canDelete) ...[
            const Divider(height: 16, color: AppColors.silverLight),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (canEdit && onUpdate != null)
                  FilledButton.tonalIcon(
                    onPressed: onUpdate,
                    icon: const Icon(Icons.edit_note_rounded, size: 16),
                    label: const Text('Update / Close'),
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      backgroundColor: AppColors.forestMint,
                      foregroundColor: AppColors.primaryDark,
                    ),
                  ),
                if (canEdit && canDelete) const SizedBox(width: 8),
                if (canDelete && onDelete != null)
                  IconButton(
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: AppColors.error,
                      size: 20,
                    ),
                    tooltip: 'Delete Complaint',
                    visualDensity: VisualDensity.compact,
                    onPressed: onDelete,
                  ),
              ],
            ),
          ] else if (readOnlyBadge) ...[
            const Divider(height: 16, color: AppColors.silverLight),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSilver,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.silverBorder),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.visibility_outlined,
                        size: 13,
                        color: AppColors.textSecondary,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'View Only (Zonal)',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MetaTag extends StatelessWidget {
  final IconData icon;
  final String label;

  const _MetaTag({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.surfaceSilver,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.silverLight),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: AppColors.silverDark),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dialog mirroring `ComplaintForm.html` — logs a new complaint directly to Google Sheets.
Future<void> showLogComplaintDialog(
  BuildContext context,
  DivisionProvider provider, {
  String? initialSite,
}) async {
  final snap = provider.snapshot;
  final writableSites = snap == null
      ? const <TrackerSite>[]
      : snap.sites
          .where((s) => provider.canMutateDivision(s.division))
          .toList();
  if (snap == null || writableSites.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'No editable division sites available. Assigned zonal sites are view-only.',
        ),
        backgroundColor: AppColors.error,
      ),
    );
    return;
  }
  final messenger = ScaffoldMessenger.of(context);
  await showDialog<void>(
    context: context,
    builder: (_) => _LogComplaintDialog(
      provider: provider,
      snap: snap,
      writableSites: writableSites,
      messenger: messenger,
      initialSite: initialSite,
    ),
  );
}

class _LogComplaintDialog extends StatefulWidget {
  final DivisionProvider provider;
  final TrackerSnapshot snap;
  final List<TrackerSite> writableSites;
  final ScaffoldMessengerState messenger;
  final String? initialSite;

  const _LogComplaintDialog({
    required this.provider,
    required this.snap,
    required this.writableSites,
    required this.messenger,
    this.initialSite,
  });

  @override
  State<_LogComplaintDialog> createState() => _LogComplaintDialogState();
}

class _LogComplaintDialogState extends State<_LogComplaintDialog> {
  late final List<String> regions;
  late String selectedRegion;
  late String selectedDivision;
  late String selectedSite;
  late final List<String> initialStatuses;
  late String selectedStatus;
  late String selectedDepartment;
  late String selectedPriority;
  String selectedBrand = '';
  String selectedAttendedBy = '';

  late final TextEditingController dateCtrl;
  late final TextEditingController descCtrl;
  late final TextEditingController spareReqCtrl;
  late final TextEditingController remarksCtrl;

  final formKey = GlobalKey<FormState>();
  bool isSubmitting = false;
  String? dialogError;

  TrackerSnapshot get snap => widget.snap;
  TrackerDropdowns get dropdowns => snap.dropdowns;
  DivisionProvider get provider => widget.provider;

  @override
  void initState() {
    super.initState();
    regions = widget.writableSites
        .map((s) => s.region)
        .where((r) => r.isNotEmpty)
        .toSet()
        .toList();
    if (regions.isEmpty) regions.addAll(dropdowns.regions);

    TrackerSite? prefillSite;
    if (widget.initialSite != null) {
      final candidate = widget.initialSite!.trim().toLowerCase();
      for (final s in widget.writableSites) {
        if (s.site.toLowerCase() == candidate) {
          prefillSite = s;
          break;
        }
      }
    }
    prefillSite ??= widget.writableSites.first;

    selectedRegion =
        prefillSite.region.isNotEmpty ? prefillSite.region : regions.first;
    selectedDivision = prefillSite.division;
    selectedSite = prefillSite.site;

    initialStatuses = dropdowns.statuses.where((s) => s != 'Closed').toList();
    selectedStatus =
        initialStatuses.contains('Open') ? 'Open' : initialStatuses.first;
    selectedDepartment = dropdowns.departments.first;
    selectedPriority = dropdowns.priorities.contains('Medium')
        ? 'Medium'
        : dropdowns.priorities.first;

    dateCtrl = TextEditingController(
      text: DateFormat('yyyy-MM-dd').format(DateTime.now()),
    );
    descCtrl = TextEditingController();
    spareReqCtrl = TextEditingController();
    remarksCtrl = TextEditingController();
  }

  @override
  void dispose() {
    dateCtrl.dispose();
    descCtrl.dispose();
    spareReqCtrl.dispose();
    remarksCtrl.dispose();
    super.dispose();
  }

  void setModalState(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  List<String> divisionsFor(String region) {
    final divs = widget.writableSites
        .where((s) => s.region == region)
        .map((s) => s.division)
        .where((d) => d.isNotEmpty)
        .toSet()
        .toList();
    if (divs.isEmpty && region == 'Telangana') return ['Division 8'];
    return divs;
  }

  List<String> sitesFor(String region, String division) {
    return widget.writableSites
        .where((s) => s.region == region && s.division == division)
        .map((s) => s.site)
        .toList();
  }

  @override
  Widget build(BuildContext ctx) {
    final dialogCtx = ctx;
    final divisionList = divisionsFor(selectedRegion);
    if (!divisionList.contains(selectedDivision)) {
      selectedDivision = divisionList.isNotEmpty ? divisionList.first : '';
    }
    final siteList = sitesFor(selectedRegion, selectedDivision);
    if (!siteList.contains(selectedSite)) {
      selectedSite = siteList.isNotEmpty ? siteList.first : '';
    }
    final siteMeta =
        selectedSite.isNotEmpty ? snap.findSiteByName(selectedSite) : null;

    return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: AppColors.silverLight),
            ),
            titlePadding: EdgeInsets.zero,
            title: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(14),
                ),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'LOG MAINTENANCE COMPLAINT',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      snap.nextId,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            content: SizedBox(
              width: 520,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              key: ValueKey('log_reg_$selectedRegion'),
                              initialValue: selectedRegion,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: '1. Region',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                              items: regions
                                  .map(
                                    (r) => DropdownMenuItem(
                                      value: r,
                                      child: Text(r,
                                          overflow: TextOverflow.ellipsis),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val == null) return;
                                setModalState(() {
                                  selectedRegion = val;
                                  final divs = divisionsFor(val);
                                  selectedDivision =
                                      divs.isNotEmpty ? divs.first : '';
                                  final sites =
                                      sitesFor(val, selectedDivision);
                                  selectedSite =
                                      sites.isNotEmpty ? sites.first : '';
                                });
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              key: ValueKey('log_div_$selectedDivision'),
                              initialValue: selectedDivision.isNotEmpty
                                  ? selectedDivision
                                  : null,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: '2. Division',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                              items: divisionList
                                  .map(
                                    (d) => DropdownMenuItem(
                                      value: d,
                                      child: Text(d,
                                          overflow: TextOverflow.ellipsis),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val == null) return;
                                setModalState(() {
                                  selectedDivision = val;
                                  final sites = sitesFor(selectedRegion, val);
                                  selectedSite =
                                      sites.isNotEmpty ? sites.first : '';
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              key: ValueKey('log_site_$selectedSite'),
                              initialValue:
                                  selectedSite.isNotEmpty ? selectedSite : null,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: '3. Site *',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                              items: siteList
                                  .map(
                                    (s) => DropdownMenuItem(
                                      value: s,
                                      child: Text(s,
                                          overflow: TextOverflow.ellipsis),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val == null) return;
                                setModalState(() => selectedSite = val);
                              },
                              validator: (val) => (val == null || val.isEmpty)
                                  ? 'Site required'
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: dateCtrl,
                              readOnly: true,
                              decoration: const InputDecoration(
                                labelText: 'Complaint Date',
                                isDense: true,
                                suffixIcon:
                                    Icon(Icons.calendar_today_outlined, size: 16),
                                border: OutlineInputBorder(),
                              ),
                              onTap: () async {
                                final current =
                                    DateTime.tryParse(dateCtrl.text) ??
                                        DateTime.now();
                                final picked = await showDatePicker(
                                  context: dialogCtx,
                                  initialDate: current,
                                  firstDate: DateTime(2024),
                                  lastDate: DateTime(2030),
                                );
                                if (picked != null) {
                                  setModalState(() {
                                    dateCtrl.text =
                                        DateFormat('yyyy-MM-dd').format(picked);
                                  });
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: AppColors.forestMint,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.silverLight),
                        ),
                        child: Text(
                          siteMeta != null
                              ? '${siteMeta.region}  |  ${siteMeta.division} (${siteMeta.area})  |  In-Charge: ${siteMeta.inCharge}'
                              : 'Select a site with assigned In-Charge',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: selectedDepartment,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Department',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                              items: dropdowns.departments
                                  .map(
                                    (d) => DropdownMenuItem(
                                      value: d,
                                      child: Text(d,
                                          overflow: TextOverflow.ellipsis),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setModalState(() => selectedDepartment = v);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: selectedPriority,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Priority',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                              items: dropdowns.priorities
                                  .map(
                                    (p) => DropdownMenuItem(
                                      value: p,
                                      child: Text(p,
                                          overflow: TextOverflow.ellipsis),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setModalState(() => selectedPriority = v);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: selectedBrand,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Brand (Optional)',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                              items: [
                                const DropdownMenuItem(
                                    value: '', child: Text('-- Select --')),
                                ...dropdowns.brands.map(
                                  (b) => DropdownMenuItem(
                                    value: b,
                                    child: Text(b,
                                        overflow: TextOverflow.ellipsis),
                                  ),
                                ),
                              ],
                              onChanged: (v) =>
                                  setModalState(() => selectedBrand = v ?? ''),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: selectedStatus,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Initial Status',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                              items: initialStatuses
                                  .map(
                                    (s) => DropdownMenuItem(
                                      value: s,
                                      child: Text(s,
                                          overflow: TextOverflow.ellipsis),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setModalState(() => selectedStatus = v);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: descCtrl,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Complaint Description *',
                          hintText:
                              'Describe the issue clearly (e.g., Nozzle A2 switch not working)...',
                          border: OutlineInputBorder(),
                        ),
                        validator: (val) =>
                            (val == null || val.trim().isEmpty)
                                ? 'Please enter a Complaint Description.'
                                : null,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: spareReqCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Spare Requirements',
                                hintText: 'e.g., Switch 1 no',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: selectedAttendedBy,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Assigned / Attended By',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                              items: [
                                const DropdownMenuItem(
                                    value: '',
                                    child: Text('-- Unassigned --')),
                                ...dropdowns.attendedByList.map(
                                  (a) => DropdownMenuItem(
                                    value: a,
                                    child: Text(a,
                                        overflow: TextOverflow.ellipsis),
                                  ),
                                ),
                              ],
                              onChanged: (v) => setModalState(
                                  () => selectedAttendedBy = v ?? ''),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: remarksCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Remarks',
                          hintText: 'Optional initial notes',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                      if (dialogError != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          dialogError!,
                          style: const TextStyle(
                            color: AppColors.error,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSubmitting ? null : () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton.icon(
                onPressed: isSubmitting || siteList.isEmpty
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        setModalState(() {
                          isSubmitting = true;
                          dialogError = null;
                        });
                        final nav = Navigator.of(ctx);
                        try {
                          final created = await provider.addComplaint({
                            'site': selectedSite,
                            'complaintDate': dateCtrl.text.trim(),
                            'brand': selectedBrand,
                            'department': selectedDepartment,
                            'priority': selectedPriority,
                            'status': selectedStatus,
                            'description': descCtrl.text.trim(),
                            'spareReq': spareReqCtrl.text.trim(),
                            'attendedBy': selectedAttendedBy,
                            'remarks': remarksCtrl.text.trim(),
                          });
                          nav.pop();
                          widget.messenger.showSnackBar(
                            SnackBar(
                              content: Text(
                                'Saved ${created.id} for ${created.site} to Google Sheet!',
                              ),
                              backgroundColor: AppColors.success,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        } catch (e) {
                          setModalState(() {
                            isSubmitting = false;
                            dialogError =
                                e.toString().replaceAll('Exception: ', '');
                          });
                        }
                      },
                icon: isSubmitting
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send_rounded, size: 16),
                label: Text(isSubmitting ? 'Saving...' : 'Submit Complaint'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          );
  }
}

/// Dialog mirroring `UpdateForm.html` — updates or closes an existing Google Sheet complaint.
Future<void> showUpdateComplaintDialog(
  BuildContext context,
  DivisionProvider provider,
  TrackerComplaint complaint,
) async {
  final messenger = ScaffoldMessenger.of(context);
  await showDialog<void>(
    context: context,
    builder: (_) => _UpdateComplaintDialog(
      provider: provider,
      complaint: complaint,
      messenger: messenger,
    ),
  );
}

class _UpdateComplaintDialog extends StatefulWidget {
  final DivisionProvider provider;
  final TrackerComplaint complaint;
  final ScaffoldMessengerState messenger;

  const _UpdateComplaintDialog({
    required this.provider,
    required this.complaint,
    required this.messenger,
  });

  @override
  State<_UpdateComplaintDialog> createState() => _UpdateComplaintDialogState();
}

class _UpdateComplaintDialogState extends State<_UpdateComplaintDialog> {
  late final TrackerDropdowns dropdowns;
  late final List<String> statusChoices;
  late String selectedStatus;
  late final TextEditingController completedCtrl;
  late final TextEditingController spareReqCtrl;
  late final TextEditingController spareUsedCtrl;
  late final TextEditingController attendedCtrl;
  late final TextEditingController closedByCtrl;
  late final TextEditingController amountCtrl;
  late final TextEditingController remarksCtrl;
  late final TextEditingController descCtrl;
  late String selectedPriority;

  bool isSubmitting = false;
  String? dialogError;

  DivisionProvider get provider => widget.provider;
  TrackerComplaint get complaint => widget.complaint;

  @override
  void initState() {
    super.initState();
    final snap = provider.snapshot;
    dropdowns = snap?.dropdowns ?? const TrackerDropdowns();
    statusChoices = dropdowns.statuses.toList();
    if (!statusChoices.contains(complaint.status)) {
      statusChoices.add(complaint.status);
    }

    selectedStatus = complaint.status;
    completedCtrl = TextEditingController(text: complaint.completedDate);
    spareReqCtrl = TextEditingController(text: complaint.spareReq);
    spareUsedCtrl = TextEditingController(text: complaint.spareUsed);
    attendedCtrl = TextEditingController(text: complaint.attendedBy);
    closedByCtrl = TextEditingController(text: complaint.closedBy);
    amountCtrl = TextEditingController(
      text: complaint.amountSpent != null
          ? complaint.amountSpent!.toStringAsFixed(0)
          : '',
    );
    remarksCtrl = TextEditingController(text: complaint.remarks);
    descCtrl = TextEditingController(text: complaint.description);
    selectedPriority = dropdowns.priorities.contains(complaint.priority)
        ? complaint.priority
        : dropdowns.priorities.first;
  }

  @override
  void dispose() {
    completedCtrl.dispose();
    spareReqCtrl.dispose();
    spareUsedCtrl.dispose();
    attendedCtrl.dispose();
    closedByCtrl.dispose();
    amountCtrl.dispose();
    remarksCtrl.dispose();
    descCtrl.dispose();
    super.dispose();
  }

  void setModalState(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  @override
  Widget build(BuildContext ctx) {
    final dialogCtx = ctx;
    return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppColors.silverLight),
          ),
          titlePadding: EdgeInsets.zero,
          title: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: const BoxDecoration(
              color: Color(0xFF1E293B),
              borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'UPDATE / CLOSE COMPLAINT',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    complaint.id,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSilver,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.silverLight),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${complaint.id}  •  ${complaint.site}  •  Date: ${complaint.date}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${complaint.region} · ${complaint.division} · In-Charge: ${complaint.inCharge} · Dept: ${complaint.department}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          key: ValueKey('upd_status_$selectedStatus'),
                          initialValue: selectedStatus,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Status',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                          items: statusChoices
                              .map(
                                (st) => DropdownMenuItem(
                                  value: st,
                                  child: Text(st),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val == null) return;
                            setModalState(() {
                              selectedStatus = val;
                              if (val == 'Closed' &&
                                  completedCtrl.text.trim().isEmpty) {
                                completedCtrl.text = DateFormat('yyyy-MM-dd')
                                    .format(DateTime.now());
                              }
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: completedCtrl,
                          readOnly: true,
                          decoration: InputDecoration(
                            labelText: 'Date of Completion',
                            isDense: true,
                            border: const OutlineInputBorder(),
                            suffixIcon: completedCtrl.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear, size: 16),
                                    onPressed: () =>
                                        setModalState(() => completedCtrl.clear()),
                                  )
                                : const Icon(Icons.calendar_today_outlined,
                                    size: 16),
                          ),
                          onTap: () async {
                            final current =
                                DateTime.tryParse(completedCtrl.text) ??
                                    DateTime.now();
                            final picked = await showDatePicker(
                              context: dialogCtx,
                              initialDate: current,
                              firstDate: DateTime(2024),
                              lastDate: DateTime(2030),
                            );
                            if (picked != null) {
                              setModalState(() {
                                completedCtrl.text =
                                    DateFormat('yyyy-MM-dd').format(picked);
                              });
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: spareReqCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Spare Requirements',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: spareUsedCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Spare Used',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: attendedCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Attended By',
                            hintText: 'Technician / Engineer',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: closedByCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Closed By',
                            hintText: 'Engineer / Vendor Name',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: amountCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Amount Spent (₹)',
                            hintText: '0',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          key: ValueKey('upd_prio_$selectedPriority'),
                          initialValue: selectedPriority,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Priority',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                          items: dropdowns.priorities
                              .map(
                                (p) => DropdownMenuItem(
                                  value: p,
                                  child: Text(p),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setModalState(() => selectedPriority = v);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: descCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Complaint Description',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: remarksCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Remarks',
                      hintText: 'Work done / status notes',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (dialogError != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      dialogError!,
                      style: const TextStyle(
                        color: AppColors.error,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSubmitting ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: isSubmitting
                  ? null
                  : () async {
                      setModalState(() {
                        isSubmitting = true;
                        dialogError = null;
                      });
                      final nav = Navigator.of(ctx);
                      try {
                        final updated = await provider.updateComplaint({
                          if (complaint.row > 0) 'row': complaint.row,
                          'id': complaint.id,
                          'priority': selectedPriority,
                          'description': descCtrl.text.trim(),
                          'status': selectedStatus,
                          'completedDate': completedCtrl.text.trim(),
                          'spareReq': spareReqCtrl.text.trim(),
                          'spareUsed': spareUsedCtrl.text.trim(),
                          'attendedBy': attendedCtrl.text.trim(),
                          'closedBy': closedByCtrl.text.trim(),
                          'amountSpent': amountCtrl.text.trim(),
                          'remarks': remarksCtrl.text.trim(),
                        });
                        nav.pop();
                        widget.messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              'Updated ${updated.id} -> ${updated.status} in Google Sheet.',
                            ),
                            backgroundColor: AppColors.success,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      } catch (e) {
                        setModalState(() {
                          isSubmitting = false;
                          dialogError =
                              e.toString().replaceAll('Exception: ', '');
                        });
                      }
                    },
              icon: isSubmitting
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save_rounded, size: 16),
              label: Text(isSubmitting ? 'Updating...' : 'Save Update'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.success,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        );
  }
}

/// Admin dialog to connect or update the Google Apps Script Web App URL.
Future<void> showConnectGSheetDialog(
  BuildContext context,
  DivisionProvider provider,
) async {
  final messenger = ScaffoldMessenger.of(context);
  await showDialog<void>(
    context: context,
    builder: (_) => _ConnectGSheetDialog(
      provider: provider,
      messenger: messenger,
    ),
  );
}

class _ConnectGSheetDialog extends StatefulWidget {
  final DivisionProvider provider;
  final ScaffoldMessengerState messenger;

  const _ConnectGSheetDialog({
    required this.provider,
    required this.messenger,
  });

  @override
  State<_ConnectGSheetDialog> createState() => _ConnectGSheetDialogState();
}

class _ConnectGSheetDialogState extends State<_ConnectGSheetDialog> {
  final TextEditingController urlCtrl = TextEditingController();
  bool isSaving = false;
  String? dialogError;

  DivisionProvider get provider => widget.provider;

  @override
  void dispose() {
    urlCtrl.dispose();
    super.dispose();
  }

  void setModalState(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  @override
  Widget build(BuildContext ctx) {
    return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppColors.silverLight),
          ),
          title: Row(
            children: [
              Icon(Icons.link_rounded, color: AppColors.primary),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Connect Maintenance Google Sheet',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    '1. Open your Google Sheet ("Thenpandian Group - Maintenance Complaint Tracker") -> Extensions -> Apps Script.\n'
                    '2. Paste the updated Code.gs from D:\\Maintenance\\apps_script\\Code.gs.\n'
                    '3. Click Deploy -> New deployment -> Web app (Execute as: Me, Who has access: Anyone) and paste the /exec URL below:',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: () {
                      Clipboard.setData(
                        ClipboardData(text: provider.spreadsheetUrl),
                      );
                      widget.messenger.showSnackBar(
                        const SnackBar(
                          content: Text('Spreadsheet URL copied'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceSilver,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.silverLight),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.table_chart_outlined,
                              size: 16, color: AppColors.primary),
                          const SizedBox(width: 6),
                          const Expanded(
                            child: Text(
                              'Sheet ID: ${DivisionMaintenanceService.defaultSpreadsheetId}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const Icon(Icons.copy_rounded, size: 14),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: urlCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Apps Script Web App URL *',
                      hintText: 'https://script.google.com/macros/s/.../exec',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (dialogError != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      dialogError!,
                      style: const TextStyle(
                        color: AppColors.error,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: isSaving
                  ? null
                  : () async {
                      final raw = urlCtrl.text.trim();
                      if (raw.isEmpty) {
                        setModalState(
                            () => dialogError = 'Please enter the Web App URL.');
                        return;
                      }
                      setModalState(() {
                        isSaving = true;
                        dialogError = null;
                      });
                      final nav = Navigator.of(ctx);
                      try {
                        await provider.connectWebAppUrl(raw);
                        nav.pop();
                        widget.messenger.showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Connected to Maintenance Google Sheet!',
                            ),
                            backgroundColor: AppColors.success,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      } catch (e) {
                        setModalState(() {
                          isSaving = false;
                          dialogError =
                              e.toString().replaceAll('Exception: ', '');
                        });
                      }
                    },
              icon: isSaving
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_circle_outline_rounded, size: 16),
              label: Text(isSaving ? 'Connecting...' : 'Verify & Connect'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        );
  }
}
