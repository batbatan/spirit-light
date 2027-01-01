import 'dart:convert';
import 'dart:ui';

import 'package:http/http.dart' as http;

class SiteApi {
  SiteApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://duhovnasvetlina.com',
  );

  static const supportedLocales = {'bg', 'en', 'de', 'es', 'ru'};
  static const localeOverride = String.fromEnvironment('APP_LOCALE');

  static String get locale {
    final override = localeOverride.toLowerCase();
    if (supportedLocales.contains(override)) return override;

    final systemLocale = PlatformDispatcher.instance.locale.languageCode;
    return supportedLocales.contains(systemLocale) ? systemLocale : 'bg';
  }

  Future<Map<String, dynamic>> getData(
    String path, {
    Map<String, String> query = const {},
  }) async {
    final normalizedBase = baseUrl.replaceFirst(RegExp(r'/+$'), '');
    final uri = Uri.parse('$normalizedBase/api/v1/$path')
        .replace(queryParameters: {...query, 'locale': locale});
    final response = await _client
        .get(
          uri,
          headers: {'Accept': 'application/json', 'Accept-Language': locale},
        )
        .timeout(const Duration(seconds: 18));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw SiteApiException('Сървърът върна код ${response.statusCode}.');
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const SiteApiException('Получените данни са невалидни.');
    }
    return decoded;
  }

  Future<void> registerDevice(Map<String, dynamic> body) async {
    final normalizedBase = baseUrl.replaceFirst(RegExp(r'/+$'), '');
    final uri = Uri.parse('$normalizedBase/api/v1/mobile/devices');
    final response = await _client
        .post(
          uri,
          headers: {
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 18));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw SiteApiException(
        'Неуспешна регистрация на устройството (${response.statusCode}).',
      );
    }
  }

  Future<void> submitFeedback({
    required String email,
    required String message,
    String? name,
  }) async {
    final normalizedBase = baseUrl.replaceFirst(RegExp(r'/+$'), '');
    final uri = Uri.parse('$normalizedBase/api/v1/mobile/feedback');
    final response = await _client
        .post(
          uri,
          headers: {
            'Accept': 'application/json',
            'Accept-Language': locale,
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'name': name?.trim().isEmpty == true ? null : name?.trim(),
            'email': email.trim(),
            'message': message.trim(),
            'locale': locale,
            'website': '',
          }),
        )
        .timeout(const Duration(seconds: 18));

    if (response.statusCode == 429) {
      throw const SiteApiException(
        'Изпрати няколко съобщения съвсем скоро. Опитай отново след малко.',
      );
    }
    if (response.statusCode == 422) {
      throw const SiteApiException(
        'Провери имейл адреса и дали съобщението е поне 10 знака.',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw SiteApiException(
        'Съобщението не беше изпратено (${response.statusCode}). Опитай отново.',
      );
    }
  }
}

class SiteApiException implements Exception {
  const SiteApiException(this.message);

  final String message;

  @override
  String toString() => message;
}
