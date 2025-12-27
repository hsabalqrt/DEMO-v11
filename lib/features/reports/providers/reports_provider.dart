import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rxdart/rxdart.dart';
import '../../../core/extensions/client_extensions.dart';
import '../../../core/database/app_database.dart';
import '../../../core/providers/database_provider.dart';

class ReportsData {
  final int totalClients;
  final int newClients;
  final int totalReports;
  final int totalAgents;
  final double completionRate; // 0.0 to 1.0
  final List<int> weeklyVisits; // Last 7 days
  final Map<String, int> clientsByCategory;
  final Map<String, int> clientsByProvince; // New
  final Map<String, int> agentsByProvince; // New
  final Map<String, List<Client>> clientsByProvinceList; // New for analysis

  ReportsData({
    required this.totalClients,
    required this.newClients,
    required this.totalReports,
    required this.totalAgents,
    required this.completionRate,
    required this.weeklyVisits,
    required this.clientsByCategory,
    required this.clientsByProvince,
    required this.agentsByProvince,
    required this.clientsByProvinceList,
  });
}

class ReportsFilterNotifier extends Notifier<String> {
  @override
  String build() => 'all';

  void setFilter(String filter) {
    state = filter;
  }
}

final reportsFilterProvider = NotifierProvider<ReportsFilterNotifier, String>(
  ReportsFilterNotifier.new,
);

final reportsProvider = StreamProvider<ReportsData>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final filter = ref.watch(reportsFilterProvider);

  // Combine queries into a single stream for efficiency and consistency
  return Rx.combineLatest3(
    db.select(db.clients).watch(),
    db.select(db.fieldReports).watch(),
    db.select(db.tasks).watch(),
    (
      List<Client> allClients,
      List<FieldReport> allReports,
      List<Task> allTasks,
    ) {
      // 1. Filter Data based on Date
      final filteredClients = allClients.where((c) {
        if (filter == 'all') return true;
        // Re-implement date filter logic for list filtering
        final now = DateTime.now();
        DateTime startDate;
        if (filter == 'month') {
          startDate = DateTime(now.year, now.month, 1);
        } else {
          final int daysToSubtract = (now.weekday + 1) % 7;
          final startOfWeek = now.subtract(Duration(days: daysToSubtract));
          startDate = DateTime(
            startOfWeek.year,
            startOfWeek.month,
            startOfWeek.day,
          );
        }
        return c.createdAt.isAfter(startDate) ||
            c.createdAt.isAtSameMomentAs(startDate);
      }).toList();

      final filteredReports = allReports.where((r) {
        if (filter == 'all') return true;
        final now = DateTime.now();
        DateTime startDate;
        if (filter == 'month') {
          startDate = DateTime(now.year, now.month, 1);
        } else {
          final int daysToSubtract = (now.weekday + 1) % 7;
          final startOfWeek = now.subtract(Duration(days: daysToSubtract));
          startDate = DateTime(
            startOfWeek.year,
            startOfWeek.month,
            startOfWeek.day,
          );
        }
        return r.createdAt.isAfter(startDate) ||
            r.createdAt.isAtSameMomentAs(startDate);
      }).toList();

      final filteredTasks = allTasks.where((t) {
        if (filter == 'all') return true;
        final now = DateTime.now();
        DateTime startDate;
        if (filter == 'month') {
          startDate = DateTime(now.year, now.month, 1);
        } else {
          final int daysToSubtract = (now.weekday + 1) % 7;
          final startOfWeek = now.subtract(Duration(days: daysToSubtract));
          startDate = DateTime(
            startOfWeek.year,
            startOfWeek.month,
            startOfWeek.day,
          );
        }
        return t.createdAt.isAfter(startDate) ||
            t.createdAt.isAtSameMomentAs(startDate);
      }).toList();

      // 2. Calculate Client Stats
      int totalClients = 0;
      int totalAgents = 0;
      final Map<String, int> clientsByCategory = {};
      final Map<String, int> clientsByProvince = {};
      final Map<String, int> agentsByProvince = {};
      final Map<String, List<Client>> clientsByProvinceList = {};

      for (var client in filteredClients) {
        final cat = client.category ?? 'Uncategorized';
        final province = client.province ?? 'غير محدد';

        // Use the extension property for consistency
        final isAgent = client.isAgent;

        if (isAgent) {
          totalAgents++;
          agentsByProvince[province] = (agentsByProvince[province] ?? 0) + 1;
        } else {
          totalClients++;
          clientsByCategory[cat] = (clientsByCategory[cat] ?? 0) + 1;
          clientsByProvince[province] = (clientsByProvince[province] ?? 0) + 1;
        }

        // Populate list for analysis
        if (!clientsByProvinceList.containsKey(province)) {
          clientsByProvinceList[province] = [];
        }
        clientsByProvinceList[province]!.add(client);
      }

      // 3. New Clients (This Month)
      final now = DateTime.now();
      final startOfMonth = DateTime(now.year, now.month, 1);
      final newClientsCount = allClients
          .where(
            (c) =>
                c.createdAt.isAfter(startOfMonth) ||
                c.createdAt.isAtSameMomentAs(startOfMonth),
          )
          .length;

      // 4. Reports Stats
      final totalReports = filteredReports.length;

      // 5. Completion Rate
      double completionRate = 0.0;
      if (filteredTasks.isNotEmpty) {
        final completed = filteredTasks
            .where((t) => t.status == 'completed')
            .length;
        completionRate = completed / filteredTasks.length;
      }

      // 6. Weekly Visits (Last 7 days)
      final sevenDaysAgo = now.subtract(const Duration(days: 6));
      final recentReports = allReports
          .where((r) => r.createdAt.isAfter(sevenDaysAgo))
          .toList();

      List<int> weeklyVisits = List.filled(7, 0);
      for (var report in recentReports) {
        final diff = now.difference(report.createdAt).inDays;
        if (diff >= 0 && diff < 7) {
          weeklyVisits[6 - diff]++;
        }
      }

      return ReportsData(
        totalClients: totalClients,
        newClients: newClientsCount,
        totalReports: totalReports,
        totalAgents: totalAgents,
        completionRate: completionRate,
        weeklyVisits: weeklyVisits,
        clientsByCategory: clientsByCategory,
        clientsByProvince: clientsByProvince,
        agentsByProvince: agentsByProvince,
        clientsByProvinceList: clientsByProvinceList,
      );
    },
  );
});
