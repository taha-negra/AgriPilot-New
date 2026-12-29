import 'package:flutter/foundation.dart';

import '../services/chatbot_api.dart';

/// Conversations passées avec l'assistant, partagées entre la page, la colonne
/// de gauche et la feuille du téléphone.
class ConversationHistory extends ChangeNotifier {
  ConversationHistory({required this.api, required this.userId});

  final ChatbotApi api;
  final int userId;

  List<ChatbotConversation> items = const [];
  bool loading = false;
  String? error;
  bool _disposed = false;

  Future<void> load() async {
    loading = true;
    error = null;
    _changed();
    try {
      items = await api.conversations(exploitantId: userId);
    } on ChatbotApiException catch (exception) {
      error = exception.message;
    } catch (_) {
      error = 'Chargement des conversations impossible.';
    }
    loading = false;
    _changed();
  }

  Future<void> delete(ChatbotConversation conversation) async {
    await api.deleteConversation(conversation.id);
    items = items.where((item) => item.id != conversation.id).toList();
    _changed();
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
