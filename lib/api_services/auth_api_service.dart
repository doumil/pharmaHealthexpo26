// lib/services/auth_api_service.dart

import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pharma_health_expo/model/user_model.dart';
import '../global/app_config.dart';
import '../services/fr_to_en_translator.dart';
import 'notification_api_service.dart';

class AuthApiService {
  // 🌐 اعتماد الروابط والمتغيرات بـ الجلوبال ديريكت
  static final String _baseUrl = "${AppConfig.baseUrl}/api";
  static String get _editionId => AppConfig.editionId;
  static final String _apiKey = AppConfig.apiKey;

  // -------------------------------------------------------------------------
  // STEP 1: Send Verification Code to Gmail
  // -------------------------------------------------------------------------
  Future sendVerificationCode(String email) async {
    final Uri uri = Uri.parse('$_baseUrl/event/edition/$_editionId/sendVerificationCode/AppMobile');

    try {
      print('DEBUG: Step 1 Request to: $uri');
      final response = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'X-Api-Key': _apiKey,
        },
        body: jsonEncode({'email': email}),
      );

      final Map<String, dynamic> responseData = json.decode(response.body);

      if (response.statusCode == 200 && responseData['status'] == 'success') {
        final String msg = responseData['message'] != null
            ? await FrToEnTranslator.t(responseData['message'].toString())
            : 'Code sent successfully.';
        return {
          'success': true,
          'message': msg,
        };
      } else {
        final String msg = responseData['message'] != null
            ? await FrToEnTranslator.t(responseData['message'].toString())
            : 'Failed to send code.';
        return {
          'success': false,
          'message': msg,
        };
      }
    } catch (e) {
      print('DEBUG: Step 1 Exception: $e');
      return {'success': false, 'message': 'Network error in Step 1.'};
    }
  }

  // -------------------------------------------------------------------------
  // STEP 2: Verify Code -> Get Small Token ($2y$12...)
  // -------------------------------------------------------------------------
  Future verifyCode(String email, String code) async {
    final Uri uri = Uri.parse('$_baseUrl/verifyVerificationCode/AppMobile');

    try {
      print('DEBUG: Step 2 Request to: $uri');
      final response = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'X-Api-Key': _apiKey,
        },
        body: jsonEncode({
          'email': email,
          'verification_code': code,
          'editionId': int.tryParse(_editionId),
        }),
      );

      final Map<String, dynamic> responseData = json.decode(response.body);

      if (response.statusCode == 200 && responseData['status'] == 'success') {
        String smallToken = responseData['user']['token'];
        String qrCodeXml = responseData['order'] != null ? responseData['order']['qrcode'] : "";

        print("DEBUG: Step 2 Success. Small Token: $smallToken");

        return await _getFinalFullToken(smallToken, responseData['user'], qrCodeXml);
      } else {
        final String msg = responseData['message'] != null
            ? await FrToEnTranslator.t(responseData['message'].toString())
            : 'Invalid code.';
        return {
          'success': false,
          'message': msg,
        };
      }
    } catch (e) {
      print('DEBUG: Step 2 Exception: $e');
      return {'success': false, 'message': 'Verification failed (Step 2).'};
    }
  }

  // -------------------------------------------------------------------------
  // STEP 3: Exchange Small Token for Full Token (JWT) via GET
  // -------------------------------------------------------------------------
  Future _getFinalFullToken(String smallToken, Map<String, dynamic> userMap, String qrCode) async {
    final String encodedToken = Uri.encodeComponent(smallToken.trim());

    // 💡 استخدام الرابط المركزي من AppConfig
    final String url = '${AppConfig.baseUrl}/api/login/link?tokenus=$encodedToken';
    final Uri uri = Uri.parse(url);

    try {
      print("DEBUG: Requesting Step 3 (GET) -> $url");

      final response = await http.get(
        uri,
        headers: {
          'Accept': 'application/json',
          'X-Api-Key': _apiKey,
        },
      );

      print("DEBUG: Step 3 Response Code: ${response.statusCode}");
      print("DEBUG: Step 3 Response Body: ${response.body}");

      if (response.statusCode == 200) {
        final Map<String, dynamic> linkData = json.decode(response.body);

        if (linkData.containsKey('token')) {
          String fullJwtToken = linkData['token'];

          final dynamic translatedUser = await FrToEnTranslator.translateJson(userMap);
          final Map<String, dynamic> finalUserMap = translatedUser is Map<String, dynamic>
              ? translatedUser
              : Map<String, dynamic>.from(userMap);

          finalUserMap['token'] = fullJwtToken;
          final User user = User.fromJson(finalUserMap);

          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('authToken', fullJwtToken);
          await prefs.setString('currentUserJson', jsonEncode(finalUserMap));
          await prefs.setString('qrCodeXml', qrCode);

          // 🚀 إرسال وتخزين FCM Token للسيرفر أوتوماتيكياً بعد نجاح الدخول
          await NotificationApiService.initAndSendFcmToken();

          return {
            'success': true,
            'user': user,
            'token': fullJwtToken,
          };
        }
      }

      return {
        'success': false,
        'message': 'Full token exchange failed (Error ${response.statusCode}).',
      };
    } catch (e) {
      print("DEBUG: Step 3 Exception: $e");
      return {'success': false, 'message': 'Connection error in final step.'};
    }
  }

  Future forgetPassword(String email) async {
    return await sendVerificationCode(email);
  }
}