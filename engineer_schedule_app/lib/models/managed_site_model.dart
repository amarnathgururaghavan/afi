/// Per-user site catalog model shared across My Zonal and My Division.
class ManagedSite {
  final String id;
  final String? userId;
  final String siteCode;
  final String name;
  final String scheduleName;
  final String zone;
  final String state;
  final bool isSchedule;
  final bool isZonal;
  final bool isDivision;
  final DateTime? createdAt;

  const ManagedSite({
    required this.id,
    this.userId,
    required this.siteCode,
    required this.name,
    required this.scheduleName,
    this.zone = 'TN-V',
    this.state = 'Tamil Nadu',
    this.isSchedule = false,
    this.isZonal = false,
    this.isDivision = false,
    this.createdAt,
  });

  factory ManagedSite.fromJson(Map<String, dynamic> json) {
    final name = (json['name']?.toString() ?? '').trim();
    final scheduleName = (json['schedule_name']?.toString() ?? '').trim();
    return ManagedSite(
      id: json['id']?.toString() ?? '',
      userId: json['user_id']?.toString(),
      siteCode: (json['site_code']?.toString() ?? '').trim().toUpperCase(),
      name: name,
      scheduleName:
          (scheduleName.isNotEmpty ? scheduleName : name).toUpperCase(),
      zone: (json['zone']?.toString() ?? 'TN-V').trim(),
      state: (json['state']?.toString() ?? 'Tamil Nadu').trim(),
      isSchedule: json['is_schedule'] == true,
      isZonal: json['is_zonal'] == true,
      isDivision: json['is_division'] == true,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }

  ManagedSite copyWith({
    String? id,
    String? userId,
    String? siteCode,
    String? name,
    String? scheduleName,
    String? zone,
    String? state,
    bool? isSchedule,
    bool? isZonal,
    bool? isDivision,
    DateTime? createdAt,
  }) {
    return ManagedSite(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      siteCode: siteCode ?? this.siteCode,
      name: name ?? this.name,
      scheduleName: scheduleName ?? this.scheduleName,
      zone: zone ?? this.zone,
      state: state ?? this.state,
      isSchedule: isSchedule ?? this.isSchedule,
      isZonal: isZonal ?? this.isZonal,
      isDivision: isDivision ?? this.isDivision,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  static const Map<String, String> _knownCodes = {
    'OLD WASHERMANPET': 'OWP',
    'THIRUVALLUR': 'TVR',
    'VYASARPADI': 'VYS',
    'AVADI': 'AVD',
    'NEMAM': 'NEM',
    'POTHERI': 'POT',
    'EGMORE': 'EGM',
    'SHOLINGANALLUR': 'SHL',
    'WIMCO NAGAR': 'WIM',
    'THIRUNINDRAVUR': 'TNV',
    'THIRUNINRAVUR': 'TNV',
    'MADURAVOYAL': 'MDV',
    'WEST TAMBARAM': 'WTBM',
    'KANCHEEPURAM': 'KPM',
    'KANCHIPURAM': 'KPM',
    'PUDUPET': 'PDP',
    'SEMBIUM': 'SMB',
    'VALASARAVAKKAM': 'VLS',
    'TONDAIRPET': 'TPT',
    'TONDIARPET': 'TPT',
    'KARNATAKA': 'KA',
    'ISUZU': 'ISU',
    'HIGH TEMP': 'HTP',
    'REDHILLS': 'RDH',
    'KADABA KA': 'KDK',
  };

  /// Generates a clean default site code suggestion from a human-readable site name.
  static String suggestCode(String rawName) {
    final normalized = rawName.trim().toUpperCase().replaceAll(RegExp(r'\s+'), ' ');
    final known = _knownCodes[normalized];
    if (known != null) return known;

    final words = normalized
        .replaceAll(RegExp(r'[^A-Z0-9\s]'), '')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return '';
    if (words.length >= 3) {
      return words.take(4).map((w) => w[0]).join();
    }
    if (words.length == 2) {
      final first = words[0];
      final second = words[1];
      if (first.length >= 2 && second.length >= 2) {
        return '${first.substring(0, 2)}${second[0]}';
      }
      return '${first[0]}$second'.substring(
        0,
        ('${first[0]}$second'.length).clamp(1, 5),
      );
    }
    final single = words[0];
    return single.length <= 4 ? single : single.substring(0, 3);
  }
}
