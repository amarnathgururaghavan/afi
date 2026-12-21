/// Models representing live Google Sheet data for
/// "Thenpandian Group - Maintenance Complaint Tracker" inside My Division.

/// Canonical list of all 8 maintenance divisions across TN, KA, and TG.
const List<String> kAllMaintenanceDivisions = [
  'Division 1',
  'Division 2',
  'Division 3',
  'Division 4',
  'Division 5',
  'Division 6',
  'Division 7',
  'Division 8',
];

/// Canonical list of the 7 Tamil Nadu Zonal names.
const List<String> kAllZonalNames = [
  'TN-I',
  'TN-II',
  'TN-III',
  'TN-IV',
  'TN-V',
  'TN-VI',
  'TN-VII',
];

/// Additional zones present in the Karnataka Google Sheet directory.
const List<String> kAdditionalSheetZones = [
  'KA-I',
  'KA-II',
  'KA-III',
  'KA-IV',
];

/// Combines the 7 primary zones with KA/custom zones, deduplicated and ordered.
List<String> allZonalOptions([Iterable<String> extra = const []]) {
  final seen = <String>{};
  final out = <String>[];
  for (final z in [...kAllZonalNames, ...kAdditionalSheetZones, ...extra]) {
    final clean = z.trim();
    if (clean.isNotEmpty && seen.add(clean.toUpperCase())) {
      out.add(clean);
    }
  }
  return out;
}

/// Derives region name from Division Name / Zonal Name tags.
String inferRegionFromDivisionOrZone({
  required String division,
  required String zone,
}) {
  final d = division.trim();
  final z = zone.trim().toUpperCase();
  if (d == 'Division 8') return 'Telangana';
  if (d == 'Division 5' ||
      d == 'Division 6' ||
      d == 'Division 7' ||
      z.startsWith('KA')) {
    return 'Karnataka';
  }
  return 'Tamil Nadu';
}

class TrackerSite {
  final String dbId;
  final String sNo;
  final String site;
  final String siteCode;
  final String scheduleName;
  final String region;
  final String division;
  final String zonalName;
  final String inCharge;
  final String area;
  final bool isSchedule;
  final bool isCashChecking;
  final bool isMaintenance;

  const TrackerSite({
    this.dbId = '',
    this.sNo = '',
    required this.site,
    this.siteCode = '',
    this.scheduleName = '',
    required this.region,
    required this.division,
    this.zonalName = '',
    this.inCharge = '',
    this.area = '',
    this.isSchedule = true,
    this.isCashChecking = true,
    this.isMaintenance = true,
  });

  factory TrackerSite.fromJson(Map<String, dynamic> json) {
    return TrackerSite(
      dbId: (json['dbId']?.toString() ?? json['id']?.toString() ?? '').trim(),
      sNo: json['sNo']?.toString() ?? '',
      site: (json['site']?.toString() ?? '').trim(),
      siteCode: (json['siteCode']?.toString() ?? '').trim().toUpperCase(),
      scheduleName: (json['scheduleName']?.toString() ?? '').trim().toUpperCase(),
      region: (json['region']?.toString() ?? '').trim(),
      division: (json['division']?.toString() ?? '').trim(),
      zonalName: (json['zonalName']?.toString() ?? json['zone']?.toString() ?? '')
          .trim(),
      inCharge: (json['inCharge']?.toString() ?? '').trim(),
      area: (json['area']?.toString() ?? '').trim(),
      isSchedule: json['isSchedule'] != false,
      isCashChecking: json['isCashChecking'] != false,
      isMaintenance: json['isMaintenance'] != false,
    );
  }

