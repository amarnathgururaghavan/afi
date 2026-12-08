import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/user_permissions_model.dart';
import '../providers/auth_provider.dart';
import '../providers/zonal_provider.dart';
import '../utils/constants.dart';
import 'maintenance_complaints_dashboard.dart';

/// The "My Zonal" module view featuring:
/// 1. Target Retail Outlets: OWP (Old Washermanpet), TPT (Tondiarpet), WIM (Wimco Nagar)
/// 2. Maintenance Complaints Dashboard with Realtime Sync & 1-Click Status Cycling
/// 3. 4-Nozzle Cash Verification & Reconciliation (A1, A2, B1, B2) with Denominations Calculator
class MyZonalView extends StatefulWidget {
  final int initialTabIndex;
  const MyZonalView({super.key, this.initialTabIndex = 0});

  @override
  State<MyZonalView> createState() => _MyZonalViewState();
}

class _MyZonalViewState extends State<MyZonalView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final zonal = Provider.of<ZonalProvider>(context, listen: false);
      zonal.initialize(userId: auth.currentUserId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final canEditComplaints = auth.canEdit(AppTab.zonalComplaints);
    final canDeleteComplaints = auth.canDelete(AppTab.zonalComplaints);
    final canEditCash = auth.canEdit(AppTab.zonalCash);
    final canDeleteCash = auth.canDelete(AppTab.zonalCash);

    return Consumer<ZonalProvider>(
      builder: (context, zonal, _) {
        final activeIndex =
            (widget.initialTabIndex >= 0 && widget.initialTabIndex < 2)
                ? widget.initialTabIndex
                : 0;

        return IndexedStack(
          index: activeIndex,
          children: [
            MaintenanceComplaintsDashboard(
              provider: zonal,
              emptySitesMessage:
                  'No zonal sites added yet. Go to Settings > Sites and enable Zonal to add one.',
              allowAdd: canEditComplaints,
              allowEdit: canEditComplaints,
              allowDelete: canDeleteComplaints,
            ),
            _CashCheckingDashboard(
              zonal: zonal,
              canEdit: canEditCash,
              canDelete: canDeleteCash,
            ),
          ],
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// 2. 4-NOZZLE CASH VERIFICATION & RECONCILIATION DASHBOARD
// ═══════════════════════════════════════════════════════════════════════════════

class _CashCheckingDashboard extends StatefulWidget {
  final ZonalProvider zonal;
  final bool canEdit;
  final bool canDelete;
  const _CashCheckingDashboard({
    required this.zonal,
    this.canEdit = true,
    this.canDelete = true,
  });

  @override
  State<_CashCheckingDashboard> createState() => _CashCheckingDashboardState();
}

class _CashCheckingDashboardState extends State<_CashCheckingDashboard> {
  int _subTabIndex = 0; // 0 = Entry Form, 1 = History

  @override
  Widget build(BuildContext context) {
    final zonal = widget.zonal;
    final effectiveSubTab = widget.canEdit ? _subTabIndex : 1;

    return Column(
      children: [
        // Sub-switcher: New Entry vs History
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          color: AppColors.surfaceSilver,
          child: Row(
            children: [
              Expanded(
                child: widget.canEdit
                    ? SegmentedButton<int>(
                        segments: const [
                          ButtonSegment(
                            value: 0,
                            label: Text('New Verification',
                                style: TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w700)),
                            icon: Icon(Icons.edit_note_rounded, size: 18),
                          ),
                          ButtonSegment(
                            value: 1,
                            label: Text('Verification History',
                                style: TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w700)),
                            icon: Icon(Icons.history_rounded, size: 18),
                          ),
                        ],
                        selected: {effectiveSubTab},
                        onSelectionChanged: (set) {
                          setState(() => _subTabIndex = set.first);
                          if (_subTabIndex == 1) zonal.loadHistory();
                        },
                      )
                    : Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.silverLight),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.history_rounded,
                                size: 18, color: AppColors.primary),
                            const SizedBox(width: 8),
                            Text(
                              'Verification History (View Only)',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),

        // Sub Tab Body
        Expanded(
          child: effectiveSubTab == 0
              ? _CashVerificationForm(zonal: zonal)
              : _CashVerificationHistory(
                  zonal: zonal,
                  canDelete: widget.canDelete,
                ),
        ),
      ],
    );
  }
}

class _CashVerificationForm extends StatefulWidget {
  final ZonalProvider zonal;
  const _CashVerificationForm({required this.zonal});

  @override
  State<_CashVerificationForm> createState() => _CashVerificationFormState();
}

class _CashVerificationFormState extends State<_CashVerificationForm> {
  static final DateFormat _entryDateFormat = DateFormat('dd MMM yyyy');

  final TextEditingController _remarksCtrl = TextEditingController();

  // Controllers per nozzle
  final Map<String, TextEditingController> _openCtrls = {};
  final Map<String, TextEditingController> _closeCtrls = {};
  final Map<String, TextEditingController> _cardCtrls = {};
  final Map<String, TextEditingController> _upiCtrls = {};
  final Map<String, TextEditingController> _expCtrls = {};
  final Map<String, TextEditingController> _remarkCtrls = {};
  final Map<String, Map<String, TextEditingController>> _denomCtrls = {};

  final List<String> denominations = ['500', '200', '100', '50', '20', '10', 'coins'];

  @override
  void initState() {
    super.initState();
    for (final name in widget.zonal.nozzleNames) {
      final f = widget.zonal.nozzleForms[name]!;
      _openCtrls[name] = TextEditingController(text: f.openingReading > 0 ? f.openingReading.toStringAsFixed(2) : '');
      _closeCtrls[name] = TextEditingController(text: f.closingReading > 0 ? f.closingReading.toStringAsFixed(2) : '');
      _cardCtrls[name] = TextEditingController(text: f.cardAmount > 0 ? f.cardAmount.toStringAsFixed(2) : '');
      _upiCtrls[name] = TextEditingController(text: f.upiAmount > 0 ? f.upiAmount.toStringAsFixed(2) : '');
      _expCtrls[name] = TextEditingController(text: f.otherExpAmount > 0 ? f.otherExpAmount.toStringAsFixed(2) : '');
      _remarkCtrls[name] = TextEditingController(text: f.otherExpRemark);

      _denomCtrls[name] = {};
      for (final d in denominations) {
        final count = f.denominations[d] ?? 0;
        _denomCtrls[name]![d] = TextEditingController(text: count > 0 ? count.toString() : '');
      }
    }
  }

  @override
  void dispose() {
    _remarksCtrl.dispose();
    for (final c in _openCtrls.values) {
      c.dispose();
    }
    for (final c in _closeCtrls.values) {
      c.dispose();
    }
    for (final c in _cardCtrls.values) {
      c.dispose();
    }
    for (final c in _upiCtrls.values) {
      c.dispose();
    }
    for (final c in _expCtrls.values) {
      c.dispose();
    }
    for (final c in _remarkCtrls.values) {
      c.dispose();
    }
    for (final m in _denomCtrls.values) {
      for (final c in m.values) {
        c.dispose();
      }
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final zonal = widget.zonal;
    final activeNozzle = zonal.activeNozzleName;
    final activeForm = zonal.activeNozzleForm;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ─── Header Card: Outlet & Date Selection ──────────────────────────
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.silverLight),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('RETAIL OUTLET', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.silverDark)),
                      const SizedBox(height: 4),
                      if (zonal.sites.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            'No Zonal sites yet (add in Settings > Sites)',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        )
                      else
                        DropdownButton<String>(
                          value: zonal.sites.any((s) => s.id == zonal.cashSiteId)
                              ? zonal.cashSiteId
                              : zonal.sites.first.id,
                          isExpanded: true,
                          underline: const SizedBox.shrink(),
                          items: zonal.sites
                              .map(
                                (s) => DropdownMenuItem(
                                  value: s.id,
                                  child: Text('${s.name} (${s.id})'),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) zonal.setCashSiteId(val);
                          },
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('ENTRY DATE', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.silverDark)),
                      const SizedBox(height: 4),
                      InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: zonal.cashEntryDate,
                            firstDate: DateTime(2024),
                            lastDate: DateTime(2030),
                          );
                          if (picked != null) zonal.setCashEntryDate(picked);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceSilver,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _entryDateFormat.format(zonal.cashEntryDate),
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                              ),
                              Icon(Icons.calendar_month, size: 16, color: AppColors.primary),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // ─── 4-Nozzle Selector Tabs (A1, A2, B1, B2) ───────────────────────
          Row(
            children: List.generate(zonal.nozzleNames.length, (idx) {
              final name = zonal.nozzleNames[idx];
              final isSel = idx == zonal.activeNozzleIndex;
              final form = zonal.nozzleForms[name]!;
              final diff = form.difference;

              Color indicatorColor = AppColors.success;
              if (diff.abs() > 0.01) {
                indicatorColor = diff < 0 ? AppColors.error : AppColors.accent;
              }

              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: idx < 3 ? 6.0 : 0),
                  child: InkWell(
                    onTap: () => zonal.setActiveNozzleIndex(idx),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: isSel ? AppColors.primary : Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isSel ? AppColors.primary : AppColors.silverLight,
                          width: isSel ? 2 : 1,
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(
                            'Nozzle $name',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: isSel ? Colors.white : AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: form.saleAmount > 0 ? indicatorColor : Colors.grey.shade300,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 12),

          // ─── Active Nozzle Card ─────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.silverLight),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'NOZZLE $activeNozzle SHIFT READINGS',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDark,
                        letterSpacing: 0.8,
                      ),
                    ),
                    _buildDifferenceBadge(activeForm.difference),
                  ],
                ),
                const SizedBox(height: 12),

                // Opening & Closing Readings
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _openCtrls[activeNozzle],
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Opening Reading',
                          hintText: '0.00',
                          isDense: true,
                        ),
                        onChanged: (val) {
                          final open = double.tryParse(val) ?? 0.0;
                          final close = double.tryParse(_closeCtrls[activeNozzle]!.text) ?? 0.0;
                          zonal.updateNozzleReadings(
                            nozzleName: activeNozzle,
                            opening: open,
                            closing: close,
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _closeCtrls[activeNozzle],
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Closing Reading',
                          hintText: '0.00',
                          isDense: true,
                        ),
                        onChanged: (val) {
                          final open = double.tryParse(_openCtrls[activeNozzle]!.text) ?? 0.0;
                          final close = double.tryParse(val) ?? 0.0;
                          zonal.updateNozzleReadings(
                            nozzleName: activeNozzle,
                            opening: open,
                            closing: close,
                          );
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Sale Amount Display
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.forestMint.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.forestMint),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total Fuel Sale (Closing - Opening):',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primaryDark),
                      ),
                      Text(
                        '₹${activeForm.saleAmount.toStringAsFixed(2)}',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Non-Cash Collections: Card, UPI, Other Exp
                const Text(
                  'NON-CASH COLLECTIONS & EXPENSES',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.silverDark),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _cardCtrls[activeNozzle],
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Card (POS) ₹', isDense: true),
                        onChanged: (val) {
                          zonal.updateNozzleNonCash(
                            nozzleName: activeNozzle,
                            card: double.tryParse(val) ?? 0.0,
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _upiCtrls[activeNozzle],
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'UPI (QR) ₹', isDense: true),
                        onChanged: (val) {
                          zonal.updateNozzleNonCash(
                            nozzleName: activeNozzle,
                            upi: double.tryParse(val) ?? 0.0,
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _expCtrls[activeNozzle],
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Other Exp ₹', isDense: true),
                        onChanged: (val) {
                          zonal.updateNozzleNonCash(
                            nozzleName: activeNozzle,
                            otherExp: double.tryParse(val) ?? 0.0,
                          );
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _remarkCtrls[activeNozzle],
                  decoration: const InputDecoration(
                    labelText: 'Expense / Shift Note for this Nozzle (optional)',
                    isDense: true,
                  ),
                  onChanged: (val) {
                    zonal.updateNozzleNonCash(nozzleName: activeNozzle, remark: val);
                  },
                ),
                const SizedBox(height: 16),

                // Denominations Table
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'DENOMINATIONS CALCULATOR',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.silverDark),
                    ),
                    Text(
                      'Cash Total: ₹${activeForm.cashTotal.toStringAsFixed(2)}',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.primary),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _buildDenominationGrid(activeNozzle, activeForm, zonal),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // ─── Overall 4-Nozzle Reconciliation Summary Card ───────────────────
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.primaryDark, AppColors.primary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x22000000),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'OVERALL SHIFT RECONCILIATION (ALL 4 NOZZLES)',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.accentLight,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _buildSummaryStat('Total Sales', '₹${zonal.totalSales.toStringAsFixed(2)}'),
                    _buildSummaryStat('Total Cash', '₹${zonal.totalCash.toStringAsFixed(2)}'),
                    _buildSummaryStat('Total Card', '₹${zonal.totalCard.toStringAsFixed(2)}'),
                    _buildSummaryStat('Total UPI', '₹${zonal.totalUpi.toStringAsFixed(2)}'),
                  ],
                ),
                const SizedBox(height: 10),
                const Divider(color: Colors.white24, height: 1),
                const SizedBox(height: 10),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'NET DIFFERENCE',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white70),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${zonal.overallNetDifference >= 0 ? '+' : ''}₹${zonal.overallNetDifference.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                            color: zonal.overallNetDifference.abs() < 0.01
                                ? const Color(0xFF86EFAC)
                                : zonal.overallNetDifference < 0
                                    ? const Color(0xFFFCA5A5)
                                    : const Color(0xFFFDE047),
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'STATUS: ${zonal.computedManualStatus.toUpperCase()}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Remarks Input
          TextField(
            controller: _remarksCtrl,
            decoration: const InputDecoration(
              labelText: 'Overall Verification Remarks (Optional)',
              hintText: 'e.g. Day shift closing verified by supervisor',
              filled: true,
              fillColor: Colors.white,
            ),
            onChanged: (v) => zonal.setCashRemarks(v),
          ),
          const SizedBox(height: 16),

          // Submit Button
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              icon: zonal.isSubmittingCash
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : const Icon(Icons.cloud_upload_rounded),
              label: Text(
                zonal.isSubmittingCash ? 'Saving Verification...' : 'Submit 4-Nozzle Verification',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              onPressed: (zonal.isSubmittingCash || zonal.sites.isEmpty)
                  ? null
                  : () async {
                      try {
                        await zonal.submitCashVerification();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Cash Verification saved successfully to Supabase!'),
                              backgroundColor: AppColors.success,
                            ),
                          );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Submission failed: $e'),
                              backgroundColor: AppColors.error,
                            ),
                          );
                        }
                      }
                    },
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildSummaryStat(String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 10, color: Colors.white70)),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildDifferenceBadge(double diff) {
    Color bg;
    Color text;
    String label;

    if (diff.abs() < 0.01) {
      bg = const Color(0xFFDCFCE7);
      text = const Color(0xFF15803D);
      label = 'Balanced (₹0.00)';
    } else if (diff < 0) {
      bg = const Color(0xFFFEE2E2);
      text = const Color(0xFFB91C1C);
      label = 'Shortage (-₹${diff.abs().toStringAsFixed(2)})';
    } else {
      bg = const Color(0xFFFEF3C7);
      text = const Color(0xFFB45309);
      label = 'Surplus (+₹${diff.toStringAsFixed(2)})';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: text,
        ),
      ),
    );
  }

  Widget _buildDenominationGrid(String nozzleName, NozzleFormState form, ZonalProvider zonal) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppColors.surfaceSilver,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: denominations.map((d) {
          final isCoins = d == 'coins';
          final multiplier = isCoins ? 1 : int.parse(d);
          final ctrl = _denomCtrls[nozzleName]![d]!;
          final count = form.denominations[d] ?? 0;
          final subtotal = count * multiplier;

          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                SizedBox(
                  width: 55,
                  child: Text(
                    isCoins ? 'Coins' : '₹$d',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                ),
                const Text('×', style: TextStyle(color: Colors.grey)),
                const SizedBox(width: 8),
                SizedBox(
                  width: 80,
                  height: 32,
                  child: TextField(
                    controller: ctrl,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    decoration: InputDecoration(
                      hintText: '0',
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(6),
                        borderSide: const BorderSide(color: AppColors.silverLight),
                      ),
                    ),
                    onChanged: (val) {
                      final c = int.tryParse(val) ?? 0;
                      zonal.updateNozzleDenomination(
                        nozzleName: nozzleName,
                        denomKey: d,
                        count: c,
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                const Text('=', style: TextStyle(color: Colors.grey)),
                const Spacer(),
                Text(
                  '₹${subtotal.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// 3. CASH VERIFICATION HISTORY LOG
// ═══════════════════════════════════════════════════════════════════════════════

class _CashVerificationHistory extends StatelessWidget {
  static final DateFormat _historyDateFormat = DateFormat('dd MMM yyyy');

  final ZonalProvider zonal;
  final bool canDelete;
  const _CashVerificationHistory({
    required this.zonal,
    this.canDelete = true,
  });

  Future<void> _confirmDelete(BuildContext context, String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Verification?'),
        content: const Text(
          'Are you sure you want to delete this cash verification record?',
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
      await zonal.deleteVerification(id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Verification record deleted'),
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

  @override
  Widget build(BuildContext context) {
    if (zonal.history.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.receipt_long_outlined, size: 54, color: AppColors.silverDark),
              const SizedBox(height: 12),
              const Text(
                'No cash verification entries submitted yet.',
                style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.refresh),
                label: const Text('Refresh History'),
                onPressed: () => zonal.loadHistory(),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: zonal.history.length,
      itemBuilder: (context, index) {
        final item = zonal.history[index];
        final isShortage = item.manualStatus == 'shortage';
        final isOkay = item.manualStatus == 'okay';

        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          elevation: 1,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          child: ExpansionTile(
            leading: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: isOkay
                    ? AppColors.forestMint
                    : isShortage
                        ? const Color(0xFFFEE2E2)
                        : const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                item.siteId,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: isOkay
                      ? AppColors.primary
                      : isShortage
                          ? AppColors.error
                          : AppColors.accent,
                ),
              ),
            ),
            title: Text(
              '${_historyDateFormat.format(item.entryDate)}  •  ${item.entryTime}',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
            subtitle: Text(
              'Sales: ₹${item.totalSales.toStringAsFixed(2)}  |  Diff: ₹${item.netDifference.toStringAsFixed(2)}',
              style: TextStyle(
                fontSize: 11,
                color: isShortage ? AppColors.error : AppColors.textSecondary,
                fontWeight: isShortage ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (item.remarks != null && item.remarks!.isNotEmpty) ...[
                      Text('Remarks: ${item.remarks}', style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic)),
                      const SizedBox(height: 8),
                    ],
                    if (canDelete)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 16,
                            color: AppColors.error,
                          ),
                          label: const Text(
                            'Delete Record',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.error,
                            ),
                          ),
                          onPressed: () => _confirmDelete(context, item.id),
                        ),
                      ),
                    const Text('NOZZLE DETAILS', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.silverDark)),
                    const SizedBox(height: 6),
                    ...item.nozzles.map((n) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceSilver,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Nozzle ${n.nozzleName}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                            Text('Sale: ₹${n.saleAmount.toStringAsFixed(2)}', style: const TextStyle(fontSize: 11)),
                            Text('Cash: ₹${n.cashTotal.toStringAsFixed(2)}', style: const TextStyle(fontSize: 11)),
                            Text(
                              'Diff: ₹${n.difference.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: n.difference.abs() < 0.01
                                    ? AppColors.success
                                    : n.difference < 0
                                        ? AppColors.error
                                        : AppColors.accent,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
