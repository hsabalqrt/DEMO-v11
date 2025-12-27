import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:screenshot/screenshot.dart';
import 'package:gal/gal.dart';
import '../../../../core/constants/app_colors.dart';

class MovementDetailsSheet extends StatefulWidget {
  final Map<String, dynamic> movement;

  const MovementDetailsSheet({super.key, required this.movement});

  @override
  State<MovementDetailsSheet> createState() => _MovementDetailsSheetState();
}

class _MovementDetailsSheetState extends State<MovementDetailsSheet> {
  final ScreenshotController _screenshotController = ScreenshotController();
  bool _isSaving = false;

  Future<void> _saveImage() async {
    setState(() => _isSaving = true);
    try {
      // Check permissions (Gal handles this internally usually, but good to be safe)
      if (!await Gal.hasAccess()) {
        await Gal.requestAccess();
      }

      final Uint8List? image = await _screenshotController.capture(
        delay: const Duration(milliseconds: 100),
        pixelRatio: 3.0, // Higher resolution
      );

      if (image != null) {
        await Gal.putImageBytes(
          image,
          name: 'movement_receipt_${DateTime.now().millisecondsSinceEpoch}',
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('تم حفظ الصورة في المعرض بنجاح'),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.pop(context);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('فشل حفظ الصورة: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final movement = widget.movement;
    final type = movement['type'];
    final quantity = movement['quantity'];
    final itemName = movement['item']?['name'] ?? 'Unknown';
    final date = DateTime.parse(movement['created_at']);
    final formattedDate = DateFormat('yyyy-MM-dd').format(date);
    final formattedTime = DateFormat('hh:mm a').format(date);
    final notes = movement['notes'];

    // Creator
    final creator = movement['creator'];
    final creatorName = creator?['name'] ?? 'النظام';

    // Parse Source
    final source = movement['source'];
    final sourceType = movement['source_type'];
    String sourceName = 'غير معروف';
    String sourceRole = 'مصدر';

    if (source != null) {
      sourceName = source['name'] ?? 'ID: ${source['id']}';
      if (sourceType != null) {
        if (sourceType.contains('User')) sourceRole = 'مستخدم / مخزن';
        if (sourceType.contains('Client')) sourceRole = 'عميل';
      }
    } else {
      // If source is null, check type
      if (type == 'in') {
        sourceName = 'مورد خارجي / شراء';
        sourceRole = 'مورد';
      } else if (type == 'out') {
        sourceName = 'المخزون الرئيسي';
        sourceRole = 'مخزن';
      } else if (type == 'return') {
        sourceName = creatorName; // The marketer returning the item
        sourceRole = 'مسوق';
      } else {
        sourceName = '-';
      }
    }

    // Parse Destination
    final destination = movement['destination'];
    final destinationType = movement['destination_type'];
    String destName = 'غير معروف';
    String destRole = 'وجهة';

    if (destination != null) {
      destName = destination['name'] ?? 'ID: ${destination['id']}';
      if (destinationType != null) {
        if (destinationType.contains('User')) destRole = 'مسوق / موظف';
        if (destinationType.contains('Client')) destRole = 'عميل';
      }
    } else {
      // If destination is null, check type
      if (type == 'in') {
        destName = 'المخزون الرئيسي';
        destRole = 'مخزن';
      } else if (type == 'out') {
        destName = 'خارجي / تالف';
        destRole = 'وجهة';
      } else if (type == 'return') {
        destName = 'المخزون الرئيسي';
        destRole = 'مخزن';
      } else {
        destName = '-';
      }
    }

    Color typeColor = Colors.grey;
    String typeLabel = type;
    IconData typeIcon = Icons.info;

    switch (type) {
      case 'in':
        typeColor = Colors.green;
        typeLabel = 'إضافة للمخزون';
        typeIcon = Icons.add_circle_outline;
        break;
      case 'out':
        typeColor = Colors.red;
        typeLabel = 'صرف / توزيع';
        typeIcon = Icons.remove_circle_outline;
        break;
      case 'return':
        typeColor = Colors.blue;
        typeLabel = 'مرتجع';
        typeIcon = Icons.keyboard_return;
        break;
      case 'adjustment':
        typeColor = Colors.orange;
        typeLabel = 'تسويه جردية';
        typeIcon = Icons.tune;
        break;
    }

    return Screenshot(
      controller: _screenshotController,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with Handle
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            const SizedBox(height: 24),

            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: typeColor.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(typeIcon, color: typeColor, size: 32),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        itemName,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        typeLabel,
                        style: TextStyle(
                          fontSize: 14,
                          color: typeColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${quantity > 0 ? '+' : ''}$quantity',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
            const Text(
              'تفاصيل العملية',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            _buildDetailRow(
              Icons.calendar_today,
              'التاريخ',
              '$formattedDate  •  $formattedTime',
            ),
            _buildDetailRow(Icons.person_outline, 'بواسطة', creatorName),
            const Divider(height: 32),
            Row(
              children: [
                Expanded(
                  child: _buildInfoCard(
                    'من (المصدر)',
                    sourceName,
                    sourceRole,
                    Colors.orange,
                  ),
                ),
                const SizedBox(width: 16),
                const Icon(Icons.arrow_forward, color: Colors.grey),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildInfoCard(
                    'إلى (الوجهة)',
                    destName,
                    destRole,
                    Colors.blue,
                  ),
                ),
              ],
            ),
            if (notes != null && notes.toString().isNotEmpty) ...[
              const SizedBox(height: 24),
              const Text(
                'ملاحظات',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.notes, size: 20, color: Colors.grey),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        notes,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 32),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isSaving ? null : _saveImage,
                    icon: _isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.download_rounded),
                    label: const Text('حفظ الإيصال'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      side: const BorderSide(color: AppColors.jabaliBlue),
                      foregroundColor: AppColors.jabaliBlue,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.jabaliBlue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text(
                      'إغلاق',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Colors.grey),
          const SizedBox(width: 12),
          Text(label, style: const TextStyle(color: Colors.grey)),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard(String label, String name, String role, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            name,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            role,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }
}
