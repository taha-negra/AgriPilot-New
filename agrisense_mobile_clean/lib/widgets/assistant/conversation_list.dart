import 'package:flutter/material.dart';

import '../../services/chatbot_api.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/format_helpers.dart';
import 'assistant_questions.dart';

/// Conversation passée : question entière, jour, nombre de questions.
class ConversationRow extends StatelessWidget {
  const ConversationRow({
    super.key,
    required this.conversation,
    required this.onTap,
    this.selected = false,
    this.onDelete,
  });

  final ChatbotConversation conversation;
  final VoidCallback onTap;
  final bool selected;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final day = conversationDay(conversation.lastInteractionAt);
    return Material(
      color: selected ? AppColors.primaryLight : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 11, onDelete == null ? 16 : 4, 11),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      conversation.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleSmall.copyWith(
                        color: selected
                            ? AppColors.primaryDark
                            : AppColors.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (day.isNotEmpty) day,
                        if (conversation.messageCount > 0)
                          countLabel(conversation.messageCount, 'question'),
                      ].join(', '),
                      style: AppTextStyles.labelMedium,
                    ),
                  ],
                ),
              ),
              if (onDelete != null)
                IconButton(
                  tooltip: 'Supprimer cette conversation',
                  onPressed: onDelete,
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 20,
                    color: AppColors.muted,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Toutes les conversations, dans la feuille du téléphone ou la colonne de
/// gauche sur grand écran.
class ConversationList extends StatelessWidget {
  const ConversationList({
    super.key,
    required this.conversations,
    required this.activeId,
    required this.loading,
    required this.error,
    required this.onSelect,
    required this.onDelete,
    required this.onRetry,
    this.shrinkWrap = false,
  });

  final List<ChatbotConversation> conversations;
  final String? activeId;
  final bool loading;
  final String? error;
  final ValueChanged<ChatbotConversation> onSelect;
  final ValueChanged<ChatbotConversation> onDelete;
  final VoidCallback onRetry;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    if (error != null && conversations.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(error!, style: AppTextStyles.bodyMedium),
            TextButton(onPressed: onRetry, child: const Text('Réessayer')),
          ],
        ),
      );
    }
    if (conversations.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          loading
              ? 'Chargement des conversations…'
              : 'Vos conversations apparaîtront ici.',
          style: AppTextStyles.bodyMedium,
        ),
      );
    }
    return ListView.separated(
      shrinkWrap: shrinkWrap,
      padding: EdgeInsets.zero,
      itemCount: conversations.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final conversation = conversations[index];
        return ConversationRow(
          conversation: conversation,
          selected: conversation.id == activeId,
          onTap: () => onSelect(conversation),
          onDelete: () => onDelete(conversation),
        );
      },
    );
  }
}
