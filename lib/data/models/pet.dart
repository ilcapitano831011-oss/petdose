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
  });

  final String id;
  final String familyId;
  final String name;
  final PetSpecies species;
  final double weightKg;

  Pet copyWith({
    String? id,
    String? familyId,
    String? name,
    PetSpecies? species,
    double? weightKg,
  }) {
    return Pet(
      id: id ?? this.id,
      familyId: familyId ?? this.familyId,
      name: name ?? this.name,
      species: species ?? this.species,
      weightKg: weightKg ?? this.weightKg,
    );
  }

  factory Pet.fromJson(Map<String, dynamic> json) {
    return Pet(
      id: json['id'] as String,
      familyId: json['family_id'] as String,
      name: json['name'] as String,
      species: PetSpecies.fromValue(json['species'] as String),
      weightKg: (json['weight_kg'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'family_id': familyId,
      'name': name,
      'species': species.value,
      'weight_kg': weightKg,
    };
  }
}
