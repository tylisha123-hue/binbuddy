class City {
  const City({required this.id, required this.name, required this.state});

  final int id;
  final String name;
  final String state;

  factory City.fromJson(Map<String, dynamic> j) =>
      City(id: j['id'] as int, name: j['name'] as String, state: j['state'] as String? ?? '');
}

class CollectorMaterial {
  const CollectorMaterial({
    required this.code,
    this.priceMin,
    this.priceMax,
    this.currency,
    this.isVerified = false,
    this.priceCity,
  });

  final String code;
  final String? priceMin;
  final String? priceMax;
  final String? currency;
  final bool isVerified;
  final String? priceCity;

  bool get hasPrice => priceMin != null && priceMax != null;

  factory CollectorMaterial.fromJson(Map<String, dynamic> j) => CollectorMaterial(
        code: j['code'] as String,
        priceMin: j['price_min_per_kg']?.toString(),
        priceMax: j['price_max_per_kg']?.toString(),
        currency: j['currency'] as String?,
        isVerified: j['is_verified'] as bool? ?? false,
        priceCity: j['price_city'] as String?,
      );
}

/// Every number comes from the server, which does the calculation.
class Estimate {
  const Estimate({
    required this.materialCode,
    required this.quantityKg,
    required this.qualityGrade,
    required this.priceMin,
    required this.priceMax,
    required this.currency,
    required this.baseMin,
    required this.baseMax,
    required this.rewardPoints,
    required this.rewardPointsPerKg,
    required this.isVerified,
    required this.gradeAdjusted,
    required this.gradeMultiplier,
    required this.notes,
    this.rewardDailyCap,
    this.priceCity,
    this.source,
  });

  final String materialCode;
  final String quantityKg;
  final String qualityGrade;
  final String priceMin;
  final String priceMax;
  final String currency;
  final String baseMin;
  final String baseMax;
  final int rewardPoints;
  final String rewardPointsPerKg;
  final int? rewardDailyCap;
  final bool isVerified;
  final bool gradeAdjusted;
  final String gradeMultiplier;
  final List<String> notes;
  final String? priceCity;
  final String? source;

  factory Estimate.fromJson(Map<String, dynamic> j) => Estimate(
        materialCode: j['material_code'] as String,
        quantityKg: '${j['quantity_kg']}',
        qualityGrade: j['quality_grade'] as String,
        priceMin: '${j['price_min_per_kg']}',
        priceMax: '${j['price_max_per_kg']}',
        currency: j['currency'] as String? ?? 'INR',
        baseMin: '${j['base_min']}',
        baseMax: '${j['base_max']}',
        rewardPoints: (j['reward_points'] as num?)?.toInt() ?? 0,
        rewardPointsPerKg: '${j['reward_points_per_kg']}',
        rewardDailyCap: (j['reward_daily_cap'] as num?)?.toInt(),
        isVerified: j['is_verified'] as bool? ?? false,
        gradeAdjusted: j['grade_adjusted'] as bool? ?? false,
        gradeMultiplier: '${j['grade_multiplier']}',
        notes: [for (final n in (j['notes'] as List? ?? const [])) '$n'],
        priceCity: j['price_city'] as String?,
        source: j['source'] as String?,
      );
}
