import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:drift/drift.dart' as drift;
import '../../../core/constants/api_constants.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/sync_service.dart';
import '../../../core/providers/database_provider.dart';
import '../../../core/database/app_database.dart';

class CreateItemDialog extends ConsumerStatefulWidget {
  const CreateItemDialog({super.key});

  @override
  ConsumerState<CreateItemDialog> createState() => _CreateItemDialogState();
}

class _CreateItemDialogState extends ConsumerState<CreateItemDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _unitController = TextEditingController();
  final _descriptionController = TextEditingController();

  // Category creation controllers
  final _newCategoryNameController = TextEditingController();

  String _itemType = 'gift';
  int? _selectedCategoryId;
  bool _isLoading = false;
  bool _isCreatingCategory = false;

  @override
  void dispose() {
    _nameController.dispose();
    _unitController.dispose();
    _descriptionController.dispose();
    _newCategoryNameController.dispose();
    super.dispose();
  }

  Future<void> _createCategory() async {
    if (_newCategoryNameController.text.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('يرجى إدخال اسم الفئة')));
      return;
    }

    setState(() => _isCreatingCategory = true);

    try {
      final authService = ref.read(authServiceProvider);
      final token = await authService.getToken();
      final url = Uri.parse('${ApiConstants.baseUrl}/categories');

      // Auto-generate code from name (e.g., "Electronics" -> "ELECTRONICS_123")
      final randomSuffix = DateTime.now().millisecondsSinceEpoch
          .toString()
          .substring(8);
      final generatedCode =
          '${_newCategoryNameController.text.trim().toUpperCase().replaceAll(' ', '_')}_$randomSuffix';

      final response = await http.post(
        url,
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'name': _newCategoryNameController.text,
          'code': generatedCode,
          'status': 'active',
        }),
      );

      if (response.statusCode == 201) {
        // Sync categories to get the new one
        await ref.read(syncServiceProvider).pullCategories();

        if (mounted) {
          Navigator.pop(context); // Close category dialog
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('تم إنشاء الفئة بنجاح')));
          // Clear fields
          _newCategoryNameController.clear();
        }
      } else {
        // Decode error message from server
        final error = jsonDecode(response.body);
        throw Exception(
          error['message'] ?? 'فشل إنشاء الفئة: ${response.statusCode}',
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('خطأ: $e')));
      }
    } finally {
      if (mounted) setState(() => _isCreatingCategory = false);
    }
  }

  void _showAddCategoryDialog() {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'إضافة فئة جديدة',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.jabaliBlue,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _newCategoryNameController,
                decoration: InputDecoration(
                  labelText: 'اسم الفئة',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('إلغاء'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _isCreatingCategory ? null : _createCategory,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.jabaliBlue,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _isCreatingCategory
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text('إضافة'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedCategoryId == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('يرجى اختيار الفئة')));
      return;
    }

    setState(() => _isLoading = true);

    try {
      final authService = ref.read(authServiceProvider);
      final token = await authService.getToken();

      final url = Uri.parse('${ApiConstants.baseUrl}/items');
      final response = await http.post(
        url,
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'name': _nameController.text,
          // 'code': _codeController.text, // Removed as requested
          'item_type': _itemType,
          'unit': _unitController.text,
          'description': _descriptionController.text,
          'status': 'active',
          'category_id': _selectedCategoryId,
        }),
      );

      if (response.statusCode == 201) {
        ref.read(syncServiceProvider).pullItems();

        if (mounted) {
          Navigator.of(context).pop(true);
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('تم إنشاء الصنف بنجاح')));
        }
      } else {
        final error = jsonDecode(response.body);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(error['message'] ?? 'فشل إنشاء الصنف')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('حدث خطأ: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final database = ref.watch(appDatabaseProvider);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(25),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.symmetric(vertical: 20),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.jabaliBlue, Color(0xFF3949AB)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
              ),
              child: const Center(
                child: Text(
                  'إنشاء صنف جديد',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),

            // Body
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Name
                      _buildTextField(
                        controller: _nameController,
                        label: 'اسم الصنف',
                        icon: Icons.inventory_2_rounded,
                        validator: (v) => v?.isEmpty == true ? 'مطلوب' : null,
                      ),
                      const SizedBox(height: 16),

                      // Category Dropdown
                      StreamBuilder<List<Category>>(
                        stream: database.select(database.categories).watch(),
                        builder: (context, snapshot) {
                          final categories = snapshot.data ?? [];

                          return Row(
                            children: [
                              Expanded(
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Colors.grey[50],
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: Colors.grey[300]!,
                                    ),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  child: DropdownButtonHideUnderline(
                                    child: DropdownButton<int>(
                                      value: _selectedCategoryId,
                                      hint: Row(
                                        children: [
                                          Icon(
                                            Icons.category_rounded,
                                            color: Colors.grey[600],
                                            size: 20,
                                          ),
                                          const SizedBox(width: 12),
                                          Text(
                                            'اختر الفئة',
                                            style: TextStyle(
                                              color: Colors.grey[600],
                                            ),
                                          ),
                                        ],
                                      ),
                                      isExpanded: true,
                                      items: categories
                                          .map(
                                            (c) => DropdownMenuItem(
                                              value: c.remoteId,
                                              child: Text(c.name),
                                            ),
                                          )
                                          .toList(),
                                      onChanged: (val) => setState(
                                        () => _selectedCategoryId = val,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton.filled(
                                onPressed: _showAddCategoryDialog,
                                icon: const Icon(Icons.add),
                                style: IconButton.styleFrom(
                                  backgroundColor: AppColors.jabaliGold,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                tooltip: 'إضافة فئة جديدة',
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 16),

                      // Type
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.grey[50],
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey[300]!),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _itemType,
                            isExpanded: true,
                            icon: const Icon(Icons.arrow_drop_down_rounded),
                            items: const [
                              DropdownMenuItem(
                                value: 'gift',
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.card_giftcard,
                                      color: AppColors.jabaliGold,
                                      size: 20,
                                    ),
                                    SizedBox(width: 12),
                                    Text('هدية'),
                                  ],
                                ),
                              ),
                              DropdownMenuItem(
                                value: 'sale',
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.sell,
                                      color: AppColors.jabaliBlue,
                                      size: 20,
                                    ),
                                    SizedBox(width: 12),
                                    Text('بيع'),
                                  ],
                                ),
                              ),
                            ],
                            onChanged: (val) =>
                                setState(() => _itemType = val!),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Unit
                      _buildTextField(
                        controller: _unitController,
                        label: 'الوحدة (مثلاً: حبة، كرتون)',
                        icon: Icons.straighten_rounded,
                        validator: (v) => v?.isEmpty == true ? 'مطلوب' : null,
                      ),
                      const SizedBox(height: 16),

                      // Description
                      _buildTextField(
                        controller: _descriptionController,
                        label: 'الوصف',
                        icon: Icons.description_rounded,
                        maxLines: 3,
                      ),
                      const SizedBox(height: 24),

                      // Actions
                      Row(
                        children: [
                          Expanded(
                            child: TextButton(
                              onPressed: () => Navigator.pop(context),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(color: Colors.grey[300]!),
                                ),
                              ),
                              child: const Text(
                                'إلغاء',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                gradient: const LinearGradient(
                                  colors: [
                                    AppColors.jabaliBlue,
                                    Color(0xFF3949AB),
                                  ],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.jabaliBlue.withValues(
                                      alpha: 0.3,
                                    ),
                                    blurRadius: 8,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: ElevatedButton(
                                onPressed: _isLoading ? null : _submit,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  shadowColor: Colors.transparent,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: _isLoading
                                    ? const SizedBox(
                                        height: 20,
                                        width: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Text(
                                        'إنشاء',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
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
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? Function(String?)? validator,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: Colors.grey[50],
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey[300]!),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey[300]!),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.jabaliBlue, width: 2),
        ),
        prefixIcon: Icon(icon, color: Colors.grey[600]),
        contentPadding: const EdgeInsets.all(16),
      ),
    );
  }
}
