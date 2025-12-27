import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/database/app_database.dart';

class AssignmentDetailsDialog extends StatelessWidget {
  final InventoryAssignment assignment;
  final Item item;
  final User? user;

  const AssignmentDetailsDialog({
    super.key,
    required this.assignment,
    required this.item,
    required this.user,
  });

  @override
  Widget build(BuildContext context) {
    final isGift = item.itemType == 'gift';
    final statusColor = assignment.status == 'active'
        ? Colors.green
        : Colors.orange;
    final statusText = assignment.status == 'active' ? 'نشط' : 'مسترجع';

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Glassmorphism Background
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.5),
                    width: 1.5,
                  ),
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
                    // Header Icon
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: isGift
                              ? [AppColors.jabaliGold, Colors.orange]
                              : [AppColors.jabaliBlue, const Color(0xFF0D47A1)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color:
                                (isGift
                                        ? AppColors.jabaliGold
                                        : AppColors.jabaliBlue)
                                    .withValues(alpha: 0.4),
                            blurRadius: 12,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Icon(
                        isGift ? Icons.card_giftcard : Icons.inventory_2,
                        color: Colors.white,
                        size: 32,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Title
                    Text(
                      item.name,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2D3436),
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color:
                            (isGift
                                    ? AppColors.jabaliGold
                                    : AppColors.jabaliBlue)
                                .withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        isGift ? 'هدية' : 'صنف للبيع',
                        style: TextStyle(
                          color: isGift
                              ? AppColors.jabaliGold
                              : AppColors.jabaliBlue,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Details
                    _buildDetailItem(
                      Icons.person_outline,
                      'المسوق',
                      user?.name ?? "غير معروف (#${assignment.marketerId})",
                      Colors.blueGrey,
                    ),
                    const Divider(height: 24),
                    _buildDetailItem(
                      Icons.numbers,
                      'الكمية المسندة',
                      '${assignment.quantity} ${item.unit ?? ""}',
                      Colors.blueGrey,
                    ),
                    const Divider(height: 24),
                    _buildDetailItem(
                      Icons.info_outline,
                      'الحالة',
                      statusText,
                      statusColor,
                      isBold: true,
                    ),
                    if (user?.email != null) ...[
                      const Divider(height: 24),
                      _buildDetailItem(
                        Icons.email_outlined,
                        'البريد الإلكتروني',
                        user!.email!,
                        Colors.blueGrey,
                      ),
                    ],

                    const SizedBox(height: 32),

                    // Close Button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.jabaliBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          elevation: 0,
                        ),
                        child: const Text(
                          'إغلاق',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailItem(
    IconData icon,
    String label,
    String value,
    Color color, {
    bool isBold = false,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.grey[100],
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 20, color: Colors.grey[600]),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[500],
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  fontSize: 16,
                  color: isBold ? color : const Color(0xFF2D3436),
                  fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
