import 'dart:io';
import 'dart:ui';
import '../../../../core/extensions/client_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/yemen_map_data.dart';
import '../../../../core/database/app_database.dart';
import '../../clients/presentation/client_details_screen.dart';
import '../providers/reports_provider.dart';
import 'widgets/interactive_yemen_map.dart';

class MapAnalysisScreen extends ConsumerStatefulWidget {
  final ReportsData data;

  const MapAnalysisScreen({super.key, required this.data});

  @override
  ConsumerState<MapAnalysisScreen> createState() => _MapAnalysisScreenState();
}

class _MapAnalysisScreenState extends ConsumerState<MapAnalysisScreen>
    with SingleTickerProviderStateMixin {
  String _selectedFilter = 'all';
  String? _selectedGovernorateId;
  String? _selectedGovernorateName;

  // New State Variables
  String _searchQuery = '';
  String _sortOption = 'name'; // 'name', 'visit', 'importance'

  late AnimationController _panelController;
  late Animation<Offset> _panelSlideAnimation;

  @override
  void initState() {
    super.initState();
    _panelController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _panelSlideAnimation =
        Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero).animate(
          CurvedAnimation(parent: _panelController, curve: Curves.easeOutCubic),
        );
  }

  @override
  void dispose() {
    _panelController.dispose();
    super.dispose();
  }

  void _onGovernorateSelected(String id) {
    setState(() {
      _selectedGovernorateId = id.isEmpty ? null : id;
      if (_selectedGovernorateId != null) {
        final govData = YemenMapData.paths.firstWhere(
          (element) => element['id'] == id,
          orElse: () => {'ar_name': ''},
        );
        _selectedGovernorateName = govData['ar_name'] as String;
        _panelController.forward();
      } else {
        _selectedGovernorateName = null;
        _panelController.reverse();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // 1. Background (Dark Gradient for "Dashboard" feel)
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF1A1A2E), // Dark Blue
                  Color(0xFF16213E), // Slightly lighter
                  Color(0xFF0F3460), // Accent Blue
                ],
              ),
            ),
          ),

          // 2. Map Layer
          Positioned.fill(
            child: InteractiveYemenMap(
              data: widget.data,
              filter: _selectedFilter,
              isInteractive: true,
              selectedGovernorateId: _selectedGovernorateId,
              onGovernorateSelected: _onGovernorateSelected,
            ),
          ),

          // 3. Floating Glass Header
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    _buildGlassButton(
                      icon: Icons.arrow_back,
                      onTap: () => Navigator.pop(context),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical:
                                  4, // Reduced vertical padding for dropdown
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.2),
                              ),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: _selectedGovernorateId,
                                hint: const Text(
                                  'اختر المحافظة',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                dropdownColor: const Color(0xFF16213E),
                                icon: const Icon(
                                  Icons.keyboard_arrow_down,
                                  color: Colors.white,
                                ),
                                isExpanded: true,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                                items: [
                                  const DropdownMenuItem<String>(
                                    value: null,
                                    child: Text('تحليل التوزيع الجغرافي'),
                                  ),
                                  ...YemenMapData.paths.map((gov) {
                                    return DropdownMenuItem<String>(
                                      value: gov['id'] as String,
                                      child: Text(gov['ar_name'] as String),
                                    );
                                  }),
                                ],
                                onChanged: (value) {
                                  if (value != null) {
                                    _onGovernorateSelected(value);
                                  } else {
                                    _onGovernorateSelected('');
                                  }
                                },
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 4. Floating Filters
          Positioned(
            top: 100,
            right: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _buildFilterChip('الكل', 'all'),
                const SizedBox(height: 12),
                _buildFilterChip('العملاء', 'clients'),
                const SizedBox(height: 12),
                _buildFilterChip('الوكلاء', 'agents'),
              ],
            ),
          ),

          // 5. Dismiss Layer (Transparent)
          if (_selectedGovernorateId != null)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () {
                  FocusScope.of(context).unfocus(); // Close keyboard if open
                  _onGovernorateSelected('');
                },
                child: Container(color: Colors.transparent),
              ),
            ),

          // 6. Animated Floating Details Panel
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            height:
                MediaQuery.of(context).size.height * 0.75, // Increased height
            child: SlideTransition(
              position: _panelSlideAnimation,
              child: _buildDetailsPanel(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGlassButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
            ),
            child: Icon(icon, color: Colors.white),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip(String label, String value) {
    final isSelected = _selectedFilter == value;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedFilter = value;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.jabaliGold
              : Colors.white.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
            color: isSelected
                ? AppColors.jabaliGold
                : Colors.white.withValues(alpha: 0.2),
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.jabaliGold.withValues(alpha: 0.4),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : [],
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.black87 : Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildDetailsPanel(BuildContext context) {
    if (_selectedGovernorateName == null) return const SizedBox.shrink();

    final clients =
        widget.data.clientsByProvinceList[_selectedGovernorateName] ?? [];

    // Filter & Search Logic
    var filteredClients = clients.where((c) {
      // Filter by Type
      if (_selectedFilter == 'agents' && c.category != 'وكيل') return false;
      if (_selectedFilter == 'clients' && c.category == 'وكيل') return false;

      // Filter by Search
      if (_searchQuery.isNotEmpty) {
        final query = _searchQuery.toLowerCase();
        final name = c.name.toLowerCase();
        final phone = c.phone?.firstOrNull?.toLowerCase() ?? '';
        return name.contains(query) || phone.contains(query);
      }
      return true;
    }).toList();

    // Sort Logic
    filteredClients.sort((a, b) {
      switch (_sortOption) {
        case 'visit':
          final dateA = a.lastVisit ?? DateTime(2000);
          final dateB = b.lastVisit ?? DateTime(2000);
          return dateB.compareTo(dateA); // Newest first
        case 'importance':
          final impA = a.importance ?? 'Z';
          final impB = b.importance ?? 'Z';
          return impA.compareTo(impB); // A -> Z
        case 'name':
        default:
          return a.name.compareTo(b.name);
      }
    });

    return Container(
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 30,
            offset: const Offset(0, -10),
          ),
        ],
      ),
      child: Column(
        children: [
          // Handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _selectedGovernorateName!,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: AppColors.jabaliBlue,
                      ),
                    ),
                    Text(
                      '${filteredClients.length} سجل موجود',
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 28),
                  onPressed: () {
                    FocusScope.of(context).unfocus();
                    _onGovernorateSelected('');
                  },
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.grey[100],
                    foregroundColor: Colors.black,
                  ),
                ),
              ],
            ),
          ),

          // Search & Sort Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                // Search Field
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: TextField(
                      onChanged: (value) {
                        setState(() {
                          _searchQuery = value;
                        });
                      },
                      decoration: const InputDecoration(
                        hintText: 'بحث بالاسم أو الرقم...',
                        border: InputBorder.none,
                        icon: Icon(Icons.search, color: Colors.grey),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // Sort Dropdown
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _sortOption,
                      icon: const Icon(Icons.sort, color: AppColors.jabaliBlue),
                      items: const [
                        DropdownMenuItem(value: 'name', child: Text('الاسم')),
                        DropdownMenuItem(
                          value: 'visit',
                          child: Text('آخر زيارة'),
                        ),
                        DropdownMenuItem(
                          value: 'importance',
                          child: Text('الأهمية'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() {
                            _sortOption = value;
                          });
                        }
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),

          const Divider(height: 1),

          // List
          Expanded(
            child: filteredClients.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.search_off_rounded,
                          size: 64,
                          color: Colors.grey[300],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'لا توجد نتائج',
                          style: TextStyle(color: Colors.grey[500]),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: filteredClients.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final client = filteredClients[index];
                      return _buildClientItem(client, index);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildClientItem(Client client, int index) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 400 + (index * 50)),
      curve: Curves.easeOut,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, 20 * (1 - value)),
          child: Opacity(opacity: value, child: child),
        );
      },
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ClientDetailsScreen(clientId: client.id),
            ),
          );
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey[100]!),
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
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.jabaliBlue.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  image: client.effectiveProfileImage != null
                      ? DecorationImage(
                          image: FileImage(File(client.effectiveProfileImage!)),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: client.effectiveProfileImage == null
                    ? Center(
                        child: Text(
                          client.name.isNotEmpty ? client.name[0] : '?',
                          style: const TextStyle(
                            color: AppColors.jabaliBlue,
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      client.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (client.phone != null &&
                            client.phone!.isNotEmpty) ...[
                          Icon(Icons.phone, size: 14, color: Colors.grey[500]),
                          const SizedBox(width: 4),
                          Text(
                            client.phone!.first,
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(width: 12),
                        ],
                        if (client.lastVisit != null) ...[
                          Icon(
                            Icons.history,
                            size: 14,
                            color: Colors.grey[500],
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${client.lastVisit!.day}/${client.lastVisit!.month}',
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: client.category == 'وكيل'
                          ? Colors.purple.withValues(alpha: 0.1)
                          : AppColors.success.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      client.category ?? 'عميل',
                      style: TextStyle(
                        color: client.category == 'وكيل'
                            ? Colors.purple
                            : AppColors.success,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (client.importance != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      client.importance!,
                      style: TextStyle(
                        color: _getImportanceColor(client.importance),
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _getImportanceColor(String? importance) {
    switch (importance) {
      case 'A':
        return AppColors.success;
      case 'B':
        return AppColors.warning;
      case 'C':
      default:
        return AppColors.danger;
    }
  }
}