  TrackerSite copyWith({
    String? dbId,
    String? sNo,
    String? site,
    String? siteCode,
    String? scheduleName,
    String? region,
    String? division,
    String? zonalName,
    String? inCharge,
    String? area,
    bool? isSchedule,
    bool? isCashChecking,
    bool? isMaintenance,
  }) {
    return TrackerSite(
      dbId: dbId ?? this.dbId,
      sNo: sNo ?? this.sNo,
      site: site ?? this.site,
      siteCode: siteCode ?? this.siteCode,
      scheduleName: scheduleName ?? this.scheduleName,
      region: region ?? this.region,
      division: division ?? this.division,
      zonalName: zonalName ?? this.zonalName,
      inCharge: inCharge ?? this.inCharge,
      area: area ?? this.area,
      isSchedule: isSchedule ?? this.isSchedule,
      isCashChecking: isCashChecking ?? this.isCashChecking,
      isMaintenance: isMaintenance ?? this.isMaintenance,
    );
  }

  Map<String, dynamic> toJson() => {
        'dbId': dbId,
        'sNo': sNo,
        'site': site,
        'siteCode': siteCode,
        'scheduleName': scheduleName,
        'region': region,
        'division': division,
        'zonalName': zonalName,
        'inCharge': inCharge,
        'area': area,
        'isSchedule': isSchedule,
        'isCashChecking': isCashChecking,
        'isMaintenance': isMaintenance,
      };
}

class TrackerDropdowns {
  final List<String> regions;
  final List<String> divisions;
  final List<String> statuses;
  final List<String> departments;
  final List<String> priorities;
  final List<String> brands;
  final List<String> attendedByList;

  const TrackerDropdowns({
    this.regions = const ['Tamil Nadu', 'Karnataka', 'Telangana'],
    this.divisions = const [
      'Division 1',
      'Division 2',
      'Division 3',
      'Division 4',
      'Division 5',
      'Division 6',
      'Division 7',
      'Division 8',
    ],
    this.statuses = const ['Open', 'In Progress', 'Spare Pending', 'Closed'],
    this.departments = const [
      'Mechanical',
      'Electrical',
      'Civil',
      'ATG / Instrumentation',
      'Safety / PESO',
      'Other',
    ],
    this.priorities = const ['Critical', 'High', 'Medium', 'Low'],
    this.brands = const [
      'GASPLUS',
      'PROPEL',
      'SOOPER',
      'TEIPL',
      'TAG',
      'TLIT',
      'Other',
    ],
    this.attendedByList = const [
      'Amarnath Guru',
      'Nandakumar',
      'Venkatesh',
      'Praveen Kumar',
      'Vendor Team',
      'Other',
    ],
  });

  static List<String> _parseStringList(
    dynamic raw,
    List<String> fallback,
  ) {
    if (raw is! List) return fallback;
    final list = raw
        .map((e) => e?.toString().trim() ?? '')
        .where((s) => s.isNotEmpty)
        .toList();
    return list.isEmpty ? fallback : list;
  }

  factory TrackerDropdowns.fromJson(Map<String, dynamic>? json) {
    const defaults = TrackerDropdowns();
    if (json == null) return defaults;
    return TrackerDropdowns(
      regions: _parseStringList(json['regions'], defaults.regions),
      divisions: _parseStringList(json['divisions'], defaults.divisions),
      statuses: _parseStringList(json['statuses'], defaults.statuses),
      departments:
          _parseStringList(json['departments'], defaults.departments),
      priorities: _parseStringList(json['priorities'], defaults.priorities),
      brands: _parseStringList(json['brands'], defaults.brands),
      attendedByList:
          _parseStringList(json['attendedByList'], defaults.attendedByList),
    );
  }
}

class TrackerRegionMeta {
  final String region;
  final String divisionsCovered;

  const TrackerRegionMeta({
    required this.region,
    this.divisionsCovered = '',
  });

  factory TrackerRegionMeta.fromJson(Map<String, dynamic> json) {
    return TrackerRegionMeta(
      region: (json['region']?.toString() ?? '').trim(),
      divisionsCovered: (json['divisionsCovered']?.toString() ?? '').trim(),
    );
  }
}

class TrackerDivisionMeta {
  final String division;
  final String region;
  final String area;
  final String inCharge;

  const TrackerDivisionMeta({
    required this.division,
    required this.region,
    this.area = '',
    this.inCharge = '',
  });

