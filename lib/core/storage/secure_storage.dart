import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../constants/app_constants.dart';

class SecureStorage {
  static final SecureStorage _instance = SecureStorage._internal();
  factory SecureStorage() => _instance;
  SecureStorage._internal();

  final FlutterSecureStorage _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );

  // Access Token
  Future<void> saveAccessToken(String token) async {
    await _storage.write(key: AppConstants.keyAccessToken, value: token);
  }

  Future<String?> getAccessToken() async {
    return await _storage.read(key: AppConstants.keyAccessToken);
  }

  // Refresh Token
  Future<void> saveRefreshToken(String token) async {
    await _storage.write(key: AppConstants.keyRefreshToken, value: token);
  }

  Future<String?> getRefreshToken() async {
    return await _storage.read(key: AppConstants.keyRefreshToken);
  }

  // User ID
  Future<void> saveUserId(String userId) async {
    await _storage.write(key: AppConstants.keyUserId, value: userId);
  }

  Future<String?> getUserId() async {
    return await _storage.read(key: AppConstants.keyUserId);
  }

  // Phone Number
  Future<void> savePhoneNumber(String phone) async {
    await _storage.write(key: AppConstants.keyPhoneNumber, value: phone);
  }

  Future<String?> getPhoneNumber() async {
    return await _storage.read(key: AppConstants.keyPhoneNumber);
  }

  // Current Brand ID
  Future<void> saveCurrentBrandId(String brandId) async {
    await _storage.write(key: AppConstants.keyCurrentBrandId, value: brandId);
  }

  Future<String?> getCurrentBrandId() async {
    return await _storage.read(key: AppConstants.keyCurrentBrandId);
  }

  // Auth Check
  Future<bool> isAuthenticated() async {
    final token = await getAccessToken();
    return token != null && token.isNotEmpty;
  }

  // Clear All
  Future<void> clearAll() async {
    await _storage.deleteAll();
  }

  // Clear Auth
  Future<void> clearAuth() async {
    await _storage.delete(key: AppConstants.keyAccessToken);
    await _storage.delete(key: AppConstants.keyRefreshToken);
    await _storage.delete(key: AppConstants.keyUserId);
  }

  // Content Plans (Workaround until backend implements /content-plans endpoint)
  Future<void> savePlan(String planId, Map<String, dynamic> planData) async {
    final key = 'plan_$planId';
    await _storage.write(key: key, value: jsonEncode(planData));
    
    // Update plans list
    final plansListJson = await _storage.read(key: 'plans_list');
    List<String> plansList = [];
    if (plansListJson != null) {
      plansList = List<String>.from(jsonDecode(plansListJson));
    }
    if (!plansList.contains(planId)) {
      plansList.add(planId);
      await _storage.write(key: 'plans_list', value: jsonEncode(plansList));
    }
  }

  Future<Map<String, dynamic>?> getPlan(String planId) async {
    final key = 'plan_$planId';
    final planJson = await _storage.read(key: key);
    if (planJson != null) {
      return jsonDecode(planJson);
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> getAllPlans() async {
    final plansListJson = await _storage.read(key: 'plans_list');
    if (plansListJson == null) return [];
    
    final plansList = List<String>.from(jsonDecode(plansListJson));
    final plans = <Map<String, dynamic>>[];
    
    for (final planId in plansList) {
      final plan = await getPlan(planId);
      if (plan != null) {
        plans.add(plan);
      }
    }
    
    return plans;
  }

  Future<void> deletePlan(String planId) async {
    final key = 'plan_$planId';
    await _storage.delete(key: key);
    
    // Update plans list
    final plansListJson = await _storage.read(key: 'plans_list');
    if (plansListJson != null) {
      List<String> plansList = List<String>.from(jsonDecode(plansListJson));
      plansList.remove(planId);
      await _storage.write(key: 'plans_list', value: jsonEncode(plansList));
    }
  }
}

