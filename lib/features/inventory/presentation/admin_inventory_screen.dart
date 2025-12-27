import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/layout/custom_drawer.dart';
import '../../../core/providers/database_provider.dart';
import '../../../core/database/app_database.dart';
import 'package:drift/drift.dart' as drift;
import '../../../core/widgets/app_header.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/grid_background.dart';
import '../../../core/widgets/speed_dial_fab.dart';
import '../../../core/services/sync_service.dart';
import 'admin_assignment_dialog.dart';
import 'create_item_dialog.dart';
import 'tabs/admin_history_tab.dart';
import 'widgets/item_selection_dialog.dart';
import 'widgets/admin_stock_movement_dialog.dart';
import 'widgets/assignment_details_dialog.dart';

class AdminInventoryScreen extends ConsumerStatefulWidget {
  const AdminInventoryScreen({super.key});

  @override
  ConsumerState<AdminInventoryScreen> createState() =>
      _AdminInventoryScreenState();
}

class _AdminInventoryScreenState extends ConsumerState<AdminInventoryScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isSyncing = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    // Trigger initial sync
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncData();
    });
  }

  Future<void> _syncData() async {
    setState(() => _isSyncing = true);
    try {
      await ref
          .read(syncServiceProvider)
          .pullCategories(); // Sync categories too
      await ref.read(syncServiceProvider).pullItems();
      await ref.read(syncServiceProvider).pullAssignments();
      await ref.read(syncServiceProvider).pullDistributions();
      await ref.read(syncServiceProvider).pullUsers();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تحديث البيانات بنجاح')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('حدث خطأ أثناء التحديث: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lightGridBackground,
      drawer: const CustomDrawer(),
      body: GridBackground(
        child: Column(
          children: [
            // Header matching ManagerDashboardScreen
            Builder(
              builder: (context) => AppHeader(
                title: 'إدارة المخزون',
                showBackButton: false,
                gradient: const LinearGradient(
                  colors: [AppColors.jabaliBlue, Color(0xFF0D47A1)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                onMenuPressed: () => Scaffold.of(context).openDrawer(),
                actions: [
                  IconButton(
                    icon: _isSyncing
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Icon(Icons.sync, color: Colors.white),
                    onPressed: _isSyncing ? null : _syncData,
                  ),
                ],
              ),
            ),

            // Custom Tab Bar
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(25),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: TabBar(
                controller: _tabController,
                isScrollable: true,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.grey,
                indicator: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.jabaliBlue, Color(0xFF3949AB)],
                  ),
                  borderRadius: BorderRadius.circular(25),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.jabaliBlue.withValues(alpha: 0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.transparent,
                padding: const EdgeInsets.all(4),
                tabs: const [
                  Tab(
                    text: 'الرئيسية',
                    icon: Icon(Icons.dashboard_rounded, size: 20),
                  ),
                  Tab(
                    text: 'الأصناف',
                    icon: Icon(Icons.category_rounded, size: 20),
                  ),
                  Tab(
                    text: 'العهد',
                    icon: Icon(Icons.assignment_rounded, size: 20),
                  ),
                  Tab(
                    text: 'السجل',
                    icon: Icon(Icons.history_rounded, size: 20),
                  ),
                ],
              ),
            ),

            // Tab View
            Expanded(
              child: RefreshIndicator(
                onRefresh: _syncData,
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildDashboardTab(),
                    _buildItemsTab(),
                    _buildAssignmentsTab(),
                    const AdminHistoryTab(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: _buildFab(context),
    );
  }

  Widget _buildFab(BuildContext context) {
    return SpeedDialFAB(
      label: 'إجراء جديد',
      openBackgroundColor: AppColors.jabaliGold,
      closedBackgroundColor: AppColors.jabaliGold,
      closedGradient: const LinearGradient(
        colors: [AppColors.jabaliGold, Colors.orange],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      // Keep the same gradient when open to avoid annoying flash
      openGradient: const LinearGradient(
        colors: [AppColors.jabaliGold, Colors.orange],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      children: [
        SpeedDialChild(
          label: 'إضافة للمخزون (شراء/توريد)',
          icon: Icons.add_circle_outline,
          backgroundColor: Colors.green,
          onTap: () async {
            final item = await showDialog<Item>(
              context: context,
              builder: (context) => const ItemSelectionDialog(),
            );
            if (item != null && mounted) {
              await showDialog(
                context: context,
                builder: (context) =>
                    AdminStockMovementDialog(item: item, type: 'in'),
              );
              _syncData(); // Refresh
            }
          },
        ),
        SpeedDialChild(
          label: 'صرف من المخزون (تالف/استخدام)',
          icon: Icons.remove_circle_outline,
          backgroundColor: Colors.red,
          onTap: () async {
            final item = await showDialog<Item>(
              context: context,
              builder: (context) => const ItemSelectionDialog(),
            );
            if (item != null && mounted) {
              await showDialog(
                context: context,
                builder: (context) =>
                    AdminStockMovementDialog(item: item, type: 'out'),
              );
              _syncData(); // Refresh
            }
          },
        ),
        SpeedDialChild(
          label: 'إسناد عهدة',
          icon: Icons.assignment_add,
          backgroundColor: AppColors.jabaliBlue,
          onTap: () {
            _showAssignStockDialog(context);
          },
        ),
        SpeedDialChild(
          label: 'إنشاء صنف جديد',
          icon: Icons.add_box_rounded,
          backgroundColor: AppColors.jabaliGold,
          onTap: () {
            _showCreateItemDialog(context);
          },
        ),
      ],
    );
  }

  void _showAssignStockDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => const AdminAssignmentDialog(),
    );
  }

  void _showCreateItemDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => const CreateItemDialog(),
    );
  }

  Widget _buildDashboardTab() {
    final database = ref.watch(appDatabaseProvider);

    return StreamBuilder(
      stream: database.select(database.items).watch(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final items = snapshot.data as List<Item>;
        final totalItems = items.length;
        final totalStock = items.fold<int>(
          0,
          (sum, item) => sum + item.totalStock,
        );

        return SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _buildPremiumStatCard(
                      'إجمالي الأصناف',
                      totalItems.toString(),
                      Icons.category_rounded,
                      const [Color(0xFF4FACFE), Color(0xFF00F2FE)],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _buildPremiumStatCard(
                      'إجمالي المخزون',
                      totalStock.toString(),
                      Icons.inventory_2_rounded,
                      const [Color(0xFF43E97B), Color(0xFF38F9D7)],
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPremiumStatCard(
    String title,
    String value,
    IconData icon,
    List<Color> gradientColors,
  ) {
    return Container(
      height: 160,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: gradientColors[0].withValues(alpha: 0.2),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -20,
            bottom: -20,
            child: Icon(
              icon,
              size: 100,
              color: gradientColors[0].withValues(alpha: 0.05),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: gradientColors),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: gradientColors[0].withValues(alpha: 0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(icon, color: Colors.white, size: 24),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2D3436),
                      ),
                    ),
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey[500],
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItemsTab() {
    final database = ref.watch(appDatabaseProvider);

    return StreamBuilder(
      stream: database.select(database.items).watch(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (!snapshot.hasData || (snapshot.data as List).isEmpty) {
          return _buildEmptyState('لا توجد أصناف', Icons.category_outlined);
        }

        final items = snapshot.data as List<Item>;

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            return _buildItemCard(item);
          },
        );
      },
    );
  }

  Widget _buildItemCard(Item item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.jabaliBlue.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            item.name.substring(0, 1),
            style: const TextStyle(
              color: AppColors.jabaliBlue,
              fontWeight: FontWeight.bold,
              fontSize: 20,
            ),
          ),
        ),
        title: Text(
          item.name,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(
              'الكود: ${item.code ?? "-"}',
              style: TextStyle(color: Colors.grey[500], fontSize: 12),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.inventory_2_outlined,
                  size: 14,
                  color: Colors.grey[600],
                ),
                const SizedBox(width: 4),
                Text(
                  '${item.totalStock} ${item.unit}',
                  style: TextStyle(
                    color: Colors.grey[800],
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ],
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: item.itemType == 'gift'
                ? AppColors.jabaliGold.withValues(alpha: 0.1)
                : AppColors.jabaliBlue.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            item.itemType == 'gift' ? 'هدية' : 'بيع',
            style: TextStyle(
              color: item.itemType == 'gift'
                  ? AppColors.jabaliGold
                  : AppColors.jabaliBlue,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAssignmentsTab() {
    final database = ref.watch(appDatabaseProvider);

    return StreamBuilder(
      stream:
          (database.select(
            database.inventoryAssignments,
          )..orderBy([(t) => drift.OrderingTerm.desc(t.id)])).join([
            drift.innerJoin(
              database.items,
              database.items.remoteId.equalsExp(
                database.inventoryAssignments.itemId,
              ),
            ),
            drift.leftOuterJoin(
              database.users,
              database.users.remoteId.equalsExp(
                database.inventoryAssignments.marketerId,
              ),
            ),
          ]).watch(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (!snapshot.hasData || (snapshot.data as List).isEmpty) {
          return _buildEmptyState(
            'لا توجد عهد مسندة',
            Icons.assignment_outlined,
          );
        }

        final rows = snapshot.data as List<drift.TypedResult>;

        // DEBUG: Print first row details to check data
        if (rows.isNotEmpty) {
          final firstRow = rows.first;
          final assignment = firstRow.readTable(database.inventoryAssignments);
          final user = firstRow.readTableOrNull(database.users);
          print(
            'DEBUG: Assignment ${assignment.id}, MarketerID: ${assignment.marketerId}, User found: ${user != null}, UserName: ${user?.name}',
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: rows.length,
          itemBuilder: (context, index) {
            final row = rows[index];
            final assignment = row.readTable(database.inventoryAssignments);
            final item = row.readTable(database.items);
            final user = row.readTableOrNull(database.users);

            return _buildAssignmentCard(assignment, item, user);
          },
        );
      },
    );
  }

  Widget _buildAssignmentCard(
    InventoryAssignment assignment,
    Item item,
    User? user,
  ) {
    final isGift = item.itemType == 'gift';
    final statusColor = assignment.status == 'active'
        ? Colors.green
        : Colors.orange;
    final statusText = assignment.status == 'active' ? 'نشط' : 'مسترجع';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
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
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            showDialog(
              context: context,
              builder: (context) => AssignmentDetailsDialog(
                assignment: assignment,
                item: item,
                user: user,
              ),
            );
          },
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // Icon Container
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isGift
                          ? [AppColors.jabaliGold, Colors.orange]
                          : [AppColors.jabaliBlue, const Color(0xFF3949AB)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(15),
                    boxShadow: [
                      BoxShadow(
                        color:
                            (isGift
                                    ? AppColors.jabaliGold
                                    : AppColors.jabaliBlue)
                                .withValues(alpha: 0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(
                    isGift ? Icons.card_giftcard : Icons.inventory_2_outlined,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 16),

                // Content
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Color(0xFF2D3436),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            Icons.person_outline,
                            size: 14,
                            color: Colors.grey[500],
                          ),
                          const SizedBox(width: 4),
                          Text(
                            user?.name ?? 'مسوق #${assignment.marketerId}',
                            style: TextStyle(
                              fontSize: 13,
                              color: user?.name != null
                                  ? Colors.grey[700]
                                  : Colors.red[300],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Trailing Info
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${assignment.quantity}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        color: Color(0xFF2D3436),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        statusText,
                        style: TextStyle(
                          color: statusColor,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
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
    );
  }

  Widget _buildEmptyState(String message, IconData icon) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 64, color: Colors.grey[300]),
          const SizedBox(height: 16),
          Text(
            message,
            style: TextStyle(
              fontSize: 18,
              color: Colors.grey[400],
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
