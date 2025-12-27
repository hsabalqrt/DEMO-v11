import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/database/app_database.dart';
import 'inventory_movement_dialog.dart';

class MarketerItemActionsSheet extends StatelessWidget {
  final InventoryAssignment assignment;
  final Item item;
  final VoidCallback onRefresh;

  const MarketerItemActionsSheet({
    super.key,
    required this.assignment,
    required this.item,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            item.name,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 24),
          _buildActionItem(
            context,
            'إضافة للمخزون (شراء/توريد)',
            Icons.add_circle_outline,
            Colors.green,
            'in',
          ),
          const SizedBox(height: 16),
          _buildActionItem(
            context,
            'صرف من المخزون (تالف/استخدام)',
            Icons.remove_circle_outline,
            Colors.red,
            'out',
          ),
          const SizedBox(height: 16),
          _buildActionItem(
            context,
            'إرجاع للمخزن',
            Icons.keyboard_return,
            Colors.blue,
            'return',
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildActionItem(
    BuildContext context,
    String title,
    IconData icon,
    Color color,
    String type,
  ) {
    return InkWell(
      onTap: () async {
        Navigator.pop(context); // Close sheet
        final result = await showDialog<bool>(
          context: context,
          builder: (context) => InventoryMovementDialog(
            assignment: assignment,
            itemName: item.name,
            type: type,
          ),
        );

        if (result == true) {
          onRefresh();
        }
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.1)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
            Icon(
              Icons.arrow_forward_ios_rounded,
              size: 16,
              color: Colors.grey[400],
            ),
          ],
        ),
      ),
    );
  }
}