  factory TrackerDivisionMeta.fromJson(Map<String, dynamic> json) {
    return TrackerDivisionMeta(
      division: (json['division']?.toString() ?? '').trim(),
      region: (json['region']?.toString() ?? '').trim(),
      area: (json['area']?.toString() ?? '').trim(),
      inCharge: (json['inCharge']?.toString() ?? '').trim(),
    );
  }
}

class TrackerKaRotationEntry {
  final String month;
  final String division;
  final String area;
  final String visitedBy;

  const TrackerKaRotationEntry({
    required this.month,
    required this.division,
    required this.area,
    required this.visitedBy,
  });

  factory TrackerKaRotationEntry.fromJson(Map<String, dynamic> json) {
    return TrackerKaRotationEntry(
      month: (json['month']?.toString() ?? '').trim(),
      division: (json['division']?.toString() ?? '').trim(),
      area: (json['area']?.toString() ?? '').trim(),
      visitedBy: (json['visitedBy']?.toString() ?? '').trim(),
    );
  }
}

class TrackerZonalZone {
  final String sNo;
  final String state;
  final String zone;
  final String zonalHead;
  final String sitesCovered;
  final String maintenanceDivisions;

  const TrackerZonalZone({
    this.sNo = '',
    required this.state,
    required this.zone,
    required this.zonalHead,
    required this.sitesCovered,
    required this.maintenanceDivisions,
  });

  factory TrackerZonalZone.fromJson(Map<String, dynamic> json) {
    return TrackerZonalZone(
      sNo: (json['sNo']?.toString() ?? '').trim(),
      state: (json['state']?.toString() ?? '').trim(),
      zone: (json['zone']?.toString() ?? '').trim(),
      zonalHead: (json['zonalHead']?.toString() ?? '').trim(),
      sitesCovered: (json['sitesCovered']?.toString() ?? '').trim(),
      maintenanceDivisions:
          (json['maintenanceDivisions']?.toString() ?? '').trim(),
    );
  }
}

class TrackerDivisionLead {
  final String sNo;
  final String region;
  final String division;
  final String divisionLead;
  final String sitesCount;
  final String areaScope;
  final String statusMode;
  final String remarks;

  const TrackerDivisionLead({
    this.sNo = '',
    required this.region,
    required this.division,
    required this.divisionLead,
    this.sitesCount = '',
    this.areaScope = '',
    this.statusMode = '',
    this.remarks = '',
  });

  factory TrackerDivisionLead.fromJson(Map<String, dynamic> json) {
    return TrackerDivisionLead(
      sNo: (json['sNo']?.toString() ?? '').trim(),
      region: (json['region']?.toString() ?? '').trim(),
      division: (json['division']?.toString() ?? '').trim(),
      divisionLead: (json['divisionLead']?.toString() ?? '').trim(),
      sitesCount: (json['sitesCount']?.toString() ?? '').trim(),
      areaScope: (json['areaScope']?.toString() ?? '').trim(),
      statusMode: (json['statusMode']?.toString() ?? '').trim(),
      remarks: (json['remarks']?.toString() ?? '').trim(),
    );
  }
}

class TrackerSiteContactRow {
  final String sNo;
  final String stateRegion;
  final String zone;
  final String zonalHead;
  final String aldsRoSite;
  final String trackerSite;
  final String division;
  final String divisionLead;

  const TrackerSiteContactRow({
    this.sNo = '',
    required this.stateRegion,
    required this.zone,
    required this.zonalHead,
    required this.aldsRoSite,
    required this.trackerSite,
    required this.division,
    required this.divisionLead,
  });

  factory TrackerSiteContactRow.fromJson(Map<String, dynamic> json) {
    return TrackerSiteContactRow(
      sNo: (json['sNo']?.toString() ?? '').trim(),
      stateRegion: (json['stateRegion']?.toString() ?? '').trim(),
      zone: (json['zone']?.toString() ?? '').trim(),
      zonalHead: (json['zonalHead']?.toString() ?? '').trim(),
      aldsRoSite: (json['aldsRoSite']?.toString() ?? '').trim(),
      trackerSite: (json['trackerSite']?.toString() ?? '').trim(),
      division: (json['division']?.toString() ?? '').trim(),
      divisionLead: (json['divisionLead']?.toString() ?? '').trim(),
    );
  }
}

