class ScribeUser {
  const ScribeUser({
    required this.id,
    required this.email,
    required this.name,
  });

  final String id;
  final String email;
  final String name;

  factory ScribeUser.fromJson(Map<String, dynamic> json) {
    final userJson = json['user'] as Map<String, dynamic>? ?? json;
    return ScribeUser(
      id: userJson['id'] as String,
      email: userJson['email'] as String,
      name: userJson['name'] as String? ?? userJson['email'] as String,
    );
  }
}

