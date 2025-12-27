import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:image_picker/image_picker.dart';
import 'package:drift/drift.dart' as drift;
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/providers/clients_provider.dart';
import '../../../core/widgets/image_viewer_screen.dart';
import '../../../core/widgets/phone_selector_dialog.dart';
import '../../../core/extensions/client_extensions.dart';
import '../../customers/presentation/customer_form_screen.dart';

import 'client_employees_screen.dart';
import '../../../core/services/permission_service.dart';
import '../../inventory/presentation/client_distribution_dialog.dart';
import '../../tasks/data/task_repository.dart';
import '../../tasks/domain/task_model.dart' as tm;
import '../../tasks/presentation/tasks_list.dart'; // For tasksFutureProvider
import '../../tasks/presentation/task_details_screen.dart';

class ClientDetailsScreen extends ConsumerWidget {
  final int clientId;

  const ClientDetailsScreen({super.key, required this.clientId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clientsAsync = ref.watch(clientsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: clientsAsync.when(
        data: (clients) {
          final client = clients.where((c) => c.id == clientId).firstOrNull;

          if (client == null) {
            return const Center(child: Text('العميل غير موجود'));
          }

          debugPrint(
            'DEBUG: ClientDetailsScreen build - Client: ${client.name}, ProfileImage: ${client.effectiveProfileImage}',
          );

          return CustomScrollView(
            slivers: [
              _buildSliverAppBar(context, ref, client),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 100),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    _buildAnimatedItem(
                      0,
                      _buildContactSection(context, client),
                    ),
                    _buildAnimatedItem(
                      1,
                      _buildTasksSection(context, ref, client),
                    ),
                    _buildAnimatedItem(
                      2,
                      _buildEmployeesSection(context, client),
                    ),
                    if (client.gpsLocation != null &&
                        ref.read(permissionServiceProvider).canViewMap())
                      _buildAnimatedItem(
                        3,
                        _buildLocationSection(context, client),
                      ),
                    _buildAnimatedItem(
                      4,
                      _buildShopInfoSection(context, client),
                    ),
                    _buildAnimatedItem(
                      5,
                      _buildCooperationAndSalesSection(context, client),
                    ),
                    _buildAnimatedItem(
                      6,
                      _buildFeedbackAndSuggestionsSection(context, client),
                    ),
                    _buildAnimatedItem(
                      7,
                      _buildSpecificDataSection(context, client),
                    ),
                    _buildAnimatedItem(
                      8,
                      _buildVisitInfoSection(context, client),
                    ),
                    if (client.imagesInside != null &&
                        client.imagesInside!.isNotEmpty)
                      _buildAnimatedItem(
                        9,
                        _buildInsideImagesSection(context, client),
                      ),
                    if (client.imagesOutside != null &&
                        client.imagesOutside!.isNotEmpty)
                      _buildAnimatedItem(
                        10,
                        _buildOutsideImagesSection(context, client),
                      ),
                  ]),
                ),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(child: Text('خطأ: $error')),
      ),
      floatingActionButton: _buildFab(context, ref),
    );
  }

