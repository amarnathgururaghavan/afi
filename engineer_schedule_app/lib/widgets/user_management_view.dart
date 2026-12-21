import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/division_tracker_models.dart';
import '../models/profile_model.dart';
import '../models/user_permissions_model.dart';
import '../providers/auth_provider.dart';
import '../providers/division_provider.dart';
import '../providers/schedule_provider.dart';
import '../services/supabase_service.dart';
import '../utils/constants.dart';

/// User Management view inside Admin Menu > Users.
/// Shows user names cleanly (without position titles) and lets authorized
/// managers configure per-tab multi-select `View`, `Edit`, and `Delete` access
/// for every user across all application tabs.
class UserManagementView extends StatefulWidget {
  final SupabaseService? supabaseService;
  final List<TrackerSite>? availableDivisionSites;

  const UserManagementView({
    super.key,
    this.supabaseService,
    this.availableDivisionSites,
  });

  @override
  State<UserManagementView> createState() => _UserManagementViewState();
}

class _UserManagementViewState extends State<UserManagementView> {
  late final SupabaseService _supabaseService =
      widget.supabaseService ?? SupabaseService();
  final TextEditingController _searchController = TextEditingController();

  List<ProfileModel> _users = [];
  bool _isLoading = true;
  String? _error;
  String _searchQuery = '';
  final Set<String> _savingUserIds = {};
  final Set<String> _collapsedUserIds = {};

