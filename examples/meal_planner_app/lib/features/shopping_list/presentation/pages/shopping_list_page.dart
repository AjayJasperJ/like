import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meal_planner_app/features/shopping_list/presentation/bloc/shopping_list_bloc.dart';

class ShoppingListPage extends StatelessWidget {
  const ShoppingListPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Shopping List'),
        actions: [
          IconButton(
            icon: const Icon(Icons.cleaning_services_outlined),
            tooltip: 'Clear Completed',
            onPressed: () => context
                .read<ShoppingListBloc>()
                .add(const ShoppingCompletedCleared()),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddDialog(context),
        child: const Icon(Icons.add),
      ),
      body: BlocBuilder<ShoppingListBloc, ShoppingListState>(
        builder: (context, state) {
          if (state.items.isEmpty) {
            return const Center(
              child: Text('No items. Assign meals or tap + to add.'),
            );
          }
          return ListView.builder(
            itemCount: state.items.length,
            itemBuilder: (_, i) {
              final item = state.items[i];
              return CheckboxListTile(
                value: item.isPurchased,
                title: Text(
                  item.name,
                  style: TextStyle(
                    decoration:
                        item.isPurchased ? TextDecoration.lineThrough : null,
                  ),
                ),
                subtitle: item.measure.isEmpty ? null : Text(item.measure),
                secondary: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => context
                      .read<ShoppingListBloc>()
                      .add(ShoppingItemRemoved(item.id)),
                ),
                onChanged: (_) => context
                    .read<ShoppingListBloc>()
                    .add(ShoppingItemToggled(item.id)),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _showAddDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final measureCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Ingredient'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Ingredient'),
            ),
            TextField(
              controller: measureCtrl,
              decoration: const InputDecoration(labelText: 'Measure (optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              context.read<ShoppingListBloc>().add(
                    ShoppingItemAdded(
                      name: nameCtrl.text,
                      measure: measureCtrl.text,
                    ),
                  );
              Navigator.pop(ctx);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }
}
