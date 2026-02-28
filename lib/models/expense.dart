class Expense {
  int? id;
  String date;
  int amount;
  String groupA;
  String groupB;
  String? description;
  int? bankId;
  String? batchId; // UUID shared by split-transaction items

  Expense({
    this.id,
    required this.date,
    required this.amount,
    required this.groupA,
    required this.groupB,
    this.description,
    this.bankId,
    this.batchId,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'date': date,
      'amount': amount,
      'groupA': groupA,
      'groupB': groupB,
      'description': description,
      'bank_id': bankId,
      'batch_id': batchId,
    };
  }

  factory Expense.fromMap(Map<String, dynamic> map) {
    return Expense(
      id: map['id'],
      date: map['date'],
      amount: map['amount'],
      groupA: map['groupA'],
      groupB: map['groupB'],
      description: map['description'],
      bankId: map['bank_id'],
      batchId: map['batch_id']?.toString(),
    );
  }

  @override
  String toString() =>
      'Expense{id: $id, date: $date, amount: $amount, groupA: $groupA, groupB: $groupB, desc: $description, bankId: $bankId, batchId: $batchId}';
}
