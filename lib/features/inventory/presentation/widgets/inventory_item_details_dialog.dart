import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/database/app_database.dart';

class InventoryItemDetailsDialog extends StatelessWidget {
  final InventoryAssignment assignment;
  final Item item;
  final Map<String, dynamic> user;

  const InventoryItemDetailsDialog({
    super.key,
    required this.assignment,
    required this.item,
    required this.user,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      elevation: 0,
      backgroundColor: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: const Color(0xFFEFEFF5), // Light greyish blue background
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header: Item Name and Icon
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    item.name,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(
                      0xFFEADEC6,
                    ).withValues(alpha: 0.5), // Beige/Gold tint
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.inventory_2_outlined,
                    color: Color(0xFFD4AF37), // Gold color
                    size: 28,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),

            // Details
            _buildDetailRow(Icons.person, 'المسوق:', user['name'] ?? 'Unknown'),
            _buildDetailRow(
              Icons.numbers,
              'الكمية:',
              '${assignment.quantity} حبة',
            ),
            _buildDetailRow(
              Icons.info_outline,
              'الحالة:',
              'نشط',
              valueColor: Colors.green,
            ),
            _buildDetailRow(
              Icons.email_outlined,
              'البريد:',
              user['email'] ?? '-',
              isLast: true,
            ),

            const SizedBox(height: 32),

            // Close Button
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  'إغلاق',
                  style: TextStyle(
                    color: AppColors.jabaliBlue,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(
    IconData icon,
    String label,
    String value, {
    Color? valueColor,
    bool isLast = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Colors.grey.shade400),
          const SizedBox(width: 12),
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign
                  .left, // Align value to the left (English style) or right based on preference, user image shows left-ish alignment for email
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: valueColor ?? AppColors.textPrimary,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