class TrackerComplaint {
  final int row;
  final String id;
  final String date;
  final String region;
  final String division;
  final String inCharge;
  final String site;
  final String brand;
  final String department;
  final String description;
  final String priority;
  final String status;
  final String spareReq;
  final String spareUsed;
  final String attendedBy;
  final String completedDate;
  final String closedBy;
  final double? amountSpent;
  final String remarks;

  const TrackerComplaint({
    this.row = 0,
    required this.id,
    this.date = '',
    this.region = '',
    this.division = '',
    this.inCharge = '',
    required this.site,
    this.brand = '',
    this.department = '',
    required this.description,
    this.priority = 'Medium',
    this.status = 'Open',
    this.spareReq = '',
    this.spareUsed = '',
    this.attendedBy = '',
    this.completedDate = '',
    this.closedBy = '',
    this.amountSpent,
    this.remarks = '',
  });

  factory TrackerComplaint.fromJson(Map<String, dynamic> json) {
    final rawAmt = json['amountSpent'];
    double? parsedAmt;
    if (rawAmt is num) {
      parsedAmt = rawAmt.toDouble();
    } else if (rawAmt != null && rawAmt.toString().trim().isNotEmpty) {
      parsedAmt = double.tryParse(rawAmt.toString().trim());
    }
    return TrackerComplaint(
      row: (json['row'] is num)
          ? (json['row'] as num).toInt()
          : (int.tryParse(json['row']?.toString() ?? '') ?? 0),
      id: (json['id']?.toString() ?? '').trim(),
      date: (json['date']?.toString() ?? '').trim(),
      region: (json['region']?.toString() ?? '').trim(),
      division: (json['division']?.toString() ?? '').trim(),
      inCharge: (json['inCharge']?.toString() ?? '').trim(),
      site: (json['site']?.toString() ?? '').trim(),
      brand: (json['brand']?.toString() ?? '').trim(),
      department: (json['department']?.toString() ?? '').trim(),
      description: (json['description']?.toString() ?? '').trim(),
      priority: (json['priority']?.toString() ?? '').trim().isEmpty
          ? 'Medium'
          : json['priority'].toString().trim(),
      status: (json['status']?.toString() ?? '').trim().isEmpty
          ? 'Open'
          : json['status'].toString().trim(),
      spareReq: (json['spareReq']?.toString() ?? '').trim(),
      spareUsed: (json['spareUsed']?.toString() ?? '').trim(),
      attendedBy: (json['attendedBy']?.toString() ?? '').trim(),
      completedDate: (json['completedDateIso']?.toString() ??
              json['completedDate']?.toString() ??
              '')
          .trim(),
      closedBy: (json['closedBy']?.toString() ?? '').trim(),
      amountSpent: parsedAmt,
      remarks: (json['remarks']?.toString() ?? '').trim(),
    );
  }

  bool get isClosed => status == 'Closed';
  bool get isOpen => status == 'Open';
  bool get isInProgress => status == 'In Progress';
  bool get isSparePending => status == 'Spare Pending';
}

class TrackerStatusCounts {
  final int siteCount;
  final int total;
  final int open;
  final int inProgress;
  final int sparePending;
  final int closed;
  final double totalCost;

  const TrackerStatusCounts({
    this.siteCount = 0,
    this.total = 0,
    this.open = 0,
    this.inProgress = 0,
    this.sparePending = 0,
    this.closed = 0,
    this.totalCost = 0.0,
  });

  double get closurePct => total == 0 ? 0.0 : (closed / total) * 100.0;

