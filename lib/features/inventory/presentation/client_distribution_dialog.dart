import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart' as drift;
import '../../../core/database/app_database.dart';
import '../../../core/providers/database_provider.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/sync_service.dart';
import '../../../core/constants/app_colors.dart';

class ClientDistributionDialog extends ConsumerStatefulWidget {
  final int clientId;
  final String clientName;

  const ClientDistributionDialog({
    super.key,
    required this.clientId,
    required this.clientName,
  });

  @override
  ConsumerState<ClientDistributionDialog> createState() =>
      _ClientDistributionDialogState();
}

class _ClientDistributionDialogState
    extends ConsumerState<ClientDistributionDialog> {
  final _formKey = GlobalKey<FormState>();
  InventoryAssignment? _selectedAssignment;
  final _quantityController = TextEditingController();
  final _notesController = TextEditingController();

  List<InventoryAssignment> _assignments = [];
  Map<int, Item> _items = {};
  bool _isLoading = true;
  bool _isSubmitting = false;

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
      final assignments = await db.getMyAssignments(user['id']);
      // Filter out assignments with 0 quantity
      final availableAssignments = assignments
          .where((a) => a.quantity > 0)
          .toList();

      final itemIds = availableAssignments.map((a) => a.itemId).toSet();
      final allItems = await db.getAllItems();
      final itemsMap = {
        for (var item in allItems)
          if (itemIds.contains(item.id)) item.id: item,
      };

      if (mounted) {
        setState(() {
          _assignments = availableAssignments;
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

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedAssignment == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('يرجى اختيار الهدية')));
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final db = ref.read(appDatabaseProvider);
      final syncService = ref.read(syncServiceProvider);
      final userData = ref.read(currentUserProvider);
      final user = userData?['user'];

      if (user == null) throw Exception('User not logged in');

      final quantity = int.parse(_quantityController.text);

      // 1. Insert Distribution Record
      final distCompanion = InventoryDistributionsCompanion(
        marketerId: drift.Value(user['id']),
        clientId: drift.Value(widget.clientId),
        itemId: drift.Value(_selectedAssignment!.itemId),
        quantity: drift.Value(quantity),
        distributedAt: drift.Value(DateTime.now()),
        notes: drift.Value(_notesController.text),
      );

      await db.insertDistribution(distCompanion);

      // 2. Decrement Local Inventory
      final newQuantity = _selectedAssignment!.quantity - quantity;
      await (db.update(
        db.inventoryAssignments,
      )..where((t) => t.id.equals(_selectedAssignment!.id))).write(
        InventoryAssignmentsCompanion(quantity: drift.Value(newQuantity)),
      );

      // 3. Queue for Sync
      await syncService.queueOperation('inventory_distributions', 'insert', {
        'marketer_id': user['id'],
        'client_id': widget.clientId,
        'item_id': _selectedAssignment!.itemId,
        'quantity': quantity,
        'distributed_at': DateTime.now().toIso8601String(),
        'notes': _notesController.text,
      });

      if (mounted) {
        Navigator.of(context).pop(true); // Return true on success
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('تم صرف الهدية بنجاح')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('حدث خطأ: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(25),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.symmetric(vertical: 20),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.jabaliBlue, Color(0xFF3949AB)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
              ),
              child: Center(
                child: Text(
                  'صرف هدية لـ ${widget.clientName}',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),

            // Body
            Flexible(
              child: _isLoading
                  ? const SizedBox(
                      height: 200,
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : _assignments.isEmpty
                  ? Container(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.inventory_2_outlined,
                            size: 64,
                            color: Colors.grey[400],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'لا توجد هدايا متوفرة في عهدتك',
                            style: TextStyle(
                              fontSize: 16,
                              color: Colors.grey[600],
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 24),
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('إغلاق'),
                          ),
                        ],
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Item Selection
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.grey[50],
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.grey[300]!),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<InventoryAssignment>(
                                  value: _selectedAssignment,
                                  hint: Row(
                                    children: [
                                      Icon(
                                        Icons.card_giftcard,
                                        color: Colors.grey[600],
                                        size: 20,
                                      ),
                                      const SizedBox(width: 12),
                                      Text(
                                        'اختر الهدية',
                                        style: TextStyle(
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                    ],
                                  ),
                                  isExpanded: true,
                                  items: _assignments.map((assignment) {
                                    final item = _items[assignment.itemId];
                                    return DropdownMenuItem(
                                      value: assignment,
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.card_giftcard,
                                            color: AppColors.jabaliGold,
                                            size: 20,
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Text(
                                              '${item?.name ?? "Unknown"}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.jabaliBlue
                                                  .withValues(alpha: 0.1),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              '${assignment.quantity} متوفر',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: AppColors.jabaliBlue,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                  onChanged: (value) {
                                    setState(() {
                                      _selectedAssignment = value;
                                    });
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Quantity
                            TextFormField(
                              controller: _quantityController,
                              keyboardType: TextInputType.number,
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'يرجى إدخال الكمية';
                                }
                                final qty = int.tryParse(value);
                                if (qty == null || qty <= 0) {
                                  return 'كمية غير صحيحة';
                                }
                                if (_selectedAssignment != null &&
                                    qty > _selectedAssignment!.quantity) {
                                  return 'الكمية أكبر من المتوفر (${_selectedAssignment!.quantity})';
                                }
                                return null;
                              },
                              decoration: InputDecoration(
                                labelText: 'الكمية',
                                filled: true,
                                fillColor: Colors.grey[50],
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: Colors.grey[300]!,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: Colors.grey[300]!,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(
                                    color: AppColors.jabaliBlue,
                                    width: 2,
                                  ),
                                ),
                                prefixIcon: Icon(
                                  Icons.numbers,
                                  color: Colors.grey[600],
                                ),
                                contentPadding: const EdgeInsets.all(16),
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Notes
                            TextFormField(
                              controller: _notesController,
                              maxLines: 3,
                              decoration: InputDecoration(
                                labelText: 'ملاحظات (اختياري)',
                                filled: true,
                                fillColor: Colors.grey[50],
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: Colors.grey[300]!,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: Colors.grey[300]!,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(
                                    color: AppColors.jabaliBlue,
                                    width: 2,
                                  ),
                                ),
                                prefixIcon: Icon(
                                  Icons.note_alt_outlined,
                                  color: Colors.grey[600],
                                ),
                                contentPadding: const EdgeInsets.all(16),
                              ),
                            ),
                            const SizedBox(height: 24),

                            // Actions
                            Row(
                              children: [
                                Expanded(
                                  child: TextButton(
                                    onPressed: () => Navigator.pop(context),
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 16,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        side: BorderSide(
                                          color: Colors.grey[300]!,
                                        ),
                                      ),
                                    ),
                                    child: const Text(
                                      'إلغاء',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(12),
                                      gradient: const LinearGradient(
                                        colors: [
                                          AppColors.jabaliBlue,
                                          Color(0xFF3949AB),
                                        ],
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: AppColors.jabaliBlue
                                              .withValues(alpha: 0.3),
                                          blurRadius: 8,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: ElevatedButton(
                                      onPressed: _isSubmitting ? null : _submit,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.transparent,
                                        shadowColor: Colors.transparent,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 16,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                      ),
                                      child: _isSubmitting
                                          ? const SizedBox(
                                              height: 20,
                                              width: 20,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.white,
                                              ),
                                            )
                                          : const Text(
                                              'صرف الهدية',
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 16,
                                              ),
                                            ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
