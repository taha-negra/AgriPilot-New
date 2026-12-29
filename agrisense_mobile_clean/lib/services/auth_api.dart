import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/app_user.dart';
import 'api_client.dart';
import '../models/country.dart';

class AuthApi {
  AuthApi({http.Client? client}) : _client = client ?? ApiClient();

  static const _configuredBaseUrl = String.fromEnvironment('API_BASE_URL');
  static final String baseUrl = _resolveBaseUrl();

  final http.Client _client;

  static String _resolveBaseUrl() {
    final configured = _configuredBaseUrl.trim();
    if (configured.isNotEmpty) {
      return _withoutTrailingSlash(configured);
    }

    final current = Uri.base;
    final canUseCurrentHost =
        (current.scheme == 'http' || current.scheme == 'https') &&
        current.host.isNotEmpty;
    if (canUseCurrentHost) {
      return Uri(
        scheme: current.scheme,
        host: current.host,
        port: current.hasPort ? current.port : null,
      ).toString();
    }

    return 'http://localhost:3002';
  }

  static String _withoutTrailingSlash(String value) {
    if (value.endsWith('/')) {
      return value.substring(0, value.length - 1);
    }
    return value;
  }

  Future<Map<String, dynamic>> login({
    required String identifiant,
    required String password,
  }) async {
    final response = await _client.post(
      Uri.parse('$baseUrl/exploitants/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'identifiant': identifiant, 'mot_de_passe': password}),
    );
    return _handleResponse(response);
  }

  /// Ferme la session cote serveur (efface le cookie du navigateur).
  Future<void> logout() async {
    final response = await _client.post(
      Uri.parse('$baseUrl/exploitants/logout'),
    );
    _handleResponse(response);
  }

  Future<Map<String, dynamic>> register({
    required String fullName,
    required String email,
    required String phone,
    required String password,
    required Country country,
  }) async {
    final names = _splitFullName(fullName);
    final response = await _client.post(
      Uri.parse('$baseUrl/exploitants'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'prenom': names.firstName,
        'nom': names.lastName,
        'email': email,
        'telephone': phone,
        'mot_de_passe': password,
        'adresse': null,
        'pays': country.code,
      }),
    );
    return _handleResponse(response);
  }

  Future<AppUser> findProfile(int userId) async {
    final response = await _client.get(
      Uri.parse('$baseUrl/exploitants/$userId'),
    );
    return AppUser.fromJson(_handleResponse(response));
  }

  Future<AppUser> updateProfile({
    required int userId,
    required String currentEmail,
    required String currentPassword,
    required String nom,
    required String prenom,
    required String email,
    required String? phone,
    required String? address,
    required Country country,
    String? newPassword,
  }) async {
    await login(identifiant: currentEmail, password: currentPassword);

    final body = <String, dynamic>{
      'nom': nom,
      'prenom': prenom,
      'email': email,
      'telephone': _blankToNull(phone),
      'adresse': _blankToNull(address),
      'pays': country.code,
      'mot_de_passe_actuel': currentPassword,
    };
    final cleanPassword = newPassword?.trim();
    if (cleanPassword != null && cleanPassword.isNotEmpty) {
      body['mot_de_passe'] = cleanPassword;
    }

    final response = await _client.put(
      Uri.parse('$baseUrl/exploitants/$userId'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    return AppUser.fromJson(_handleResponse(response));
  }

  Future<void> deleteProfile(int userId) async {
    final response = await _client.delete(
      Uri.parse('$baseUrl/exploitants/$userId'),
    );
    _handleResponse(response);
  }

  Map<String, dynamic> _handleResponse(http.Response response) {
    final data = _decodeObject(response.body);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data;
    }

    final message = data['message'];
    if (message is String) {
      throw AuthApiException(message, response.statusCode);
    }
    if (message is List && message.isNotEmpty) {
      throw AuthApiException(message.join(', '), response.statusCode);
    }
    throw AuthApiException('Opération impossible', response.statusCode);
  }

  Map<String, dynamic> _decodeObject(String body) {
    if (body.isEmpty) return <String, dynamic>{};
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) return decoded;
    if (decoded is List && decoded.isNotEmpty) {
      final first = decoded.first;
      if (first is Map<String, dynamic>) return first;
    }
    return <String, dynamic>{};
  }

  _NameParts _splitFullName(String value) {
    final parts = value.trim().split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return _NameParts(firstName: parts.first, lastName: parts.first);
    }
    return _NameParts(
      firstName: parts.first,
      lastName: parts.sublist(1).join(' '),
    );
  }

  String? _blankToNull(String? value) {
    final text = value?.trim();
    if (text == null || text.isEmpty) return null;
    return text;
  }
}

class AuthApiException implements Exception {
  AuthApiException(this.message, this.statusCode);

  final String message;
  final int statusCode;
}

class _NameParts {
  const _NameParts({required this.firstName, required this.lastName});

  final String firstName;
  final String lastName;
}