  factory TrackerStatusCounts.fromComplaints(
    Iterable<TrackerComplaint> items, {
    int siteCount = 0,
  }) {
    int total = 0;
    int open = 0;
    int inProgress = 0;
    int sparePending = 0;
    int closed = 0;
    double totalCost = 0.0;

    for (final c in items) {
      total++;
      if (c.status == 'Open') {
        open++;
      } else if (c.status == 'In Progress') {
        inProgress++;
      } else if (c.status == 'Spare Pending') {
        sparePending++;
      } else if (c.status == 'Closed') {
        closed++;
      }
      if (c.amountSpent != null) {
        totalCost += c.amountSpent!;
      }
    }

    return TrackerStatusCounts(
      siteCount: siteCount,
      total: total,
      open: open,
      inProgress: inProgress,
      sparePending: sparePending,
      closed: closed,
      totalCost: totalCost,
    );
  }
}

class TrackerRegionSummary {
  final String region;
  final String divisionsCovered;
  final TrackerStatusCounts counts;

  const TrackerRegionSummary({
    required this.region,
    this.divisionsCovered = '',
    required this.counts,
  });
}

class TrackerDivisionSummary {
  final String division;
  final String region;
  final String area;
  final String inCharge;
  final TrackerStatusCounts counts;

  const TrackerDivisionSummary({
    required this.division,
    required this.region,
    this.area = '',
    this.inCharge = '',
    required this.counts,
  });
}

class TrackerSiteSummary {
  final TrackerSite site;
  final TrackerStatusCounts counts;

  const TrackerSiteSummary({
    required this.site,
    required this.counts,
  });
}

class TrackerSnapshot {
  final String spreadsheetTitle;
  final String spreadsheetId;
  final String spreadsheetUrl;
  final String generatedAt;
  final String nextId;
  final String tgNote;
  final List<TrackerSite> sites;
  final TrackerDropdowns dropdowns;
  final List<TrackerRegionMeta> regionsMeta;
  final List<TrackerDivisionMeta> divisionsMeta;
  final List<TrackerKaRotationEntry> kaRotation;
  final List<TrackerZonalZone> zonalDirectory;
  final List<TrackerDivisionLead> divisionLeads;
  final List<TrackerSiteContactRow> siteContactMatrix;
  final List<TrackerComplaint> complaints;

  const TrackerSnapshot({
    this.spreadsheetTitle = 'Thenpandian Group - Maintenance Complaint Tracker',
    this.spreadsheetId = '',
    this.spreadsheetUrl = '',
    this.generatedAt = '',
    this.nextId = 'TPM-0001',
    this.tgNote = '',
    this.sites = const [],
    this.dropdowns = const TrackerDropdowns(),
    this.regionsMeta = const [],
    this.divisionsMeta = const [],
    this.kaRotation = const [],
    this.zonalDirectory = const [],
    this.divisionLeads = const [],
    this.siteContactMatrix = const [],
    this.complaints = const [],
  });

  factory TrackerSnapshot.fromJson(Map<String, dynamic> json) {
    List<T> mapList<T>(dynamic raw, T Function(Map<String, dynamic>) fn) {
      if (raw is! List) return [];
      return raw
          .whereType<Map>()
          .map((e) => fn(Map<String, dynamic>.from(e)))
          .toList();
    }

    return TrackerSnapshot(
      spreadsheetTitle: (json['spreadsheetTitle']?.toString() ?? '').trim(),
      spreadsheetId: (json['spreadsheetId']?.toString() ?? '').trim(),
      spreadsheetUrl: (json['spreadsheetUrl']?.toString() ?? '').trim(),
      generatedAt: (json['generatedAt']?.toString() ?? '').trim(),
      nextId: (json['nextId']?.toString() ?? '').trim().isEmpty
          ? 'TPM-0001'
          : json['nextId'].toString().trim(),
      tgNote: (json['tgNote']?.toString() ?? '').trim(),
      sites: mapList(json['sites'], TrackerSite.fromJson),
      dropdowns: TrackerDropdowns.fromJson(
        json['dropdowns'] is Map
            ? Map<String, dynamic>.from(json['dropdowns'] as Map)
            : null,
      ),
      regionsMeta: mapList(json['regions'], TrackerRegionMeta.fromJson),
      divisionsMeta: mapList(json['divisions'], TrackerDivisionMeta.fromJson),
      kaRotation: mapList(json['kaRotation'], TrackerKaRotationEntry.fromJson),
      zonalDirectory:
          mapList(json['zonalDirectory'], TrackerZonalZone.fromJson),
      divisionLeads:
          mapList(json['divisionLeads'], TrackerDivisionLead.fromJson),
      siteContactMatrix:
          mapList(json['siteContactMatrix'], TrackerSiteContactRow.fromJson),
      complaints: mapList(json['complaints'], TrackerComplaint.fromJson),
    );
  }

