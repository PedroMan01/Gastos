import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/bank_provider.dart';
import '../models/bank.dart';

class BankManagementScreen extends StatefulWidget {
  const BankManagementScreen({super.key});

  @override
  State<BankManagementScreen> createState() => _BankManagementScreenState();
}

class _BankManagementScreenState extends State<BankManagementScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<BankProvider>().loadBanks();
    });
  }

  void _showAddEditDialog({Bank? existing}) {
    final nameController = TextEditingController(text: existing?.name ?? '');
    int selectedColor =
        existing?.color ?? BankProvider.availableColors.first.toARGB32();

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: Text(existing == null ? "Añadir Banco" : "Editar Banco"),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      hintText: "Nombre del banco",
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text("Selecciona un color:"),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: BankProvider.availableColors.map((color) {
                      final isSelected = color.toARGB32() == selectedColor;
                      return GestureDetector(
                        onTap: () {
                          setDialogState(
                            () => selectedColor = color.toARGB32(),
                          );
                        },
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                            border: isSelected
                                ? Border.all(color: Colors.black, width: 3)
                                : null,
                          ),
                          child: isSelected
                              ? const Icon(
                                  Icons.check,
                                  color: Colors.white,
                                  size: 18,
                                )
                              : null,
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text("Cancelar"),
                ),
                FilledButton(
                  onPressed: () {
                    if (nameController.text.isEmpty) return;
                    final bankProvider = context.read<BankProvider>();
                    if (existing == null) {
                      bankProvider.addBank(
                        nameController.text.trim(),
                        selectedColor,
                      );
                    } else {
                      bankProvider.updateBank(
                        existing.id!,
                        nameController.text.trim(),
                        selectedColor,
                      );
                    }
                    Navigator.pop(ctx);
                  },
                  child: const Text("Guardar"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Gestión de Bancos")),
      body: Consumer<BankProvider>(
        builder: (context, provider, child) {
          if (provider.banks.isEmpty) {
            return const Center(
              child: Text(
                "No hay bancos.\nToca + para agregar uno.",
                textAlign: TextAlign.center,
              ),
            );
          }
          return ListView.builder(
            itemCount: provider.banks.length,
            itemBuilder: (context, index) {
              final bank = provider.banks[index];
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: bank.displayColor,
                  child: Text(
                    bank.name[0].toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                title: Text(bank.name),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit),
                      onPressed: () => _showAddEditDialog(existing: bank),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () async {
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text("Eliminar banco"),
                            content: const Text(
                              "Los gastos asociados quedarán sin banco asignado. ¿Continuar?",
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text("Cancelar"),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text(
                                  "Eliminar",
                                  style: TextStyle(color: Colors.red),
                                ),
                              ),
                            ],
                          ),
                        );
                        if (confirm == true) {
                          provider.deleteBank(bank.id!);
                        }
                      },
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddEditDialog(),
        child: const Icon(Icons.add),
      ),
    );
  }
}
