import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/auth_service.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userData = ref.watch(currentUserProvider);

    // Handle potential nesting (e.g. { "user": { ... } } vs { "id": ... })
    final user = (userData != null && userData.containsKey('user'))
        ? userData['user']
        : userData;

    // Fallback data if user is null (shouldn't happen if logged in)
    final name = user?['name'] ?? 'مستخدم';
    final email = user?['email'] ?? 'لا يوجد بريد إلكتروني';
    final rawPhone = user?['phone'];
    final phone = _parsePhone(rawPhone);

    // Handle roles (could be list of objects or strings)
    String role = 'موظف';
    if (user?['roles'] != null) {
      final roles = user!['roles'];
      if (roles is List && roles.isNotEmpty) {
        if (roles.first is Map) {
          role = roles.first['name'] ?? 'موظف';
        } else if (roles.first is String) {
          role = roles.first;
        }
      }
    }

    final branch = user?['branch']?['name'] ?? 'الفرع الرئيسي';
    final joinDate = user?['created_at']?.toString().split('T')[0] ?? '-';

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: SingleChildScrollView(
        child: Column(
          children: [
            _buildHeader(context, name, role),
            const SizedBox(height: 180), // Reduced spacing for a cleaner look
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  _buildInfoCard(context, 'معلومات التواصل', [
                    _InfoItem(
                      icon: Icons.phone_android_rounded,
                      label: 'رقم الهاتف',
                      value: phone,
                      color: Colors.blue,
                    ),
                    _InfoItem(
                      icon: Icons.email_rounded,
                      label: 'البريد الإلكتروني',
                      value: email,
                      color: Colors.orange,
                    ),
                  ]),
                  const SizedBox(height: 16),
                  _buildInfoCard(context, 'معلومات العمل', [
                    _InfoItem(
                      icon: Icons.business_rounded,
                      label: 'الفرع',
                      value: branch,
                      color: Colors.purple,
                    ),
                    _InfoItem(
                      icon: Icons.calendar_month_rounded,
                      label: 'تاريخ الانضمام',
                      value: joinDate,
                      color: Colors.teal,
                    ),
                  ]),
                  const SizedBox(height: 30),
                  _buildLogoutButton(context, ref),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _parsePhone(dynamic rawPhone) {
    if (rawPhone == null) return 'لا يوجد رقم هاتف';

    try {
      // Case 1: It's already a List (Dart Object)
      if (rawPhone is List) {
        if (rawPhone.isNotEmpty) {
          final first = rawPhone.first;
          if (first is Map) {
            return first['number']?.toString() ?? rawPhone.toString();
          }
          return first.toString();
        }
        return '';
      }

      // Case 2: String that looks like a List (JSON or Dart toString)
      String str = rawPhone.toString();
      if (str.trim().startsWith('[')) {
        // Try JSON decode first
        try {
          final List<dynamic> parsed = jsonDecode(str);
          if (parsed.isNotEmpty && parsed[0] is Map) {
            return parsed[0]['number']?.toString() ?? str;
          }
        } catch (_) {
          // If JSON decode fails, try Regex (for Dart toString format like [{number: ...}])
          final regex = RegExp(r'number"?\s*:\s*"?(\d+)"?');
          final match = regex.firstMatch(str);
          if (match != null) {
            return match.group(1)!;
          }
        }
      }
      return str;
    } catch (e) {
      return rawPhone.toString();
    }
  }

  Widget _buildHeader(BuildContext context, String name, String role) {
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        // Background Gradient with Shape
        Container(
          height: 240,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF1A237E), // Deep Blue
                Color(0xFF3949AB), // Lighter Blue
              ],
            ),
            borderRadius: BorderRadius.only(
              bottomLeft: Radius.circular(50),
              bottomRight: Radius.circular(50),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 10,
                offset: Offset(0, 5),
              ),
            ],
          ),
        ),
        // Decorative Circles
        Positioned(
          top: -50,
          right: -50,
          child: Container(
            width: 200,
            height: 200,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withOpacity(0.05),
            ),
          ),
        ),
        Positioned(
          bottom: 50,
          left: -30,
          child: Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withOpacity(0.05),
            ),
          ),
        ),

        // App Bar Title & Back Button
        Positioned(
          top: 40,
          left: 0,
          right: 0,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Back Button
                  IconButton(
                    onPressed: () => context.pop(),
                    icon: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),

                  // Title
                  Text(
                    'الملف الشخصي',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                    ),
                  ),

                  // Placeholder for balance (invisible icon)
                  const SizedBox(width: 48),
                ],
              ),
            ),
          ),
        ),

        // Profile Image & Name
        Positioned(
          top: 160, // Moved up
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.15),
                      blurRadius: 15,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: const CircleAvatar(
                  radius: 65,
                  backgroundColor: Color(0xFFF0F2F5),
                  backgroundImage: AssetImage('assets/images/icon.png'),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                name,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1A237E),
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8EAF6),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFC5CAE9)),
                ),
                child: Text(
                  role,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF3949AB),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInfoCard(
    BuildContext context,
    String title,
    List<_InfoItem> items,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 4,
                height: 24,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2D3436),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          ...items.map((item) => _buildInfoRow(item)).toList(),
        ],
      ),
    );
  }

  Widget _buildInfoRow(_InfoItem item) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: item.color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(item.icon, color: item.color, size: 22),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.label,
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  item.value,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2D3436),
                  ),
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.right,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLogoutButton(BuildContext context, WidgetRef ref) {
    return Container(
      width: double.infinity,
      height: 60,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.red.withOpacity(0.2),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: () async {
          final confirm = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Text('تسجيل الخروج'),
              content: const Text('هل أنت متأكد أنك تريد تسجيل الخروج؟'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('إلغاء'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text(
                    'خروج',
                    style: TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          );

          if (confirm == true) {
            await ref.read(authServiceProvider).logout();
            ref.read(currentUserProvider.notifier).clear();
            if (context.mounted) {
              context.go('/login');
            }
          }
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: Colors.red,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: Colors.red.shade100, width: 1.5),
          ),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.logout_rounded),
            SizedBox(width: 10),
            Text(
              'تسجيل الخروج',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoItem {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  _InfoItem({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });
}
