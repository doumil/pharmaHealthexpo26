// lib/services/fr_to_en_translator.dart

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class FrToEnTranslator {
  static const String _cacheKey = 'fr_to_en_cache_v1';
  static final Map<String, String> _memoryCache = {};
  static bool _isLoaded = false;

  static const Set<String> _ignoredKeys = {
    'id',
    'uuid',
    'token',
    'email',
    'password',
    'phone',
    'tel',
    'url',
    'link',
    'website',
    'image',
    'img',
    'logo',
    'avatar',
    'photo',
    'banner',
    'file',
    'pdf',
    'qr',
    'qrcode',
    'code',
    'status',
    'color',
    'date',
    'created_at',
    'updated_at',
    'start_date',
    'end_date',
    'time',
    'lat',
    'lng',
    'latitude',
    'longitude',
  };

  static Future<void> _ensureCacheLoaded() async {
    if (_isLoaded) return;
    _isLoaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_cacheKey);
      if (raw != null && raw.isNotEmpty) {
        final dynamic decoded = json.decode(raw);
        if (decoded is Map) {
          decoded.forEach((key, value) {
            if (key is String && value is String) {
              _memoryCache[key] = value;
            }
          });
        }
      }
    } catch (e) {
      debugPrint('FrToEnTranslator cache load error: $e');
    }
  }

  static Future<void> _saveToCache(String source, String translated) async {
    _memoryCache[source] = translated;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey, json.encode(_memoryCache));
    } catch (e) {
      debugPrint('FrToEnTranslator cache save error: $e');
    }
  }

  static bool _shouldSkipString(String value) {
    if (value.isEmpty || value.length <= 2) return true;
    if (value.startsWith('http://') || value.startsWith('https://') || value.startsWith('/')) {
      return true;
    }
    if (value.contains('@') && value.contains('.')) return true;
    if (RegExp(r'^[0-9\s\-\+\:\.\,\/]+$').hasMatch(value)) return true;
    return false;
  }

  static Future<String> t(String? text) async {
    if (text == null) return '';
    final String trimmed = text.trim();
    if (trimmed.isEmpty) return '';
    if (_shouldSkipString(trimmed)) return trimmed;

    await _ensureCacheLoaded();

    if (_memoryCache.containsKey(trimmed)) {
      return _memoryCache[trimmed]!;
    }

    try {
      final Uri uri = Uri.parse(
        'https://api.mymemory.translated.net/get?q=${Uri.encodeComponent(trimmed)}&langpair=fr|en',
      );
      final http.Response response = await http.get(uri).timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final dynamic body = json.decode(response.body);
        if (body is Map && body['responseData'] is Map) {
          final dynamic translated = body['responseData']['translatedText'];
          if (translated is String && translated.trim().isNotEmpty) {
            final String cleanResult = translated.trim();
            await _saveToCache(trimmed, cleanResult);
            return cleanResult;
          }
        }
      }
    } catch (e) {
      debugPrint('FrToEnTranslator request error: $e');
    }

    return trimmed;
  }

  static Future<dynamic> translateJson(dynamic input) async {
    if (input is String) {
      return await t(input);
    }
    if (input is List) {
      return await Future.wait(input.map((item) => translateJson(item)));
    }
    if (input is Map) {
      final Map<String, dynamic> result = {};
      for (final entry in input.entries) {
        final String key = entry.key.toString();
        if (_ignoredKeys.contains(key.toLowerCase())) {
          result[key] = entry.value;
        } else {
          result[key] = await translateJson(entry.value);
        }
      }
      return result;
    }
    return input;
  }
}