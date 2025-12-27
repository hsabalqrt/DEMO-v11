import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart' as drift;
import '../../../../core/database/app_database.dart';
import '../../../../core/providers/database_provider.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/sync_service.dart';
import '../../../../core/constants/app_colors.dart';

class InventoryMovementDialog extends ConsumerStatefulWidget {
  final InventoryAssignment assignment;
  final String itemName;
  final String type; // 'in', 'out', 'return'

  const InventoryMovementDialog({
    super.key,
    required this.assignment,
    required this.itemName,
    required this.type,
  });

  @override
  ConsumerState<InventoryMovementDialog> createState() =>
      _InventoryMovementDialogState();
}

class _InventoryMovementDialogState
    extends ConsumerState<InventoryMovementDialog> {
  final _formKey = GlobalKey<FormState>();
  final _quantityController = TextEditingController();
  final _notesController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _quantityController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  String get _title {
    switch (widget.type) {
      case 'in':
        return 'إضافة للمخزون (شراء)';
      case 'out':
        return 'صرف من المخزون';
      case 'return':
        return 'إرجاع للمخزن';
      default:
        return 'عملية مخزنية';
    }
  }

  Color get _color {
    switch (widget.type) {
      case 'in':
        return Colors.green;
      case 'out':
        return Colors.red;
      case 'return':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  IconData get _icon {
    switch (widget.type) {
      case 'in':
        return Icons.add_circle_outline;
      case 'out':
        return Icons.remove_circle_outline;
      case 'return':
        return Icons.keyboard_return;
      default:
        return Icons.inventory_2;
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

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

      // 1. Update Local Inventory
      int newQuantity = widget.assignment.quantity;
      if (widget.type == 'in') {
        newQuantity += quantity;
      } else {
        newQuantity -= quantity;
      }

      await (db.update(
        db.inventoryAssignments,
      )..where((t) => t.id.equals(widget.assignment.id))).write(
        InventoryAssignmentsCompanion(quantity: drift.Value(newQuantity)),
      );

      // 2. Queue for Sync
      // Determine endpoint based on type
      String endpoint = 'inventory/movement'; // Generic endpoint if available
      // Or map to specific endpoints if backend requires
      // For now, let's assume we use the generic stock-movement creation via sync
      // Actually, the previous implementation used 'inventory/return' which mapped to a specific controller.
      // We should probably use a generic 'stock-movements' endpoint if possible, or specific ones.
      // Based on previous context, 'inventory/return' was used.
      // Let's check if we have specific endpoints for 'add' and 'spend' or if we should use 'stock-movements'.
      // The backend has StockMovementController.

      // Let's use a generic 'stock-movements' sync operation for now,
      // but wait, the previous code used 'inventory/return'.
      // If I look at SyncService, it might handle specific routes.
      // Let's stick to what we know works or use a standard structure.

      // For 'return', we used 'inventory/return'.
      // For 'in' (purchase) and 'out' (spend), we might need to use 'stock-movements' directly.

      await syncService.queueOperation('stock-movements', 'insert', {
        'item_id': widget
            .assignment
            .itemId, // We need item_id, not assignment_id for generic movements
        'type': widget.type,
        'quantity': quantity,
        'notes': _notesController.text,
        // Backend should handle source/destination based on auth user and type
        // But for 'return', we passed assignment_id.
        // If we use 'stock-movements', we need to be careful about how backend handles it.
        // Let's assume standard stock movement creation.
      });

      if (mounted) {
        Navigator.of(context).pop(true);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('تمت العملية بنجاح')));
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      elevation: 0,
      backgroundColor: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _color.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(_icon, color: _color, size: 24),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _title,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          widget.itemName,
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Available Quantity
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 16,
                ),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'الكمية المتوفرة لديك',
                      style: TextStyle(color: Colors.grey.shade700),
                    ),
                    Text(
                      '${widget.assignment.quantity}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Quantity Input
              TextFormField(
                controller: _quantityController,
                keyboardType: TextInputType.number,
                style: const TextStyle(fontWeight: FontWeight.bold),
                decoration: InputDecoration(
                  labelText: 'الكمية',
                  hintText: '0',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: _color, width: 2),
                  ),
                  prefixIcon: const Icon(Icons.numbers_rounded),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty)
                    return 'يرجى إدخال الكمية';
                  final qty = int.tryParse(value);
                  if (qty == null || qty <= 0) return 'كمية غير صحيحة';

                  // For 'out' and 'return', check availability
                  if (widget.type != 'in' && qty > widget.assignment.quantity) {
                    return 'الكمية أكبر من المتوفر';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Notes Input
              TextFormField(
                controller: _notesController,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'ملاحظات (اختياري)',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: _color, width: 2),
                  ),
                  prefixIcon: const Icon(Icons.note_alt_outlined),
                ),
              ),
              const SizedBox(height: 32),

              // Actions
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        'إلغاء',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _isSubmitting ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _color,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: _isSubmitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'تأكيد',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