  TrackerSnapshot copyWith({
    String? nextId,
    List<TrackerSite>? sites,
    TrackerDropdowns? dropdowns,
    List<TrackerComplaint>? complaints,
  }) {
    return TrackerSnapshot(
      spreadsheetTitle: spreadsheetTitle,
      spreadsheetId: spreadsheetId,
      spreadsheetUrl: spreadsheetUrl,
      generatedAt: generatedAt,
      nextId: nextId ?? this.nextId,
      tgNote: tgNote,
      sites: sites ?? this.sites,
      dropdowns: dropdowns ?? this.dropdowns,
      regionsMeta: regionsMeta,
      divisionsMeta: divisionsMeta,
      kaRotation: kaRotation,
      zonalDirectory: zonalDirectory,
      divisionLeads: divisionLeads,
      siteContactMatrix: siteContactMatrix,
      complaints: complaints ?? this.complaints,
    );
  }

  TrackerStatusCounts get overallCounts => TrackerStatusCounts.fromComplaints(
        complaints,
        siteCount: sites.length,
      );

  List<TrackerRegionSummary> computeRegionSummaries() {
    final regionOrder = <String>[
      ...regionsMeta.map((r) => r.region),
      ...dropdowns.regions,
      ...sites.map((s) => s.region),
    ].where((r) => r.isNotEmpty).toSet().toList();

    final coveredByRegion = {
      for (final r in regionsMeta) r.region: r.divisionsCovered,
    };

    return regionOrder.map((reg) {
      final regSites = sites.where((s) => s.region == reg).toList();
      final regSiteNames = regSites.map((s) => s.site).toSet();
      final regComplaints = complaints.where(
        (c) => c.region == reg || regSiteNames.contains(c.site),
      );
      return TrackerRegionSummary(
        region: reg,
        divisionsCovered: coveredByRegion[reg] ?? '',
        counts: TrackerStatusCounts.fromComplaints(
          regComplaints,
          siteCount: regSites.length,
        ),
      );
    }).toList();
  }

  List<TrackerDivisionSummary> computeDivisionSummaries({String? region}) {
    final metas = <String, TrackerDivisionMeta>{};
    for (final m in divisionsMeta) {
      metas[m.division] = m;
    }
    for (final s in sites) {
      if (s.division.isNotEmpty && !metas.containsKey(s.division)) {
        metas[s.division] = TrackerDivisionMeta(
          division: s.division,
          region: s.region,
          area: s.area,
          inCharge: s.inCharge,
        );
      }
    }
    for (final divName in dropdowns.divisions) {
      if (divName.isNotEmpty && !metas.containsKey(divName)) {
        metas[divName] = TrackerDivisionMeta(
          division: divName,
          region: '',
        );
      }
    }

    final result = <TrackerDivisionSummary>[];
    for (final meta in metas.values) {
      if (region != null &&
          region != 'ALL' &&
          region != 'All' &&
          meta.region != region) {
        continue;
      }
      final divSites = sites.where((s) => s.division == meta.division).toList();
      final divSiteNames = divSites.map((s) => s.site).toSet();
      final divComplaints = complaints.where(
        (c) => c.division == meta.division || divSiteNames.contains(c.site),
      );
      result.add(
        TrackerDivisionSummary(
          division: meta.division,
          region: meta.region,
          area: meta.area,
          inCharge: meta.inCharge,
          counts: TrackerStatusCounts.fromComplaints(
            divComplaints,
            siteCount: divSites.length,
          ),
        ),
      );
    }
    return result;
  }

