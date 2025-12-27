import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/providers/database_provider.dart';
import '../../../core/database/app_database.dart';
import '../../../core/services/auth_service.dart';
import 'widgets/movement_details_sheet.dart';

class MarketerHistoryScreen extends ConsumerStatefulWidget {
  const MarketerHistoryScreen({super.key});

  @override
  ConsumerState<MarketerHistoryScreen> createState() =>
      _MarketerHistoryScreenState();
}

class _MarketerHistoryScreenState extends ConsumerState<MarketerHistoryScreen> {
  List<Map<String, dynamic>> _allMovements = [];
  List<Map<String, dynamic>> _filteredMovements = [];
  bool _isLoading = true;
  String _searchQuery = '';
  String _filterType = 'all'; // all, today, week, month

  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final db = ref.read(appDatabaseProvider);
    final userData = ref.read(currentUserProvider);
    final user = userData?['user'];

    if (user != null) {
      final userId = user['id'];

      // 1. Get Assignments (Received from Admin)
      final assignments = await db.getMyAssignments(userId);

      // 2. Get Distributions (Given to Clients)
      final distributions = await (db.select(
        db.inventoryDistributions,
      )..where((t) => t.marketerId.equals(userId))).get();

      // 3. Get Items to map names
      final items = await db.getAllItems();
      final itemMap = {for (var i in items) i.id: i};

      // 4. Get Clients to map names (for distributions)
      final clients = await db.getAllClients();
      final clientMap = {for (var c in clients) c.id: c};

      final List<Map<String, dynamic>> combined = [];

      // Add Distributions (OUT)
      for (var d in distributions) {
        final item = itemMap[d.itemId];
        final client = clientMap[d.clientId];

        combined.add({
          'id': d.id,
          'type': 'out',
          'quantity': d.quantity,
          'created_at': d.distributedAt.toIso8601String(),
          'notes': d.notes,
          'item': {'id': item?.id, 'name': item?.name ?? 'Unknown'},
          'creator': {'id': user['id'], 'name': user['name']},
          'source': {'id': user['id'], 'name': user['name']},
          'source_type': 'User',
          'destination': {
            'id': client?.id,
            'name': client?.name ?? 'Client #${d.clientId}',
          },
          'destination_type': 'Client',
        });
      }

      // Sort by date desc
      combined.sort((a, b) {
        final dateA = DateTime.parse(a['created_at']);
        final dateB = DateTime.parse(b['created_at']);
        return dateB.compareTo(dateA);
      });

      if (mounted) {
        setState(() {
          _allMovements = combined;
          _applyFilters();
          _isLoading = false;
        });
      }
    }
  }

  void _applyFilters() {
    List<Map<String, dynamic>> temp = List.from(_allMovements);

    // 1. Search Filter
    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      temp = temp.where((m) {
        final itemName = (m['item']?['name'] ?? '').toString().toLowerCase();
        final destName = (m['destination']?['name'] ?? '')
            .toString()
            .toLowerCase();
        return itemName.contains(query) || destName.contains(query);
      }).toList();
    }

    // 2. Date Filter
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    if (_filterType == 'today') {
      temp = temp.where((m) {
        final date = DateTime.parse(m['created_at']);
        return DateTime(date.year, date.month, date.day) == today;
      }).toList();
    } else if (_filterType == 'week') {
      final weekAgo = today.subtract(const Duration(days: 7));
      temp = temp.where((m) {
        final date = DateTime.parse(m['created_at']);
        return date.isAfter(weekAgo);
      }).toList();
    } else if (_filterType == 'month') {
      final monthAgo = DateTime(today.year, today.month - 1, today.day);
      temp = temp.where((m) {
        final date = DateTime.parse(m['created_at']);
        return date.isAfter(monthAgo);
      }).toList();
    }

    setState(() {
      _filteredMovements = temp;
    });
  }

  Map<String, List<Map<String, dynamic>>> _groupMovementsByDate(
    List<Map<String, dynamic>> movements,
  ) {
    final Map<String, List<Map<String, dynamic>>> grouped = {};
    for (var movement in movements) {
      final date = DateTime.parse(movement['created_at']);
      final dateKey = DateFormat('yyyy-MM-dd').format(date);
      if (!grouped.containsKey(dateKey)) {
        grouped[dateKey] = [];
      }
      grouped[dateKey]!.add(movement);
    }
    return grouped;
  }

  String _formatDateHeader(String dateKey) {
    final date = DateTime.parse(dateKey);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final checkDate = DateTime(date.year, date.month, date.day);

    if (checkDate == today) {
      return 'اليوم';
    } else if (checkDate == yesterday) {
      return 'أمس';
    } else {
      return DateFormat('EEEE, d MMMM', 'ar').format(date);
    }
  }

  @override
  Widget build(BuildContext context) {
    final groupedMovements = _groupMovementsByDate(_filteredMovements);
    final sortedKeys = groupedMovements.keys.toList()
      ..sort((a, b) => b.compareTo(a));

    return Scaffold(
      appBar: AppBar(
        title: const Text('سجل توزيعاتي'),
        backgroundColor: AppColors.jabaliBlue,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      backgroundColor: Colors.grey[50],
      body: Column(
        children: [
          // Header with Search and Filters
          Container(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            decoration: BoxDecoration(
              color: AppColors.jabaliBlue,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(24),
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.jabaliBlue.withValues(alpha: 0.2),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                // Search Bar
                TextField(
                  controller: _searchController,
                  onChanged: (value) {
                    setState(() => _searchQuery = value);
                    _applyFilters();
                  },
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'بحث عن صنف أو عميل...',
                    hintStyle: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                    prefixIcon: const Icon(Icons.search, color: Colors.white),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.15),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                ),
                const SizedBox(height: 16),
                // Filter Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildFilterChip('all', 'الكل'),
                      const SizedBox(width: 8),
                      _buildFilterChip('today', 'اليوم'),
                      const SizedBox(width: 8),
                      _buildFilterChip('week', 'هذا الأسبوع'),
                      const SizedBox(width: 8),
                      _buildFilterChip('month', 'هذا الشهر'),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),

          // Timeline List
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredMovements.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.history_toggle_off,
                          size: 64,
                          color: Colors.grey[300],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'لا توجد سجلات',
                          style: TextStyle(
                            fontSize: 18,
                            color: Colors.grey[500],
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: sortedKeys.length,
                    itemBuilder: (context, index) {
                      final dateKey = sortedKeys[index];
                      final movements = groupedMovements[dateKey]!;

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Date Header
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 12,
                              horizontal: 8,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.jabaliBlue.withValues(
                                      alpha: 0.1,
                                    ),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    _formatDateHeader(dateKey),
                                    style: const TextStyle(
                                      color: AppColors.jabaliBlue,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                                const Expanded(child: Divider(indent: 16)),
                              ],
                            ),
                          ),
                          // Timeline Items
                          ...movements.map((movement) {
                            return _buildTimelineItem(movement);
                          }),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String value, String label) {
    final isSelected = _filterType == value;
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        setState(() {
          _filterType = value;
          _applyFilters();
        });
      },
      backgroundColor: Colors.white.withValues(alpha: 0.15),
      selectedColor: Colors.white,
      labelStyle: TextStyle(
        color: isSelected ? AppColors.jabaliBlue : AppColors.jabaliGrey,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
      ),
      checkmarkColor: AppColors.jabaliBlue,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide.none,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
    );
  }

  Widget _buildTimelineItem(Map<String, dynamic> movement) {
    final type = movement['type'];
    final quantity = movement['quantity'];
    final itemName = movement['item']?['name'] ?? 'Unknown';
    final date = DateTime.parse(movement['created_at']);
    final time = DateFormat('HH:mm').format(date);
    final destination = movement['destination']?['name'] ?? 'Unknown';

    Color color = Colors.red;
    IconData icon = Icons.arrow_upward_rounded;
    String label = 'صرف';

    return IntrinsicHeight(
      child: Row(
        children: [
          // Timeline Line & Dot
          SizedBox(
            width: 40,
            child: Column(
              children: [
                Container(width: 2, height: 20, color: Colors.grey[300]),
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: 0.4),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
                Expanded(child: Container(width: 2, color: Colors.grey[300])),
              ],
            ),
          ),

          // Content Card
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: GestureDetector(
                onTap: () {
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (context) =>
                        MovementDetailsSheet(movement: movement),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.all(16),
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
                  child: Row(
                    children: [
                      // Icon Box
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(icon, color: color, size: 24),
                      ),
                      const SizedBox(width: 16),
                      // Details
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              itemName,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: Color(0xFF2D3436),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'إلى: $destination',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey[600],
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '$time ${DateFormat('yyyy-MM-dd').format(date)}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey[500],
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Quantity
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '-$quantity',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                              color: color,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
