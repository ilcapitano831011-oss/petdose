import 'dose_log.dart';

/// 반려동물 종류 (Supabase `pets.species` 매핑: 'dog' | 'cat')
enum PetSpecies {
  dog('dog', '강아지'),
  cat('cat', '고양이');

  const PetSpecies(this.value, this.labelKo);

  final String value;
  final String labelKo;

  static PetSpecies fromValue(String value) {
    return PetSpecies.values.firstWhere(
      (e) => e.value == value,
      orElse: () => PetSpecies.dog,
    );
  }
}

/// 반려동물 모델 (`pets` 테이블)
class Pet {
  const Pet({
    required this.id,
    required this.familyId,
    required this.name,
    required this.species,
    required this.weightKg,
    this.avoidedSites = const [],
  });

  final String id;
  final String familyId;
  final String name;
  final PetSpecies species;
  final double weightKg;

  /// 부음/통증 등으로 당분간 주사·수액을 피해야 할 부위 목록
  final List<InjectionSite> avoidedSites;

  Pet copyWith({
    String? id,
    String? familyId,
    String? name,
    PetSpecies? species,
    double? weightKg,
    List<InjectionSite>? avoidedSites,
  }) {
    return Pet(
      id: id ?? this.id,
      familyId: familyId ?? this.familyId,
      name: name ?? this.name,
      species: species ?? this.species,
      weightKg: weightKg ?? this.weightKg,
      avoidedSites: avoidedSites ?? this.avoidedSites,
    );
  }

  factory Pet.fromJson(Map<String, dynamic> json) {
    final rawAvoided = (json['avoided_sites'] as List<dynamic>? ?? []);
    return Pet(
      id: json['id'] as String,
      familyId: json['family_id'] as String,
      name: json['name'] as String,
      species: PetSpecies.fromValue(json['species'] as String),
      weightKg: (json['weight_kg'] as num).toDouble(),
      avoidedSites: rawAvoided
          .map((e) => InjectionSite.fromValue(e as String?))
          .whereType<InjectionSite>()
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'family_id': familyId,
      'name': name,
      'species': species.value,
      'weight_kg': weightKg,
      'avoided_sites': avoidedSites.map((e) => e.value).toList(),
    };
  }
}
