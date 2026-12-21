import 'division_tracker_models.dart';
import 'managed_site_model.dart';
import 'zonal_models.dart';

/// Unified base record in `public.site_master` shared across:
/// - Schedule (`scheduleName`, when `isSchedule == true`)
/// - Cash Checking (`toZonalSite()`, when `isCashChecking == true` & assigned)
/// - Maintenance Tracker (`toTrackerSite()`, when `isMaintenance == true` & assigned)
class SiteMasterEntry {
  final String id;
  final int? sNo;
  final String siteCode;
  final String name;
  final String scheduleName;
  final String region;
  final String divisionName;
  final String zonalName;
  final String inCharge;
  final String area;
  final bool isSchedule;
  final bool isCashChecking;
  final bool isMaintenance;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const SiteMasterEntry({
    required this.id,
    this.sNo,
    required this.siteCode,
    required this.name,
    required this.scheduleName,
    this.region = 'Tamil Nadu',
    this.divisionName = '',
    this.zonalName = '',
    this.inCharge = '',
    this.area = '',
    this.isSchedule = true,
    this.isCashChecking = true,
    this.isMaintenance = true,
    this.isActive = true,
    this.createdAt,
    this.updatedAt,
  });

  factory SiteMasterEntry.fromJson(Map<String, dynamic> json) {
    final name = (json['name']?.toString() ?? '').trim();
    final rawCode = (json['site_code']?.toString() ?? '').trim().toUpperCase();
    final rawSchedule = (json['schedule_name']?.toString() ?? '').trim();
    return SiteMasterEntry(
      id: (json['id']?.toString() ?? '').trim(),
      sNo: json['s_no'] is int
          ? json['s_no'] as int
          : int.tryParse(json['s_no']?.toString() ?? ''),
      siteCode: rawCode.isNotEmpty ? rawCode : ManagedSite.suggestCode(name),
      name: name,
      scheduleName:
          (rawSchedule.isNotEmpty ? rawSchedule : name).toUpperCase(),
      region: (json['region']?.toString() ?? 'Tamil Nadu').trim().isEmpty
          ? 'Tamil Nadu'
          : json['region'].toString().trim(),
      divisionName: (json['division_name']?.toString() ?? '').trim(),
      zonalName: (json['zonal_name']?.toString() ?? '').trim(),
      inCharge: (json['in_charge']?.toString() ?? '').trim(),
      area: (json['area']?.toString() ?? '').trim(),
      isSchedule: json['is_schedule'] != false,
      isCashChecking: json['is_cash_checking'] != false,
      isMaintenance: json['is_maintenance'] != false,
      isActive: json['is_active'] != false,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString())
          : null,
    );
  }

  Map<String, dynamic> toInsertJson() => {
        if (sNo != null) 's_no': sNo,
        'site_code': siteCode.trim().toUpperCase(),
        'name': name.trim(),
        'schedule_name':
            (scheduleName.trim().isNotEmpty ? scheduleName : name)
                .trim()
                .toUpperCase(),
        'region': region.trim().isEmpty
            ? inferRegionFromDivisionOrZone(
                division: divisionName,
                zone: zonalName,
              )
            : region.trim(),
        'division_name': divisionName.trim(),
        'zonal_name': zonalName.trim(),
        'in_charge': inCharge.trim(),
        'area': area.trim(),
        'is_schedule': isSchedule,
        'is_cash_checking': isCashChecking,
        'is_maintenance': isMaintenance,
        'is_active': isActive,
      };

  Map<String, dynamic> toUpdateJson() => toInsertJson();

  SiteMasterEntry copyWith({
    String? id,
    int? sNo,
    String? siteCode,
    String? name,
    String? scheduleName,
    String? region,
    String? divisionName,
    String? zonalName,
    String? inCharge,
    String? area,
    bool? isSchedule,
    bool? isCashChecking,
    bool? isMaintenance,
    bool? isActive,
  }) {
    return SiteMasterEntry(
      id: id ?? this.id,
      sNo: sNo ?? this.sNo,
      siteCode: siteCode ?? this.siteCode,
      name: name ?? this.name,
      scheduleName: scheduleName ?? this.scheduleName,
      region: region ?? this.region,
      divisionName: divisionName ?? this.divisionName,
      zonalName: zonalName ?? this.zonalName,
      inCharge: inCharge ?? this.inCharge,
      area: area ?? this.area,
      isSchedule: isSchedule ?? this.isSchedule,
      isCashChecking: isCashChecking ?? this.isCashChecking,
      isMaintenance: isMaintenance ?? this.isMaintenance,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  TrackerSite toTrackerSite() => TrackerSite(
        dbId: id,
        sNo: sNo?.toString() ?? '',
        site: name,
        siteCode: siteCode,
        scheduleName: scheduleName,
        region: region,
        division: divisionName,
        zonalName: zonalName,
        inCharge: inCharge,
        area: area,
        isSchedule: isSchedule,
        isCashChecking: isCashChecking,
        isMaintenance: isMaintenance,
      );

  Site toZonalSite() => Site(
        id: siteCode,
        name: name,
        state: region,
        zone: zonalName.isNotEmpty ? zonalName : divisionName,
      );
}
