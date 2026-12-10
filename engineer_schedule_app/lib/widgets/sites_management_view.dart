import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/managed_site_model.dart';
import '../models/user_permissions_model.dart';
import '../providers/auth_provider.dart';
import '../providers/division_provider.dart';
import '../providers/managed_sites_provider.dart';
import '../providers/schedule_provider.dart';
import '../providers/zonal_provider.dart';
import '../utils/constants.dart';

/// Per-user Sites management view under Settings > Sites.
///
/// Each signed-in user manages their own Zonal & Division sites independently
/// (no shared/common site list across users). Admins additionally have an
/// optional "Schedule Sites" button to manage the shared Schedule dropdown sites.
class SitesManagementView extends StatefulWidget {
  const SitesManagementView({super.key});

  @override
  State<SitesManagementView> createState() => _SitesManagementViewState();
}

class _SitesManagementViewState extends State<SitesManagementView> {
  static const String _customSiteChoice = '__CUSTOM__';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final provider = context.read<ManagedSitesProvider>();
    _searchController.text = provider.searchQuery;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = context.read<AuthProvider>();
      context
          .read<ManagedSitesProvider>()
          .loadSites(silent: provider.hasLoaded, userId: auth.currentUserId)
          .catchError((_) {});
      context.read<ScheduleProvider>().loadScheduleSites().catchError((_) {});
    });
  }

  List<String> _selectableScheduleSites() {
    final raw = context.read<ScheduleProvider>().scheduleSites;
    final source = raw.isNotEmpty ? raw : kPredefinedSites;
    final seen = <String>{};
    final result = <String>[];
    for (final item in source) {
      final upper = item.trim().toUpperCase();
      if (upper.isEmpty || upper == 'LEAVE') continue;
      if (seen.add(upper)) result.add(upper);
    }
    return result;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final auth = context.read<AuthProvider>();
    try {
      await Future.wait([
        context
            .read<ManagedSitesProvider>()
            .loadSites(userId: auth.currentUserId),
        _syncDownstreamProviders(userId: auth.currentUserId),
      ]);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to refresh sites: $e'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _syncDownstreamProviders({
    String? userId,
    bool zonal = true,
    bool division = true,
  }) async {
    final auth = context.read<AuthProvider>();
    final uid = userId ?? auth.currentUserId;
    final hasZonalAccess = UserPermissions.canManageZonalSites(auth.canView);
    final hasDivisionAccess =
        UserPermissions.canManageDivisionSites(auth.canView);
    final futures = <Future<void>>[];
    if (zonal && hasZonalAccess) {
      futures.add(
        context.read<ZonalProvider>().loadSites(userId: uid).catchError((_) {}),
      );
    }
    if (division && hasDivisionAccess) {
      futures.add(
        context
            .read<DivisionProvider>()
            .loadSites(userId: uid)
            .catchError((_) {}),
      );
    }
    if (futures.isNotEmpty) {
      await Future.wait(futures);
    }
  }

  Future<void> _toggleModule(
    ManagedSite site, {
    bool? isZonal,
    bool? isDivision,
  }) async {
    final managed = context.read<ManagedSitesProvider>();
    final uid = context.read<AuthProvider>().currentUserId;
    try {
      await managed.toggleModule(
        site,
        isZonal: isZonal,
        isDivision: isDivision,
      );
      if (!mounted) return;
      await _syncDownstreamProviders(
        userId: uid,
        zonal: isZonal != null,
        division: isDivision != null,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Failed to update site option: ${e.toString().replaceAll('Exception: ', '')}',
          ),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  String _moduleDescription({
    required bool hasZonalAccess,
    required bool hasDivisionAccess,
  }) {
    if (hasZonalAccess && hasDivisionAccess) {
      return 'My Zonal & My Division';
    }
    if (hasZonalAccess) return 'My Zonal';
    if (hasDivisionAccess) return 'My Division';
    return 'your assigned modules';
  }

  Future<void> _showSiteDialog({ManagedSite? site}) async {
    final isEditing = site != null;
    final auth = context.read<AuthProvider>();
    final hasZonalAccess = UserPermissions.canManageZonalSites(auth.canView);
    final hasDivisionAccess =
        UserPermissions.canManageDivisionSites(auth.canView);
    final existingSites = context.read<ManagedSitesProvider>().sites;
    final scheduleChoices = _selectableScheduleSites();

    String? initialDropdownValue;
    if (isEditing) {
      final existingNameUpper = site.name.trim().toUpperCase();
      final existingSchedUpper = site.scheduleName.trim().toUpperCase();
      final matchIdx = scheduleChoices.indexWhere(
        (s) => s == existingNameUpper || s == existingSchedUpper,
      );
      initialDropdownValue =
          matchIdx != -1 ? scheduleChoices[matchIdx] : _customSiteChoice;
    } else if (scheduleChoices.isNotEmpty) {
      final existingNames =
          existingSites.map((s) => s.name.trim().toUpperCase()).toSet();
      final unused = scheduleChoices.where((s) => !existingNames.contains(s));
      initialDropdownValue =
          unused.isNotEmpty ? unused.first : scheduleChoices.first;
    } else {
      initialDropdownValue = _customSiteChoice;
    }

    String selectedScheduleSite = initialDropdownValue;
    final formKey = GlobalKey<FormState>();
    final initialSiteName = isEditing
        ? site.name
        : (selectedScheduleSite != _customSiteChoice
            ? selectedScheduleSite
            : '');
    final nameCtrl = TextEditingController(text: initialSiteName);
    final codeCtrl = TextEditingController(
      text: isEditing
          ? site.siteCode
          : (selectedScheduleSite != _customSiteChoice
              ? ManagedSite.suggestCode(selectedScheduleSite)
              : ''),
    );
    final zoneCtrl = TextEditingController(
      text: site?.zone ??
          (hasDivisionAccess && !hasZonalAccess ? 'Division - I' : 'TN-V'),
    );
    final stateCtrl = TextEditingController(text: site?.state ?? 'Tamil Nadu');

    bool codeManuallyEdited = isEditing;
    bool selZonal = site?.isZonal ?? hasZonalAccess;
    bool selDivision = site?.isDivision ?? (!hasZonalAccess && hasDivisionAccess);
    bool isSubmitting = false;
    String? dialogError;
    final targetDesc = _moduleDescription(
      hasZonalAccess: hasZonalAccess,
      hasDivisionAccess: hasDivisionAccess,
    );

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogContext, setModalState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: AppColors.silverLight),
              ),
              title: Row(
                children: [
                  Icon(
                    isEditing
                        ? Icons.edit_location_alt_rounded
                        : Icons.add_location_alt_rounded,
                    color: AppColors.primary,
                    size: 24,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isEditing ? 'Edit Site' : 'Add Site',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 440,
                child: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          isEditing
                              ? 'Update your personal site details for $targetDesc.'
                              : 'Select a site from Schedule Sites for your own $targetDesc data.',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<String>(
                          key: ValueKey('sched_site_dd_$selectedScheduleSite'),
                          initialValue: selectedScheduleSite,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: 'Select Site (Schedule Sites) *',
                            prefixIcon: const Icon(Icons.location_on_outlined),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          items: [
                            ...scheduleChoices.map(
                              (s) => DropdownMenuItem<String>(
                                value: s,
                                child: Text(
                                  s,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            const DropdownMenuItem<String>(
                              value: _customSiteChoice,
                              child: Text(
                                'Other (Enter custom site name)...',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                          onChanged: (val) {
                            if (val == null) return;
                            setModalState(() {
                              selectedScheduleSite = val;
                              if (val != _customSiteChoice) {
                                nameCtrl.text = val;
                                if (!isEditing && !codeManuallyEdited) {
                                  codeCtrl.text = ManagedSite.suggestCode(val);
                                }
                              } else if (!isEditing) {
                                nameCtrl.clear();
                                if (!codeManuallyEdited) {
                                  codeCtrl.clear();
                                }
                              }
                            });
                          },
                          validator: (val) {
                            if (val == null || val.isEmpty) {
                              return 'Please select a site';
                            }
                            return null;
                          },
                        ),
                        if (selectedScheduleSite == _customSiteChoice) ...[
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: nameCtrl,
                            textCapitalization: TextCapitalization.words,
                            autofocus: !isEditing,
                            decoration: InputDecoration(
                              labelText: 'Custom Site Name *',
                              hintText: 'e.g. Redhills, Old Washermanpet',
                              prefixIcon: const Icon(Icons.edit_location_outlined),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onChanged: (val) {
                              if (!codeManuallyEdited && !isEditing) {
                                codeCtrl.text = ManagedSite.suggestCode(val);
                              }
                            },
                            validator: (val) {
                              if (selectedScheduleSite == _customSiteChoice &&
                                  (val == null || val.trim().isEmpty)) {
                                return 'Please enter site name';
                              }
                              return null;
                            },
                          ),
                        ],
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: codeCtrl,
                          enabled: !isEditing,
                          textCapitalization: TextCapitalization.characters,
                          decoration: InputDecoration(
                            labelText: 'Site Code / Short ID *',
                            hintText: 'e.g. OWP, RDH, AVD',
                            prefixIcon: const Icon(Icons.tag_rounded),
                            filled: isEditing,
                            fillColor:
                                isEditing ? AppColors.surfaceSilver : null,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onChanged: (_) => codeManuallyEdited = true,
                          validator: (val) {
                            final v = val?.trim() ?? '';
                            if (v.isEmpty) return 'Please enter a site code';
                            if (v.length > 12) {
                              return 'Keep code under 12 characters';
                            }
                            if (v.contains(' ')) {
                              return 'Code cannot contain spaces';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: zoneCtrl,
                                decoration: InputDecoration(
                                  labelText: 'Zone / Division',
                                  hintText: 'TN-V / Division - I',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextFormField(
                                controller: stateCtrl,
                                textCapitalization: TextCapitalization.words,
                                decoration: InputDecoration(
                                  labelText: 'State',
                                  hintText: 'Tamil Nadu',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (hasZonalAccess || hasDivisionAccess) ...[
                          const SizedBox(height: 14),
                          Text(
                            hasZonalAccess && hasDivisionAccess
                                ? 'ENABLE IN YOUR MODULES (MULTI-SELECT)'
                                : 'MODULE',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: AppColors.silverDark,
                              letterSpacing: 0.7,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              if (hasZonalAccess)
                                Expanded(
                                  child: _ModuleToggleButton(
                                    label: 'Zonal',
                                    icon: Icons.storefront_rounded,
                                    selected: selZonal,
                                    activeColor: const Color(0xFFD97706),
                                    onTap: () =>
                                        setModalState(() => selZonal = !selZonal),
                                  ),
                                ),
                              if (hasZonalAccess && hasDivisionAccess)
                                const SizedBox(width: 10),
                              if (hasDivisionAccess)
                                Expanded(
                                  child: _ModuleToggleButton(
                                    label: 'Division',
                                    icon: Icons.domain_rounded,
                                    selected: selDivision,
                                    activeColor: const Color(0xFF0F766E),
                                    onTap: () => setModalState(
                                        () => selDivision = !selDivision),
                                  ),
                                ),
                            ],
                          ),
                        ],
                        if (dialogError != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            dialogError!,
                            style: const TextStyle(
                              color: AppColors.error,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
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
                  onPressed:
                      isSubmitting ? null : () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;
                          final visibleHasSelection =
                              (hasZonalAccess && selZonal) ||
                                  (hasDivisionAccess && selDivision);
                          if (!visibleHasSelection) {
                            setModalState(() {
                              if (hasZonalAccess && hasDivisionAccess) {
                                dialogError =
                                    'Select at least one module (Zonal or Division).';
                              } else if (hasZonalAccess) {
                                dialogError = 'Please select Zonal.';
                              } else {
                                dialogError = 'Please select Division.';
                              }
                            });
                            return;
                          }
                          setModalState(() {
                            isSubmitting = true;
                            dialogError = null;
                          });

                          final nav = Navigator.of(ctx);
                          final messenger = ScaffoldMessenger.of(context);
                          final managed = context.read<ManagedSitesProvider>();
                          final uid = context.read<AuthProvider>().currentUserId;
                          final code = codeCtrl.text.trim().toUpperCase();
                          final name = nameCtrl.text.trim();

                          try {
                            if (isEditing) {
                              await managed.editSiteDetails(
                                site: site,
                                name: name,
                                zone: zoneCtrl.text.trim(),
                                state: stateCtrl.text.trim(),
                                isZonal: selZonal,
                                isDivision: selDivision,
                              );
                            } else {
                              await managed.addSite(
                                userId: uid,
                                siteCode: code,
                                name: name,
                                zone: zoneCtrl.text.trim(),
                                state: stateCtrl.text.trim(),
                                isZonal: selZonal,
                                isDivision: selDivision,
                              );
                            }
                            if (!mounted) return;
                            await _syncDownstreamProviders(userId: uid);
                            nav.pop();
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(isEditing
                                    ? 'Site "$name ($code)" updated!'
                                    : 'Site "$name ($code)" added!'),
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
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  child: isSubmitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(isEditing ? 'Save Site' : 'Add Site'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _confirmDeleteSite(ManagedSite site) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.silverLight),
        ),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 24),
            SizedBox(width: 8),
            Text('Delete Site?'),
          ],
        ),
        content: Text(
          'Permanently delete your site "${site.name} (${site.siteCode})"?\n\n'
          'Tip: To only hide this site from My Zonal or My Division without losing your complaint/cash history, unselect its toggle button instead.',
          style: const TextStyle(height: 1.4),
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

    if (confirmed != true || !mounted) return;
    final uid = context.read<AuthProvider>().currentUserId;

    try {
      await context.read<ManagedSitesProvider>().deleteSite(site.id);
      if (!mounted) return;
      await _syncDownstreamProviders(userId: uid);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Site "${site.name} (${site.siteCode})" deleted'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Failed to delete site: ${e.toString().replaceAll('Exception: ', '')}',
          ),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _showSharedScheduleSitesDialog() async {
    final siteCtrl = TextEditingController();
    bool isSubmitting = false;
    String? modalError;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogContext, setModalState) {
            final scheduleSites = dialogContext.watch<ScheduleProvider>().scheduleSites;
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: AppColors.silverLight),
              ),
              title: Row(
                children: [
                  Icon(Icons.calendar_today_rounded,
                      color: AppColors.primary, size: 22),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Shared Schedule Sites',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Schedule dropdown sites are shared across all Schedule users.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: siteCtrl,
                            textCapitalization: TextCapitalization.characters,
                            decoration: InputDecoration(
                              hintText: 'Add site name (e.g. REDHILLS)',
                              isDense: true,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: isSubmitting
                              ? null
                              : () async {
                                  final raw = siteCtrl.text.trim();
                                  if (raw.isEmpty) return;
                                  setModalState(() {
                                    isSubmitting = true;
                                    modalError = null;
                                  });
                                  try {
                                    await context
                                        .read<ScheduleProvider>()
                                        .addScheduleSite(raw);
                                    siteCtrl.clear();
                                    setModalState(() => isSubmitting = false);
                                  } catch (e) {
                                    setModalState(() {
                                      isSubmitting = false;
                                      modalError = e
                                          .toString()
                                          .replaceAll('Exception: ', '');
                                    });
                                  }
                                },
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Add'),
                        ),
                      ],
                    ),
                    if (modalError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        modalError!,
                        style: const TextStyle(
                          color: AppColors.error,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 280),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: scheduleSites.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, index) {
                          final name = scheduleSites[index];
                          return ListTile(
                            dense: true,
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 4),
                            title: Text(
                              name,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            trailing: IconButton(
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: AppColors.error,
                                size: 18,
                              ),
                              tooltip: 'Remove schedule site',
                              onPressed: isSubmitting
                                  ? null
                                  : () async {
                                      try {
                                        await context
                                            .read<ScheduleProvider>()
                                            .deleteScheduleSite(name);
                                      } catch (e) {
                                        setModalState(() {
                                          modalError = e
                                              .toString()
                                              .replaceAll('Exception: ', '');
                                        });
                                      }
                                    },
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Close'),
                ),
              ],
            );
          },
        );
      },
    );
    siteCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ManagedSitesProvider>();
    final auth = context.watch<AuthProvider>();
    final hasZonalAccess = UserPermissions.canManageZonalSites(auth.canView);
    final hasDivisionAccess =
        UserPermissions.canManageDivisionSites(auth.canView);
    final targetDesc = _moduleDescription(
      hasZonalAccess: hasZonalAccess,
      hasDivisionAccess: hasDivisionAccess,
    );
    final filtered = provider.filteredSites;
    final total = provider.sites.length;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                bottom: BorderSide(color: AppColors.silverLight, width: 1),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Text(
                            'My Sites',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.forestMint,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.silverLight),
                            ),
                            child: Text(
                              '${filtered.length} ${total == 1 ? 'site' : 'sites'}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        if (auth.isAdmin)
                          OutlinedButton.icon(
                            onPressed: _showSharedScheduleSitesDialog,
                            icon: const Icon(
                              Icons.calendar_today_rounded,
                              size: 14,
                            ),
                            label: const Text('Schedule Sites'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        FilledButton.icon(
                          onPressed: () => _showSiteDialog(),
                          icon: const Icon(
                            Icons.add_location_alt_rounded,
                            size: 16,
                          ),
                          label: const Text('Add Site'),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Configure your own sites for $targetDesc.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 40,
                  child: TextField(
                    controller: _searchController,
                    onChanged: provider.setSearchQuery,
                    style: const TextStyle(fontSize: 13),
                    decoration: InputDecoration(
                      hintText: 'Search your sites by name, code, or zone...',
                      hintStyle: const TextStyle(
                        fontSize: 13,
                        color: AppColors.silverMuted,
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        size: 18,
                        color: AppColors.silverDark,
                      ),
                      suffixIcon: provider.searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close, size: 16),
                              onPressed: () {
                                _searchController.clear();
                                provider.setSearchQuery('');
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: AppColors.surfaceSilver,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 0,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide:
                            const BorderSide(color: AppColors.silverLight),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide:
                            const BorderSide(color: AppColors.silverLight),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: provider.isLoading && filtered.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _refresh,
                    color: AppColors.primary,
                    child: filtered.isEmpty
                        ? ListView(
                            children: [
                              const SizedBox(height: 80),
                              Center(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 24),
                                  child: Text(
                                    'No personal sites added yet.\nTap Add Site to set up your own sites for $targetDesc.',
                                    textAlign: TextAlign.center,
                                    style: AppTextStyles.bodyMedium,
                                  ),
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final site = filtered[index];
                              final isUpdating =
                                  provider.isUpdatingSite(site.id);
                              return _buildSiteCard(
                                site,
                                isUpdating,
                                hasZonalAccess: hasZonalAccess,
                                hasDivisionAccess: hasDivisionAccess,
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSiteCard(
    ManagedSite site,
    bool isUpdating, {
    required bool hasZonalAccess,
    required bool hasDivisionAccess,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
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
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  site.siteCode,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 11.5,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      site.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                        color: AppColors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${site.zone} • ${site.state}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (isUpdating)
                const Padding(
                  padding: EdgeInsets.only(right: 6),
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              IconButton(
                icon: Icon(
                  Icons.edit_outlined,
                  color: AppColors.primary,
                  size: 19,
                ),
                tooltip: 'Edit Site',
                visualDensity: VisualDensity.compact,
                onPressed: () => _showSiteDialog(site: site),
              ),
              IconButton(
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.error,
                  size: 19,
                ),
                tooltip: 'Delete Site',
                visualDensity: VisualDensity.compact,
                onPressed: () => _confirmDeleteSite(site),
              ),
            ],
          ),
          if (hasZonalAccess || hasDivisionAccess) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                if (hasZonalAccess)
                  Expanded(
                    child: _ModuleToggleButton(
                      label: 'Zonal',
                      icon: Icons.storefront_rounded,
                      selected: site.isZonal,
                      activeColor: const Color(0xFFD97706),
                      onTap: () => _toggleModule(site, isZonal: !site.isZonal),
                    ),
                  ),
                if (hasZonalAccess && hasDivisionAccess)
                  const SizedBox(width: 10),
                if (hasDivisionAccess)
                  Expanded(
                    child: _ModuleToggleButton(
                      label: 'Division',
                      icon: Icons.domain_rounded,
                      selected: site.isDivision,
                      activeColor: const Color(0xFF0F766E),
                      onTap: () =>
                          _toggleModule(site, isDivision: !site.isDivision),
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

/// Reusable multi-select toggle chip button for Zonal / Division flags.
class _ModuleToggleButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final Color activeColor;
  final VoidCallback? onTap;

  const _ModuleToggleButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.activeColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor =
        selected ? activeColor.withValues(alpha: 0.12) : AppColors.surfaceSilver;
    final borderColor = selected ? activeColor : AppColors.silverLight;
    final fgColor = selected ? activeColor : AppColors.textSecondary;

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: borderColor,
              width: selected ? 1.5 : 1.0,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  selected
                      ? Icons.check_box_rounded
                      : Icons.check_box_outline_blank_rounded,
                  size: 16,
                  color: fgColor,
                ),
                const SizedBox(width: 4),
                Icon(icon, size: 14, color: fgColor),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: selected ? activeColor : AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
