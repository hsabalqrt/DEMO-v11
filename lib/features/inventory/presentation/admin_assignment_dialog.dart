import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import '../../../core/constants/api_constants.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/providers/database_provider.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/database/app_database.dart';

class AdminAssignmentDialog extends ConsumerStatefulWidget {
  const AdminAssignmentDialog({super.key});

  @override
  ConsumerState<AdminAssignmentDialog> createState() =>
      _AdminAssignmentDialogState();
}

class _AdminAssignmentDialogState extends ConsumerState<AdminAssignmentDialog> {
  final _formKey = GlobalKey<FormState>();
  final _quantityController = TextEditingController();

  bool _isLoading = false;
  List<dynamic> _marketers = [];
  bool _isLoadingMarketers = true;

  int? _selectedMarketerId;
  int? _selectedItemId;
  int _availableStock = 0;

  @override
  void initState() {
    super.initState();
    _fetchMarketers();
  }

  Future<void> _fetchMarketers() async {
    try {
      final authService = ref.read(authServiceProvider);
      final token = await authService.getToken();

      final url = Uri.parse('${ApiConstants.baseUrl}/users?role=field_agent');
      final response = await http.get(
        url,
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          setState(() {
            _marketers = data['data'];
            _isLoadingMarketers = false;
          });
        }
      } else {
        print('Failed to fetch marketers: ${response.body}');
        setState(() {
          _isLoadingMarketers = false;
        });
      }
    } catch (e) {
      print('Error fetching marketers: $e');
      setState(() {
        _isLoadingMarketers = false;
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedMarketerId == null || _selectedItemId == null) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final authService = ref.read(authServiceProvider);
      final token = await authService.getToken();

      final url = Uri.parse('${ApiConstants.baseUrl}/inventory_assignments');
      final response = await http.post(
        url,
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'marketer_id': _selectedMarketerId,
          'item_id': _selectedItemId,
          'quantity': int.parse(_quantityController.text),
        }),
      );

      if (response.statusCode == 201) {
        if (mounted) {
          Navigator.of(context).pop(true);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم إسناد العهدة بنجاح')),
          );
        }
      } else {
        final error = jsonDecode(response.body);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(error['message'] ?? 'فشل الإسناد')),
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
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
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
                  'إسناد عهدة جديدة',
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
                      // Marketer Dropdown
                      _isLoadingMarketers
                          ? const Center(child: CircularProgressIndicator())
                          : Container(
                              decoration: BoxDecoration(
                                color: Colors.grey[50],
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.grey[300]!),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButtonFormField<int>(
                                  decoration: const InputDecoration(
                                    border: InputBorder.none,
                                    prefixIcon: Icon(
                                      Icons.person,
                                      color: Colors.grey,
                                    ),
                                    labelText: 'المسوق',
                                  ),
                                  items: _marketers.map<DropdownMenuItem<int>>((
                                    user,
                                  ) {
                                    return DropdownMenuItem<int>(
                                      value: user['id'],
                                      child: Text(user['name']),
                                    );
                                  }).toList(),
                                  onChanged: (value) {
                                    setState(() {
                                      _selectedMarketerId = value;
                                    });
                                  },
                                  validator: (value) => value == null
                                      ? 'يرجى اختيار المسوق'
                                      : null,
                                ),
                              ),
                            ),
                      const SizedBox(height: 16),

                      // Item Dropdown
                      StreamBuilder<List<Item>>(
                        stream: database.select(database.items).watch(),
                        builder: (context, snapshot) {
                          if (!snapshot.hasData) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }

                          final items = snapshot.data!;

                          return Container(
                            decoration: BoxDecoration(
                              color: Colors.grey[50],
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.grey[300]!),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButtonFormField<int>(
                                decoration: const InputDecoration(
                                  border: InputBorder.none,
                                  prefixIcon: Icon(
                                    Icons.category,
                                    color: Colors.grey,
                                  ),
                                  labelText: 'الصنف',
                                ),
                                items: items.map((item) {
                                  return DropdownMenuItem<int>(
                                    value: item.remoteId,
                                    child: Text(
                                      '${item.name} (متوفر: ${item.totalStock})',
                                    ),
                                  );
                                }).toList(),
                                onChanged: (value) {
                                  final selectedItem = items.firstWhere(
                                    (i) => i.remoteId == value,
                                  );
                                  setState(() {
                                    _selectedItemId = value;
                                    _availableStock = selectedItem.totalStock;
                                  });
                                },
                                validator: (value) =>
                                    value == null ? 'يرجى اختيار الصنف' : null,
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 16),

                      // Quantity Input
                      TextFormField(
                        controller: _quantityController,
                        decoration: InputDecoration(
                          labelText: 'الكمية',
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
                            borderSide: const BorderSide(
                              color: AppColors.jabaliBlue,
                              width: 2,
                            ),
                          ),
                          prefixIcon: const Icon(
                            Icons.numbers,
                            color: Colors.grey,
                          ),
                          suffixText: _selectedItemId != null
                              ? '/ $_availableStock'
                              : null,
                        ),
                        keyboardType: TextInputType.number,
                        validator: (value) {
                          if (value == null || value.isEmpty) return 'مطلوب';
                          final qty = int.tryParse(value);
                          if (qty == null || qty <= 0) return 'كمية غير صحيحة';
                          if (_selectedItemId != null &&
                              qty > _availableStock) {
                            return 'الكمية أكبر من المتوفر';
                          }
                          return null;
                        },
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
                                        'إسناد',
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
}
