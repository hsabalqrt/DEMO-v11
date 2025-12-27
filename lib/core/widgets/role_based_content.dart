import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/permission_service.dart';

class RoleBasedContent extends ConsumerWidget {
  final Widget child;
  final List<String> allowedRoles;
  final Widget fallback;

  const RoleBasedContent({
    super.key,
    required this.child,
    required this.allowedRoles,
    this.fallback = const SizedBox.shrink(),
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final permissionService = ref.watch(permissionServiceProvider);

    if (permissionService.hasRole(allowedRoles)) {
      return child;
    }

    return fallback;
  }
}
