import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/chatbot_api.dart';
import '../services/exploitation_api.dart';
import '../theme/app_colors.dart';
import '../theme/app_shadows.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/profile_icon_button.dart';

class ChatbotScreen extends StatefulWidget {
  const ChatbotScreen({
    super.key,
    required this.user,
    required this.exploitation,
  });

  final AppUser user;
  final CreatedExploitation exploitation;

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends State<ChatbotScreen> {
  final ChatbotApi _chatbotApi = ChatbotApi();
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  List<ChatbotConversation> _conversations = const [];
  final List<_ChatMessage> _messages = [];
  String? _activeConversationId;
  String _activeConversationTitle = 'Nouvelle conversation';
  bool _loadingConversations = true;
  bool _loadingMessages = false;
  bool _sending = false;
  String? _conversationError;

  @override
  void initState() {
    super.initState();
    _loadConversations(selectLatestIfNeeded: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadConversations({bool selectLatestIfNeeded = false}) async {
    setState(() {
      _loadingConversations = true;
      _conversationError = null;
    });
    try {
      final rows = await _chatbotApi.conversations(
        exploitantId: widget.user.id,
      );
      if (!mounted) return;
      setState(() {
        _conversations = rows;
        if (_activeConversationId != null) {
          final active = rows.where(
            (conversation) => conversation.id == _activeConversationId,
          );
          if (active.isNotEmpty) {
            _activeConversationTitle = active.first.title;
          }
        }
      });
      if (selectLatestIfNeeded &&
          _activeConversationId == null &&
          rows.isNotEmpty) {
        await _selectConversation(rows.first);
      }
    } on ChatbotApiException catch (error) {
      if (!mounted) return;
      setState(() => _conversationError = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _conversationError = 'Chargement des conversations impossible.',
      );
    } finally {
      if (mounted) setState(() => _loadingConversations = false);
    }
  }

  Future<void> _selectConversation(ChatbotConversation conversation) async {
    if (_activeConversationId == conversation.id && _messages.isNotEmpty) {
      return;
    }
    setState(() {
      _activeConversationId = conversation.id;
      _activeConversationTitle = conversation.title;
      _loadingMessages = true;
      _messages.clear();
    });
    try {
      final interactions = await _chatbotApi.conversationMessages(
        exploitantId: widget.user.id,
        conversationId: conversation.id,
      );
      if (!mounted) return;
      setState(() {
        _messages
          ..clear()
          ..addAll(_messagesFromInteractions(interactions));
      });
      _scrollToBottom();
    } on ChatbotApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _messages.add(_ChatMessage.assistant(error.message, isError: true));
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _messages.add(
          _ChatMessage.assistant(
            'Chargement de la conversation impossible.',
            isError: true,
          ),
        );
      });
    } finally {
      if (mounted) setState(() => _loadingMessages = false);
    }
  }

  List<_ChatMessage> _messagesFromInteractions(
    List<ChatbotInteraction> interactions,
  ) {
    final messages = <_ChatMessage>[];
    for (final interaction in interactions) {
      if (interaction.question.trim().isNotEmpty) {
        messages.add(_ChatMessage.user(interaction.question));
      }
      if (interaction.answer.trim().isNotEmpty) {
        messages.add(_ChatMessage.assistant(interaction.answer));
      }
    }
    return messages;
  }

  void _startNewConversation() {
    setState(() {
      _activeConversationId = null;
      _activeConversationTitle = 'Nouvelle conversation';
      _messages.clear();
      _conversationError = null;
    });
  }

