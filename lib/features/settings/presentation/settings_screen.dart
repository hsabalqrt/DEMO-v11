import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/providers/theme_provider.dart';
import '../../../core/providers/design_provider.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeProvider);
    final isDark = themeMode == ThemeMode.dark;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: Column(
        children: [
          _buildHeader(context),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              children: [
                const SizedBox(height: 20),
                _buildSectionHeader(context, 'عام'),
                _buildSettingsTile(
                  context,
                  icon: Icons.sync_rounded,
                  title: 'إعدادات المزامنة',
                  subtitle: 'التحكم في المزامنة التلقائية واليدوية',
                  onTap: () => context.push('/settings/sync'),
                  iconColor: Colors.blue,
                ),
                _buildSettingsTile(
                  context,
                  icon: isDark
                      ? Icons.dark_mode_rounded
                      : Icons.light_mode_rounded,
                  title: 'المظهر',
                  subtitle: isDark ? 'الوضع الليلي' : 'الوضع النهاري',
                  trailing: Switch.adaptive(
                    value: isDark,
                    onChanged: (value) {
                      ref.read(themeProvider.notifier).toggleTheme();
                    },
                    activeColor: AppColors.jabaliGold,
                  ),
                  iconColor: Colors.purple,
                ),
                _buildSettingsTile(
                  context,
                  icon: Icons.view_quilt_rounded,
                  title: 'تصميم الشاشة الرئيسية',
                  subtitle: _getDesignName(ref.watch(homeDesignProvider)),
                  trailing: PopupMenuButton<HomeDesignType>(
                    initialValue: ref.watch(homeDesignProvider),
                    onSelected: (HomeDesignType result) {
                      ref.read(homeDesignProvider.notifier).setDesign(result);
                    },
                    itemBuilder: (BuildContext context) =>
                        <PopupMenuEntry<HomeDesignType>>[
                          const PopupMenuItem<HomeDesignType>(
                            value: HomeDesignType.classic,
                            child: Text('كلاسيكي (أبيض)'),
                          ),
                          const PopupMenuItem<HomeDesignType>(
                            value: HomeDesignType.wave,
                            child: Text('موجة (أزرق متدرج)'),
                          ),
                          const PopupMenuItem<HomeDesignType>(
                            value: HomeDesignType.modern,
                            child: Text('حديث (أزرق مدمج)'),
                          ),
                        ],
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'تغيير',
                            style: TextStyle(
                              color: Colors.grey.shade700,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.arrow_drop_down_rounded,
                            color: Colors.grey.shade700,
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  ),
                  iconColor: Colors.indigo,
                ),

                const SizedBox(height: 24),
                _buildSectionHeader(context, 'الحساب'),
                _buildSettingsTile(
                  context,
                  icon: Icons.person_outline_rounded,
                  title: 'الملف الشخصي',
                  subtitle: 'تعديل بياناتك الشخصية',
                  onTap: () => context.push('/profile'),
                  iconColor: Colors.orange,
                ),
                _buildSettingsTile(
                  context,
                  icon: Icons.lock_outline_rounded,
                  title: 'تغيير كلمة المرور',
                  subtitle: 'تحديث كلمة المرور الخاصة بك',
                  onTap: () {}, // TODO: Implement change password
                  iconColor: Colors.redAccent,
                ),

                const SizedBox(height: 24),
                _buildSectionHeader(context, 'الدعم'),
                _buildSettingsTile(
                  context,
                  icon: Icons.help_outline_rounded,
                  title: 'المساعدة والدعم',
                  subtitle: 'تواصل معنا للحصول على المساعدة',
                  onTap: () => context.push('/help'),
                  iconColor: Colors.green,
                ),
                _buildSettingsTile(
                  context,
                  icon: Icons.info_outline_rounded,
                  title: 'عن التطبيق',
                  subtitle: 'الإصدار 1.0.0',
                  onTap: () {},
                  iconColor: Colors.teal,
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        // Background Gradient with Shape
        Container(
          height: 160,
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
              bottomLeft: Radius.circular(40),
              bottomRight: Radius.circular(40),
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
          top: -40,
          right: -40,
          child: Container(
            width: 150,
            height: 150,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withOpacity(0.05),
            ),
          ),
        ),
        Positioned(
          bottom: 20,
          left: -20,
          child: Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withOpacity(0.05),
            ),
          ),
        ),

        // App Bar Title & Back Button
        Positioned(
          top: 50,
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
                    'الإعدادات',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                    ),
                  ),

                  // Placeholder for balance
                  const SizedBox(width: 48),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16, right: 8, top: 8),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 20,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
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
    );
  }

  Widget _buildSettingsTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    String? subtitle,
    VoidCallback? onTap,
    Widget? trailing,
    Color? iconColor,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: (iconColor ?? AppColors.jabaliBlue).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    icon,
                    color: iconColor ?? AppColors.jabaliBlue,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Color(0xFF2D3436),
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey[600],
                            height: 1.2,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (trailing != null)
                  trailing
                else
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 16,
                    color: Colors.grey.shade300,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _getDesignName(HomeDesignType type) {
    switch (type) {
      case HomeDesignType.classic:
        return 'كلاسيكي (أبيض)';
      case HomeDesignType.wave:
        return 'موجة (أزرق متدرج)';
      case HomeDesignType.modern:
        return 'حديث (أزرق مدمج)';
    }
  }
}
