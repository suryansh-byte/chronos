import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class CopilotServiceException implements Exception {
  const CopilotServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}

class CopilotService {
  CopilotService({http.Client? client, Uri? baseUri})
      : _client = client ?? http.Client(),
        _baseUri = baseUri ?? _defaultBaseUri;

  static const _configuredUrl = String.fromEnvironment('CHRONOS_COPILOT_URL');

  static Uri get _defaultBaseUri {
    if (_configuredUrl.isNotEmpty) return Uri.parse(_configuredUrl);
    if (kIsWeb) return Uri.parse('http://localhost:4317');
    if (defaultTargetPlatform == TargetPlatform.android) {
      return Uri.parse('http://10.0.2.2:4317');
    }
    return Uri.parse('http://127.0.0.1:4317');
  }

  final http.Client _client;
  final Uri _baseUri;

  Uri get _healthUri => _baseUri.replace(path: '/health');
  Uri get _chatUri => _baseUri.replace(path: '/api/chat');

  Future<bool> checkAvailability() async {
    try {
      final response = await _client.get(_healthUri).timeout(
            const Duration(seconds: 3),
          );
      if (response.statusCode != 200) return false;
      final body = _decodeJson(response.body);
      return body['status'] == 'ready';
    } on Exception {
      return false;
    }
  }

  Future<String> sendMessage(String message, {String? appContext}) async {
    final http.Response response;
    try {
      response = await _client
          .post(
            _chatUri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'message': message,
              if (appContext != null && appContext.trim().isNotEmpty)
                'context': appContext,
            }),
          )
          .timeout(const Duration(seconds: 125));
    } on TimeoutException {
      throw const CopilotServiceException(
        'The request timed out. Try again in a moment.',
      );
    } on http.ClientException {
      throw const CopilotServiceException(
        'Cannot reach the local Copilot service. Start it from the '
        'copilot-service folder and try again.',
      );
    }

    final Map<String, dynamic> body;
    try {
      body = _decodeJson(response.body);
    } on FormatException {
      throw const CopilotServiceException(
        'The Copilot service returned an invalid response.',
      );
    }

    if (response.statusCode != 200) {
      final error = body['error'];
      throw CopilotServiceException(
        error is String ? error : 'Copilot could not answer this request.',
      );
    }

    final reply = body['reply'];
    if (reply is! String || reply.trim().isEmpty) {
      throw const CopilotServiceException(
        'Copilot returned an empty response.',
      );
    }
    return reply;
  }

  Map<String, dynamic> _decodeJson(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Expected a JSON object.');
    }
    return decoded;
  }

  void close() => _client.close();
}
