import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';

import '../../../core/services/auth_service.dart';
import '../../../core/services/sync_service.dart';
import 'campaigns_list.dart';
import 'tasks_list.dart';
import '../../../core/layout/custom_drawer.dart';

class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      setState(() {}); // Rebuild to update FAB
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final isManager = user?['role'] == 'manager' || user?['role'] == 'admin';

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      drawer: const CustomDrawer(),
      body: Stack(
        children: [
          // Premium Header Background
          Container(
            height: 260,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.jabaliBlue, AppColors.jabaliBlueDark],
              ),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(32),
                bottomRight: Radius.circular(32),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 20,
                  offset: Offset(0, 10),
                ),
              ],
            ),
          ),

          Column(
            children: [
              // Custom AppBar
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: IconButton(
                          icon: const Icon(
                            Icons.menu_rounded,
                            color: Colors.white,
                          ),
                          onPressed: () {
                            _scaffoldKey.currentState?.openDrawer();
                          },
                        ),
                      ),
                      const Expanded(
                        child: Text(
                          'إدارة المهام والحملات',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      // Sync Button
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: IconButton(
                          icon: const Icon(Icons.sync, color: Colors.white),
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
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Modern Glass Tabs
              Container(
                height: 56,
                margin: const EdgeInsets.symmetric(horizontal: 24),
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.2),
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(child: _buildTabItem('المهام', 0)),
                    Expanded(child: _buildTabItem('الحملات', 1)),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Content
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [_buildTasksTab(), const CampaignsList()],
                ),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: _buildFab(isManager),
    );
  }

  Widget _buildFab(bool isManager) {
    // If on Tasks tab (index 0), show Add Task
    if (_tabController.index == 0) {
      return FloatingActionButton.extended(
        onPressed: () => context.push('/create-task'),
        label: const Text(
          'مهمة جديدة',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        icon: const Icon(Icons.add_task_rounded),
        backgroundColor: AppColors.jabaliBlue,
        foregroundColor: Colors.white,
        elevation: 4,
      );
    }
    // If on Campaigns tab (index 1), show Add Campaign
    else {
      return FloatingActionButton.extended(
        onPressed: () {
          context.push('/campaign-wizard');
        },
        label: const Text(
          'حملة جديدة',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        icon: const Icon(Icons.campaign_rounded),
        backgroundColor: AppColors.jabaliGold,
        foregroundColor: Colors.black,
        elevation: 4,
      );
    }
  }

  Widget _buildTabItem(String title, int index) {
    final isSelected = _tabController.index == index;
    return GestureDetector(
      onTap: () {
        _tabController.animateTo(index);
        setState(() {});
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(24),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : [],
        ),
        alignment: Alignment.center,
        child: Text(
          title,
          style: TextStyle(
            color: isSelected ? AppColors.jabaliBlue : Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ),
    );
  }

  Widget _buildTasksTab() {
    return const TasksList();
  }
}