  Widget _buildAnimatedItem(int index, Widget child) {
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 500),
      tween: Tween(begin: 0.0, end: 1.0),
      curve: Interval(
        (index * 0.1).clamp(0.0, 1.0),
        1.0,
        curve: Curves.easeOutQuart,
      ),
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, 30 * (1 - value)),
          child: Opacity(opacity: value, child: child),
        );
      },
      child: Padding(padding: const EdgeInsets.only(bottom: 16), child: child),
    );
  }

  Widget _buildSliverAppBar(
    BuildContext context,
    WidgetRef ref,
    Client client,
  ) {
    final permissionService = ref.watch(permissionServiceProvider);
    final canEdit = permissionService.canEditClient(client.createdAt);
    final canDelete = permissionService.canDeleteClient();

    return SliverAppBar(
      expandedHeight: 320.0,
      floating: false,
      pinned: true,
      backgroundColor: AppColors.jabaliBlue,
      stretch: true,
      actions: [
        if (permissionService.isMarketer)
          Container(
            margin: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: IconButton(
              icon: const Icon(Icons.card_giftcard, color: Colors.white),
              tooltip: 'صرف هدية',
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => ClientDistributionDialog(
                    clientId: client.id,
                    clientName: client.name,
                  ),
                );
              },
            ),
          ),
        if (canEdit)
          Container(
            margin: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: IconButton(
              icon: const Icon(Icons.edit, color: Colors.white),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => CustomerFormScreen(
                      clientType: client.isAgent ? 'agent' : 'client',
                      clientId: client.id,
                      clientToEdit: client.toCompanion(true),
                    ),
                  ),
                );
              },
            ),
          )
        else if (permissionService.isMarketer)
          Container(
            margin: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: IconButton(
              icon: const Icon(Icons.lock_clock, color: Colors.grey),
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('لا يمكن تعديل العميل بعد مرور 24 ساعة'),
                  ),
                );
              },
            ),
          ),
        if (canDelete)
          Container(
            margin: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: IconButton(
              icon: const Icon(Icons.delete, color: Colors.white),
              onPressed: () => _showDeleteDialog(context, ref),
            ),
          ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        stretchModes: const [
          StretchMode.zoomBackground,
          StretchMode.blurBackground,
        ],
        background: Stack(
          fit: StackFit.expand,
          children: [
            // Background Image or Gradient
            client.effectiveProfileImage != null
                ? Image(
                    image: _getImageProvider(client.effectiveProfileImage!),
                    fit: BoxFit.cover,
                  )
                : Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                        colors: [AppColors.jabaliBlue, Color(0xFF1A237E)],
                      ),
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          right: -50,
                          top: -50,
                          child: Icon(
                            Icons.circle,
                            size: 300,
                            color: Colors.white.withValues(alpha: 0.05),
                          ),
                        ),
                        Positioned(
                          left: -30,
                          bottom: -30,
                          child: Icon(
                            Icons.circle,
                            size: 200,
                            color: Colors.white.withValues(alpha: 0.05),
                          ),
                        ),
                      ],
                    ),
                  ),

            // Gradient Overlay for readability
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.7),
                  ],
                ),
              ),
            ),

            // Content
            Positioned(
              bottom: 20,
              left: 20,
              right: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Profile Image with Glassmorphism
                  Row(
                    children: [
                      Hero(
                        tag: 'client_card_${client.id}',
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.5),
                              width: 1,
                            ),
                          ),
                          child: CircleAvatar(
                            radius: 40,
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.9,
                            ),
                            backgroundImage:
                                client.effectiveProfileImage != null
                                ? _getImageProvider(
                                    client.effectiveProfileImage!,
                                  )
                                : null,
                            onBackgroundImageError:
                                client.effectiveProfileImage != null
                                ? (exception, stackTrace) {
                                    debugPrint(
                                      'DEBUG: Image load error: $exception',
                                    );
                                  }
                                : null,
                            child: client.effectiveProfileImage == null
                                ? const Icon(
                                    Icons.store,
                                    size: 40,
                                    color: AppColors.jabaliBlue,
                                  )
                                : null,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              client.name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                shadows: [
                                  Shadow(
                                    offset: Offset(0, 2),
                                    blurRadius: 4,
                                    color: Colors.black45,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              children: [
                                _buildGlassBadge(
                                  client.category ?? 'غير محدد',
                                  Colors.white,
                                ),
                                if (client.isAgent)
                                  _buildGlassBadge(
                                    'وكيل',
                                    AppColors.jabaliGold,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Camera Icon
            Positioned(
              bottom: 20,
              left: 20,
              child: GestureDetector(
                onTap: () => _changeProfileImage(context, ref, client),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(30),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.3),
                        ),
                      ),
                      child: const Icon(
                        Icons.camera_alt,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGlassBadge(String text, Color color) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.2),
            border: Border.all(color: color.withValues(alpha: 0.5), width: 1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required BuildContext context,
    required String title,
    required IconData icon,
    required List<Widget> children,
    Widget? trailing,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.jabaliBlue.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: AppColors.jabaliBlue, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2D3436),
                    ),
                  ),
                ),
                if (trailing != null) trailing,
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1, color: Color(0xFFF1F2F6)),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(children: children),
          ),
        ],
      ),
    );
  }

  Widget _buildContactSection(BuildContext context, Client client) {
    return _buildSectionCard(
      context: context,
      title: 'معلومات الاتصال',
      icon: Icons.contact_phone_outlined,
      children: [
        if (client.shopPhoneList.isNotEmpty) ...[
          const Text(
            'أرقام المحل:',
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey),
          ),
          ...client.shopPhoneList.map((phone) => _buildPhoneItem(phone)),
          const SizedBox(height: 12),
        ],
        if (client.phoneNumbers.isNotEmpty) ...[
          const Text(
            'أرقام المالك:',
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey),
          ),
          ...client.phoneNumbers.map((phone) => _buildPhoneItem(phone)),
          const SizedBox(height: 16),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.location_on_outlined,
              size: 20,
              color: Colors.grey,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                [client.province, client.district, client.address]
                        .where((e) => e != null && e.isNotEmpty)
                        .join(' - ')
                        .isEmpty
                    ? 'لا يوجد عنوان'
                    : [
                        client.province,
                        client.district,
                        client.address,
                      ].where((e) => e != null && e.isNotEmpty).join(' - '),
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.4,
                  color: Color(0xFF636E72),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPhoneItem(String phone) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE9ECEF)),
      ),
      child: Row(
        children: [
          const Icon(Icons.phone_iphone, size: 20, color: AppColors.jabaliBlue),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              phone,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Color(0xFF2D3436),
                letterSpacing: 0.5,
              ),
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTasksSection(
    BuildContext context,
    WidgetRef ref,
    Client client,
  ) {
    final tasksAsync = ref.watch(tasksFutureProvider);

    return _buildSectionCard(
      context: context,
      title: 'المهام المرتبطة',
      icon: Icons.task_alt,
      children: [
        tasksAsync.when(
          data: (tasks) {
            final List<tm.Task> taskList = tasks;
            final clientTasks = taskList
                .where((t) => t.clientId == client.id)
                .toList();

            if (clientTasks.isEmpty) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 8.0),
                child: Text('لا توجد مهام مرتبطة بهذا العميل'),
              );
            }

            return Column(
              children: clientTasks
                  .map((task) => _buildClientTaskItem(context, task))
                  .toList(),
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, s) => Text('خطأ في تحميل المهام: $e'),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('الميزة قيد التطوير')),
              );
            },
            icon: const Icon(Icons.add),
            label: const Text('إضافة مهمة جديدة'),
          ),
        ),
      ],
    );
  }

  Widget _buildClientTaskItem(BuildContext context, tm.Task task) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: ListTile(
        title: Text(
          task.title,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(task.status),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) =>
                  TaskDetailsScreen(taskId: task.id.toString()),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmployeesSection(BuildContext context, Client client) {
    return _buildSectionCard(
      context: context,
      title: 'الموظفين',
      icon: Icons.people_outline,
      children: [
        InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => ClientEmployeesScreen(
                  clientId: client.id,
                  clientName: client.name,
                ),
              ),
            );
          },
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.jabaliBlue.withOpacity(0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.jabaliBlue.withOpacity(0.1)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.jabaliBlue.withOpacity(0.1),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.people,
                    color: AppColors.jabaliBlue,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 16),
                const Expanded(
                  child: Text(
                    'عرض وإدارة الموظفين',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2D3436),
                    ),
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_ios,
                  size: 16,
                  color: Colors.grey,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLocationSection(BuildContext context, Client client) {
    return _buildSectionCard(
      context: context,
      title: 'الموقع الجغرافي',
      icon: Icons.map_outlined,
      children: [
        GestureDetector(
          onTap: () => _openInMaps(context, client.gpsLocation!),
          child: Container(
            height: 160,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: Colors.grey.shade100,
              image: const DecorationImage(
                image: AssetImage(
                  'assets/images/map_placeholder.png',
                ), // You might want to add a placeholder asset
                fit: BoxFit.cover,
                opacity: 0.4,
              ),
            ),
            child: Stack(
              children: [
                // If you don't have a map placeholder, use a gradient
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.blue.shade50.withValues(alpha: 0.5),
                        Colors.blue.shade100.withValues(alpha: 0.5),
                      ],
                    ),
                  ),
                ),
                Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.jabaliBlue.withValues(
                                alpha: 0.2,
                              ),
                              blurRadius: 15,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.location_on,
                          size: 32,
                          color: AppColors.jabaliBlue,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'فتح في الخريطة',
                          style: TextStyle(
                            color: AppColors.jabaliBlue,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildVisitInfoSection(BuildContext context, Client client) {
    return _buildSectionCard(
      context: context,
      title: 'معلومات الزيارة',
      icon: Icons.calendar_today_outlined,
      children: [
        _buildInfoRow(
          'آخر زيارة',
          client.lastVisit != null
              ? '${client.lastVisit!.year}-${client.lastVisit!.month.toString().padLeft(2, '0')}-${client.lastVisit!.day.toString().padLeft(2, '0')}'
              : 'غير محدد',
          Icons.history,
          iconColor: Colors.blue,
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Divider(height: 1),
        ),
        _buildInfoRow(
          'مستوى الولاء',
          client.loyaltyLevel ?? 'غير محدد',
          Icons.star_outline,
          valueColor: AppColors.jabaliGold,
          iconColor: AppColors.jabaliGold,
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Divider(height: 1),
        ),
        _buildInfoRow(
          'الأهمية',
          client.importance ?? 'C',
          Icons.priority_high,
          valueColor: _getImportanceColor(client.importance),
          iconColor: _getImportanceColor(client.importance),
        ),
      ],
    );
  }

  Color _getImportanceColor(String? importance) {
    switch (importance) {
      case 'A':
        return AppColors.success;
      case 'B':
        return AppColors.warning;
      default:
        return AppColors.danger;
    }
  }

  Widget _buildInfoRow(
    String label,
    String value,
    IconData icon, {
    Color? valueColor,
    Color? iconColor,
  }) {
    final effectiveIconColor = iconColor ?? AppColors.jabaliBlue;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE9ECEF)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: effectiveIconColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 20, color: effectiveIconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: valueColor ?? const Color(0xFF2D3436),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpandableTextRow(
    IconData icon,
    String label,
    String text, {
    Color? iconColor,
  }) {
    final effectiveIconColor = iconColor ?? AppColors.jabaliBlue;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE9ECEF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: effectiveIconColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 20, color: effectiveIconColor),
              ),
              const SizedBox(width: 12),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2D3436),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            text,
            style: const TextStyle(
              fontSize: 14,
              color: Color(0xFF636E72),
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShopInfoSection(BuildContext context, Client client) {
    return _buildSectionCard(
      context: context,
      title: 'بيانات المحل والمالك',
      icon: Icons.store,
      children: [
        _buildInfoRow(
          'اسم المحل',
          client.shopName ?? '-',
          Icons.store,
          iconColor: Colors.blue,
        ),
        if (client.shopPhones != null && client.shopPhones!.isNotEmpty)
          _buildInfoRow(
            'هواتف المحل',
            client.shopPhones!.join(', '),
            Icons.phone,
            iconColor: Colors.green,
          ),
        _buildInfoRow(
          'اسم المالك',
          (client.ownerName != null && client.ownerName!.isNotEmpty)
              ? client.ownerName!
              : client.name,
          Icons.person,
          iconColor: Colors.indigo,
        ),
        if (client.ownerPhones != null && client.ownerPhones!.isNotEmpty)
          _buildInfoRow(
            'هواتف المالك',
            client.ownerPhones!.join(', '),
            Icons.phone_android,
            iconColor: Colors.green,
          ),
        _buildInfoRow(
          'حجم المحل',
          client.shopSize ?? '-',
          Icons.straighten,
          iconColor: Colors.teal,
        ),
        if (client.technicianCount != null)
          _buildInfoRow(
            'عدد الفنيين',
            client.technicianCount.toString(),
            Icons.engineering,
            iconColor: Colors.orange,
          ),
      ],
    );
  }

  Widget _buildCooperationAndSalesSection(BuildContext context, Client client) {
    return _buildSectionCard(
      context: context,
      title: 'التعامل والمبيعات',
      icon: Icons.handshake,
      children: [
        _buildInfoRow(
          'مستوى التعامل',
          client.cooperationLevel ?? '-',
          Icons.handshake,
          iconColor: Colors.blue,
        ),
        if (client.hasBias == true)
          _buildInfoRow(
            'التعصب لشركة',
            client.biasCompanyName ?? '-',
            Icons.business,
            iconColor: Colors.red,
          ),
        _buildInfoRow(
          'المورد الرئيسي',
          client.mainSupplierName ?? '-',
          Icons.local_shipping,
          iconColor: Colors.indigo,
        ),
        if (client.supplierSatisfactionRating != null)
          _buildInfoRow(
            'تقييم المورد',
            '${client.supplierSatisfactionRating}/5',
            Icons.star,
            iconColor: Colors.amber,
          ),
        _buildInfoRow(
          'توفر بضاعة المنافسين',
          client.competitorGoodsAvailability ?? '-',
          Icons.inventory,
          iconColor: Colors.orange,
        ),
        _buildInfoRow(
          'توفر بضاعة الجبلي',
          client.aljabaliGoodsAvailability ?? '-',
          Icons.check_circle,
          iconColor: Colors.teal,
        ),
        _buildInfoRow(
          'الأكثر مبيعاً (الجبلي)',
          client.bestSellingItemAljabali ?? '-',
          Icons.trending_up,
          iconColor: Colors.green,
        ),
        _buildInfoRow(
          'الأكثر مبيعاً (منافسين)',
          client.bestSellingItemCompetitors ?? '-',
          Icons.trending_up,
          iconColor: Colors.deepOrange,
        ),
        if (client.quantitySold != null)
          _buildInfoRow(
            'الكمية المباعة',
            client.quantitySold.toString(),
            Icons.shopping_cart,
            iconColor: Colors.blueGrey,
          ),
      ],
    );
  }

  Widget _buildFeedbackAndSuggestionsSection(
    BuildContext context,
    Client client,
  ) {
    return _buildSectionCard(
      context: context,
      title: 'الملاحظات والمقترحات',
      icon: Icons.feedback,
      children: [
        if (client.positiveFeedback != null &&
            client.positiveFeedback!.isNotEmpty)
          _buildExpandableTextRow(
            Icons.thumb_up,
            'ملاحظات إيجابية',
            client.positiveFeedback!,
            iconColor: Colors.green,
          ),
        if (client.negativeFeedback != null &&
            client.negativeFeedback!.isNotEmpty)
          _buildExpandableTextRow(
            Icons.thumb_down,
            'ملاحظات سلبية',
            client.negativeFeedback!,
            iconColor: Colors.red,
          ),
        if (client.consumerComplaints != null &&
            client.consumerComplaints!.isNotEmpty)
          _buildExpandableTextRow(
            Icons.warning,
            'شكاوى المستهلكين',
            client.consumerComplaints!,
            iconColor: Colors.orange,
          ),
        if (client.suggestionsNewParts != null &&
            client.suggestionsNewParts!.isNotEmpty)
          _buildExpandableTextRow(
            Icons.add_circle,
            'مقترحات أصناف جديدة',
            client.suggestionsNewParts!,
            iconColor: Colors.blue,
          ),
        if (client.suggestionsImprovement != null &&
            client.suggestionsImprovement!.isNotEmpty)
          _buildExpandableTextRow(
            Icons.build,
            'مقترحات للتحسين',
            client.suggestionsImprovement!,
            iconColor: Colors.purple,
          ),
      ],
    );
  }

  Widget _buildSpecificDataSection(BuildContext context, Client client) {
    if (client.category == 'ورشة / ميكانيكي' ||
        client.category == 'محل قطع غيار') {
      return _buildSectionCard(
        context: context,
        title: 'بيانات الورشة',
        icon: Icons.build_circle,
        children: [
          _buildInfoRow(
            'نوع الورشة',
            client.workshopType ?? '-',
            Icons.category,
            iconColor: Colors.blue,
          ),
          if (client.installedSparePartsTypes != null &&
              client.installedSparePartsTypes!.isNotEmpty)
            _buildInfoRow(
              'أنواع قطع الغيار المركبة',
              client.installedSparePartsTypes!.join(', '),
              Icons.settings,
              iconColor: Colors.teal,
            ),
          _buildInfoRow(
            'القطع الأكثر طلباً',
            client.mostRequestedParts ?? '-',
            Icons.star,
            iconColor: Colors.orange,
          ),
          if (client.technicalNotes != null &&
              client.technicalNotes!.isNotEmpty)
            _buildExpandableTextRow(
              Icons.note,
              'ملاحظات فنية',
              client.technicalNotes!,
              iconColor: Colors.indigo,
            ),
        ],
      );
    } else if (client.category == 'بنشر / تاجر زيوت' ||
        client.category == 'زيوت' ||
        client.category == 'أخرى') {
      return _buildSectionCard(
        context: context,
        title: 'بيانات الزيوت',
        icon: Icons.opacity,
        children: [
          _buildInfoRow(
            'يوجد زيوت فلانج',
            client.hasFlangeOils == true ? 'نعم' : 'لا',
            Icons.check_box,
            iconColor: Colors.blue,
          ),
          _buildInfoRow(
            'الزيت الأكثر استخداماً',
            client.mostUsedOilType ?? '-',
            Icons.oil_barrel,
            iconColor: Colors.teal,
          ),
          _buildInfoRow(
            'سبب الاستخدام',
            client.oilUsageReason ?? '-',
            Icons.question_answer,
            iconColor: Colors.purple,
          ),
          if (client.oilSalesIncreaseRequirements != null)
            _buildExpandableTextRow(
              Icons.trending_up,
              'متطلبات زيادة المبيعات',
              client.oilSalesIncreaseRequirements!,
              iconColor: Colors.orange,
            ),
          if (client.opinionAljabaliOils != null)
            _buildExpandableTextRow(
              Icons.comment,
              'رأي في زيوت الجبلي',
              client.opinionAljabaliOils!,
              iconColor: Colors.indigo,
            ),
        ],
      );
    }
    return const SizedBox.shrink();
  }

  Widget _buildFab(BuildContext context, WidgetRef ref) {
    return FloatingActionButton.extended(
      onPressed: () {
        final clientsAsync = ref.read(clientsProvider);
        clientsAsync.whenData((clients) {
          final client = clients.where((c) => c.id == clientId).firstOrNull;
          if (client != null) {
            final shopPhones = client.shopPhoneList;
            final ownerPhones =
                client.phoneNumbers; // Main phone is Owner Phone

            if (shopPhones.isNotEmpty && ownerPhones.isNotEmpty) {
              // Show choice dialog
              showDialog(
                context: context,
                builder: (context) => Dialog(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'اختر جهة الاتصال',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: AppColors.jabaliBlue,
                          ),
                        ),
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            Expanded(
                              child: _buildContactOption(
                                context,
                                icon: Icons.store,
                                label: 'أرقام المحل',
                                phones: shopPhones,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: _buildContactOption(
                                context,
                                icon: Icons.person,
                                label: 'أرقام المالك',
                                phones: ownerPhones,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            } else if (shopPhones.isNotEmpty) {
              PhoneSelectorDialog.show(context, shopPhones);
            } else if (ownerPhones.isNotEmpty) {
              PhoneSelectorDialog.show(context, ownerPhones);
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('لا توجد أرقام هاتف متاحة')),
              );
            }
          }
        });
      },
      backgroundColor: AppColors.jabaliBlue,
      icon: const Icon(Icons.call),
      label: const Text(
        'اتصال',
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
      ),
    );
  }

  Widget _buildContactOption(
    BuildContext context, {
    required IconData icon,
    required String label,
    required List<String> phones,
  }) {
    return InkWell(
      onTap: () {
        Navigator.pop(context);
        PhoneSelectorDialog.show(context, phones);
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        decoration: BoxDecoration(
          color: AppColors.jabaliBlue.withOpacity(0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppColors.jabaliBlue.withOpacity(0.1),
            width: 1,
          ),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.jabaliBlue.withOpacity(0.1),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(icon, size: 32, color: AppColors.jabaliBlue),
            ),
            const SizedBox(height: 16),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2D3436),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _changeProfileImage(
    BuildContext context,
    WidgetRef ref,
    Client client,
  ) async {
    final ImagePicker picker = ImagePicker();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.photo_camera),
                title: const Text('التقاط صورة'),
                onTap: () async {
                  Navigator.pop(context);
                  final XFile? photo = await picker.pickImage(
                    source: ImageSource.camera,
                  );
                  if (photo != null) {
                    await ref
                        .read(clientControllerProvider.notifier)
                        .updateClient(
                          client
                              .copyWith(profileImage: drift.Value(photo.path))
                              .toCompanion(true),
                        );
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library),
                title: const Text('اختيار من المعرض'),
                onTap: () async {
                  Navigator.pop(context);
                  final XFile? photo = await picker.pickImage(
                    source: ImageSource.gallery,
                  );
                  if (photo != null) {
                    await ref
                        .read(clientControllerProvider.notifier)
                        .updateClient(
                          client
                              .copyWith(profileImage: drift.Value(photo.path))
                              .toCompanion(true),
                        );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openInMaps(BuildContext context, String gpsLocation) async {
    final coords = gpsLocation.split(',');
    if (coords.length == 2) {
      final lat = coords[0];
      final lng = coords[1];

      // Use geo: scheme for showing location with a marker
      final geoUrl = Uri.parse('geo:$lat,$lng?q=$lat,$lng');

      // Fallback web URL
      final webUrl = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=$lat,$lng',
      );

      try {
        if (await canLaunchUrl(geoUrl)) {
          await launchUrl(geoUrl);
        } else if (await canLaunchUrl(webUrl)) {
          await launchUrl(webUrl, mode: LaunchMode.externalApplication);
        } else {
          throw 'Could not launch maps';
        }
      } catch (e) {
        debugPrint('Error launching maps: $e');
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('تعذر فتح الخرائط')));
        }
      }
    }
  }

  ImageProvider _getImageProvider(String path) {
    debugPrint('DEBUG: _getImageProvider called with path: $path');
    if (path.startsWith('http')) {
      debugPrint('DEBUG: Returning NetworkImage: $path');
      return NetworkImage(path);
    } else if (File(path).existsSync()) {
      debugPrint('DEBUG: Returning FileImage: $path');
      return FileImage(File(path));
    } else {
      // Assume it's a relative path from server storage
      // 1. Replace backslashes with forward slashes (Windows fix)
      String cleanPath = path.replaceAll('\\', '/');

      // 2. Remove leading slash if present
      if (cleanPath.startsWith('/')) {
        cleanPath = cleanPath.substring(1);
      }

      // 3. Construct URL
      final url = '${ApiConstants.storageUrl}/$cleanPath';
      final encodedUrl = Uri.encodeFull(url);

      debugPrint('DEBUG: Constructed URL: $url');
      debugPrint('DEBUG: Encoded URL: $encodedUrl');

      // 4. Encode URL to handle Arabic characters and spaces
      return NetworkImage(encodedUrl);
    }
  }

  void _showDeleteDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف العميل'),
        content: const Text('هل أنت متأكد من حذف هذا العميل؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () async {
              await ref
                  .read(clientControllerProvider.notifier)
                  .deleteClient(clientId);
              if (context.mounted) {
                Navigator.pop(context);
                Navigator.pop(context);
              }
            },
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
  }

  Widget _buildInsideImagesSection(BuildContext context, Client client) {
    return _buildSectionCard(
      context: context,
      title: 'صور داخل المحل',
      icon: Icons.storefront_outlined,
      children: [
        SizedBox(
          height: 140,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: client.imagesInside?.length ?? 0,
            itemBuilder: (context, index) {
              return GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ImageViewerScreen(
                        imagePaths: client.imagesInside ?? [],
                        initialIndex: index,
                      ),
                    ),
                  );
                },
                child: Hero(
                  tag: 'client_inside_image_${client.id}_$index',
                  child: Container(
                    margin: const EdgeInsets.only(left: 12),
                    width: 140,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image(
                        image: _getImageProvider(client.imagesInside![index]),
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            color: Colors.grey.shade200,
                            child: const Icon(
                              Icons.broken_image,
                              size: 40,
                              color: Colors.grey,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildOutsideImagesSection(BuildContext context, Client client) {
    return _buildSectionCard(
      context: context,
      title: 'صور خارج المحل',
      icon: Icons.camera_outdoor_outlined,
      children: [
        SizedBox(
          height: 140,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: client.imagesOutside?.length ?? 0,
            itemBuilder: (context, index) {
              return GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ImageViewerScreen(
                        imagePaths: client.imagesOutside ?? [],
                        initialIndex: index,
                      ),
                    ),
                  );
                },
                child: Hero(
                  tag: 'client_outside_image_${client.id}_$index',
                  child: Container(
                    margin: const EdgeInsets.only(left: 12),
                    width: 140,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image(
                        image: _getImageProvider(client.imagesOutside![index]),
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            color: Colors.grey.shade200,
                            child: const Icon(
                              Icons.broken_image,
                              size: 40,
                              color: Colors.grey,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
