import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/database/app_database.dart';
import '../../../core/providers/database_provider.dart';
import '../../../core/services/auth_service.dart';
import 'widgets/inventory_item_details_dialog.dart';
import 'widgets/inventory_movement_dialog.dart';
import 'widgets/marketer_item_history_sheet.dart';

class MarketerInventoryScreen extends ConsumerStatefulWidget {
  const MarketerInventoryScreen({super.key});

  @override
  ConsumerState<MarketerInventoryScreen> createState() =>
      _MarketerInventoryScreenState();
}

class _MarketerInventoryScreenState
    extends ConsumerState<MarketerInventoryScreen> {
  List<InventoryAssignment> _assignments = [];
  Map<int, Item> _items = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadInventory();
  }

  Future<void> _loadInventory() async {
    final db = ref.read(appDatabaseProvider);
    final userData = ref.read(currentUserProvider);
    final user = userData?['user'];

    if (user != null) {
      // Get assignments
      final assignments = await db.getMyAssignments(user['id']);

      // Get items for these assignments
      final itemIds = assignments.map((a) => a.itemId).toSet();
      final allItems = await db.getAllItems();
      final itemsMap = {
        for (var item in allItems)
          if (itemIds.contains(item.id)) item.id: item,
      };

      if (mounted) {
        setState(() {
          _assignments = assignments;
          _items = itemsMap;
          _isLoading = false;
        });
      }
    } else {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('المخزون الشخصي (العهد)'),
        actions: [
          IconButton(
            icon: const Icon(Icons.history_rounded),
            tooltip: 'سجل التوزيعات',
            onPressed: () {
              context.go('/inventory/history');
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _assignments.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.inventory_2_outlined,
                    size: 64,
                    color: Colors.grey.shade300,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'لا توجد عهد مسندة إليك',
                    style: TextStyle(
                      fontSize: 18,
                      color: Colors.grey.shade500,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _assignments.length,
              itemBuilder: (context, index) {
                final assignment = _assignments[index];
                final item = _items[assignment.itemId];

                if (item == null) return const SizedBox.shrink();

                return Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(20),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () {
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (context) => MarketerItemHistorySheet(
                            itemId: item.id,
                            itemName: item.name,
                          ),
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Row(
                          children: [
                            // Icon Container
                            Container(
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.inventory_2_outlined,
                                color: Colors.blue.shade400,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 16),

                            // Text Info
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.name,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF1E293B), // Slate 800
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'الرمز: ${item.code ?? "-"}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade500,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Quantity Badge
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.green.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '${assignment.quantity}',
                                style: const TextStyle(
                                  color: Colors.green,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ),

                            const SizedBox(width: 12),

                            // Info Button
                            IconButton(
                              onPressed: () {
                                final user = ref.read(
                                  currentUserProvider,
                                )?['user'];
                                if (user != null) {
                                  showDialog(
                                    context: context,
                                    builder: (context) =>
                                        InventoryItemDetailsDialog(
                                          assignment: assignment,
                                          item: item,
                                          user: user,
                                        ),
                                  );
                                }
                              },
                              icon: const Icon(
                                Icons.info_outline_rounded,
                                color: Colors.grey,
                              ),
                              tooltip: 'تفاصيل العهدة',
                              style: IconButton.styleFrom(
                                backgroundColor: Colors.grey.shade100,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),

                            const SizedBox(width: 8),

                            // Return Button
                            IconButton(
                              onPressed: () async {
                                final result = await showDialog<bool>(
                                  context: context,
                                  builder: (context) => InventoryMovementDialog(
                                    assignment: assignment,
                                    itemName: item.name,
                                    type: 'return',
                                  ),
                                );

                                if (result == true) {
                                  _loadInventory(); // Refresh list
                                }
                              },
                              icon: const Icon(
                                Icons.keyboard_return_rounded,
                                color: Colors.orange,
                              ),
                              tooltip: 'إرجاع للمخزن',
                              style: IconButton.styleFrom(
                                backgroundColor: Colors.orange.withValues(
                                  alpha: 0.1,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
