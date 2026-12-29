class MedicineCategory {
  final String id;
  final String name;
  final String description;

  const MedicineCategory({
    required this.id,
    required this.name,
    this.description = '',
  });

  MedicineCategory copyWith({String? id, String? name, String? description}) {
    return MedicineCategory(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'description': description,
    };
  }

  factory MedicineCategory.fromMap(Map<String, dynamic> map, {String? id}) {
    return MedicineCategory(
      id: id ?? map['id']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
    );
  }
}
