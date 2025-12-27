import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import '../../../core/constants/api_constants.dart';
import '../domain/campaign_model.dart';

final campaignRepositoryProvider = Provider<CampaignRepository>((ref) {
  return CampaignRepository();
});

class CampaignRepository {
  final _storage = const FlutterSecureStorage();
  final String _baseUrl = ApiConstants.baseUrl;

  Future<List<Campaign>> getCampaigns() async {
    final token = await _storage.read(key: 'auth_token');
    if (token == null) throw Exception('Not authenticated');

    final response = await http.get(
      Uri.parse('$_baseUrl/campaigns'),
      headers: {'Authorization': 'Bearer $token', 'Accept': 'application/json'},
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final List<dynamic> campaignsJson = data['data'];
      return campaignsJson.map((json) => Campaign.fromJson(json)).toList();
    } else {
      throw Exception('Failed to load campaigns: ${response.body}');
    }
  }

  Future<Campaign> getCampaign(String id) async {
    final token = await _storage.read(key: 'auth_token');
    if (token == null) throw Exception('Not authenticated');

    final response = await http.get(
      Uri.parse('$_baseUrl/campaigns/$id'),
      headers: {'Authorization': 'Bearer $token', 'Accept': 'application/json'},
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return Campaign.fromJson(data);
    } else {
      throw Exception('Failed to load campaign: ${response.body}');
    }
  }

  Future<Campaign> createCampaign(Map<String, dynamic> campaignData) async {
    final token = await _storage.read(key: 'auth_token');
    if (token == null) throw Exception('Not authenticated');

    final response = await http.post(
      Uri.parse('$_baseUrl/campaigns'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: jsonEncode(campaignData),
    );

    if (response.statusCode == 201 || response.statusCode == 200) {
      final data = jsonDecode(response.body);
      // Handle different response structures (e.g., wrapped in 'data' or direct)
      final campaignJson = data['data'] ?? data;
      return Campaign.fromJson(campaignJson);
    } else {
      throw Exception('Failed to create campaign: ${response.body}');
    }
  }
}
