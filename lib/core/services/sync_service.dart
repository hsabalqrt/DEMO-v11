import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'package:drift/drift.dart' as drift;
import 'package:drift/drift.dart'; // For OrderingTerm
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import '../database/app_database.dart';
import '../providers/database_provider.dart';
import '../constants/api_constants.dart';
import 'auth_service.dart';

final syncServiceProvider = Provider<SyncService>((ref) {
  return SyncService(
    ref.watch(appDatabaseProvider),
    ref.watch(authServiceProvider),
  );
});

class SyncService {
  final AppDatabase _db;
  final AuthService _authService;

  static const String _baseUrl = ApiConstants.baseUrl;

  Timer? _timer;
  bool _isSyncing = false;
  bool _autoSyncEnabled = true;

  SyncService(this._db, this._authService) {
    _startSyncTimer();
  }

  void _startSyncTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(minutes: 1), (timer) {
      if (_autoSyncEnabled) {
        syncPendingItems();
      }
    });
  }

  void enableAutoSync() {
    _autoSyncEnabled = true;
  }

  void disableAutoSync() {
    _autoSyncEnabled = false;
  }

  bool get isAutoSyncEnabled => _autoSyncEnabled;

  Future<void> syncPendingItems() async {
    if (_isSyncing) return;
    _isSyncing = true;

    try {
      // Get pending items from SyncQueue
      final pendingItems =
          await (_db.select(_db.syncQueue)
                ..where((tbl) => tbl.status.equals('pending'))
                ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
              .get();

      for (final item in pendingItems) {
        bool success = false;
        try {
          success = await _processSyncItem(item);
        } catch (e) {
          print('Error processing sync item ${item.id}: $e');
        }

        if (success) {
          // Mark as completed or delete
          await (_db.delete(
            _db.syncQueue,
          )..where((t) => t.id.equals(item.id))).go();
        } else {
          // Increment retry count or mark as failed
          await (_db.update(
            _db.syncQueue,
          )..where((t) => t.id.equals(item.id))).write(
            SyncQueueCompanion(
              retryCount: drift.Value(item.retryCount + 1),
              // status: drift.Value('failed'), // Optionally mark as failed after N retries
            ),
          );
        }
      }
    } finally {
      _isSyncing = false;
    }
  }

  Future<bool> _processSyncItem(SyncQueueData item) async {
    print(
      'Processing sync item: ${item.entity} - ${item.operation} (ID: ${item.id})',
    );
    final token = await _authService.getToken();
    if (token == null) {
      print('Sync skipped: No auth token');
      return false;
    }

    final url = Uri.parse('$_baseUrl/${item.entity}');
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
    };

    http.Response response;

    switch (item.operation) {
      case 'insert':
        // Handle file uploads before sending payload
        var payloadMap = jsonDecode(item.payload ?? '{}');

        // Resolve Foreign Keys (Local ID -> Remote ID)
        if (item.entity == 'client_employees') {
          final localClientId = payloadMap['client_id'];
          print(
            'DEBUG: Resolving client_id for employee. Local ID: $localClientId',
          );

          if (localClientId != null && localClientId is int) {
            final remoteClientId = await _getRemoteId('clients', localClientId);
            print('DEBUG: Found Remote Client ID: $remoteClientId');

            if (remoteClientId != null) {
              payloadMap['client_id'] = remoteClientId;
            } else {
              print(
                'Sync Skipped: Remote Client ID not found for employee (Local Client ID: $localClientId)',
              );
              return false; // Retry later when client is synced
            }
          } else {
            print('DEBUG: localClientId is null or not int: $localClientId');
          }
        }

        // Resolve Foreign Keys for Inventory Distributions
        if (item.entity == 'inventory_distributions') {
          // Resolve Client ID
          final localClientId = payloadMap['client_id'];
          if (localClientId != null && localClientId is int) {
            final remoteClientId = await _getRemoteId('clients', localClientId);
            if (remoteClientId != null) {
              payloadMap['client_id'] = remoteClientId;
            } else {
              print(
                'Sync Skipped: Remote Client ID not found (Local: $localClientId)',
              );
              return false;
            }
          }

          // Resolve Item ID
          final localItemId = payloadMap['item_id'];
          if (localItemId != null && localItemId is int) {
            final remoteItemId = await _getRemoteId('items', localItemId);
            if (remoteItemId != null) {
              payloadMap['item_id'] = remoteItemId;
            } else {
              print(
                'Sync Skipped: Remote Item ID not found (Local: $localItemId)',
              );
              return false;
            }
          }

          // Resolve Marketer ID (User)
          final localMarketerId = payloadMap['marketer_id'];
          if (localMarketerId != null && localMarketerId is int) {
            final remoteMarketerId = await _getRemoteId(
              'users',
              localMarketerId,
            );
            if (remoteMarketerId != null) {
              payloadMap['marketer_id'] = remoteMarketerId;
            } else {
              print(
                'Sync Skipped: Remote Marketer ID not found (Local: $localMarketerId)',
              );
              return false;
            }
          }
        }

        payloadMap = await _handleFileUploads(payloadMap, item.entity);
        final processedPayload = jsonEncode(payloadMap);

        response = await http.post(
          url,
          headers: headers,
          body: processedPayload,
        );
        if (response.statusCode >= 200 && response.statusCode < 300) {
          // Success! Parse ID and update local record
          print('Insert success: ${response.body}');
          try {
            final responseData = jsonDecode(response.body);
            // Try multiple paths for ID
            var remoteId = responseData['data']?['id'];
            if (remoteId == null && responseData['data'] is Map) {
              // Check if it's nested under entity name (e.g. data['client']['id'])
              final entityData =
                  responseData['data'][item.entity.substring(
                    0,
                    item.entity.length - 1,
                  )]; // client from clients
              if (entityData != null && entityData is Map) {
                remoteId = entityData['id'];
              }
            }
            if (remoteId == null) {
              remoteId = responseData['id']; // Check root
            }
            final payloadMap = jsonDecode(item.payload ?? '{}');
            final localId = payloadMap['id'];

            if (remoteId != null && localId != null) {
              await _updateLocalRemoteId(item.entity, localId, remoteId);
              // Update local paths with server paths (from payloadMap)
              await _updateLocalPaths(item.entity, localId, payloadMap);
            } else {
              print(
                'Insert warning: remoteId ($remoteId) or localId ($localId) is null',
              );
            }
          } catch (e) {
            print('Error updating remote ID: $e');
          }
        } else {
          print('Insert failed: ${response.statusCode} - ${response.body}');
        }
        break;
      case 'update':
        // Handle file uploads for update as well
        var payloadMap = jsonDecode(item.payload ?? '{}');
        payloadMap = await _handleFileUploads(payloadMap, item.entity);
        final processedPayload = jsonEncode(payloadMap);

        final localId = payloadMap['id'];

        // We need the remote ID for the URL
        int? remoteId = await _getRemoteId(item.entity, localId);

        if (remoteId == null) {
          print(
            'Sync Error: No remote ID found for update (Local ID: $localId, Entity: ${item.entity})',
          );
          return false;
        }

        final updateUrl = Uri.parse('$_baseUrl/${item.entity}/$remoteId');
        response = await http.put(
          updateUrl,
          headers: headers,
          body: processedPayload,
        );

        if (response.statusCode >= 200 && response.statusCode < 300) {
          // Update local paths with server paths
          await _updateLocalPaths(item.entity, localId, payloadMap);
        }
        break;
      case 'delete':
        final payloadMap = jsonDecode(item.payload ?? '{}');
        final localId = payloadMap['id'];

        int? remoteId = payloadMap['remote_id'];
        if (remoteId == null) {
          remoteId = await _getRemoteId(item.entity, localId);
        }

        if (remoteId == null) {
          print(
            'Sync Error: No remote ID found for delete (Local ID: $localId)',
          );
          return true;
        }

        final deleteUrl = Uri.parse('$_baseUrl/${item.entity}/$remoteId');
        response = await http.delete(deleteUrl, headers: headers);
        break;
      default:
        print('Sync Error: Unknown operation ${item.operation}');
        return false;
    }

    print(
      'Sync Response (${item.operation} ${item.entity}): ${response.statusCode}',
    );
    if (response.statusCode >= 300) {
      print('Sync Error Body: ${response.body}');
      throw Exception('Sync failed: ${response.statusCode} - ${response.body}');
    }

    return response.statusCode >= 200 && response.statusCode < 300;
  }

  Future<void> _updateLocalRemoteId(
    String entity,
    int localId,
    int remoteId,
  ) async {
    switch (entity) {
      case 'clients':
        await (_db.update(_db.clients)..where((t) => t.id.equals(localId)))
            .write(ClientsCompanion(remoteId: drift.Value(remoteId)));
        break;
      case 'client_employees':
        await (_db.update(_db.clientEmployees)
              ..where((t) => t.id.equals(localId)))
            .write(ClientEmployeesCompanion(remoteId: drift.Value(remoteId)));
        break;
      case 'branches':
        await (_db.update(_db.branches)..where((t) => t.id.equals(localId)))
            .write(BranchesCompanion(remoteId: drift.Value(remoteId)));
        break;
      case 'items':
        await (_db.update(_db.items)..where((t) => t.id.equals(localId))).write(
          ItemsCompanion(remoteId: drift.Value(remoteId)),
        );
        break;
      case 'users':
        await (_db.update(_db.users)..where((t) => t.id.equals(localId))).write(
          UsersCompanion(remoteId: drift.Value(remoteId)),
        );
        break;
    }
  }

  Future<int?> _getRemoteId(String entity, int localId) async {
    switch (entity) {
      case 'clients':
        final item = await (_db.select(
          _db.clients,
        )..where((t) => t.id.equals(localId))).getSingleOrNull();
        return item?.remoteId;
      case 'client_employees':
        final item = await (_db.select(
          _db.clientEmployees,
        )..where((t) => t.id.equals(localId))).getSingleOrNull();
        return item?.remoteId;
      case 'branches':
        final item = await (_db.select(
          _db.branches,
        )..where((t) => t.id.equals(localId))).getSingleOrNull();
        return item?.remoteId;
      case 'items':
        final item = await (_db.select(
          _db.items,
        )..where((t) => t.id.equals(localId))).getSingleOrNull();
        return item?.remoteId;
      case 'users':
        final item = await (_db.select(
          _db.users,
        )..where((t) => t.id.equals(localId))).getSingleOrNull();
        return item?.remoteId;
    }
    return null;
  }

  // Helper to queue an item
  Future<void> queueOperation(
    String entity,
    String operation,
    Map<String, dynamic> data,
  ) async {
    await _db
        .into(_db.syncQueue)
        .insert(
          SyncQueueCompanion.insert(
            id: DateTime.now().millisecondsSinceEpoch
                .toString(), // Simple ID generation
            entity: entity,
            operation: operation,
            payload: drift.Value(jsonEncode(data)),
            status: drift.Value('pending'),
          ),
        );

    // Trigger sync immediately if auto-sync is on
    if (_autoSyncEnabled) {
      syncPendingItems();
    }
  }

  Future<void> syncAll() async {
    await pullClients();
    await pullBranches();
    await pullCities();
    await pullClassifications();
    await pullClientEmployees();
    await pullTasks();
    await pullCampaigns();
    await pullFieldReports();

    // Inventory Sync
    await pullCategories();
    await pullItems();
    await pullAssignments();
    await pullDistributions();

    await pullDistributions();
    await pullUsers();

    await syncPendingItems();
  }

  // --- Inventory Pull Methods ---

  Future<void> pullUsers() async {
    await _pullEntity('users', (item) async {
      final remoteId = int.tryParse(item['id'].toString());
      if (remoteId == null) return;

      final existing = await (_db.select(
        _db.users,
      )..where((t) => t.remoteId.equals(remoteId))).getSingleOrNull();

      final companion = UsersCompanion(
        remoteId: drift.Value(remoteId),
        name: drift.Value(item['name'] ?? ''),
        email: drift.Value(item['email']),
        role: drift.Value(
          item['role'],
        ), // Ensure backend sends role or we infer it
      );

      if (existing != null) {
        await (_db.update(
          _db.users,
        )..where((t) => t.remoteId.equals(remoteId))).write(companion);
      } else {
        await _db.into(_db.users).insert(companion);
      }
    });
  }

  Future<void> pullCategories() async {
    await _pullEntity('categories', (item) async {
      final remoteId = int.tryParse(item['id'].toString());
      if (remoteId == null) return;

      final existing = await (_db.select(
        _db.categories,
      )..where((t) => t.remoteId.equals(remoteId))).getSingleOrNull();

      final companion = CategoriesCompanion(
        remoteId: drift.Value(remoteId),
        name: drift.Value(item['name'] ?? ''),
        code: drift.Value(item['code'] ?? ''),
        description: drift.Value(item['description']),
        parentId: drift.Value(
          int.tryParse(item['parent_id']?.toString() ?? ''),
        ),
        level: drift.Value(int.tryParse(item['level']?.toString() ?? '1') ?? 1),
        status: drift.Value(item['status'] ?? 'active'),
      );

      if (existing != null) {
        await (_db.update(
          _db.categories,
        )..where((t) => t.remoteId.equals(remoteId))).write(companion);
      } else {
        await _db.into(_db.categories).insert(companion);
      }
    });
  }

  Future<void> pullItems() async {
    await _pullEntity('items', (item) async {
      final remoteId = int.tryParse(item['id'].toString());
      if (remoteId == null) return;

      final existing = await (_db.select(
        _db.items,
      )..where((t) => t.remoteId.equals(remoteId))).getSingleOrNull();

      final companion = ItemsCompanion(
        remoteId: drift.Value(remoteId),
        name: drift.Value(item['name'] ?? ''),
        code: drift.Value(item['code']),
        description: drift.Value(item['description']),
        categoryId: drift.Value(
          int.tryParse(item['category_id']?.toString() ?? ''),
        ),
        itemType: drift.Value(item['item_type'] ?? 'gift'),
        unit: drift.Value(item['unit']),
        totalStock: drift.Value(
          int.tryParse(item['total_stock']?.toString() ?? '0') ?? 0,
        ),
        status: drift.Value(item['status'] ?? 'active'),
      );

      if (existing != null) {
        await (_db.update(
          _db.items,
        )..where((t) => t.remoteId.equals(remoteId))).write(companion);
      } else {
        await _db.into(_db.items).insert(companion);
      }
    });
  }

  Future<void> pullAssignments() async {
    await _pullEntity('inventory_assignments', (item) async {
      final remoteId = int.tryParse(item['id'].toString());
      if (remoteId == null) return;

      final existing = await (_db.select(
        _db.inventoryAssignments,
      )..where((t) => t.remoteId.equals(remoteId))).getSingleOrNull();

      final companion = InventoryAssignmentsCompanion(
        remoteId: drift.Value(remoteId),
        marketerId: drift.Value(
          int.tryParse(item['marketer_id']?.toString() ?? '0') ?? 0,
        ),
        itemId: drift.Value(
          int.tryParse(item['item_id']?.toString() ?? '0') ?? 0,
        ),
        quantity: drift.Value(
          int.tryParse(item['quantity']?.toString() ?? '0') ?? 0,
        ),
        status: drift.Value(item['status'] ?? 'active'),
      );

      if (existing != null) {
        await (_db.update(
          _db.inventoryAssignments,
        )..where((t) => t.remoteId.equals(remoteId))).write(companion);
      } else {
        await _db.into(_db.inventoryAssignments).insert(companion);
      }
    });
  }

  Future<void> pullDistributions() async {
    await _pullEntity('inventory_distributions', (item) async {
      final remoteId = int.tryParse(item['id'].toString());
      if (remoteId == null) return;

      final existing = await (_db.select(
        _db.inventoryDistributions,
      )..where((t) => t.remoteId.equals(remoteId))).getSingleOrNull();

      final companion = InventoryDistributionsCompanion(
        remoteId: drift.Value(remoteId),
        marketerId: drift.Value(
          int.tryParse(item['marketer_id']?.toString() ?? '0') ?? 0,
        ),
        clientId: drift.Value(
          int.tryParse(item['client_id']?.toString() ?? '0') ?? 0,
        ),
        itemId: drift.Value(
          int.tryParse(item['item_id']?.toString() ?? '0') ?? 0,
        ),
        quantity: drift.Value(
          int.tryParse(item['quantity']?.toString() ?? '0') ?? 0,
        ),
        distributedAt: drift.Value(
          item['distributed_at'] != null
              ? DateTime.parse(item['distributed_at'])
              : DateTime.now(),
        ),
        notes: drift.Value(item['notes']),
      );

      if (existing != null) {
        await (_db.update(
          _db.inventoryDistributions,
        )..where((t) => t.remoteId.equals(remoteId))).write(companion);
      } else {
        await _db.into(_db.inventoryDistributions).insert(companion);
      }
    });
  }

  Future<void> pullClients() async {
    await _pullEntity('clients', (item) async {
      final remoteId = int.tryParse(item['id'].toString());
      if (remoteId == null) return;

      final existing = await (_db.select(
        _db.clients,
      )..where((t) => t.remoteId.equals(remoteId))).getSingleOrNull();

      final companion = ClientsCompanion(
        remoteId: drift.Value(remoteId),
        name: drift.Value(item['name'] ?? ''),
        phone: drift.Value(_parsePhone(item['phone'])),
        email: drift.Value(item['email']),
        category: drift.Value(item['category']),
        province: drift.Value(item['province']),
        district: drift.Value(item['district']),
        address: drift.Value(item['address']),
        gpsLocation: drift.Value(item['gps_location']),
        importance: drift.Value(item['importance']),
        isAgent: drift.Value(item['is_agent'] == 1 || item['is_agent'] == true),
        loyaltyLevel: drift.Value(item['loyalty_level']),
        notes: drift.Value(item['notes']),
        profileImage: drift.Value(item['profile_image']),
        images: drift.Value(
          item['images'] is List
              ? (item['images'] as List).cast<String>()
              : (item['images'] != null
                    ? List<String>.from(jsonDecode(item['images']))
                    : []),
        ),
        imagesInside: drift.Value(
          item['images_inside'] is List
              ? (item['images_inside'] as List).cast<String>()
              : (item['images_inside'] != null
                    ? List<String>.from(jsonDecode(item['images_inside']))
                    : []),
        ),
        imagesOutside: drift.Value(
          item['images_outside'] is List
              ? (item['images_outside'] as List).cast<String>()
              : (item['images_outside'] != null
                    ? List<String>.from(jsonDecode(item['images_outside']))
                    : []),
        ),
        // New Comprehensive Fields
        shopName: drift.Value(item['shop_name']),
        shopPhones: drift.Value(
          item['shop_phones'] is List
              ? (item['shop_phones'] as List).cast<String>()
              : (item['shop_phones'] != null
                    ? List<String>.from(jsonDecode(item['shop_phones']))
                    : []),
        ),
        ownerName: drift.Value(item['owner_name']),
        ownerPhones: drift.Value(
          item['owner_phones'] is List
              ? (item['owner_phones'] as List).cast<String>()
              : (item['owner_phones'] != null
                    ? List<String>.from(jsonDecode(item['owner_phones']))
                    : []),
        ),
        shopSize: drift.Value(item['shop_size']),
        technicianCount: drift.Value(
          int.tryParse(item['technician_count']?.toString() ?? ''),
        ),
        cooperationLevel: drift.Value(item['cooperation_level']),
        hasBias: drift.Value(item['has_bias'] == 1 || item['has_bias'] == true),
        biasCompanyName: drift.Value(item['bias_company_name']),
        mainSupplierName: drift.Value(item['main_supplier_name']),
        supplierSatisfactionRating: drift.Value(
          int.tryParse(item['supplier_satisfaction_rating']?.toString() ?? ''),
        ),
        competitorGoodsAvailability: drift.Value(
          item['competitor_goods_availability'],
        ),
        aljabaliGoodsAvailability: drift.Value(
          item['aljabali_goods_availability'],
        ),
        bestSellingItemAljabali: drift.Value(
          item['best_selling_item_aljabali'],
        ),
        bestSellingItemCompetitors: drift.Value(
          item['best_selling_item_competitors'],
        ),
        quantitySold: drift.Value(
          int.tryParse(item['quantity_sold']?.toString() ?? ''),
        ),
        positiveFeedback: drift.Value(item['positive_feedback']),
        negativeFeedback: drift.Value(item['negative_feedback']),
        consumerComplaints: drift.Value(item['consumer_complaints']),
        suggestionsNewParts: drift.Value(item['suggestions_new_parts']),
        suggestionsMeters: drift.Value(item['suggestions_meters']),
        suggestionsUnavailable: drift.Value(item['suggestions_unavailable']),
        suggestionsImprovement: drift.Value(item['suggestions_improvement']),
        workshopType: drift.Value(item['workshop_type']),
        installedSparePartsTypes: drift.Value(
          item['installed_spare_parts_types'] is List
              ? (item['installed_spare_parts_types'] as List).cast<String>()
              : (item['installed_spare_parts_types'] != null
                    ? List<String>.from(
                        jsonDecode(item['installed_spare_parts_types']),
                      )
                    : []),
        ),
        mostRequestedParts: drift.Value(item['most_requested_parts']),
        technicalNotes: drift.Value(item['technical_notes']),
        hasFlangeOils: drift.Value(
          item['has_flange_oils'] == 1 || item['has_flange_oils'] == true,
        ),
        mostUsedOilType: drift.Value(item['most_used_oil_type']),
        oilUsageReason: drift.Value(item['oil_usage_reason']),
        oilSalesIncreaseRequirements: drift.Value(
          item['oil_sales_increase_requirements'],
        ),
        opinionAljabaliOils: drift.Value(item['opinion_aljabali_oils']),
        opinionCompetitorOils: drift.Value(item['opinion_competitor_oils']),
      );

      if (existing != null) {
        await (_db.update(
          _db.clients,
        )..where((t) => t.remoteId.equals(remoteId))).write(companion);
      } else {
        await _db.into(_db.clients).insert(companion);
      }
    });
  }

  Future<void> pullFieldReports() async {
    await _pullEntity('field_reports', (item) async {
      final id = item['id']?.toString();
      if (id == null) return;

      final existing = await (_db.select(
        _db.fieldReports,
      )..where((t) => t.id.equals(id))).getSingleOrNull();

      final companion = FieldReportsCompanion(
        id: drift.Value(id),
        notes: drift.Value(item['notes']),
        location: drift.Value(item['location']),
        taskId: drift.Value(item['task_id']?.toString()),
        reporterId: drift.Value(
          int.tryParse(item['reporter_id']?.toString() ?? ''),
        ),
        photos: drift.Value(
          item['photos'] is List
              ? (item['photos'] as List).cast<String>()
              : (item['photos'] != null
                    ? List<String>.from(jsonDecode(item['photos']))
                    : []),
        ),
        syncStatus: const drift.Value('synced'),
      );

      if (existing != null) {
        await (_db.update(
          _db.fieldReports,
        )..where((t) => t.id.equals(id))).write(companion);
      } else {
        await _db.into(_db.fieldReports).insert(companion);
      }
    });
  }

  Future<void> pullTasks() async {
    await _pullEntity('tasks', (item) async {
      final id = item['id']?.toString(); // UUID should be string
      if (id == null) return;

      final existing = await (_db.select(
        _db.tasks,
      )..where((t) => t.id.equals(id))).getSingleOrNull();

      final companion = TasksCompanion(
        id: drift.Value(id),
        title: drift.Value(item['title'] ?? ''),
        description: drift.Value(item['description']),
        status: drift.Value(item['status'] ?? 'todo'),
        priority: drift.Value(item['priority'] ?? 'medium'),
        startAt: drift.Value(
          item['start_at'] != null ? DateTime.parse(item['start_at']) : null,
        ),
        dueAt: drift.Value(
          item['due_at'] != null ? DateTime.parse(item['due_at']) : null,
        ),
        location: drift.Value(item['location']),
        progressPercentage: drift.Value(
          int.tryParse(item['progress_percentage']?.toString() ?? '0') ?? 0,
        ),
        campaignId: drift.Value(
          int.tryParse(item['campaign_id']?.toString() ?? ''),
        ),
        clientId: drift.Value(
          int.tryParse(item['client_id']?.toString() ?? ''),
        ),
        assigneeId: drift.Value(
          int.tryParse(item['assignee_id']?.toString() ?? ''),
        ),
        syncStatus: const drift.Value('synced'),
      );

      if (existing != null) {
        await (_db.update(
          _db.tasks,
        )..where((t) => t.id.equals(id))).write(companion);
      } else {
        await _db.into(_db.tasks).insert(companion);
      }
    });
  }

  Future<void> pullCampaigns() async {
    await _pullEntity('campaigns', (item) async {
      final id = int.tryParse(item['id'].toString());
      if (id == null) return;

      final existing = await (_db.select(
        _db.campaigns,
      )..where((t) => t.id.equals(id))).getSingleOrNull();

      final companion = CampaignsCompanion(
        id: drift.Value(id),
        title: drift.Value(item['title'] ?? ''),
        description: drift.Value(item['description']),
        campaignType: drift.Value(item['campaign_type'] ?? 'general'),
        status: drift.Value(item['status'] ?? 'draft'),
        startDate: drift.Value(
          item['start_date'] != null
              ? DateTime.parse(item['start_date'])
              : null,
        ),
        endDate: drift.Value(
          item['end_date'] != null ? DateTime.parse(item['end_date']) : null,
        ),
        objective: drift.Value(item['objective']),
        budget: drift.Value(
          item['budget'] != null
              ? double.tryParse(item['budget'].toString()) ?? 0.0
              : 0.0,
        ),
      );

      if (existing != null) {
        await (_db.update(
          _db.campaigns,
        )..where((t) => t.id.equals(id))).write(companion);
      } else {
        await _db.into(_db.campaigns).insert(companion);
      }
    });
  }

  Future<void> pullBranches() async {
    await _pullEntity('branches', (item) async {
      final remoteId = int.tryParse(item['id'].toString());
      if (remoteId == null) return;

      final existing = await (_db.select(
        _db.branches,
      )..where((t) => t.remoteId.equals(remoteId))).getSingleOrNull();

      final companion = BranchesCompanion(
        remoteId: drift.Value(remoteId),
        name: drift.Value(item['name'] ?? ''),
        address: drift.Value(item['address']),
        phone: drift.Value(item['phone']),
        managerName: drift.Value(item['manager_name']),
      );

      if (existing != null) {
        await (_db.update(
          _db.branches,
        )..where((t) => t.remoteId.equals(remoteId))).write(companion);
      } else {
        await _db.into(_db.branches).insert(companion);
      }
    });
  }

  Future<void> pullCities() async {
    await _pullEntity('cities', (item) async {
      final remoteId = int.tryParse(item['id'].toString());
      if (remoteId == null) return;

      final existing = await (_db.select(
        _db.cities,
      )..where((t) => t.remoteId.equals(remoteId))).getSingleOrNull();

      final companion = CitiesCompanion(
        remoteId: drift.Value(remoteId),
        name: drift.Value(item['name'] ?? ''),
        governorate: drift.Value(item['governorate']),
      );

      if (existing != null) {
        await (_db.update(
          _db.cities,
        )..where((t) => t.remoteId.equals(remoteId))).write(companion);
      } else {
        await _db.into(_db.cities).insert(companion);
      }
    });
  }

  Future<void> pullClassifications() async {
    await _pullEntity('classifications', (item) async {
      final remoteId = int.tryParse(item['id'].toString());
      if (remoteId == null) return;

      final existing = await (_db.select(
        _db.classifications,
      )..where((t) => t.remoteId.equals(remoteId))).getSingleOrNull();

      final companion = ClassificationsCompanion(
        remoteId: drift.Value(remoteId),
        name: drift.Value(item['name'] ?? ''),
        type: drift.Value(item['type']),
      );

      if (existing != null) {
        await (_db.update(
          _db.classifications,
        )..where((t) => t.remoteId.equals(remoteId))).write(companion);
      } else {
        await _db.into(_db.classifications).insert(companion);
      }
    });
  }

  Future<void> pullClientEmployees() async {
    await _pullEntity('client_employees', (item) async {
      final remoteId = int.tryParse(item['id'].toString());
      if (remoteId == null) return;

      // Resolve Local Client ID from Remote Client ID
      final remoteClientId = int.tryParse(item['client_id']?.toString() ?? '0');
      if (remoteClientId == null || remoteClientId == 0) return;

      final client = await (_db.select(
        _db.clients,
      )..where((t) => t.remoteId.equals(remoteClientId))).getSingleOrNull();

      if (client == null) {
        print(
          'Skipping employee pull: Local client not found for remote client ID $remoteClientId',
        );
        return;
      }

      final existing = await (_db.select(
        _db.clientEmployees,
      )..where((t) => t.remoteId.equals(remoteId))).getSingleOrNull();

      final companion = ClientEmployeesCompanion(
        remoteId: drift.Value(remoteId),
        clientId: drift.Value(client.id), // Use Local Client ID
        name: drift.Value(item['name'] ?? ''),
        phone: drift.Value(
          item['phone'] is List
              ? (item['phone'] as List).join(', ')
              : item['phone']?.toString(),
        ),
        role: drift.Value(item['role']),
        isDecisionMaker: drift.Value(
          item['is_decision_maker'] == 1 || item['is_decision_maker'] == true,
        ),
        notes: drift.Value(item['notes']),
      );

      if (existing != null) {
        await (_db.update(
          _db.clientEmployees,
        )..where((t) => t.remoteId.equals(remoteId))).write(companion);
      } else {
        await _db.into(_db.clientEmployees).insert(companion);
      }
    });
  }

  Future<void> _pullEntity(
    String entity,
    Future<void> Function(Map<String, dynamic>) upsert,
  ) async {
    try {
      final token = await _authService.getToken();
      if (token == null) {
        print('Pull $entity skipped: No auth token');
        return;
      }

      final url = Uri.parse(
        '$_baseUrl/sync/pull',
      ); // Use the generic pull endpoint
      final response = await http.get(
        url.replace(
          queryParameters: {'entities[]': entity},
        ), // Pass entity as array
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        final List<dynamic> data = responseData['data'][entity] ?? [];

        for (final item in data) {
          await upsert(item);
        }
        print('Pull $entity successful: ${data.length} items synced.');
      } else {
        print('Pull $entity failed: ${response.statusCode}');
        print('Response length: ${response.body.length}');
        if (response.body.length > 100) {
          print('Response start: ${response.body.substring(0, 100)}');
          print(
            'Response end: ${response.body.substring(response.body.length - 100)}',
          );
        } else {
          print('Response body: ${response.body}');
        }
      }
    } catch (e) {
      print('Pull $entity error: $e');
    }
  }

  Future<Map<String, dynamic>> _handleFileUploads(
    Map<String, dynamic> payload,
    String entity,
  ) async {
    final newPayload = Map<String, dynamic>.from(payload);

    // Determine base naming components
    String safeName = 'unknown';
    final now = DateTime.now();
    // Format date as DD-MM-YYYY
    String date =
        '${now.day.toString().padLeft(2, '0')}-${now.month.toString().padLeft(2, '0')}-${now.year}';

    if (entity == 'clients') {
      final name = payload['name']?.toString() ?? 'unknown';
      // Sanitize name: remove everything except a-z, A-Z, 0-9, and _
      safeName = name
          .replaceAll(
            RegExp(r'[^\w\s\u0600-\u06FF]'),
            '',
          ) // Remove non-word chars (allow Arabic)
          .trim()
          .replaceAll(RegExp(r'\s+'), '_');

      // If name became empty (e.g. was all Arabic), use a generic name with timestamp
      if (safeName.isEmpty) {
        safeName = 'client_${DateTime.now().millisecondsSinceEpoch}';
      }
    } else if (entity == 'field_reports') {
      safeName = 'report_${payload['id'] ?? 'new'}';
    }

    // Check profile_image (Clients)
    if (newPayload.containsKey('profile_image') &&
        newPayload['profile_image'] != null) {
      final path = newPayload['profile_image'] as String;
      if (path.isNotEmpty &&
          !path.startsWith('http') &&
          File(path).existsSync()) {
        final ext = path.split('.').last;
        final filename = '${safeName}_${date}_profile.$ext';
        // Align with Filament: clients/{DD-MM-YYYY}_{name}/profiles
        final folder = 'clients/${date}_$safeName/profiles';
        print('Uploading profile to: $folder');

        final serverPath = await _uploadFile(path, folder, filename);
        if (serverPath != null) {
          newPayload['profile_image'] = serverPath;
        }
      }
    }

    // Check images list (Clients - General Gallery)
    if (newPayload.containsKey('images') && newPayload['images'] != null) {
      final images = newPayload['images'];
      if (images is List) {
        final newImages = <String>[];
        int index = 1;
        for (final img in images) {
          final path = img as String;
          if (path.isNotEmpty &&
              !path.startsWith('http') &&
              File(path).existsSync()) {
            final ext = path.split('.').last;
            final timestamp = DateTime.now().millisecondsSinceEpoch;
            final filename =
                '${safeName}_${date}_gallery_${timestamp}_$index.$ext';
            // Align with Filament: clients/{DD-MM-YYYY}_{name}/galleries
            final folder = 'clients/${date}_$safeName/galleries';

            final serverPath = await _uploadFile(path, folder, filename);
            if (serverPath != null) {
              newImages.add(serverPath);
            } else {
              newImages.add(path); // Keep original if upload fails?
            }
            index++;
          } else {
            newImages.add(path);
          }
        }
        newPayload['images'] = newImages;
      }
    }

    // Check images_inside list (Clients - Inside Shop)
    if (newPayload.containsKey('images_inside') &&
        newPayload['images_inside'] != null) {
      final images = newPayload['images_inside'];
      if (images is List) {
        final newImages = <String>[];
        int index = 1;
        for (final img in images) {
          final path = img as String;
          if (path.isNotEmpty &&
              !path.startsWith('http') &&
              File(path).existsSync()) {
            final ext = path.split('.').last;
            final timestamp = DateTime.now().millisecondsSinceEpoch;
            final filename =
                '${safeName}_${date}_inside_${timestamp}_$index.$ext';
            // Align with Filament: clients/{DD-MM-YYYY}_{name}/galleries/inside
            final folder = 'clients/${date}_$safeName/galleries/inside';

            final serverPath = await _uploadFile(path, folder, filename);
            if (serverPath != null) {
              newImages.add(serverPath);
            } else {
              newImages.add(path);
            }
            index++;
          } else {
            newImages.add(path);
          }
        }
        newPayload['images_inside'] = newImages;
      }
    }

    // Check images_outside list (Clients - Outside Shop)
    if (newPayload.containsKey('images_outside') &&
        newPayload['images_outside'] != null) {
      final images = newPayload['images_outside'];
      if (images is List) {
        final newImages = <String>[];
        int index = 1;
        for (final img in images) {
          final path = img as String;
          if (path.isNotEmpty &&
              !path.startsWith('http') &&
              File(path).existsSync()) {
            final ext = path.split('.').last;
            final timestamp = DateTime.now().millisecondsSinceEpoch;
            final filename =
                '${safeName}_${date}_outside_${timestamp}_$index.$ext';
            // Align with Filament: clients/{DD-MM-YYYY}_{name}/galleries/outside
            final folder = 'clients/${date}_$safeName/galleries/outside';

            final serverPath = await _uploadFile(path, folder, filename);
            if (serverPath != null) {
              newImages.add(serverPath);
            } else {
              newImages.add(path);
            }
            index++;
          } else {
            newImages.add(path);
          }
        }
        newPayload['images_outside'] = newImages;
      }
    }

    // Check photos list (Field Reports)
    if (newPayload.containsKey('photos') && newPayload['photos'] != null) {
      final photos = newPayload['photos'];
      if (photos is List) {
        final newPhotos = <String>[];
        int index = 1;
        for (final img in photos) {
          final path = img as String;
          if (path.isNotEmpty &&
              !path.startsWith('http') &&
              File(path).existsSync()) {
            final ext = path.split('.').last;
            final timestamp = DateTime.now().millisecondsSinceEpoch;
            final filename =
                '${safeName}_${date}_photo_${timestamp}_$index.$ext';
            final folder = 'field_reports/${date}_$safeName';

            final serverPath = await _uploadFile(path, folder, filename);
            if (serverPath != null) {
              newPhotos.add(serverPath);
            } else {
              newPhotos.add(path);
            }
            index++;
          } else {
            newPhotos.add(path);
          }
        }
        newPayload['photos'] = newPhotos;
      }
    }

    return newPayload;
  }

  Future<String?> _uploadFile(
    String localPath,
    String folder, [
    String? filename,
  ]) async {
    try {
      final token = await _authService.getToken();
      if (token == null) return null;

      final uri = Uri.parse('$_baseUrl/upload');
      final request = http.MultipartRequest('POST', uri);
      request.headers['Authorization'] = 'Bearer $token';
      request.headers['Accept'] = 'application/json';

      request.files.add(await http.MultipartFile.fromPath('file', localPath));
      request.fields['folder'] = folder;
      if (filename != null) {
        request.fields['filename'] = filename;
      }

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print('Upload successful: ${data['path']}');
        return data['path']; // Server returns relative path
      } else {
        print('Upload failed: ${response.statusCode} - ${response.body}');
        return null;
      }
    } catch (e) {
      print('Upload error: $e');
      return null;
    }
  }

  Future<void> _updateLocalPaths(
    String entity,
    int localId,
    Map<String, dynamic> payload,
  ) async {
    if (entity != 'clients') return; // Only clients have images for now

    final companion = ClientsCompanion(
      profileImage: payload.containsKey('profile_image')
          ? drift.Value(payload['profile_image'])
          : const drift.Value.absent(),
      images: payload.containsKey('images')
          ? drift.Value((payload['images'] as List).cast<String>())
          : const drift.Value.absent(),
    );

    await (_db.update(
      _db.clients,
    )..where((t) => t.id.equals(localId))).write(companion);
  }

  List<String>? _parsePhone(dynamic rawPhone) {
    if (rawPhone == null) return null;

    if (rawPhone is List) {
      return rawPhone
          .expand((e) {
            final str = e.toString();
            // If the element itself is a JSON array string
            if (str.trim().startsWith('[')) {
              try {
                final decoded = jsonDecode(str);
                if (decoded is List) {
                  return decoded
                      .map(
                        (d) =>
                            d.toString().replaceAll(RegExp(r'[\\\[\]"]'), ''),
                      )
                      .toList();
                }
              } catch (_) {}
            }
            // Sanitize the string directly
            return [str.replaceAll(RegExp(r'[\\\[\]"]'), '')];
          })
          .cast<String>()
          .toList();
    }

    if (rawPhone is String) {
      String p = rawPhone.trim();

      // Attempt to decode JSON recursively
      if (p.startsWith('[') || p.startsWith('"')) {
        try {
          final decoded = jsonDecode(p);
          return _parsePhone(decoded);
        } catch (_) {
          // Decoding failed, treat as raw string
        }
      }

      // Clean up artifacts like `["` or `"]` or `\`
      // Remove backslashes, brackets, quotes
      p = p.replaceAll(RegExp(r'[\\\[\]"]'), '');

      if (p.isEmpty) return [];
      return [p];
    }

    return [rawPhone.toString()];
  }
}