  Future<void> _send({String? quickQuestion}) async {
    if (_sending) return;
    final question = (quickQuestion ?? _controller.text).trim();
    if (question.isEmpty) return;
    _controller.clear();
    setState(() {
      _messages.add(_ChatMessage.user(question));
      _sending = true;
    });
    _scrollToBottom();

    try {
      final interaction = await _chatbotApi.ask(
        exploitantId: widget.user.id,
        exploitationId: widget.exploitation.id,
        question: question,
        conversationId: _activeConversationId,
      );
      if (!mounted) return;
      setState(() {
        _activeConversationId = interaction.conversationId;
        _activeConversationTitle =
            interaction.conversationTitle ?? _activeConversationTitle;
        _messages.add(_ChatMessage.assistant(interaction.answer));
      });
      await _loadConversations();
    } on ChatbotApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _messages.add(_ChatMessage.assistant(error.message, isError: true));
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _messages.add(
          _ChatMessage.assistant(
            'Assistant indisponible pour le moment.',
            isError: true,
          ),
        );
      });
    } finally {
      if (mounted) {
        setState(() => _sending = false);
        _scrollToBottom();
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: SafeArea(
        child: Column(
          children: [
            AgriAppBar(
              title: 'Assistant',
              showBack: false,
              trailing: ProfileIconButton(user: widget.user),
            ),
            _ConversationRail(
              loading: _loadingConversations,
              error: _conversationError,
              conversations: _conversations,
              activeConversationId: _activeConversationId,
              onNewConversation: _startNewConversation,
              onSelect: _selectConversation,
              onRetry: () => _loadConversations(selectLatestIfNeeded: true),
            ),
            Expanded(child: _buildMessages()),
            _Composer(
              controller: _controller,
              sending: _sending,
              onSend: () => _send(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessages() {
    if (_loadingMessages) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }
    if (_messages.isEmpty) {
      return _EmptyAssistantState(
        title: _activeConversationTitle,
        onPrompt: (text) => _send(quickQuestion: text),
      );
    }
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      itemCount: _messages.length + (_sending ? 1 : 0),
      itemBuilder: (context, index) {
        if (_sending && index == _messages.length) {
          return const _TypingBubble();
        }
        return _MessageBubble(message: _messages[index]);
      },
    );
  }
}

class _ConversationRail extends StatelessWidget {
  const _ConversationRail({
    required this.loading,
    required this.error,
    required this.conversations,
    required this.activeConversationId,
    required this.onNewConversation,
    required this.onSelect,
    required this.onRetry,
  });

  final bool loading;
  final String? error;
  final List<ChatbotConversation> conversations;
  final String? activeConversationId;
  final VoidCallback onNewConversation;
  final ValueChanged<ChatbotConversation> onSelect;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 58,
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          SizedBox(
            height: 42,
            child: FilledButton.icon(
              onPressed: onNewConversation,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Nouveau'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.white,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: _buildConversationList()),
        ],
      ),
    );
  }

  Widget _buildConversationList() {
    if (loading) {
      return const LinearProgressIndicator(
        minHeight: 4,
        color: AppColors.primary,
        backgroundColor: AppColors.primaryLight,
      );
    }
    if (error != null) {
      return Row(
        children: [
          Expanded(
            child: Text(
              error!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.warning,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Reessayer',
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, color: AppColors.warning),
          ),
        ],
      );
    }
    if (conversations.isEmpty) {
      return const Text(
        'Aucune conversation',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: AppColors.textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      );
    }
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      itemBuilder: (context, index) {
        final conversation = conversations[index];
        final selected = conversation.id == activeConversationId;
        return _ConversationChip(
          conversation: conversation,
          selected: selected,
          onTap: () => onSelect(conversation),
        );
      },
      separatorBuilder: (_, index) => const SizedBox(width: 8),
      itemCount: conversations.length,
    );
  }
}

class _ConversationChip extends StatelessWidget {
  const _ConversationChip({
    required this.conversation,
    required this.selected,
    required this.onTap,
  });

  final ChatbotConversation conversation;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 170,
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryLight : AppColors.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.chat_bubble_outline,
              size: 16,
              color: selected ? AppColors.primaryDark : AppColors.textSecondary,
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                conversation.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? AppColors.primaryDark : AppColors.text,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyAssistantState extends StatelessWidget {
  const _EmptyAssistantState({required this.title, required this.onPrompt});

  final String title;
  final ValueChanged<String> onPrompt;

  @override
  Widget build(BuildContext context) {
    final prompts = [
      'Quelles sont les taches a faire sur toutes les parcelles ?',
      'Quelles parcelles ont besoin d attention cette semaine ?',
      'Analyse les couts et ventes de mon exploitation.',
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 34, 20, 12),
      children: [
        Container(
          width: 64,
          height: 64,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.primaryLight,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.border),
          ),
          child: const Icon(
            Icons.smart_toy_outlined,
            color: AppColors.primaryDark,
            size: 32,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.headlineMedium.copyWith(
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: prompts
              .map(
                (prompt) => ActionChip(
                  label: Text(prompt),
                  onPressed: () => onPrompt(prompt),
                  avatar: const Icon(Icons.auto_awesome, size: 16),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.sending,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool sending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
        boxShadow: AppShadows.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.newline,
              decoration: InputDecoration(
                hintText: 'Posez votre question',
                filled: true,
                fillColor: AppColors.surface,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
                  borderSide: const BorderSide(
                    color: AppColors.primary,
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 48,
            height: 48,
            child: IconButton.filled(
              tooltip: 'Envoyer',
              onPressed: sending ? null : onSend,
              icon: sending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final _ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == _MessageRole.user;
    final color = isUser
        ? AppColors.primary
        : message.isError
        ? AppColors.errorLight
        : AppColors.white;
    final textColor = isUser
        ? AppColors.white
        : message.isError
        ? AppColors.error
        : AppColors.text;
    final maxWidth = MediaQuery.sizeOf(context).width * (isUser ? 0.78 : 0.92);
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        constraints: BoxConstraints(maxWidth: maxWidth),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isUser ? 16 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 16),
          ),
          border: isUser ? null : Border.all(color: AppColors.border),
          boxShadow: isUser ? AppShadows.sm : AppShadows.xs,
        ),
        child: isUser
            ? Text(
                message.text,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: textColor,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                ),
              )
            : _AssistantMarkdown(
                text: message.text,
                color: textColor,
                isError: message.isError,
              ),
      ),
    );
  }
}

class _AssistantMarkdown extends StatelessWidget {
  const _AssistantMarkdown({
    required this.text,
    required this.color,
    required this.isError,
  });

  final String text;
  final Color color;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final baseStyle = TextStyle(
      color: color,
      fontSize: 13.5,
      height: 1.42,
      fontWeight: isError ? FontWeight.w700 : FontWeight.w500,
    );
    final lines = _normalizeAssistantText(text).split('\n');
    final widgets = <Widget>[];
    for (final rawLine in lines) {
      final line = rawLine.trimRight();
      final trimmed = line.trim();
      if (trimmed.isEmpty) {
        widgets.add(const SizedBox(height: 8));
      } else if (trimmed.startsWith('### ')) {
        widgets.add(_markdownLine(trimmed.substring(4), baseStyle, true));
      } else if (trimmed.startsWith('## ')) {
        widgets.add(_markdownLine(trimmed.substring(3), baseStyle, true));
      } else if (trimmed.startsWith('# ')) {
        widgets.add(_markdownLine(trimmed.substring(2), baseStyle, true));
      } else if (_isBullet(trimmed)) {
        widgets.add(_BulletLine(text: trimmed.substring(2), style: baseStyle));
      } else if (_numberedPrefix(trimmed) != null) {
        final prefix = _numberedPrefix(trimmed)!;
        widgets.add(
          _NumberedLine(
            prefix: prefix,
            text: trimmed.substring(prefix.length).trimLeft(),
            style: baseStyle,
          ),
        );
      } else {
        widgets.add(_markdownLine(trimmed, baseStyle, false));
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }

  static bool _isBullet(String value) {
    return value.startsWith('- ') ||
        value.startsWith('* ') ||
        value.startsWith('• ');
  }

  static String? _numberedPrefix(String value) {
    final match = RegExp(r'^(\d+[\.\)]\s+)').firstMatch(value);
    return match?.group(1);
  }

  static String _normalizeAssistantText(String value) {
    final normalized = value
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceAll(RegExp(r'&nbsp;', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'&amp;', caseSensitive: false), '&')
        .replaceAll(RegExp(r'&lt;', caseSensitive: false), '<')
        .replaceAll(RegExp(r'&gt;', caseSensitive: false), '>');
    final output = <String>[];
    for (final rawLine in normalized.split('\n')) {
      final converted = _convertMarkdownTableLine(rawLine);
      if (converted == null) {
        output.add(rawLine);
      } else if (converted.trim().isNotEmpty) {
        output.add(converted);
      }
    }
    return output
        .join('\n')
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'[ \t]+\n'), '\n')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }

  static String? _convertMarkdownTableLine(String value) {
    final trimmed = value.trim();
    if (!_looksLikeTableRow(trimmed)) return null;
    if (_isMarkdownSeparatorRow(trimmed)) return '';
    final cells = _splitMarkdownTableRow(trimmed);
    if (cells.length < 2 || cells.every((cell) => cell.trim().isEmpty)) {
      return null;
    }
    if (_looksLikeHeaderRow(cells)) return '';

    if (cells.length == 2) {
      final left = _cleanMarkdownCell(cells[0]);
      final right = _cleanMarkdownCell(cells[1]);
      if (left.isEmpty && right.isEmpty) return '';
      if (right.isEmpty) return '- $left';
      if (left.isEmpty) return '- $right';
      return '- **$left** : $right';
    }

    final title = _cleanMarkdownCell(cells.first);
    final buffer = <String>[];
    if (title.isNotEmpty) buffer.add('### $title');

    final secondCell = _cleanMarkdownCell(cells[1]);
    if (secondCell.isNotEmpty && !_looksLikeLongSentence(secondCell)) {
      buffer.add('- Variété : $secondCell');
    } else if (secondCell.isNotEmpty) {
      buffer.add('- $secondCell');
    }

    for (final cell in cells.skip(2)) {
      for (final item in _splitCellItems(cell)) {
        if (item.isNotEmpty) buffer.add('- $item');
      }
    }
    return buffer.join('\n');
  }

  static bool _looksLikeTableRow(String value) {
    if (!value.contains('|')) return false;
    final pipeCount = '|'.allMatches(value).length;
    return value.startsWith('|') && pipeCount >= 2;
  }

  static bool _isMarkdownSeparatorRow(String value) {
    return RegExp(
      r'^\|?\s*:?-{3,}:?\s*(\|\s*:?-{3,}:?\s*)+\|?\s*$',
    ).hasMatch(value);
  }

  static List<String> _splitMarkdownTableRow(String value) {
    var row = value.trim();
    if (row.startsWith('|')) row = row.substring(1);
    if (row.endsWith('|')) row = row.substring(0, row.length - 1);
    return row.split('|').map(_cleanMarkdownCell).toList();
  }

  static bool _looksLikeHeaderRow(List<String> cells) {
    const headerKeys = {
      'action',
      'actions',
      'campagne',
      'culture',
      'date',
      'description',
      'frequence',
      'frquence',
      'module',
      'operation',
      'operations',
      'parcelle',
      'parcelles',
      'pourquoi',
      'priorite',
      'recommandation',
      'statut',
      'tache',
      'taches',
      'variete',
      'varit',
    };
    var matches = 0;
    for (final cell in cells) {
      final key = cell
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]'), '')
          .trim();
      if (headerKeys.contains(key)) matches += 1;
    }
    return matches >= 2;
  }

  static bool _looksLikeLongSentence(String value) {
    return value.length > 32 || value.contains('.') || value.contains(' - ');
  }

  static List<String> _splitCellItems(String value) {
    final cleaned = _cleanMarkdownCell(value);
    if (cleaned.isEmpty) return const [];
    return cleaned
        .split(RegExp(r'(?:\n+|\s+(?=\d+[\.\)]\s+))'))
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList();
  }

  static String _cleanMarkdownCell(String value) {
    return value
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll('**', '')
        .replaceAll('`', '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static Widget _markdownLine(String value, TextStyle baseStyle, bool heading) {
    return Padding(
      padding: EdgeInsets.only(bottom: heading ? 6 : 3),
      child: RichText(
        text: TextSpan(
          children: _inlineSpans(value, baseStyle),
          style: baseStyle.copyWith(
            fontSize: heading ? 14.5 : baseStyle.fontSize,
            fontWeight: heading ? FontWeight.w900 : baseStyle.fontWeight,
          ),
        ),
      ),
    );
  }

  static List<TextSpan> _inlineSpans(String value, TextStyle baseStyle) {
    final spans = <TextSpan>[];
    var cursor = 0;
    while (cursor < value.length) {
      final start = value.indexOf('**', cursor);
      if (start < 0) {
        spans.add(TextSpan(text: value.substring(cursor)));
        break;
      }
      if (start > cursor) {
        spans.add(TextSpan(text: value.substring(cursor, start)));
      }
      final end = value.indexOf('**', start + 2);
      if (end < 0) {
        spans.add(TextSpan(text: value.substring(start + 2)));
        break;
      }
      spans.add(
        TextSpan(
          text: value.substring(start + 2, end),
          style: baseStyle.copyWith(fontWeight: FontWeight.w900),
        ),
      );
      cursor = end + 2;
    }
    return spans;
  }
}

class _BulletLine extends StatelessWidget {
  const _BulletLine({required this.text, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                color: style.color,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: RichText(
              text: TextSpan(
                children: _AssistantMarkdown._inlineSpans(text, style),
                style: style,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NumberedLine extends StatelessWidget {
  const _NumberedLine({
    required this.prefix,
    required this.text,
    required this.style,
  });

  final String prefix;
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 24,
            child: Text(
              prefix.trim(),
              style: style.copyWith(fontWeight: FontWeight.w900),
            ),
          ),
          Expanded(
            child: RichText(
              text: TextSpan(
                children: _AssistantMarkdown._inlineSpans(text, style),
                style: style,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppColors.primary,
          ),
        ),
      ),
    );
  }
}

class _ChatMessage {
  const _ChatMessage({
    required this.role,
    required this.text,
    this.isError = false,
  });

  factory _ChatMessage.user(String text) {
    return _ChatMessage(role: _MessageRole.user, text: text);
  }

  factory _ChatMessage.assistant(String text, {bool isError = false}) {
    return _ChatMessage(
      role: _MessageRole.assistant,
      text: text,
      isError: isError,
    );
  }

  final _MessageRole role;
  final String text;
  final bool isError;
}

enum _MessageRole { user, assistant }