  @override
  void initState() {
    super.initState();
    _loadUsers();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.availableDivisionSites != null) return;
      try {
        final division = Provider.of<DivisionProvider>(context, listen: false);
        if (!division.hasLoaded && !division.isLoading) {
          division.initialize();
        }
      } on ProviderNotFoundException {
        // Standalone test or host without DivisionProvider.
      }
    });
  }

  List<TrackerSite> _readAvailableDivisionSites(BuildContext context) {
    final override = widget.availableDivisionSites;
    if (override != null) return override;
    try {
      return context.watch<DivisionProvider>().allUnscopedSites;
    } on ProviderNotFoundException {
      return const [];
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadUsers() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final users = await _supabaseService.getAllProfiles();
      if (!mounted) return;
      setState(() {
        _users = users;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _applyPermissions(
    ProfileModel user,
    UserPermissions nextPermissions, {
    required String currentUserId,
  }) async {
    // Guard against current user locking themselves out of Admin > Users
    var resolved = nextPermissions;
    if (user.id == currentUserId &&
        (!resolved.canView(AppTab.adminUsers) ||
            !resolved.canEdit(AppTab.adminUsers))) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'You cannot remove your own Admin • Users View/Edit access.',
            ),
            backgroundColor: AppColors.warning,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      resolved = resolved.toggleAction(
        AppTab.adminUsers,
        view: true,
        edit: true,
      );
      if (resolved == user.effectivePermissions) return;
    }

    final idx = _users.indexWhere((u) => u.id == user.id);
    if (idx == -1) return;

    final previous = _users[idx];
    setState(() {
      _savingUserIds.add(user.id);
      _users = List<ProfileModel>.from(_users)
        ..[idx] = user.copyWith(permissions: resolved);
    });

    try {
      final saved = await _supabaseService.updateUserPermissions(
        userId: user.id,
        permissions: resolved,
      );
      if (!mounted) return;
      final newIdx = _users.indexWhere((u) => u.id == user.id);
      if (newIdx != -1) {
        setState(() {
          _users = List<ProfileModel>.from(_users)..[newIdx] = saved;
        });
      }
      if (user.id == currentUserId) {
        context.read<AuthProvider>().updateProfileLocally(saved);
      }
    } catch (e) {
      if (!mounted) return;
      final revertIdx = _users.indexWhere((u) => u.id == user.id);
      if (revertIdx != -1) {
        setState(() {
          _users = List<ProfileModel>.from(_users)..[revertIdx] = previous;
        });
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Failed to update permissions: ${e.toString().replaceAll('Exception: ', '')}',
          ),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _savingUserIds.remove(user.id));
      }
    }
  }

  Future<void> _applyAllowedDivisions(
    ProfileModel user,
    List<String> nextDivisions, {
    required String currentUserId,
  }) async {
    final normalized = ProfileModel.normalizeDivisions(nextDivisions);
    final idx = _users.indexWhere((u) => u.id == user.id);
    if (idx == -1) return;

    final previous = _users[idx];
    setState(() {
      _savingUserIds.add(user.id);
      _users = List<ProfileModel>.from(_users)
        ..[idx] = user.copyWith(allowedDivisions: normalized);
    });

    try {
      final saved = await _supabaseService.updateUserAllowedDivisions(
        userId: user.id,
        allowedDivisions: normalized,
      );
      if (!mounted) return;
      final newIdx = _users.indexWhere((u) => u.id == user.id);
      if (newIdx != -1) {
        setState(() {
          _users = List<ProfileModel>.from(_users)..[newIdx] = saved;
        });
      }
      if (user.id == currentUserId) {
        context.read<AuthProvider>().updateProfileLocally(saved);
      }
    } catch (e) {
      if (!mounted) return;
      final revertIdx = _users.indexWhere((u) => u.id == user.id);
      if (revertIdx != -1) {
        setState(() {
          _users = List<ProfileModel>.from(_users)..[revertIdx] = previous;
        });
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Failed to update divisions: ${e.toString().replaceAll('Exception: ', '')}',
          ),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _savingUserIds.remove(user.id));
      }
    }
  }

  Future<void> _applyAllowedDivisionSites(
    ProfileModel user,
    List<String> nextSites, {
    required String currentUserId,
  }) async {
    final normalized = ProfileModel.normalizeSites(nextSites);
    final idx = _users.indexWhere((u) => u.id == user.id);
    if (idx == -1) return;

    final previous = _users[idx];
    setState(() {
      _savingUserIds.add(user.id);
      _users = List<ProfileModel>.from(_users)
        ..[idx] = user.copyWith(allowedDivisionSites: normalized);
    });

    try {
      final saved = await _supabaseService.updateUserAllowedDivisionSites(
        userId: user.id,
        allowedDivisionSites: normalized,
      );
      if (!mounted) return;
      final newIdx = _users.indexWhere((u) => u.id == user.id);
      if (newIdx != -1) {
        setState(() {
          _users = List<ProfileModel>.from(_users)..[newIdx] = saved;
        });
      }
      if (user.id == currentUserId) {
        context.read<AuthProvider>().updateProfileLocally(saved);
      }
    } catch (e) {
      if (!mounted) return;
      final revertIdx = _users.indexWhere((u) => u.id == user.id);
      if (revertIdx != -1) {
        setState(() {
          _users = List<ProfileModel>.from(_users)..[revertIdx] = previous;
        });
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Failed to update assigned sites: ${e.toString().replaceAll('Exception: ', '')}',
          ),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _savingUserIds.remove(user.id));
      }
    }
  }

  Future<List<String>?> _openSitePicker({
    required String title,
    required List<String> selectedSites,
    required List<String> selectedDivisions,
  }) async {
    List<TrackerSite> sites = widget.availableDivisionSites ?? const [];
    if (widget.availableDivisionSites == null) {
      try {
        final division = Provider.of<DivisionProvider>(context, listen: false);
        if (!division.hasLoaded && !division.isLoading) {
          await division.initialize();
        }
        sites = division.allUnscopedSites;
      } on ProviderNotFoundException {
        sites = const [];
      }
    }
    if (!mounted) return null;
    return showDialog<List<String>>(
      context: context,
      builder: (_) => _AssignDivisionSitesDialog(
        title: title,
        availableSites: sites,
        initialSelectedSites: selectedSites,
        coveredDivisions: selectedDivisions,
      ),
    );
  }

  Future<void> _showAddUserDialog() async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController();
    final emailController = TextEditingController();
    final passwordController = TextEditingController();
    UserPermissions draftPermissions = UserPermissions.standardDefault();
    List<String> draftDivisions = [];
    List<String> draftSites = [];
    bool obscurePassword = true;
    bool isSubmitting = false;
    String? dialogError;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogContext, setModalState) {
            return Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 16,
                bottom: MediaQuery.of(dialogContext).viewInsets.bottom + 20,
              ),
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            color: AppColors.silverLight,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.person_add_alt_1_rounded,
                                color: AppColors.primary,
                                size: 24,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'Add New User',
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            icon: const Icon(Icons.close, size: 20),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      TextFormField(
                        controller: nameController,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText: 'Full Name *',
                          hintText: 'e.g. Ramesh Kumar',
                          prefixIcon: const Icon(Icons.badge_outlined),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return 'Please enter full name';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),

                      TextFormField(
                        controller: emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: 'Email Address *',
                          hintText: 'e.g. user@company.com',
                          prefixIcon: const Icon(Icons.email_outlined),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return 'Please enter email';
                          }
                          if (!val.contains('@') || !val.contains('.')) {
                            return 'Enter a valid email address';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),

                      TextFormField(
                        controller: passwordController,
                        obscureText: obscurePassword,
                        decoration: InputDecoration(
                          labelText: 'Password *',
                          hintText: 'Minimum 6 characters',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            icon: Icon(
                              obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              size: 20,
                            ),
                            onPressed: () {
                              setModalState(() {
                                obscurePassword = !obscurePassword;
                              });
                            },
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        validator: (val) {
                          if (val == null || val.length < 6) {
                            return 'Password must be at least 6 characters';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      // Tab Permissions Presets + Multi-Select Matrix
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Tab Access & Permissions',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                          Wrap(
                            spacing: 6,
                            children: [
                              _PresetMiniChip(
                                label: 'Standard',
                                onTap: () => setModalState(() {
                                  draftPermissions =
                                      UserPermissions.standardDefault();
                                }),
                              ),
                              _PresetMiniChip(
                                label: 'All Access',
                                onTap: () => setModalState(() {
                                  draftPermissions =
                                      UserPermissions.allAccess();
                                }),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceSilver,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.silverLight),
                        ),
                        child: Column(
                          children: [
                            for (int i = 0;
                                i < UserPermissions.configurableTabs.length;
                                i++) ...[
                              if (i > 0)
                                const Divider(
                                  height: 10,
                                  color: AppColors.silverLight,
                                ),
                              _PermissionTabRow(
                                tab: UserPermissions.configurableTabs[i],
                                permission: draftPermissions.forTab(
                                    UserPermissions.configurableTabs[i]),
                                enabled: true,
                                onToggleView: (next) => setModalState(() {
                                  draftPermissions =
                                      draftPermissions.toggleAction(
                                    UserPermissions.configurableTabs[i],
                                    view: next,
                                  );
                                }),
                                onToggleEdit: (next) => setModalState(() {
                                  draftPermissions =
                                      draftPermissions.toggleAction(
                                    UserPermissions.configurableTabs[i],
                                    edit: next,
                                  );
                                }),
                                onToggleDelete: (next) => setModalState(() {
                                  draftPermissions =
                                      draftPermissions.toggleAction(
                                    UserPermissions.configurableTabs[i],
                                    delete: next,
                                  );
                                }),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Maintenance Divisions Assignment (1..8)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Maintenance Divisions (1–8) — Lead Edit/Delete',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                          if (!draftPermissions.canEdit(AppTab.adminUsers))
                            Wrap(
                              spacing: 6,
                              children: [
                                _PresetMiniChip(
                                  label: 'All 8',
                                  onTap: () => setModalState(() {
                                    draftDivisions =
                                        List<String>.from(kAllMaintenanceDivisions);
                                  }),
                                ),
                                _PresetMiniChip(
                                  label: 'Clear',
                                  onTap: () => setModalState(() {
                                    draftDivisions = [];
                                  }),
                                ),
                              ],
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (draftPermissions.canEdit(AppTab.adminUsers))
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: AppColors.forestMint,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.silverLight),
                          ),
                          child: Text(
                            'Admin users automatically have access to all 8 divisions & all sites.',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceSilver,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.silverLight),
                          ),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: kAllMaintenanceDivisions.map((div) {
                              final selected = draftDivisions.contains(div);
                              return FilterChip(
                                label: Text(div),
                                selected: selected,
                                visualDensity: VisualDensity.compact,
                                selectedColor: AppColors.primary,
                                checkmarkColor: Colors.white,
                                labelStyle: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: selected
                                      ? Colors.white
                                      : AppColors.textPrimary,
                                ),
                                onSelected: (on) {
                                  setModalState(() {
                                    final next =
                                        List<String>.from(draftDivisions);
                                    if (on) {
                                      if (!next.contains(div)) next.add(div);
                                    } else {
                                      next.remove(div);
                                    }
                                    draftDivisions = next;
                                  });
                                },
                              );
                            }).toList(),
                          ),
                        ),
                      if (!draftPermissions.canEdit(AppTab.adminUsers)) ...[
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Assigned Sites — View Only (${draftSites.length})',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                            Wrap(
                              spacing: 6,
                              children: [
                                _PresetMiniChip(
                                  label: 'Select Sites',
                                  onTap: () async {
                                    final picked = await _openSitePicker(
                                      title: 'Assign Sites for New User',
                                      selectedSites: draftSites,
                                      selectedDivisions: draftDivisions,
                                    );
                                    if (picked != null) {
                                      setModalState(() => draftSites = picked);
                                    }
                                  },
                                ),
                                if (draftSites.isNotEmpty)
                                  _PresetMiniChip(
                                    label: 'Clear Sites',
                                    onTap: () =>
                                        setModalState(() => draftSites = []),
                                  ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        if (draftSites.isEmpty)
                          const Text(
                            'Optional: assign Zonal Head sites (read-only view in Maintenance Tracker).',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textSecondary,
                            ),
                          )
                        else
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: draftSites
                                .map(
                                  (site) => InputChip(
                                    label: Text(
                                      site,
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                    visualDensity: VisualDensity.compact,
                                    onDeleted: () => setModalState(() {
                                      draftSites = draftSites
                                          .where((s) => s != site)
                                          .toList();
                                    }),
                                  ),
                                )
                                .toList(),
                          ),
                      ],
                      const SizedBox(height: 16),

                      if (dialogError != null) ...[
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.errorLight,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: AppColors.error.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.error_outline_rounded,
                                color: AppColors.error,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  dialogError!,
                                  style: const TextStyle(
                                    color: AppColors.error,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],

                      FilledButton(
                        onPressed: isSubmitting
                            ? null
                            : () async {
                                if (!formKey.currentState!.validate()) return;
                                setModalState(() {
                                  isSubmitting = true;
                                  dialogError = null;
                                });

                                final nav = Navigator.of(ctx);
                                final messenger = ScaffoldMessenger.of(context);
                                final hasAdminTabs = draftPermissions
                                    .canEdit(AppTab.adminUsers);
                                try {
                                  final createdUser =
                                      await _supabaseService.adminCreateUser(
                                    email: emailController.text.trim(),
                                    password: passwordController.text,
                                    fullName: nameController.text.trim(),
                                    role: hasAdminTabs ? 'admin' : 'user',
                                    permissions: draftPermissions,
                                  );
                                  if (!hasAdminTabs &&
                                      draftDivisions.isNotEmpty) {
                                    await _supabaseService
                                        .updateUserAllowedDivisions(
                                      userId: createdUser.id,
                                      allowedDivisions: draftDivisions,
                                    );
                                  }
                                  if (!hasAdminTabs && draftSites.isNotEmpty) {
                                    await _supabaseService
                                        .updateUserAllowedDivisionSites(
                                      userId: createdUser.id,
                                      allowedDivisionSites: draftSites,
                                    );
                                  }

                                  final createdEmail =
                                      emailController.text.trim();
                                  final createdPassword =
                                      passwordController.text;
                                  final createdName =
                                      nameController.text.trim();

                                  if (!mounted) return;
                                  nav.pop();
                                  messenger.showSnackBar(
                                    const SnackBar(
                                      content: Text('User created successfully!'),
                                      backgroundColor: AppColors.success,
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                  await _loadUsers();
                                  if (mounted) {
                                    final auth = context.read<AuthProvider>();
                                    await context
                                        .read<ScheduleProvider>()
                                        .loadSchedules(
                                          isAdmin: auth.isAdmin,
                                          userId: auth.currentUserId,
                                        );
                                    if (!mounted) return;

                                    showDialog<void>(
                                      context: context,
                                      builder: (alertCtx) => AlertDialog(
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          side: const BorderSide(
                                            color: AppColors.silverLight,
                                          ),
                                        ),
                                        title: const Row(
                                          children: [
                                            Icon(
                                              Icons.check_circle_rounded,
                                              color: AppColors.success,
                                              size: 24,
                                            ),
                                            SizedBox(width: 8),
                                            Text('User Ready to Sign In'),
                                          ],
                                        ),
                                        content: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Account for "$createdName" has been created.',
                                              style:
                                                  const TextStyle(fontSize: 14),
                                            ),
                                            const SizedBox(height: 12),
                                            Container(
                                              padding: const EdgeInsets.all(10),
                                              decoration: BoxDecoration(
                                                color: AppColors.surfaceSilver,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                border: Border.all(
                                                  color: AppColors.silverLight,
                                                ),
                                              ),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    'Email: $createdEmail',
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      fontSize: 13,
                                                      color: AppColors.primary,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    'Password: $createdPassword',
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      fontSize: 13,
                                                      color: AppColors.primary,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(height: 12),
                                            const Text(
                                              'The user can now sign in immediately using these credentials.',
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                color: AppColors.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                        actions: [
                                          FilledButton(
                                            onPressed: () =>
                                                Navigator.of(alertCtx).pop(),
                                            style: FilledButton.styleFrom(
                                              backgroundColor: AppColors.primary,
                                            ),
                                            child: const Text('OK'),
                                          ),
                                        ],
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  final cleanErr = e
                                      .toString()
                                      .replaceAll('Exception: ', '')
                                      .replaceAll('Failed to create user: ', '');
                                  setModalState(() {
                                    isSubmitting = false;
                                    dialogError = cleanErr;
                                  });
                                  if (!mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content:
                                          Text('Error creating user: $cleanErr'),
                                      backgroundColor: AppColors.error,
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                }
                              },
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: isSubmitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Create Account',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _confirmDeleteUser(ProfileModel user) async {
    final currentUserId = context.read<AuthProvider>().currentUserId;
    if (user.id == currentUserId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You cannot delete your own account!'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.silverLight),
        ),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 26),
            SizedBox(width: 8),
            Text('Delete User?'),
          ],
        ),
        content: Text(
          'Are you sure you want to permanently delete "${user.fullName}" (${user.email})?\n\n'
          'All schedules linked to this user will also be removed.',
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

    try {
      await _supabaseService.adminDeleteUser(user.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('User "${user.fullName}" deleted successfully'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
      await _loadUsers();
      if (mounted) {
        final auth = context.read<AuthProvider>();
        await context.read<ScheduleProvider>().loadSchedules(
              isAdmin: auth.isAdmin,
              userId: auth.currentUserId,
            );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to delete user: $e'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _showResetPasswordDialog(ProfileModel user) async {
    final formKey = GlobalKey<FormState>();
    final passwordController = TextEditingController();
    bool obscurePassword = true;
    bool isSubmitting = false;
    String? dialogError;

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
                    Icons.lock_reset_rounded,
                    color: AppColors.primary,
                    size: 24,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Reset Password: ${user.fullName}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Set a new login password for ${user.email}:',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: passwordController,
                      obscureText: obscurePassword,
                      decoration: InputDecoration(
                        labelText: 'New Password *',
                        hintText: 'Minimum 6 characters',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(
                            obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 20,
                          ),
                          onPressed: () {
                            setModalState(() {
                              obscurePassword = !obscurePassword;
                            });
                          },
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      validator: (val) {
                        if (val == null || val.length < 6) {
                          return 'Password must be at least 6 characters';
                        }
                        return null;
                      },
                    ),
                    if (dialogError != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        dialogError!,
                        style: const TextStyle(
                          color: AppColors.error,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;
                          setModalState(() {
                            isSubmitting = true;
                            dialogError = null;
                          });
                          try {
                            final dialogNav = Navigator.of(ctx);
                            final messenger = ScaffoldMessenger.of(context);
                            await _supabaseService.adminResetUserPassword(
                              userId: user.id,
                              newPassword: passwordController.text,
                            );
                            if (!mounted) return;
                            dialogNav.pop();
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Password for "${user.fullName}" reset successfully!',
                                ),
                                backgroundColor: AppColors.success,
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          } catch (e) {
                            setModalState(() {
                              isSubmitting = false;
                              dialogError = e
                                  .toString()
                                  .replaceAll('Exception: ', '');
                            });
                          }
                        },
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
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
                      : const Text('Save Password'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final currentUserId = auth.currentUserId;
    final canEditUsers = auth.canEdit(AppTab.adminUsers);
    final canDeleteUsers = auth.canDelete(AppTab.adminUsers);
    final availableSitesCount = _readAvailableDivisionSites(context).length;
    assert(availableSitesCount >= 0);

    final filteredUsers = _users.where((u) {
      if (_searchQuery.isEmpty) return true;
      final query = _searchQuery.toLowerCase();
      return u.fullName.toLowerCase().contains(query) ||
          u.email.toLowerCase().contains(query);
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          // ── Header Control Bar ──────────────────────────────────────────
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
                    Row(
                      children: [
                        Text(
                          'User Management',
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
                            '${filteredUsers.length} ${_users.length == 1 ? 'user' : 'users'}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (canEditUsers)
                      FilledButton.icon(
                        onPressed: _showAddUserDialog,
                        icon: const Icon(Icons.person_add_rounded, size: 16),
                        label: const Text('Add User'),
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
                const SizedBox(height: 12),

                SizedBox(
                  height: 40,
                  child: TextField(
                    controller: _searchController,
                    onChanged: (val) {
                      setState(() {
                        _searchQuery = val.trim();
                      });
                    },
                    decoration: InputDecoration(
                      hintText: 'Search user by name or email...',
                      prefixIcon: const Icon(
                        Icons.search,
                        size: 18,
                        color: AppColors.silverDark,
                      ),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 16),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {
                                  _searchQuery = '';
                                });
                              },
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      filled: true,
                      fillColor: AppColors.surfaceSilver,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(
                          color: AppColors.silverLight,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(
                          color: AppColors.silverLight,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(
                          color: AppColors.primary,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Users List with Per-Tab View/Edit/Delete Selection ──────────
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.error_outline,
                              color: AppColors.error,
                              size: 40,
                            ),
                            const SizedBox(height: 10),
                            Text('Failed to load users: $_error'),
                            const SizedBox(height: 12),
                            OutlinedButton(
                              onPressed: _loadUsers,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      )
                    : filteredUsers.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.people_outline_rounded,
                                  size: 48,
                                  color: AppColors.silverMuted,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  _searchQuery.isNotEmpty
                                      ? 'No users match "$_searchQuery"'
                                      : 'No users registered yet',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            itemCount: filteredUsers.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) => _buildUserCard(
                              filteredUsers[index],
                              currentUserId: currentUserId,
                              canEditUsers: canEditUsers,
                              canDeleteUsers: canDeleteUsers,
                            ),
                          ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserCard(
    ProfileModel user, {
    required String currentUserId,
    required bool canEditUsers,
    required bool canDeleteUsers,
  }) {
    final isCurrent = user.id == currentUserId;
    final isSaving = _savingUserIds.contains(user.id);
    final isExpanded = !_collapsedUserIds.contains(user.id);
    final perms = user.effectivePermissions;
    final initial = user.fullName.isNotEmpty
        ? user.fullName[0].toUpperCase()
        : (user.email.isNotEmpty ? user.email[0].toUpperCase() : '?');

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isCurrent ? AppColors.primary : AppColors.silverLight,
          width: isCurrent ? 1.5 : 1.0,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // User Header (Name Only — no Admin / Engineer position tag)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: AppColors.forestMint,
                  child: Text(
                    initial,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.fullName.isNotEmpty
                            ? user.fullName
                            : (user.email.isNotEmpty
                                ? user.email
                                : 'Unnamed User'),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              user.email,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.forestMint,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${perms.activeTabCount}/${UserPermissions.configurableTabs.length} Tabs',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: user.isAdmin ||
                                      user.allowedDivisions.isNotEmpty ||
                                      user.allowedDivisionSites.isNotEmpty
                                  ? AppColors.surfaceSilver
                                  : const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: user.isAdmin ||
                                        user.allowedDivisions.isNotEmpty ||
                                        user.allowedDivisionSites.isNotEmpty
                                    ? AppColors.silverLight
                                    : const Color(0xFFF59E0B),
                              ),
                            ),
                            child: Text(
                              user.divisionAccessSummary,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: user.isAdmin ||
                                        user.allowedDivisions.isNotEmpty ||
                                        user.allowedDivisionSites.isNotEmpty
                                    ? AppColors.textSecondary
                                    : const Color(0xFFB45309),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (isSaving)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                if (canEditUsers)
                  IconButton(
                    icon: Icon(
                      Icons.lock_reset_rounded,
                      color: AppColors.primary,
                      size: 20,
                    ),
                    tooltip: 'Reset Password',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _showResetPasswordDialog(user),
                  ),
                if (canDeleteUsers && !isCurrent)
                  IconButton(
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: AppColors.error,
                      size: 20,
                    ),
                    tooltip: 'Delete User',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _confirmDeleteUser(user),
                  ),
                IconButton(
                  icon: Icon(
                    isExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: AppColors.silverDark,
                  ),
                  tooltip:
                      isExpanded ? 'Hide Tab Permissions' : 'Show Tab Permissions',
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    setState(() {
                      if (isExpanded) {
                        _collapsedUserIds.add(user.id);
                      } else {
                        _collapsedUserIds.remove(user.id);
                      }
                    });
                  },
                ),
              ],
            ),
          ),

          // All-Tabs Multi-Select Matrix (`View`, `Edit`, `Delete`)
          if (isExpanded) ...[
            const Divider(height: 1, color: AppColors.silverLight),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              decoration: const BoxDecoration(
                color: AppColors.surfaceSilver,
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(12),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Tab Permissions',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryDark,
                          letterSpacing: 0.3,
                        ),
                      ),
                      if (canEditUsers)
                        Wrap(
                          spacing: 6,
                          children: [
                            _PresetMiniChip(
                              label: 'All',
                              onTap: () => _applyPermissions(
                                user,
                                UserPermissions.allAccess(),
                                currentUserId: currentUserId,
                              ),
                            ),
                            _PresetMiniChip(
                              label: 'Standard',
                              onTap: () => _applyPermissions(
                                user,
                                UserPermissions.standardDefault(),
                                currentUserId: currentUserId,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (int i = 0;
                      i < UserPermissions.configurableTabs.length;
                      i++) ...[
                    if (i > 0)
                      const Divider(height: 8, color: AppColors.silverLight),
                    _PermissionTabRow(
                      tab: UserPermissions.configurableTabs[i],
                      permission:
                          perms.forTab(UserPermissions.configurableTabs[i]),
                      enabled: canEditUsers && !isSaving,
                      onToggleView: (next) => _applyPermissions(
                        user,
                        perms.toggleAction(
                          UserPermissions.configurableTabs[i],
                          view: next,
                        ),
                        currentUserId: currentUserId,
                      ),
                      onToggleEdit: (next) => _applyPermissions(
                        user,
                        perms.toggleAction(
                          UserPermissions.configurableTabs[i],
                          edit: next,
                        ),
                        currentUserId: currentUserId,
                      ),
                      onToggleDelete: (next) => _applyPermissions(
                        user,
                        perms.toggleAction(
                          UserPermissions.configurableTabs[i],
                          delete: next,
                        ),
                        currentUserId: currentUserId,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  const Divider(height: 1, color: AppColors.silverLight),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Maintenance Divisions (1–8) — View/Edit/Delete',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryDark,
                          letterSpacing: 0.3,
                        ),
                      ),
                      if (!user.isAdmin && canEditUsers)
                        Wrap(
                          spacing: 6,
                          children: [
                            _PresetMiniChip(
                              label: 'All 8',
                              onTap: () => _applyAllowedDivisions(
                                user,
                                kAllMaintenanceDivisions,
                                currentUserId: currentUserId,
                              ),
                            ),
                            _PresetMiniChip(
                              label: 'Clear',
                              onTap: () => _applyAllowedDivisions(
                                user,
                                const [],
                                currentUserId: currentUserId,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (user.isAdmin)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.forestMint,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.silverLight),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.verified_user_outlined,
                            size: 15,
                            color: AppColors.primaryDark,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'All 8 Divisions & All Sites (Admin access)',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: kAllMaintenanceDivisions.map((div) {
                        final selected = user.allowedDivisions.contains(div);
                        return FilterChip(
                          label: Text(div),
                          selected: selected,
                          visualDensity: VisualDensity.compact,
                          selectedColor: AppColors.primary,
                          checkmarkColor: Colors.white,
                          backgroundColor: Colors.white,
                          side: BorderSide(
                            color: selected
                                ? AppColors.primary
                                : AppColors.silverBorder,
                          ),
                          labelStyle: TextStyle(
                            fontSize: 11.5,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w600,
                            color: selected
                                ? Colors.white
                                : AppColors.textPrimary,
                          ),
                          onSelected: canEditUsers && !isSaving
                              ? (on) {
                                  final next = List<String>.from(
                                    user.allowedDivisions,
                                  );
                                  if (on) {
                                    if (!next.contains(div)) next.add(div);
                                  } else {
                                    next.remove(div);
                                  }
                                  _applyAllowedDivisions(
                                    user,
                                    next,
                                    currentUserId: currentUserId,
                                  );
                                }
                              : null,
                        );
                      }).toList(),
                    ),
                  if (!user.isAdmin) ...[
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Assigned Sites — View Only (Zonal Heads)',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryDark,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (canEditUsers && !isSaving)
                          Wrap(
                            spacing: 6,
                            children: [
                              _PresetMiniChip(
                                label: 'Select Sites',
                                onTap: () async {
                                  final picked = await _openSitePicker(
                                    title:
                                        'Assign Sites • ${user.fullName.isNotEmpty ? user.fullName : user.email}',
                                    selectedSites: user.allowedDivisionSites,
                                    selectedDivisions: user.allowedDivisions,
                                  );
                                  if (picked != null) {
                                    await _applyAllowedDivisionSites(
                                      user,
                                      picked,
                                      currentUserId: currentUserId,
                                    );
                                  }
                                },
                              ),
                              if (user.allowedDivisionSites.isNotEmpty)
                                _PresetMiniChip(
                                  label: 'Clear Sites',
                                  onTap: () => _applyAllowedDivisionSites(
                                    user,
                                    const [],
                                    currentUserId: currentUserId,
                                  ),
                                ),
                            ],
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (user.allowedDivisionSites.isEmpty)
                      Text(
                        user.allowedDivisions.isEmpty
                            ? 'No divisions or sites assigned yet.'
                            : 'Division leads can edit/delete in assigned division(s). Add Zonal Head sites here for view-only access.',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      )
                    else
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: user.allowedDivisionSites.map((site) {
                          return InputChip(
                            label: Text(
                              site,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            visualDensity: VisualDensity.compact,
                            backgroundColor: Colors.white,
                            side: const BorderSide(
                              color: AppColors.silverBorder,
                            ),
                            onDeleted: canEditUsers && !isSaving
                                ? () {
                                    final next = user.allowedDivisionSites
                                        .where((s) => s != site)
                                        .toList();
                                    _applyAllowedDivisionSites(
                                      user,
                                      next,
                                      currentUserId: currentUserId,
                                    );
                                  }
                                : null,
                          );
                        }).toList(),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PresetMiniChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _PresetMiniChip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.silverBorder),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: AppColors.primary,
          ),
        ),
      ),
    );
  }
}

class _PermissionTabRow extends StatelessWidget {
  final AppTab tab;
  final TabPermission permission;
  final bool enabled;
  final ValueChanged<bool> onToggleView;
  final ValueChanged<bool> onToggleEdit;
  final ValueChanged<bool> onToggleDelete;

  const _PermissionTabRow({
    required this.tab,
    required this.permission,
    required this.enabled,
    required this.onToggleView,
    required this.onToggleEdit,
    required this.onToggleDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(
            tab.icon,
            size: 16,
            color: permission.view ? AppColors.primary : AppColors.silverDark,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              tab.label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: permission.view ? FontWeight.w700 : FontWeight.w500,
                color: permission.view
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 6),
          _ActionToggleButton(
            label: 'View',
            selected: permission.view,
            activeColor: AppColors.primary,
            onTap: enabled ? () => onToggleView(!permission.view) : null,
          ),
          const SizedBox(width: 4),
          _ActionToggleButton(
            label: 'Edit',
            selected: permission.edit,
            activeColor: const Color(0xFFD97706),
            onTap: enabled ? () => onToggleEdit(!permission.edit) : null,
          ),
          const SizedBox(width: 4),
          _ActionToggleButton(
            label: 'Delete',
            selected: permission.delete,
            activeColor: AppColors.error,
            onTap: enabled ? () => onToggleDelete(!permission.delete) : null,
          ),
        ],
      ),
    );
  }
}

class _ActionToggleButton extends StatelessWidget {
  final String label;
  final bool selected;
  final Color activeColor;
  final VoidCallback? onTap;

  const _ActionToggleButton({
    required this.label,
    required this.selected,
    required this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = selected ? activeColor.withValues(alpha: 0.14) : Colors.white;
    final borderColor = selected ? activeColor : AppColors.silverBorder;
    final textColor = selected ? activeColor : AppColors.textSecondary;

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: borderColor,
              width: selected ? 1.3 : 0.9,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                selected
                    ? Icons.check_box_rounded
                    : Icons.check_box_outline_blank_rounded,
                size: 13,
                color: textColor,
              ),
              const SizedBox(width: 3),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: textColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AssignDivisionSitesDialog extends StatefulWidget {
  final String title;
  final List<TrackerSite> availableSites;
  final List<String> initialSelectedSites;
  final List<String> coveredDivisions;

  const _AssignDivisionSitesDialog({
    required this.title,
    required this.availableSites,
    required this.initialSelectedSites,
    required this.coveredDivisions,
  });

  @override
  State<_AssignDivisionSitesDialog> createState() =>
      _AssignDivisionSitesDialogState();
}

class _AssignDivisionSitesDialogState
    extends State<_AssignDivisionSitesDialog> {
  late final TextEditingController _searchCtrl;
  late final Set<String> _selectedLower;
  late final Map<String, String> _displayByLower;
  String _divisionFilter = 'All';
  String _query = '';

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController();
    _selectedLower = {};
    _displayByLower = {};
    for (final site in widget.availableSites) {
      if (site.site.trim().isNotEmpty) {
        _displayByLower[site.site.trim().toLowerCase()] = site.site.trim();
      }
    }
    for (final raw in widget.initialSelectedSites) {
      final clean = raw.trim();
      if (clean.isNotEmpty) {
        final key = clean.toLowerCase();
        _selectedLower.add(key);
        _displayByLower.putIfAbsent(key, () => clean);
      }
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final allSites = <TrackerSite>[...widget.availableSites];
    final knownLower =
        allSites.map((s) => s.site.trim().toLowerCase()).toSet();
    for (final raw in widget.initialSelectedSites) {
      final clean = raw.trim();
      if (clean.isNotEmpty && knownLower.add(clean.toLowerCase())) {
        allSites.add(TrackerSite(site: clean, region: '', division: ''));
      }
    }

    final q = _query.trim().toLowerCase();
    final filtered = allSites.where((s) {
      if (_divisionFilter != 'All' && s.division != _divisionFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      return s.site.toLowerCase().contains(q) ||
          s.division.toLowerCase().contains(q) ||
          s.region.toLowerCase().contains(q) ||
          s.area.toLowerCase().contains(q);
    }).toList();

    return AlertDialog(
      title: Text(
        widget.title,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: AppColors.primaryDark,
        ),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      content: SizedBox(
        width: 480,
        height: 440,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Search site, division, or area...',
                prefixIcon: const Icon(Icons.search_rounded, size: 18),
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 16),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final div in ['All', ...kAllMaintenanceDivisions])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(div),
                        selected: _divisionFilter == div,
                        visualDensity: VisualDensity.compact,
                        showCheckmark: false,
                        selectedColor: AppColors.primary,
                        labelStyle: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: _divisionFilter == div
                              ? Colors.white
                              : AppColors.textPrimary,
                        ),
                        onSelected: (_) => setState(() => _divisionFilter = div),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    '${_selectedLower.length} selected (${filtered.length} shown)',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Wrap(
                  spacing: 6,
                  children: [
                    _PresetMiniChip(
                      label: 'Select Shown',
                      onTap: () => setState(() {
                        for (final s in filtered) {
                          final key = s.site.trim().toLowerCase();
                          if (key.isNotEmpty) {
                            _selectedLower.add(key);
                            _displayByLower[key] = s.site.trim();
                          }
                        }
                      }),
                    ),
                    _PresetMiniChip(
                      label: 'Clear All',
                      onTap: () => setState(() => _selectedLower.clear()),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Divider(height: 1, color: AppColors.silverLight),
            Expanded(
              child: filtered.isEmpty
                  ? const Center(
                      child: Text(
                        'No sites match the filter.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, idx) {
                        final site = filtered[idx];
                        final key = site.site.trim().toLowerCase();
                        final checked = _selectedLower.contains(key);
                        final coveredByDiv = site.division.isNotEmpty &&
                            widget.coveredDivisions.contains(site.division);
                        final subtitleParts = <String>[
                          if (site.division.isNotEmpty) site.division,
                          if (site.zonalName.isNotEmpty) site.zonalName,
                          if (site.region.isNotEmpty) site.region,
                          if (coveredByDiv) 'Covered by division',
                        ];
                        return CheckboxListTile(
                          value: checked,
                          dense: true,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(
                            site.site,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: subtitleParts.isNotEmpty
                              ? Text(
                                  subtitleParts.join(' • '),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: coveredByDiv
                                        ? AppColors.primary
                                        : AppColors.textSecondary,
                                  ),
                                )
                              : null,
                          onChanged: (val) => setState(() {
                            if (val == true) {
                              _selectedLower.add(key);
                              _displayByLower[key] = site.site.trim();
                            } else {
                              _selectedLower.remove(key);
                            }
                          }),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final result = _selectedLower
                .map((k) => _displayByLower[k] ?? k)
                .toList();
            Navigator.of(context).pop(ProfileModel.normalizeSites(result));
          },
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
          child: const Text('Save Sites'),
        ),
      ],
    );
  }
}
