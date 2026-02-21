// Modelo para el padre de familia
// Aqui guardamos sus datos basicos y su contraseña
import 'dart:convert';

class Parent {
  final int? id;
  final String name;
  final String phone;
  final String password;

  Parent({
    this.id,
    required this.name,
    required this.phone,
    required this.password,
  });

  // Convertimos el objeto a un mapa para guardarlo en la base de datos
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'phone': phone,
      'password': password,
    };
  }

  // Creamos un objeto Parent a partir de lo que nos regresa la base de datos
  factory Parent.fromMap(Map<String, dynamic> map) {
    return Parent(
      id: map['id'],
      name: map['name'],
      phone: map['phone'],
      password: map['password'],
    );
  }

  // Para poder usarlo en JSON si fuera necesario
  String toJson() => json.encode(toMap());

  factory Parent.fromJson(String source) => Parent.fromMap(json.decode(source));
}
