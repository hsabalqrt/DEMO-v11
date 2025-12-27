import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/auth_service.dart';
import '../widgets/movement_details_sheet.dart';

class AdminHistoryTab extends ConsumerStatefulWidget {
  const AdminHistoryTab({super.key});

  @override
  ConsumerState<AdminHistoryTab> createState() => _AdminHistoryTabState();
}

class _AdminHistoryTabState extends ConsumerState<AdminHistoryTab> {
  List<dynamic> _movements = [];
  bool _isLoading = true;
  String? _error;
  int _page = 1;
  bool _hasMore = true;
  final ScrollController _scrollController = ScrollController();
  Set<String> _selectedScope = {'others'};

  @override
  void initState() {
    super.initState();
    _fetchMovements();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 200 &&
        !_isLoading &&
        _hasMore) {
      _fetchMovements();
    }
  }

  Future<void> _fetchMovements() async {
    if (!_hasMore) return;

    setState(() => _isLoading = true);

    try {
      final authService = ref.read(authServiceProvider);
      final token = await authService.getToken();
      final scope = _selectedScope.first;
      final url = Uri.parse(
        '${ApiConstants.baseUrl}/stock-movements?page=$_page&scope=$scope',
      );

      final response = await http.get(
        url,
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List newItems = data['data']['data'];

        setState(() {
          if (_page == 1) {
            _movements = newItems;
          } else {
            _movements.addAll(newItems);
          }

          _hasMore =
              newItems.isNotEmpty && (data['data']['next_page_url'] != null);
          _page++;
          _isLoading = false;
        });
      } else {
        throw Exception('Failed to load history: ${response.statusCode}');
      }
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _refresh() async {
    _page = 1;
    _hasMore = true;
    _movements.clear();
    await _fetchMovements();
  }

  void _onScopeChanged(Set<String> newSelection) {
    setState(() {
      _selectedScope = newSelection;
      _page = 1;
      _hasMore = true;
      _movements = [];
      _isLoading = true;
    });
    _fetchMovements();
  }

  Map<String, List<dynamic>> _groupMovementsByDate(List<dynamic> movements) {
    final Map<String, List<dynamic>> grouped = {};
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
    final groupedMovements = _groupMovementsByDate(_movements);
    final sortedKeys = groupedMovements.keys.toList()
      ..sort((a, b) => b.compareTo(a));

    return Column(
      children: [
        // Scope Selector
        Container(
          margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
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
          child: SegmentedButton<String>(
            segments: const [
              ButtonSegment<String>(
                value: 'others',
                label: Text('عمليات الموظفين'),
                icon: Icon(Icons.people_outline),
              ),
              ButtonSegment<String>(
                value: 'my_operations',
                label: Text('عملياتي'),
                icon: Icon(Icons.person_outline),
              ),
            ],
            selected: _selectedScope,
            onSelectionChanged: _onScopeChanged,
            style: ButtonStyle(
              backgroundColor: WidgetStateProperty.resolveWith<Color?>((
                Set<WidgetState> states,
              ) {
                if (states.contains(WidgetState.selected)) {
                  return AppColors.jabaliBlue;
                }
                return Colors.transparent;
              }),
              foregroundColor: WidgetStateProperty.resolveWith<Color?>((
                Set<WidgetState> states,
              ) {
                if (states.contains(WidgetState.selected)) {
                  return Colors.white;
                }
                return AppColors.textPrimary;
              }),
              side: WidgetStateProperty.all(BorderSide.none),
              shape: WidgetStateProperty.all(
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
              ),
            ),
          ),
        ),

        // Timeline List
        Expanded(
          child: _isLoading && _movements.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: sortedKeys.length + (_hasMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == sortedKeys.length) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(16.0),
                            child: CircularProgressIndicator(),
                          ),
                        );
                      }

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
        ),
      ],
    );
  }

  Widget _buildTimelineItem(dynamic movement) {
    final type = movement['type'];
    final quantity = movement['quantity'];
    final itemName = movement['item']?['name'] ?? 'Unknown';
    final date = DateTime.parse(movement['created_at']);
    final time = DateFormat('hh:mm a').format(date);
    final creator = movement['creator']?['name'] ?? 'Unknown';

    Color color;
    IconData icon;
    String label;

    switch (type) {
      case 'in':
        color = Colors.green;
        icon = Icons.download_rounded;
        label = 'توريد';
        break;
      case 'out':
        color = Colors.red;
        icon = Icons.upload_rounded;
        label = 'صرف';
        break;
      case 'return':
        color = Colors.orange;
        icon = Icons.replay_rounded;
        label = 'مرتجع';
        break;
      default:
        color = Colors.blue;
        icon = Icons.swap_horiz_rounded;
        label = 'نقل';
    }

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
                            Row(
                              children: [
                                Icon(
                                  Icons.person_outline,
                                  size: 14,
                                  color: Colors.grey[500],
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  creator,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[600],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Icon(
                                  Icons.access_time,
                                  size: 14,
                                  color: Colors.grey[500],
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  time,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[600],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      // Quantity
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${type == 'in' || type == 'return' ? '+' : '-'}$quantity',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                              color: color,
                            ),
                          ),
                          Text(
                            label,
                            style: TextStyle(
                              fontSize: 12,
                              color: color.withValues(alpha: 0.8),
                              fontWeight: FontWeight.bold,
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
