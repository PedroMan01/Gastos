import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:flutter/services.dart';
import '../providers/expense_provider.dart';
import '../providers/bank_provider.dart';
import '../utils/currency_formatter.dart';
import 'history_screen.dart';
import 'bank_management_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _groupAController = TextEditingController();
  final TextEditingController _groupBController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final FocusNode _groupAFocusNode = FocusNode();
  final FocusNode _groupBFocusNode = FocusNode();
  final FocusNode _descriptionFocusNode = FocusNode();

  bool _isSplitMode = false;
  final List<SplitItem> _splitItems = [];
  // Controllers for split item amount fields (managed alongside _splitItems)
  final List<TextEditingController> _splitAmountControllers = [];

  @override
  void initState() {
    super.initState();
    _dateController.text = DateFormat('dd/MM/yyyy').format(DateTime.now());

    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ExpenseProvider>().loadExpenses();
      context.read<ExpenseProvider>().loadDistinctGroups();
      context.read<BankProvider>().loadBanks();
    });

    // Instant autocomplete: force options to re-evaluate on focus
    _groupAFocusNode.addListener(() {
      if (_groupAFocusNode.hasFocus) {
        // Trigger optionsBuilder by nudging the controller value
        _groupAController.value = TextEditingValue(
          text: _groupAController.text,
          selection: _groupAController.selection,
        );
      }
    });
    _groupBFocusNode.addListener(() {
      if (_groupBFocusNode.hasFocus) {
        _groupBController.value = TextEditingValue(
          text: _groupBController.text,
          selection: _groupBController.selection,
        );
      }
    });
    _descriptionFocusNode.addListener(() {
      if (_descriptionFocusNode.hasFocus) {
        _descriptionController.value = TextEditingValue(
          text: _descriptionController.text,
          selection: _descriptionController.selection,
        );
      }
    });
  }

  @override
  void dispose() {
    _dateController.dispose();
    _amountController.dispose();
    _groupAController.dispose();
    _groupBController.dispose();
    _descriptionController.dispose();
    _groupAFocusNode.dispose();
    _groupBFocusNode.dispose();
    _descriptionFocusNode.dispose();
    for (final c in _splitAmountControllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _clearForm() {
    _amountController.clear();
    _groupAController.clear();
    _groupBController.clear();
    _descriptionController.clear();
    // Unfocus everything so keyboard hides
    FocusScope.of(context).unfocus();
    setState(() {
      _isSplitMode = false;
      _splitItems.clear();
      for (final c in _splitAmountControllers) {
        c.dispose();
      }
      _splitAmountControllers.clear();
    });
  }

  // ---------- Split validation ----------

  /// Parses the formatted amount text (e.g. "1.500") into an int.
  int get _totalAmount => parseFormattedInt(_amountController.text);

  int get _splitSum => _splitItems.fold(0, (sum, item) => sum + item.amount);

  /// ONLY condition: items exist AND amounts sum matches total.
  /// Category can be empty – will default to "General" on save.
  bool get _splitIsValid => _splitItems.isNotEmpty && _splitSum == _totalAmount;

  // ---------- Save ----------

  void _saveExpense() {
    final amount = parseFormattedInt(_amountController.text);
    if (amount <= 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Ingresa un monto válido")));
      return;
    }

    String dateISO;
    try {
      DateTime parsed = DateFormat('dd/MM/yyyy').parse(_dateController.text);
      dateISO = parsed.toIso8601String();
    } catch (e) {
      dateISO = DateTime.now().toIso8601String();
    }

    final bankProvider = context.read<BankProvider>();
    final expenseProvider = context.read<ExpenseProvider>();
    final bankId = bankProvider.lastUsedBank?.id;

    if (_isSplitMode) {
      if (!_splitIsValid) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("La suma del desglose debe ser igual al monto total"),
          ),
        );
        return;
      }

      // Default empty groupA/groupB to "General"
      for (final item in _splitItems) {
        if (item.groupA.isEmpty) item.groupA = 'General';
        if (item.groupB.isEmpty) item.groupB = 'General';
      }

      expenseProvider
          .addExpenseBatch(
            date: dateISO,
            items: _splitItems,
            description: _descriptionController.text.trim().isEmpty
                ? null
                : _descriptionController.text.trim(),
            bankId: bankId,
          )
          .then((_) {
            if (!mounted) return;
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text("Desglose guardado!")));
            _clearForm();
          });
    } else {
      String groupA = _groupAController.text.trim();
      String groupB = _groupBController.text.trim();
      String description = _descriptionController.text.trim();
      if (groupA.isEmpty) groupA = "General";
      if (groupB.isEmpty) groupB = "General";

      expenseProvider
          .addExpense(
            date: dateISO,
            amount: amount,
            groupA: groupA,
            groupB: groupB,
            description: description.isEmpty ? null : description,
            bankId: bankId,
          )
          .then((_) {
            if (!mounted) return;
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text("Gasto guardado!")));
            _clearForm();
          });
    }
  }

  // ---------- Autocomplete helpers ----------

  Widget _buildAutocompleteField({
    required TextEditingController controller,
    required FocusNode focusNode,
    required List<String> allOptions,
    required String label,
    required IconData icon,
    void Function(String)? onChanged,
    void Function(String)? onSelected,
  }) {
    return RawAutocomplete<String>(
      textEditingController: controller,
      focusNode: focusNode,
      optionsBuilder: (TextEditingValue textEditingValue) {
        // Show all options when empty (instant autocomplete on focus)
        if (textEditingValue.text.isEmpty) return allOptions;
        return allOptions.where(
          (option) => option.toLowerCase().contains(
            textEditingValue.text.toLowerCase(),
          ),
        );
      },
      optionsViewBuilder: (context, onSel, options) {
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 4.0,
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 200, maxWidth: 300),
              child: ListView.builder(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                itemCount: options.length,
                itemBuilder: (context, index) {
                  final option = options.elementAt(index);
                  return ListTile(
                    dense: true,
                    title: Text(option),
                    onTap: () => onSel(option),
                  );
                },
              ),
            ),
          ),
        );
      },
      fieldViewBuilder: (context, ctrl, fn, onFieldSubmitted) {
        return TextFormField(
          controller: ctrl,
          focusNode: fn,
          decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
          onChanged: onChanged,
        );
      },
      onSelected: (selection) {
        onSelected?.call(selection);
      },
    );
  }

  // ---------- Bank selector BottomSheet ----------

  void _showBankSelector() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        return Consumer<BankProvider>(
          builder: (context, bankProvider, _) {
            return SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Padding(
                    padding: EdgeInsets.all(12.0),
                    child: Text(
                      "Seleccionar Banco",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Colors.grey,
                      radius: 14,
                    ),
                    title: const Text("Ninguno"),
                    onTap: () {
                      bankProvider.setLastUsedBank(null);
                      Navigator.pop(ctx);
                      setState(() {});
                    },
                  ),
                  const Divider(height: 1),
                  ...bankProvider.banks.map(
                    (bank) => ListTile(
                      leading: CircleAvatar(
                        backgroundColor: bank.displayColor,
                        radius: 14,
                      ),
                      title: Text(bank.name),
                      trailing: bankProvider.lastUsedBank?.id == bank.id
                          ? const Icon(Icons.check, color: Colors.teal)
                          : null,
                      onTap: () {
                        bankProvider.setLastUsedBank(bank);
                        Navigator.pop(ctx);
                        setState(() {});
                      },
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.add_circle_outline),
                    title: const Text("Gestionar Bancos"),
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const BankManagementScreen(),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ---------- Build ----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Gastitos"),
        actions: [
          Consumer<BankProvider>(
            builder: (context, bankProvider, _) {
              final bank = bankProvider.lastUsedBank;
              return GestureDetector(
                onTap: _showBankSelector,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0),
                  child: CircleAvatar(
                    radius: 16,
                    backgroundColor: bank?.displayColor ?? Colors.grey.shade400,
                    child: bank == null
                        ? const Icon(
                            Icons.account_balance,
                            size: 16,
                            color: Colors.white,
                          )
                        : Text(
                            bank.name[0].toUpperCase(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      // Main body: form scrollable + buttons anchored at bottom
      body: Column(
        children: [
          // Scrollable form area
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Fecha
                  TextFormField(
                    controller: _dateController,
                    readOnly: true,
                    decoration: const InputDecoration(
                      labelText: "Fecha (dd/MM/yyyy)",
                      prefixIcon: Icon(Icons.calendar_today),
                    ),
                    onTap: () async {
                      DateTime? picked = await showDatePicker(
                        context: context,
                        initialDate: DateTime.now(),
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) {
                        _dateController.text = DateFormat(
                          'dd/MM/yyyy',
                        ).format(picked);
                      }
                    },
                  ),
                  const SizedBox(height: 10),

                  // 2. Monto (with thousands formatter)
                  TextFormField(
                    controller: _amountController,
                    decoration: const InputDecoration(
                      labelText: "Monto",
                      prefixIcon: Icon(Icons.attach_money),
                    ),
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                      ThousandsFormatter(),
                    ],
                    onChanged: (_) {
                      if (_isSplitMode) setState(() {});
                    },
                  ),
                  const SizedBox(height: 10),

                  // 3. Split Toggle
                  _buildSplitToggle(),
                  const SizedBox(height: 10),

                  // 4. Split Items (if active)
                  if (_isSplitMode) ...[
                    _buildSplitItemsList(),
                    const SizedBox(height: 8),
                    _buildSplitValidation(),
                    const SizedBox(height: 10),
                  ],

                  // 5. Grupo A (only in normal mode)
                  if (!_isSplitMode) ...[
                    Consumer<ExpenseProvider>(
                      builder: (context, provider, child) {
                        return _buildAutocompleteField(
                          controller: _groupAController,
                          focusNode: _groupAFocusNode,
                          allOptions: provider.distinctGroupsA,
                          label: "Grupo A (Categoría)",
                          icon: Icons.folder,
                          onChanged: (value) {
                            context.read<ExpenseProvider>().setFilterA(
                              value.isEmpty ? null : value,
                            );
                          },
                          onSelected: (selection) {
                            context.read<ExpenseProvider>().setFilterA(
                              selection,
                            );
                          },
                        );
                      },
                    ),
                    const SizedBox(height: 10),

                    // 6. Grupo B
                    Consumer<ExpenseProvider>(
                      builder: (context, provider, child) {
                        return _buildAutocompleteField(
                          controller: _groupBController,
                          focusNode: _groupBFocusNode,
                          allOptions: provider.distinctGroupsB,
                          label: "Grupo B (Subcategoría)",
                          icon: Icons.folder_open,
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                  ],

                  // 7. Descripción (last text field)
                  Consumer<ExpenseProvider>(
                    builder: (context, provider, child) {
                      return _buildAutocompleteField(
                        controller: _descriptionController,
                        focusNode: _descriptionFocusNode,
                        allOptions: provider.allDescriptions,
                        label: "Descripción (Opcional)",
                        icon: Icons.chat_outlined,
                      );
                    },
                  ),
                ],
              ),
            ),
          ),

          // Anchored action buttons at the bottom
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 12.0,
            ),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              border: Border(
                top: BorderSide(
                  color: Theme.of(context).dividerColor,
                  width: 0.5,
                ),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 30),
                    onPressed: _clearForm,
                    tooltip: "Limpiar",
                  ),
                  FloatingActionButton(
                    onPressed: (_isSplitMode && !_splitIsValid)
                        ? null
                        : _saveExpense,
                    backgroundColor: (_isSplitMode && !_splitIsValid)
                        ? Colors.grey
                        : null,
                    child: const Icon(Icons.check),
                  ),
                  IconButton(
                    icon: const Icon(Icons.list_alt, size: 30),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const HistoryScreen(),
                        ),
                      );
                    },
                    tooltip: "Historial",
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------- Split UI Widgets ----------

  Widget _buildSplitToggle() {
    return InkWell(
      onTap: () {
        setState(() {
          _isSplitMode = !_isSplitMode;
          if (_isSplitMode && _splitItems.isEmpty) {
            _splitItems.add(SplitItem());
            _splitItems.add(SplitItem());
            _splitAmountControllers.add(TextEditingController());
            _splitAmountControllers.add(TextEditingController());
          }
        });
      },
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
        child: Column(
          children: [
            // El gato animado / emoji
            _isSplitMode
                ? const Align(
                    alignment: Alignment.center,
                    child: Text('🐈‍⬛', style: TextStyle(fontSize: 32)),
                  )
                : const Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.only(left: 40.0),
                      child: Text('🐾  🐾', style: TextStyle(fontSize: 24)),
                    ),
                  ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Divider(color: Colors.grey.shade400, thickness: 1),
                ),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    shape: BoxShape.circle,
                  ),
                  child: Transform.rotate(
                    angle: 3.14159 / 4,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: Colors.teal,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Divider(color: Colors.grey.shade400, thickness: 1),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSplitItemsList() {
    return Column(
      children: [
        for (int i = 0; i < _splitItems.length; i++) _buildSplitItemRow(i),
        const SizedBox(height: 4),
        TextButton.icon(
          onPressed: () => setState(() {
            _splitItems.add(SplitItem());
            _splitAmountControllers.add(TextEditingController());
          }),
          icon: Icon(Icons.add, color: Colors.teal.shade700),
          label: Text(
            "Agregar item",
            style: TextStyle(
              color: Colors.teal.shade700,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSplitItemRow(int index) {
    final item = _splitItems[index];
    final amountCtrl = _splitAmountControllers[index];

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.only(top: 8, bottom: 12, left: 12, right: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.teal, width: 1.5),
      ),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // 1 ◆
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        "${index + 1}",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Colors.teal.shade700,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Transform.rotate(
                        angle: 3.14159 / 4,
                        child: Container(
                          width: 8,
                          height: 8,
                          color: Colors.teal,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 16),
                  // Monto field
                  Expanded(
                    child: TextFormField(
                      controller: amountCtrl,
                      textAlign: TextAlign.center,
                      decoration: const InputDecoration(
                        hintText: "Monto",
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 8),
                      ),
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                        ThousandsFormatter(),
                      ],
                      onChanged: (val) {
                        setState(() {
                          item.amount = parseFormattedInt(val);
                        });
                      },
                    ),
                  ),
                  const SizedBox(
                    width: 24,
                  ), // Balance the row for the delete icon
                ],
              ),
              const SizedBox(height: 12),
              // Grupo A and Grupo B stack
              Padding(
                padding: const EdgeInsets.only(left: 32.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 180,
                      child: TextFormField(
                        decoration: const InputDecoration(
                          hintText: "Grupo A",
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 8),
                        ),
                        initialValue: item.groupA,
                        onChanged: (val) => item.groupA = val.trim(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: 180,
                      child: TextFormField(
                        decoration: const InputDecoration(
                          hintText: "Grupo B",
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 8),
                        ),
                        initialValue: item.groupB,
                        onChanged: (val) => item.groupB = val.trim(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          // Remove button (top right)
          if (_splitItems.length > 2)
            Positioned(
              right: -12,
              top: -12,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.grey, size: 20),
                onPressed: () => setState(() {
                  _splitItems.removeAt(index);
                  _splitAmountControllers[index].dispose();
                  _splitAmountControllers.removeAt(index);
                }),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSplitValidation() {
    final diff = _totalAmount - _splitSum;
    final isValid = diff == 0 && _splitItems.isNotEmpty;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isValid ? Colors.green.shade50 : Colors.red.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isValid ? Colors.green : Colors.red,
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Icon(
            isValid ? Icons.check_circle : Icons.error,
            color: isValid ? Colors.green : Colors.red,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isValid
                  ? "Desglose cuadra ✓"
                  : diff > 0
                  ? "Faltan \$${_formatDots(diff.abs())} por asignar"
                  : "Excedido por \$${_formatDots(diff.abs())}",
              style: TextStyle(
                color: isValid ? Colors.green.shade800 : Colors.red.shade800,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Text(
            "\$${_formatDots(_splitSum)} / \$${_formatDots(_totalAmount)}",
            style: TextStyle(
              color: isValid ? Colors.green.shade800 : Colors.red.shade800,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  /// Formats an integer with dots as thousands separators for display.
  String _formatDots(int value) {
    final digits = value.toString();
    final buffer = StringBuffer();
    final length = digits.length;
    for (int i = 0; i < length; i++) {
      if (i > 0 && (length - i) % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }
}
