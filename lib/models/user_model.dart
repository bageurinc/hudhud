class UserModel {
  final int id;
  final String name;
  final String email;
  final String photo;

  UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.photo,
  });

  /// Tamu (masuk tanpa akun) disimpan dengan id 0.
  bool get isGuest => id == 0;

  /// Inisial nama untuk avatar tanpa foto.
  static String initialsOf(String name) {
    final parts = name
        .replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), '')
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'H';
    if (parts.length == 1) {
      final w = parts.first;
      return (w.length >= 2 ? '${w[0]}${w[w.length - 1]}' : w).toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'] is int ? json['id'] as int : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      name: json['name'] as String? ?? json['nama'] as String? ?? 'Pengguna',
      email: json['email'] as String? ?? '',
      photo: json['photo'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'photo': photo,
    };
  }
}
