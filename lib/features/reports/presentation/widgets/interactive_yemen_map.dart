import 'package:flutter/material.dart';
import 'package:path_drawing/path_drawing.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/yemen_map_data.dart';
import '../../providers/reports_provider.dart';

class InteractiveYemenMap extends StatefulWidget {
  final ReportsData data;
  final String filter; // 'all', 'clients', 'agents'
  final bool isInteractive;
  final String? selectedGovernorateId;
  final Function(String)? onGovernorateSelected;
  final VoidCallback? onExpand;

  const InteractiveYemenMap({
    super.key,
    required this.data,
    required this.filter,
    this.isInteractive = true,
    this.selectedGovernorateId,
    this.onGovernorateSelected,
    this.onExpand,
  });

  @override
  State<InteractiveYemenMap> createState() => _InteractiveYemenMapState();
}

class _InteractiveYemenMapState extends State<InteractiveYemenMap>
    with SingleTickerProviderStateMixin {
  String? _internalSelectedId;
  final TransformationController _transformationController =
      TransformationController();
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  // Normalized paths for consistent hit testing
  final Map<String, Path> _normalizedPaths = {};
  Rect _mapBounds = Rect.zero;

  @override
  void initState() {
    super.initState();
    if (widget.selectedGovernorateId != null) {
      _internalSelectedId = widget.selectedGovernorateId;
    }

    // Initialize Pulse Animation
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.5).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Pre-calculate normalized paths
    _calculateNormalizedPaths();
  }

  void _calculateNormalizedPaths() {
    Rect totalBounds = Rect.zero;

    // 1. Calculate total bounds
    for (var item in YemenMapData.paths) {
      final path = parseSvgPathData(item['path'] as String);
      if (totalBounds == Rect.zero) {
        totalBounds = path.getBounds();
      } else {
        totalBounds = totalBounds.expandToInclude(path.getBounds());
      }
    }
    _mapBounds = totalBounds;

    // 2. Store paths
    for (var item in YemenMapData.paths) {
      _normalizedPaths[item['id'] as String] = parseSvgPathData(
        item['path'] as String,
      );
    }
  }

  @override
  void didUpdateWidget(InteractiveYemenMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedGovernorateId != oldWidget.selectedGovernorateId) {
      setState(() {
        _internalSelectedId = widget.selectedGovernorateId;
      });
    }
  }

  @override
  void dispose() {
    _transformationController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Stack(
          children: [
            InteractiveViewer(
              transformationController: _transformationController,
              minScale: 0.5,
              maxScale: 4.0,
              panEnabled: widget.isInteractive,
              scaleEnabled: widget.isInteractive,
              boundaryMargin: const EdgeInsets.all(double.infinity),
              child: GestureDetector(
                onTapUp: (details) => _handleTap(details, constraints),
                child: AnimatedBuilder(
                  animation: _pulseAnimation,
                  builder: (context, child) {
                    return Transform(
                      // Add slight 3D perspective
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.001)
                        ..rotateX(0.1),
                      alignment: Alignment.center,
                      child: CustomPaint(
                        size: Size(constraints.maxWidth, constraints.maxHeight),
                        painter: _YemenMapPainter(
                          data: widget.data,
                          filter: widget.filter,
                          selectedId: _internalSelectedId,
                          context: context,
                          mapBounds: _mapBounds,
                          normalizedPaths: _normalizedPaths,
                          pulseValue: _pulseAnimation.value,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            if (widget.isInteractive)
              Positioned(bottom: 16, right: 16, child: _buildLegend()),
            if (!widget.isInteractive)
              Positioned(
                bottom: 16,
                right: 16,
                child: FloatingActionButton.extended(
                  onPressed: widget.onExpand,
                  icon: const Icon(Icons.map),
                  label: const Text('استعراض الخريطة'),
                  backgroundColor: AppColors.jabaliBlue,
                ),
              ),
          ],
        );
      },
    );
  }

  void _handleTap(TapUpDetails details, BoxConstraints constraints) {
    if (!widget.isInteractive) {
      widget.onExpand?.call();
      return;
    }

    // 1. Calculate Scale and Offset
    final Size size = Size(constraints.maxWidth, constraints.maxHeight);
    final double scaleX = size.width / _mapBounds.width;
    final double scaleY = size.height / _mapBounds.height;
    final double scale = scaleX < scaleY ? scaleX : scaleY;

    final double offsetX = (size.width - (_mapBounds.width * scale)) / 2;
    final double offsetY = (size.height - (_mapBounds.height * scale)) / 2;

    // 2. Transform Tap Point to Map Coordinates
    final Offset localPosition = _transformationController.toScene(
      details.localPosition,
    );

    // Inverse transform: (Tap - Offset) / Scale + BoundsTopLeft
    final double mapX = (localPosition.dx - offsetX) / scale + _mapBounds.left;
    final double mapY = (localPosition.dy - offsetY) / scale + _mapBounds.top;
    final Offset mapPoint = Offset(mapX, mapY);

    // 3. Check Intersection using pre-calculated paths
    String? tappedId;
    for (var entry in _normalizedPaths.entries) {
      if (entry.value.contains(mapPoint)) {
        tappedId = entry.key;
        break;
      }
    }

    // 4. Update State
    if (tappedId != null) {
      setState(() {
        _internalSelectedId = tappedId;
      });
      widget.onGovernorateSelected?.call(tappedId);
      _showGovernorateDetails(tappedId);
    } else {
      // Tapped outside any governorate
      setState(() {
        _internalSelectedId = null;
      });
      widget.onGovernorateSelected?.call(''); // Clear selection
    }
  }

  void _showGovernorateDetails(String id) {
    final govData = YemenMapData.paths.firstWhere(
      (element) => element['id'] == id,
    );
    final name = govData['ar_name'] as String;

    final int clientCount = widget.data.clientsByProvince[name] ?? 0;
    final int agentCount = widget.data.agentsByProvince[name] ?? 0;
    final int total = clientCount + agentCount;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              name,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: AppColors.jabaliBlue,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildDetailItem(
                  context,
                  'إجمالي التواجد',
                  total.toString(),
                  Icons.location_on,
                  AppColors.jabaliBlue,
                ),
                _buildDetailItem(
                  context,
                  'العملاء',
                  clientCount.toString(),
                  Icons.people,
                  AppColors.success,
                ),
                _buildDetailItem(
                  context,
                  'الوكلاء',
                  agentCount.toString(),
                  Icons.store,
                  Colors.purple,
                ),
              ],
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildLegend() {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 5),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildLegendItem(Colors.grey.shade200, 'لا توجد بيانات'),
          const SizedBox(height: 4),
          _buildLegendItem(
            AppColors.jabaliBlue.withValues(alpha: 0.2),
            'تغطية منخفضة',
          ),
          const SizedBox(height: 4),
          _buildLegendItem(
            AppColors.jabaliBlue.withValues(alpha: 0.5),
            'تغطية متوسطة',
          ),
          const SizedBox(height: 4),
          _buildLegendItem(AppColors.jabaliBlue, 'تغطية عالية'),
        ],
      ),
    );
  }

  Widget _buildLegendItem(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.grey.withValues(alpha: 0.3),
              width: 0.5,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  Widget _buildDetailItem(
    BuildContext context,
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Column(
      children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _YemenMapPainter extends CustomPainter {
  final ReportsData data;
  final String filter;
  final String? selectedId;
  final BuildContext context;
  final Rect mapBounds;
  final Map<String, Path> normalizedPaths;
  final double pulseValue;

  _YemenMapPainter({
    required this.data,
    required this.filter,
    required this.selectedId,
    required this.context,
    required this.mapBounds,
    required this.normalizedPaths,
    required this.pulseValue,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Calculate Scale and Offset to fit
    final double scaleX = size.width / mapBounds.width;
    final double scaleY = size.height / mapBounds.height;
    final double scale = scaleX < scaleY ? scaleX : scaleY;

    final double offsetX = (size.width - (mapBounds.width * scale)) / 2;
    final double offsetY = (size.height - (mapBounds.height * scale)) / 2;

    canvas.translate(offsetX, offsetY);
    canvas.scale(scale);
    canvas.translate(-mapBounds.left, -mapBounds.top);

    // 2. Draw Paths
    for (var entry in normalizedPaths.entries) {
      final id = entry.key;
      final path = entry.value;

      // Find name for data lookup
      final govData = YemenMapData.paths.firstWhere((e) => e['id'] == id);
      final name = govData['ar_name'] as String;

      int count = 0;
      if (filter == 'all') {
        count =
            (data.clientsByProvince[name] ?? 0) +
            (data.agentsByProvince[name] ?? 0);
      } else if (filter == 'clients') {
        count = data.clientsByProvince[name] ?? 0;
      } else {
        count = data.agentsByProvince[name] ?? 0;
      }

      // Determine Color
      Color color;
      if (count == 0) {
        color = Colors.grey.shade200;
      } else if (count < 5) {
        color = AppColors.jabaliBlue.withValues(alpha: 0.3);
      } else if (count < 20) {
        color = AppColors.jabaliBlue.withValues(alpha: 0.6);
      } else {
        color = AppColors.jabaliBlue;
      }

      final isSelected = selectedId == id;

      if (isSelected) {
        color = AppColors.jabaliGold;
      }

      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.fill;

      // Draw Shadow/Glow
      if (isSelected) {
        canvas.drawShadow(
          path,
          AppColors.jabaliGold.withValues(alpha: 0.5),
          8.0,
          true,
        );

        // Pulse Effect
        final pulsePaint = Paint()
          ..color = AppColors.jabaliGold.withValues(
            alpha: 0.3 * (2 - pulseValue),
          )
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0 / scale * pulseValue * 5
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);

        canvas.drawPath(path, pulsePaint);
      }

      canvas.drawPath(path, paint);

      // Thicker and more distinct borders
      final borderPaint = Paint()
        ..color = isSelected
            ? Colors.white
            : Colors.white.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? 2.5 / scale : 1.2 / scale;

      canvas.drawPath(path, borderPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _YemenMapPainter oldDelegate) {
    return oldDelegate.data != data ||
        oldDelegate.filter != filter ||
        oldDelegate.selectedId != selectedId ||
        oldDelegate.pulseValue != pulseValue;
  }
}
