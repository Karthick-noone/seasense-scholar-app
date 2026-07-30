import '../config/app_config.dart';

class ApiConstants {
  static String get baseUrl => AppConfig.apiBaseUrl;
  static String get apiUrl => AppConfig.apiRootUrl;
  
  static const String apiVersion = 'v1';
  
  // Timeouts
  static const Duration connectTimeout = Duration(seconds: 30);
  static const Duration receiveTimeout = Duration(seconds: 30);
  
  // Headers
  static const String contentType = 'application/json';
  static const String authorization = 'Authorization';
  static const String bearer = 'Bearer';
  
  // Storage keys
  static const String accessToken = 'access_token';
  static const String refreshToken = 'refresh_token';
}