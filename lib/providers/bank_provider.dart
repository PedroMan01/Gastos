import 'package:flutter/material.dart';
import '../models/bank.dart';
import '../data/database_helper.dart';

class BankProvider extends ChangeNotifier {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;
  List<Bank> _banks = [];
  Bank? _lastUsedBank;

  List<Bank> get banks => _banks;
  Bank? get lastUsedBank => _lastUsedBank;

  Future<void> loadBanks() async {
    _banks = await _dbHelper.getAllBanks();
    notifyListeners();
  }

  Future<void> addBank(String name, int colorValue) async {
    await _dbHelper.insertBank(Bank(name: name, color: colorValue));
    await loadBanks();
  }

  Future<void> updateBank(int id, String name, int colorValue) async {
    await _dbHelper.updateBank(Bank(id: id, name: name, color: colorValue));
    await loadBanks();
  }

  /// Deletes a bank. All expenses referencing it get bank_id = NULL (handled in DB layer).
  Future<void> deleteBank(int id) async {
    await _dbHelper.deleteBank(id);
    if (_lastUsedBank?.id == id) _lastUsedBank = null;
    await loadBanks();
  }

  void setLastUsedBank(Bank? bank) {
    _lastUsedBank = bank;
    notifyListeners();
  }

  /// Predefined color palette for bank creation.
  static const List<Color> availableColors = [
    Color(0xFF42A5F5), // Blue
    Color(0xFFEF5350), // Red
    Color(0xFF66BB6A), // Green
    Color(0xFFFFA726), // Orange
    Color(0xFFAB47BC), // Purple
    Color(0xFF26C6DA), // Cyan
    Color(0xFFEC407A), // Pink
    Color(0xFF8D6E63), // Brown
    Color(0xFF78909C), // Blue Grey
    Color(0xFFD4E157), // Lime
    Color(0xFFFFEE58), // Yellow
    Color(0xFF5C6BC0), // Indigo
  ];
}
