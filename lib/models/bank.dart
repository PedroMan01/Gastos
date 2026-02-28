import 'package:flutter/material.dart';

class Bank {
  int? id;
  String name;
  int? color; // ARGB value

  Bank({this.id, required this.name, this.color});

  Color get displayColor => color != null ? Color(color!) : Colors.grey;

  Map<String, dynamic> toMap() {
    return {'id': id, 'name': name, 'color': color};
  }

  factory Bank.fromMap(Map<String, dynamic> map) {
    return Bank(id: map['id'], name: map['name'], color: map['color']);
  }

  @override
  String toString() => 'Bank{id: $id, name: $name, color: $color}';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Bank && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}
