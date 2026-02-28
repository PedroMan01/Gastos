import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import '../providers/expense_provider.dart';
import '../providers/bank_provider.dart';
import '../models/expense.dart';
import '../models/bank.dart';
import '../utils/currency_formatter.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

/// Helper class that groups split-transaction expenses under one parent entry.
class _BatchGroup {
  final List<Expense> items;
  _BatchGroup(this.items);

  int get totalAmount => items.fold(0, (sum, e) => sum + e.amount);
  String get date => items.first.date;
  int? get bankId => items.first.bankId;
  String get batchId => items.first.batchId!;
}

class _HistoryScreenState extends State<HistoryScreen> {
  /// Pre-processes the flat expense list into a mixed list of
  /// [Expense] (simple) and [_BatchGroup] (split/desglose).
  List<dynamic> _groupByBatch(List<Expense> expenses) {
    final result = <dynamic>[];
    final seenBatchIds = <String>{};

    for (final expense in expenses) {
      if (expense.batchId == null) {
        // Simple expense – pass through
        result.add(expense);
      } else {
        // If we haven't processed this batch yet, group all items
        if (!seenBatchIds.contains(expense.batchId)) {
          seenBatchIds.add(expense.batchId!);
          final batchItems = expenses
              .where((e) => e.batchId == expense.batchId)
              .toList();
          result.add(_BatchGroup(batchItems));
        }
        // Already seen? Skip (was added as part of the group)
      }
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Historial"),
        actions: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios),
            onPressed: () => context.read<ExpenseProvider>().changeMonth(-1),
          ),
          Consumer<ExpenseProvider>(
            builder: (context, provider, child) {
              return Text(
                provider.formattedCurrentMonth,
                style: const TextStyle(fontSize: 16),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.arrow_forward_ios),
            onPressed: () => context.read<ExpenseProvider>().changeMonth(1),
          ),
        ],
      ),
      body: Consumer2<ExpenseProvider, BankProvider>(
        builder: (context, provider, bankProvider, child) {
          final filtered = provider.filteredExpenses;
          final grouped = _groupByBatch(filtered);

          return Column(
            children: [
              // ---------- Header: Bank Dropdown + Total ----------
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 12.0,
                ),
                color: Theme.of(
                  context,
                ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                child: Row(
                  children: [
                    // Left: Bank dropdown
                    Expanded(child: _buildBankDropdown(provider, bankProvider)),
                    const SizedBox(width: 16),
                    // Right: Total
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          "Total Filtrado",
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                        Text(
                          currencyFormat.format(provider.filteredTotal),
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              if (grouped.isEmpty)
                const Expanded(
                  child: Center(
                    child: Text("No hay gastos (con filtros actuales)"),
                  ),
                ),

              if (grouped.isNotEmpty)
                Expanded(
                  child: ListView.builder(
                    itemCount: grouped.length,
                    itemBuilder: (context, index) {
                      final entry = grouped[index];
                      if (entry is _BatchGroup) {
                        return _buildBatchGroupTile(
                          context,
                          entry,
                          bankProvider,
                          provider,
                        );
                      } else {
                        return _buildSimpleExpenseTile(
                          context,
                          entry as Expense,
                          bankProvider,
                          provider,
                        );
                      }
                    },
                  ),
                ),
            ],
          );
        },
      ),
      bottomNavigationBar: BottomAppBar(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            Consumer<ExpenseProvider>(
              builder: (context, provider, _) {
                return ElevatedButton(
                  onPressed: () =>
                      _showGroupFilterDialog(context, isGroupA: true),
                  child: Text(
                    provider.filterGroupA == null
                        ? "Filtrar A"
                        : "A: ${provider.filterGroupA}",
                  ),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.share),
              onPressed: () {
                final provider = Provider.of<ExpenseProvider>(
                  context,
                  listen: false,
                );
                Share.share(provider.exportToText());
              },
            ),
            Consumer<ExpenseProvider>(
              builder: (context, provider, _) {
                return ElevatedButton(
                  onPressed: () =>
                      _showGroupFilterDialog(context, isGroupA: false),
                  child: Text(
                    provider.filterGroupB == null
                        ? "Filtrar B"
                        : "B: ${provider.filterGroupB}",
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  // ---------- Bank Dropdown ----------

  Widget _buildBankDropdown(
    ExpenseProvider provider,
    BankProvider bankProvider,
  ) {
    // Build dropdown items
    final items = <DropdownMenuItem<int?>>[];
    items.add(
      const DropdownMenuItem<int?>(
        value: null,
        child: Row(
          children: [
            CircleAvatar(backgroundColor: Colors.grey, radius: 10),
            SizedBox(width: 8),
            Text("Todos los bancos"),
          ],
        ),
      ),
    );
    for (final bank in bankProvider.banks) {
      items.add(
        DropdownMenuItem<int?>(
          value: bank.id,
          child: Row(
            children: [
              CircleAvatar(backgroundColor: bank.displayColor, radius: 10),
              const SizedBox(width: 8),
              Text(bank.name),
            ],
          ),
        ),
      );
    }

    return DropdownButton<int?>(
      value: provider.filterBankId,
      isExpanded: true,
      underline: const SizedBox(), // no underline
      items: items,
      onChanged: (int? bankId) {
        provider.setFilterBank(bankId);
      },
    );
  }

  // ---------- Simple (non-batch) expense tile ----------

  Widget _buildSimpleExpenseTile(
    BuildContext context,
    Expense expense,
    BankProvider bankProvider,
    ExpenseProvider provider,
  ) {
    Bank? bank;
    if (expense.bankId != null) {
      try {
        bank = bankProvider.banks.firstWhere((b) => b.id == expense.bankId);
      } catch (_) {}
    }

    String dateVisual = expense.date;
    try {
      dateVisual = DateFormat(
        'dd/MM/yyyy',
      ).format(DateTime.parse(expense.date));
    } catch (_) {}

    final avatarColor = bank?.displayColor ?? Colors.grey.shade400;

    Widget tile = ListTile(
      leading: CircleAvatar(
        backgroundColor: avatarColor,
        child: Text(
          dateVisual.split('/')[0],
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      title: Text(currencyFormat.format(expense.amount)),
      subtitle: Text("${expense.groupA} > ${expense.groupB}\n$dateVisual"),
      isThreeLine: true,
      trailing: _buildTrailingIcons(expense, provider),
    );

    return Dismissible(
      key: Key(expense.id.toString()),
      direction: DismissDirection.endToStart,
      background: Container(
        color: Colors.red,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      confirmDismiss: (direction) async {
        return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text("Eliminar gasto"),
            content: const Text("¿Estás seguro?"),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text("Cancelar"),
              ),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text(
                  "Eliminar",
                  style: TextStyle(color: Colors.red),
                ),
              ),
            ],
          ),
        );
      },
      onDismissed: (direction) {
        if (expense.id != null) {
          provider.deleteExpense(expense.id!);
        }
      },
      child: tile,
    );
  }

  // ---------- Batch group tile (hierarchical) ----------

  Widget _buildBatchGroupTile(
    BuildContext context,
    _BatchGroup group,
    BankProvider bankProvider,
    ExpenseProvider provider,
  ) {
    // Resolve bank for parent
    Bank? bank;
    if (group.bankId != null) {
      try {
        bank = bankProvider.banks.firstWhere((b) => b.id == group.bankId);
      } catch (_) {}
    }

    String dateVisual = group.date;
    try {
      dateVisual = DateFormat('dd/MM/yyyy').format(DateTime.parse(group.date));
    } catch (_) {}

    final avatarColor = bank?.displayColor ?? Colors.grey.shade400;
    final primaryColor = Theme.of(context).colorScheme.primary;

    return Dismissible(
      key: Key('batch_${group.batchId}'),
      direction: DismissDirection.endToStart,
      background: Container(
        color: Colors.red,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      confirmDismiss: (direction) async {
        return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text("Eliminar desglose"),
            content: const Text("¿Eliminar todos los items de este desglose?"),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text("Cancelar"),
              ),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text(
                  "Eliminar todo",
                  style: TextStyle(color: Colors.red),
                ),
              ),
            ],
          ),
        );
      },
      onDismissed: (direction) {
        provider.deleteExpenseBatch(group.batchId);
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: primaryColor.withValues(alpha: 0.4),
              width: 3,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Parent row ──
            ListTile(
              leading: CircleAvatar(
                backgroundColor: avatarColor,
                child: Text(
                  dateVisual.split('/')[0],
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              title: Text(
                currencyFormat.format(group.totalAmount),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                "$dateVisual · Desglose (${group.items.length} items)",
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.call_split, size: 16, color: primaryColor),
                  const SizedBox(width: 4),
                  // Show description icon if first item has description
                  if (group.items.first.description != null &&
                      group.items.first.description!.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.info_outline),
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text("Descripción"),
                            content: Text(group.items.first.description!),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text("Cerrar"),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),

            // ── Child rows (indented) ──
            ...group.items.map(
              (item) => Padding(
                padding: const EdgeInsets.only(
                  left: 56.0,
                ), // indent past avatar
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: Theme.of(
                          context,
                        ).dividerColor.withValues(alpha: 0.3),
                        width: 0.5,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          "${item.groupA} > ${item.groupB}",
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.color
                                    ?.withValues(alpha: 0.8),
                              ),
                        ),
                      ),
                      Text(
                        currencyFormat.format(item.amount),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }

  Widget? _buildTrailingIcons(Expense expense, ExpenseProvider provider) {
    if (expense.description != null && expense.description!.isNotEmpty) {
      return IconButton(
        icon: const Icon(Icons.info_outline),
        onPressed: () {
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text("Descripción"),
              content: Text(expense.description!),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text("Cerrar"),
                ),
              ],
            ),
          );
        },
      );
    }
    return null;
  }

  // ---------- Filter Dialog (Dependent Filters) ----------

  void _showGroupFilterDialog(BuildContext context, {required bool isGroupA}) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        return Consumer<ExpenseProvider>(
          builder: (context, provider, _) {
            List<String> options = isGroupA
                ? provider.distinctGroupsA
                : provider.distinctGroupsB;
            return Column(
              children: [
                ListTile(
                  title: const Text("Todos (Limpiar filtro)"),
                  onTap: () {
                    if (isGroupA) {
                      provider.setFilterA(null);
                    } else {
                      provider.setFilterB(null);
                    }
                    Navigator.pop(ctx);
                  },
                ),
                const Divider(),
                Expanded(
                  child: ListView.builder(
                    itemCount: options.length,
                    itemBuilder: (c, i) => ListTile(
                      title: Text(options[i]),
                      selected: isGroupA
                          ? provider.filterGroupA == options[i]
                          : provider.filterGroupB == options[i],
                      onTap: () {
                        if (isGroupA) {
                          provider.setFilterA(options[i]);
                        } else {
                          provider.setFilterB(options[i]);
                        }
                        Navigator.pop(ctx);
                      },
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
