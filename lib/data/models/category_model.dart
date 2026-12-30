class CategoryModel {
  final int? id;
  final String name;
  final String colorHex;
  final DateTime createdAt;

  const CategoryModel({
    this.id,
    required this.name,
    required this.colorHex,
    required this.createdAt,
  });

  factory CategoryModel.fromMap(Map<String, Object?> map) {
    return CategoryModel(
      id: map['id'] as int?,
      name: (map['name'] as String?) ?? '',
      colorHex: (map['color_hex'] as String?) ?? '#4F46E5',
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'name': name,
      'color_hex': colorHex,
      'created_at': createdAt.toIso8601String(),
    };
  }
}
