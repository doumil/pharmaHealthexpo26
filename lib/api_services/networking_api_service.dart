// lib/api_services/networking_api_service.dart

import 'dart:convert';
import 'api_client.dart';
// 💡 إستيراد الـ Config الجلوبال الموحد
import 'package:pharma_health_expo/global/app_config.dart';
import 'package:pharma_health_expo/services/fr_to_en_translator.dart';
import '../model/exposant_networking_model.dart';
import '../model/commerciaux_model.dart';

class NetworkingApiService {
  // 🆔 تعويض الرقم المجمّد بـ المتغير الديناميكي من الـ Config وتحويله لـ int
  static final int currentEditionId = int.tryParse(AppConfig.editionId) ?? 1133;

  /// Fetch Exhibitors
  Future<List<ExposantNetworking>> getNetworkingExhibitors(String userToken) async {
    try {
      ApiClient.setAccessToken(userToken);
      final response = await ApiClient.get('/networking/edition/$currentEditionId', requireAuth: true);
      if (response.statusCode == 200) {
        final Map<String, dynamic> decodedData = json.decode(response.body);
        if (decodedData.containsKey('exposants') && decodedData['exposants'] is List) {
          final List<dynamic> rawList = decodedData['exposants'];
          final dynamic translated = await FrToEnTranslator.translateJson(rawList);
          final List<dynamic> list = translated is List ? translated : rawList;
          return list.map((item) => ExposantNetworking.fromJson(item)).toList();
        }
      }
      return [];
    } catch (e) {
      print('DEBUG: [NetworkingApiService] getNetworkingExhibitors Error: $e');
      return [];
    }
  }

  /// Fetch Commercials
  Future<List<CommerciauxClass>> getCommerciaux(String userToken, int exposantId) async {
    try {
      ApiClient.setAccessToken(userToken);
      final String endpoint = '/networking/edition/$currentEditionId/exposant/$exposantId';
      final response = await ApiClient.get(endpoint, requireAuth: true);
      if (response.statusCode == 200) {
        final dynamic decodedData = json.decode(response.body);
        final List<dynamic> rawList = (decodedData is List)
            ? decodedData
            : (decodedData['commerciaux'] is List ? decodedData['commerciaux'] : []);
        final dynamic translated = await FrToEnTranslator.translateJson(rawList);
        final List<dynamic> list = translated is List ? translated : rawList;
        return list.map((item) => CommerciauxClass.fromJson(item)).toList();
      }
      throw Exception("Server Error");
    } catch (e) {
      print('DEBUG: [NetworkingApiService] getCommerciaux Error: $e');
      throw Exception("Could not load commercials.");
    }
  }

  /// REAL BOOKING CALL
  /// Body settings: creneauid, startcreneau, endcreneau
  Future<bool> bookMeeting(String token, Creneau slot) async {
    try {
      ApiClient.setAccessToken(token);

      final Map<String, dynamic> body = {
        'creneauid': slot.id,
        'startcreneau': slot.debut,
        'endcreneau': slot.fin,
      };

      print("DEBUG: Final Booking Payload: $body");

      final response = await ApiClient.post(
        '/networking/creneau',
        body,
        requireAuth: true,
      );

      print("DEBUG: API Response Code: ${response.statusCode}");
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      print("DEBUG: Booking Exception: $e");
      return false;
    }
  }
}