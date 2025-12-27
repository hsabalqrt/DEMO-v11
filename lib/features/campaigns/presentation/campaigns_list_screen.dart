import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';

import '../../../core/widgets/coming_soon_widget.dart';

import '../../../core/services/sync_service.dart';

class CampaignsListScreen extends ConsumerWidget {
  const CampaignsListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('الحملات'),
        actions: [
          IconButton(
            icon: const Icon(Icons.sync),
            onPressed: () async {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('جاري مزامنة البيانات...'),
                  duration: Duration(seconds: 1),
                ),
              );
              await ref.read(syncServiceProvider).syncAll();
            },
          ),
        ],
      ),
      body: const ComingSoonWidget(
        title: 'الحملات',
        subtitle:
            'نعمل حالياً على تطوير نظام إدارة الحملات ليكون أكثر كفاءة وسهولة.',
        icon: Icons.campaign_rounded,
      ),
      // floatingActionButton: FloatingActionButton.extended(
      //   onPressed: () {
      //     // Navigate to create campaign (or show dialog)
      //     // For now, just a placeholder or simple dialog
      //     _showAddCampaignDialog(context, ref);
      //   },
      //   label: const Text('حملة جديدة'),
      //   icon: const Icon(Icons.add),
      //   backgroundColor: AppColors.primary,
      // ),
    );
  }

  /*
  void _showAddCampaignDialog(BuildContext context, WidgetRef ref) {
    final titleController = TextEditingController();
    final descriptionController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إضافة حملة جديدة'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              decoration: const InputDecoration(labelText: 'عنوان الحملة'),
            ),
            TextField(
              controller: descriptionController,
              decoration: const InputDecoration(labelText: 'الوصف'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () async {
              // Simple add for now
              /*
              final campaign = CampaignsCompanion(
                title: drift.Value(titleController.text),
                description: drift.Value(descriptionController.text),
                startDate: drift.Value(DateTime.now()),
                endDate: drift.Value(DateTime.now().add(const Duration(days: 30))),
              );
              await ref.read(campaignsControllerProvider).addCampaign(campaign);
              */
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('سيتم إضافة شاشة إنشاء الحملة قريباً'),
                ),
              );
            },
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
  }
  */
}