  List<TrackerSiteSummary> computeSiteSummaries(String division) {
    return sites.where((s) => s.division == division).map((site) {
      final matching = complaints.where((c) => c.site == site.site);
      return TrackerSiteSummary(
        site: site,
        counts: TrackerStatusCounts.fromComplaints(matching, siteCount: 1),
      );
    }).toList();
  }

  TrackerSite? findSiteByName(String siteName) {
    final target = siteName.trim().toLowerCase();
    for (final s in sites) {
      if (s.site.toLowerCase() == target) return s;
    }
    return null;
  }

  /// Returns a view of this snapshot restricted to [allowedDivisions].
  TrackerSnapshot filteredByDivisions(Iterable<String> allowedDivisions) {
    return filteredByScope(
      allowedDivisions: allowedDivisions,
      allowedSites: const [],
    );
  }

  /// Returns a view of this snapshot restricted to the UNION of
  /// [allowedDivisions] and specific [allowedSites] (case-insensitive site match).
  TrackerSnapshot filteredByScope({
    required Iterable<String> allowedDivisions,
    required Iterable<String> allowedSites,
  }) {
    final allowedDivSet = allowedDivisions
        .map((d) => d.trim())
        .where((d) => d.isNotEmpty)
        .toSet();
    final allowedSiteSet = allowedSites
        .map((s) => s.trim().toLowerCase())
        .where((s) => s.isNotEmpty)
        .toSet();

    bool matches(String division, String site) {
      if (division.isNotEmpty && allowedDivSet.contains(division)) return true;
      if (site.isNotEmpty && allowedSiteSet.contains(site.toLowerCase())) {
        return true;
      }
      return false;
    }

    final filteredSites =
        sites.where((s) => matches(s.division, s.site)).toList();

    final effectiveDivisions = <String>{...allowedDivSet};
    final allowedRegions = <String>{};
    for (final s in filteredSites) {
      if (s.division.isNotEmpty) effectiveDivisions.add(s.division);
      if (s.region.isNotEmpty) allowedRegions.add(s.region);
    }

    final filteredDivisionsMeta = divisionsMeta
        .where((d) => effectiveDivisions.contains(d.division))
        .toList();
    for (final d in filteredDivisionsMeta) {
      if (d.region.isNotEmpty) allowedRegions.add(d.region);
    }

    final filteredRegionsMeta = regionsMeta
        .where((r) => allowedRegions.contains(r.region))
        .toList();
    final filteredKaRotation = kaRotation
        .where((k) => effectiveDivisions.contains(k.division))
        .toList();
    final filteredLeads = divisionLeads
        .where((l) => effectiveDivisions.contains(l.division))
        .toList();
    final filteredMatrix = siteContactMatrix
        .where((m) => matches(m.division, m.trackerSite))
        .toList();
    final filteredComplaints = complaints
        .where((c) => matches(c.division, c.site))
        .toList();

    final orderedDivs = kAllMaintenanceDivisions
        .where(effectiveDivisions.contains)
        .toList();
    for (final d in effectiveDivisions) {
      if (!orderedDivs.contains(d)) orderedDivs.add(d);
    }

    return TrackerSnapshot(
      spreadsheetTitle: spreadsheetTitle,
      spreadsheetId: spreadsheetId,
      spreadsheetUrl: spreadsheetUrl,
      generatedAt: generatedAt,
      nextId: nextId,
      tgNote: effectiveDivisions.contains('Division 8') ? tgNote : '',
      sites: filteredSites,
      dropdowns: TrackerDropdowns(
        regions: allowedRegions.toList(),
        divisions: orderedDivs,
        statuses: dropdowns.statuses,
        departments: dropdowns.departments,
        priorities: dropdowns.priorities,
        brands: dropdowns.brands,
        attendedByList: dropdowns.attendedByList,
      ),
      regionsMeta: filteredRegionsMeta,
      divisionsMeta: filteredDivisionsMeta,
      kaRotation: filteredKaRotation,
      zonalDirectory: zonalDirectory,
      divisionLeads: filteredLeads,
      siteContactMatrix: filteredMatrix,
      complaints: filteredComplaints,
    );
  }
}
