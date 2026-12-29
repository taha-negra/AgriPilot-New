import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_client.dart';
import 'auth_api.dart';

class ChatbotApi {
  ChatbotApi({http.Client? client}) : _client = client ?? ApiClient();

  final http.Client _client;

  Future<ChatbotInteraction> ask({
    required int exploitantId,
    required int exploitationId,
    required String question,
    String? conversationId,
    int? parcelId,
  }) async {
    final payload = <String, dynamic>{
      'id_exploitant': exploitantId,
      'id_exploitation': exploitationId,
      'question_utilisateur': question,
      'id_parcelle': ?parcelId,
    };
    if (conversationId != null && conversationId.trim().isNotEmpty) {
      payload['conversation_id'] = conversationId;
    }
    final response = await _client.post(
      Uri.parse('${AuthApi.baseUrl}/chatbot'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );
    final data = _decodeObject(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return ChatbotInteraction.fromJson(data);
    }
    // Au-delà de 500, le message du serveur est technique : ne pas le montrer.
    if (response.statusCode >= 500) {
      throw ChatbotApiException(
        'L’assistant n’a pas réussi à répondre.',
        response.statusCode,
      );
    }
    final message = data['message'];
    if (message is String && message.trim().isNotEmpty) {
      throw ChatbotApiException(message, response.statusCode);
    }
    if (message is List && message.isNotEmpty) {
      throw ChatbotApiException(message.join(', '), response.statusCode);
    }
    throw ChatbotApiException(
      'Assistant indisponible pour le moment.',
      response.statusCode,
    );
  }

  Future<List<ChatbotConversation>> conversations({
    required int exploitantId,
  }) async {
    final response = await _client.get(
      Uri.parse(
        '${AuthApi.baseUrl}/chatbot/exploitant/$exploitantId/conversations',
      ),
    );
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return _decodeList(response.body)
          .map(ChatbotConversation.fromJson)
          .where((conversation) => conversation.id.isNotEmpty)
          .toList();
    }
    throw ChatbotApiException(
      'Chargement des conversations impossible.',
      response.statusCode,
    );
  }

  Future<List<ChatbotInteraction>> conversationMessages({
    required int exploitantId,
    required String conversationId,
  }) async {
    final uri = Uri.parse(
      '${AuthApi.baseUrl}/chatbot/conversations/$conversationId',
    ).replace(queryParameters: {'idExploitant': '$exploitantId'});
    final response = await _client.get(uri);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return _decodeList(
        response.body,
      ).map(ChatbotInteraction.fromJson).toList();
    }
    throw ChatbotApiException(
      'Chargement de la conversation impossible.',
      response.statusCode,
    );
  }

  Future<void> deleteConversation(String conversationId) async {
    final response = await _client.delete(
      Uri.parse('${AuthApi.baseUrl}/chatbot/conversations/$conversationId'),
    );
    if (response.statusCode >= 200 && response.statusCode < 300) return;
    throw ChatbotApiException(
      'La conversation n’a pas pu être supprimée.',
      response.statusCode,
    );
  }

  Map<String, dynamic> _decodeObject(String body) {
    if (body.isEmpty) return <String, dynamic>{};
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) return decoded;
    return <String, dynamic>{};
  }

  List<Map<String, dynamic>> _decodeList(String body) {
    if (body.isEmpty) return const <Map<String, dynamic>>[];
    final decoded = jsonDecode(body);
    if (decoded is List) {
      return decoded.whereType<Map<String, dynamic>>().toList();
    }
    return const <Map<String, dynamic>>[];
  }
}

class ChatbotConversation {
  const ChatbotConversation({
    required this.id,
    required this.title,
    required this.messageCount,
    this.lastInteractionAt,
    this.lastQuestion,
    this.lastAnswer,
  });

  final String id;
  final String title;
  final int messageCount;
  final String? lastInteractionAt;
  final String? lastQuestion;
  final String? lastAnswer;

  factory ChatbotConversation.fromJson(Map<String, dynamic> json) {
    return ChatbotConversation(
      id: _text(json['conversation_id'], ''),
      title: _text(
        json['conversation_title'],
        _text(json['last_question'], 'Conversation'),
      ),
      messageCount: int.tryParse('${json['message_count'] ?? ''}') ?? 0,
      lastInteractionAt: _optionalText(json['last_interaction_at']),
      lastQuestion: _optionalText(json['last_question']),
      lastAnswer: _optionalText(json['last_answer']),
    );
  }
}

class ChatbotInteraction {
  const ChatbotInteraction({
    required this.id,
    required this.question,
    required this.answer,
    required this.date,
    this.conversationId,
    this.conversationTitle,
  });

  final int id;
  final String? conversationId;
  final String? conversationTitle;
  final String question;
  final String answer;
  final String? date;

  factory ChatbotInteraction.fromJson(Map<String, dynamic> json) {
    return ChatbotInteraction(
      id: int.tryParse('${json['id_interaction'] ?? ''}') ?? 0,
      conversationId: _optionalText(json['conversation_id']),
      conversationTitle: _optionalText(json['conversation_title']),
      question: _text(json['question_utilisateur'], ''),
      answer: _text(json['reponse_chatbot'], 'L’assistant n’a pas répondu.'),
      date: _optionalText(json['date_interaction']),
    );
  }
}

class ChatbotApiException implements Exception {
  const ChatbotApiException(this.message, this.statusCode);

  final String message;
  final int statusCode;
}

String _text(dynamic value, String fallback) {
  final text = '${value ?? ''}'.trim();
  return text.isEmpty || text == 'null' ? fallback : text;
}

String? _optionalText(dynamic value) {
  final text = '${value ?? ''}'.trim();
  return text.isEmpty || text == 'null' ? null : text;
}
