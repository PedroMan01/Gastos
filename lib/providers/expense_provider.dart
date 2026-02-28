import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../models/expense.dart';
import '../data/database_helper.dart';

class ExpenseProvider extends ChangeNotifier {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;
  static const _uuid = Uuid();

  DateTime _currentMonth = DateTime.now();
  List<Expense> _expenses = [];
  List<String> _distinctGroupsA = [];
  List<String> _distinctGroupsB = [];
  List<String> _allDescriptions = [];
  int _monthlyTotal = 0;

  // Filter State
  String? _filterGroupA;
  String? _filterGroupB;
  int? _filterBankId;

  // Getters
  DateTime get currentMonth => _currentMonth;
  List<Expense> get expenses => _expenses;
  List<String> get distinctGroupsA => _distinctGroupsA;
  List<String> get distinctGroupsB => _distinctGroupsB;
  List<String> get allDescriptions => _allDescriptions;
  int get monthlyTotal => _monthlyTotal;

  String? get filterGroupA => _filterGroupA;
  String? get filterGroupB => _filterGroupB;
  int? get filterBankId => _filterBankId;

  String get formattedCurrentMonth {
    return DateFormat('yyyy-MM').format(_currentMonth);
  }

  // ---------- Filtered Getters ----------

  List<Expense> get filteredExpenses {
    return _expenses.where((e) {
      bool matchA = _filterGroupA == null || e.groupA == _filterGroupA;
      bool matchB = _filterGroupB == null || e.groupB == _filterGroupB;
      bool matchBank = _filterBankId == null || e.bankId == _filterBankId;
      return matchA && matchB && matchBank;
    }).toList();
  }

  double get filteredTotal {
    return filteredExpenses.fold(0, (sum, item) => sum + item.amount);
  }

  // ---------- Filters ----------

  void setFilterA(String? value) {
    _filterGroupA = value;
    _filterGroupB = null; // Reset B when A changes
    loadDistinctGroups();
    notifyListeners();
  }

  void setFilterB(String? value) {
    _filterGroupB = value;
    notifyListeners();
  }

  void setFilterBank(int? bankId) {
    _filterBankId = bankId;
    notifyListeners();
  }

  // ---------- Data Loading ----------

  Future<void> loadExpenses() async {
    String yyyyMM = formattedCurrentMonth;
    _expenses = await _dbHelper.getExpensesByMonth(yyyyMM);
    _monthlyTotal = await _dbHelper.getMonthTotal(yyyyMM);
    notifyListeners();
  }

  Future<void> loadDistinctGroups() async {
    _distinctGroupsA = await _dbHelper.getDistinctGroupA();
    _distinctGroupsB = await _dbHelper.getDistinctGroupB(
      filterA: _filterGroupA,
    );
    _allDescriptions = await _dbHelper.getAllDescriptions();
    notifyListeners();
  }

  Future<void> changeMonth(int monthsToAdd) async {
    _currentMonth = DateTime(
      _currentMonth.year,
      _currentMonth.month + monthsToAdd,
      1,
    );
    await loadExpenses();
  }

  // ---------- Single Expense ----------

  Future<void> addExpense({
    required String date,
    required int amount,
    required String groupA,
    required String groupB,
    String? description,
    int? bankId,
  }) async {
    Expense newExpense = Expense(
      date: date,
      amount: amount,
      groupA: groupA,
      groupB: groupB,
      description: description,
      bankId: bankId,
    );
    await _dbHelper.insertExpense(newExpense);
    await loadExpenses();
    await loadDistinctGroups();
  }

  // ---------- Batch / Split Expense ----------

  /// Saves multiple expenses as a split-transaction batch sharing one batchId.
  Future<void> addExpenseBatch({
    required String date,
    required List<SplitItem> items,
    String? description,
    int? bankId,
  }) async {
    final batchId = _uuid.v4();
    final expenses = items
        .map(
          (item) => Expense(
            date: date,
            amount: item.amount,
            groupA: item.groupA,
            groupB: item.groupB,
            description: description,
            bankId: bankId,
            batchId: batchId,
          ),
        )
        .toList();
    await _dbHelper.insertExpenseBatch(expenses);
    await loadExpenses();
    await loadDistinctGroups();
  }

  // ---------- Delete ----------

  Future<void> deleteExpense(int id) async {
    await _dbHelper.deleteExpense(id);
    await loadExpenses();
  }

  Future<void> deleteExpenseBatch(String batchId) async {
    await _dbHelper.deleteExpenseBatch(batchId);
    await loadExpenses();
  }

  // ---------- Subcategory Lookup ----------

  Future<List<String>> getSubcategoriesFor(String category) async {
    return await _dbHelper.getSubcategoriesFor(category);
  }

  // ---------- Export ----------

  String exportToText() {
    List<Expense> listToExport = filteredExpenses;

    if (listToExport.isEmpty) {
      return "No hay gastos para exportar (con filtros actuales).";
    }

    StringBuffer buffer = StringBuffer();
    buffer.writeln("Gastos del mes $formattedCurrentMonth");
    if (_filterGroupA != null) buffer.writeln("Filtro A: $_filterGroupA");
    if (_filterGroupB != null) buffer.writeln("Filtro B: $_filterGroupB");
    buffer.writeln("--------------------------------");

    int total = 0;
    for (var e in listToExport) {
      String dateDisplay = e.date;
      try {
        DateTime dt = DateTime.parse(e.date);
        dateDisplay = DateFormat('dd/MM/yyyy').format(dt);
      } catch (_) {}

      buffer.writeln(
        "$dateDisplay | \$${e.amount} | ${e.groupA} - ${e.groupB}",
      );
      total += e.amount;
    }

    buffer.writeln("--------------------------------");
    buffer.writeln("TOTAL: \$$total");

    return buffer.toString();
  }
}

/// Helper class for split-transaction items in the UI.
class SplitItem {
  int amount;
  String groupA;
  String groupB;

  SplitItem({this.amount = 0, this.groupA = '', this.groupB = ''});
}
