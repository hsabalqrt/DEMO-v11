import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'auth_service.dart';

final permissionServiceProvider = Provider<PermissionService>((ref) {
  final user = ref.watch(currentUserProvider);
  return PermissionService(user);
});

class PermissionService {
  final Map<String, dynamic>? _user;

  PermissionService(this._user);

  String? get _userRole {
    // 1. Check direct 'role' field
    if (_user?['role'] is String) {
      return _user!['role'] as String;
    }

    // 2. Check 'roles' list
    final roles = _user?['roles'];
    if (roles is List && roles.isNotEmpty) {
      final firstRole = roles.first;
      if (firstRole is Map) {
        return firstRole['name'] as String?;
      } else if (firstRole is String) {
        return firstRole;
      }
    }
    return null;
  }

  bool get isAdmin {
    final role = _userRole;
    print('DEBUG: Checking isAdmin. Role: $role');
    return role == 'admin' || role == 'super_admin';
  }

  bool get isMarketer {
    final role = _userRole;
    print('DEBUG: Checking isMarketer. Role: $role');
    return role == 'marketer' ||
        role == 'field_agent' ||
        role == 'field_agents';
  }

  List<String> get _permissions {
    final perms = _user?['permissions'];
    print('DEBUG: Raw permissions: $perms');
    if (perms is List) {
      return perms.map((e) => e.toString()).toList();
    }
    return [];
  }

  bool hasPermission(String permission) {
    if (isAdmin) {
      print('DEBUG: User is admin, granting permission: $permission');
      return true;
    }
    final has = _permissions.contains(permission);
    print('DEBUG: Checking permission: $permission. Result: $has');
    return has;
  }

  bool canViewMap() {
    return hasPermission('app_view_map');
  }

  bool canViewReports() {
    return hasPermission('app_view_reports');
  }

  bool canDeleteClient() {
    // Check explicit permission first
    if (hasPermission('app_delete_client')) return true;

    // Fallback to role-based default
    if (isMarketer) return false;
    return isAdmin;
  }

  bool canEditClient(DateTime? createdAt) {
    // Check explicit unlimited edit permission
    if (hasPermission('app_edit_client_unlimited')) return true;

    // If createdAt is null (e.g. new local client not yet synced), allow edit
    if (createdAt == null) {
      print('DEBUG: canEditClient - createdAt is null, allowing edit');
      return true;
    }

    // Admins can always edit
    if (isAdmin) return true;

    // Marketers can only edit within 24 hours
    if (isMarketer) {
      final now = DateTime.now();
      final difference = now.difference(createdAt);
      print(
        'DEBUG: canEditClient - Now: $now, CreatedAt: $createdAt, DiffHours: ${difference.inHours}',
      );
      return difference.inHours < 24;
    }

    // Default to false for unknown roles
    return false;
  }

  bool hasRole(List<String> allowedRoles) {
    final role = _user?['role'] as String?;
    if (role == null) return false;
    if (allowedRoles.contains('all')) return true;
    return allowedRoles.contains(role);
  }
}
