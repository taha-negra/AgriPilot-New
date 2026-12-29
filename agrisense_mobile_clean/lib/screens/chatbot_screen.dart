import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/app_user.dart';
import '../models/farm_parcel.dart';
import '../services/chatbot_api.dart';
import '../services/exploitation_api.dart';
import '../services/parcelle_api.dart';
import '../state/conversation_history.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_panel.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/assistant/assistant_answer.dart';
import '../widgets/assistant/assistant_composer.dart';
import '../widgets/assistant/assistant_questions.dart';
import '../widgets/assistant/conversation_list.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/agri_sheet.dart';

/// Assistant : une question, sa réponse, et les conversations passées.
class ChatbotScreen extends StatefulWidget {
  const ChatbotScreen({
    super.key,
    required this.user,
    required this.exploitation,
    this.chatbotApi,
    this.parcelleApi,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final ChatbotApi? chatbotApi;
  final ParcelleApi? parcelleApi;

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends State<ChatbotScreen> {
  /// Largeur à partir de laquelle les conversations restent affichées.
  static const _sideListLayout = 920.0;
  static const _readingWidth = 760.0;

  late final ChatbotApi _api = widget.chatbotApi ?? ChatbotApi();
  late final ConversationHistory _history = ConversationHistory(
    api: _api,
    userId: widget.user.id,
  );
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  final _scrollController = ScrollController();
  final _lastQuestionKey = GlobalKey();

  final List<_Exchange> _exchanges = [];
  List<FarmParcel> _parcels = const [];
  FarmParcel? _parcel;
  String? _conversationId;
  bool _loadingMessages = false;
  String? _loadError;

  /// Change à chaque changement de conversation : une réponse arrivée trop tard
  /// ne s'affiche pas au mauvais endroit.
  int _view = 0;

  bool get _sending => _exchanges.any((exchange) => exchange.waiting);
  bool get _started =>
      _exchanges.isNotEmpty || _loadingMessages || _loadError != null;

  @override
  void initState() {
    super.initState();
    _history.load();
    _loadParcels();
  }

  @override
  void dispose() {
    _history.dispose();
    _controller.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadParcels() async {
    try {
      final rows = await (widget.parcelleApi ?? ParcelleApi())
          .findByExploitation(widget.exploitation.id);
      if (!mounted) return;
      setState(() {
        _parcels = rows
            .map(FarmParcel.fromBackend)
            .whereType<FarmParcel>()
            .toList();
      });
    } catch (_) {
      // Sans la liste, les questions portent sur toute la ferme.
    }
  }

  void _newConversation() {
    setState(() {
      _view += 1;
      _conversationId = null;
      _exchanges.clear();
      _loadingMessages = false;
      _loadError = null;
      _parcel = null;
    });
    _loadParcels();
  }

  Future<void> _openConversation(ChatbotConversation conversation) async {
    if (_conversationId == conversation.id && _exchanges.isNotEmpty) return;
    final view = _view += 1;
    setState(() {
      _conversationId = conversation.id;
      _exchanges.clear();
      _loadingMessages = true;
      _loadError = null;
      _parcel = null;
    });
    try {
      final rows = await _api.conversationMessages(
        exploitantId: widget.user.id,
        conversationId: conversation.id,
      );
      if (!mounted || view != _view) return;
      setState(() {
        _loadingMessages = false;
        _exchanges.addAll([
          for (final row in rows) _Exchange(row.question, answer: row.answer),
        ]);
      });
      _showLastQuestion(animate: false);
    } catch (error) {
      if (!mounted || view != _view) return;
      setState(() {
        _loadingMessages = false;
        _loadError = error is ChatbotApiException
            ? error.message
            : 'Chargement de la conversation impossible.';
      });
    }
  }

  Future<void> _deleteConversation(ChatbotConversation conversation) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Supprimer cette conversation ?',
      message: '« ${conversation.title} »\nElle sera effacée définitivement.',
      confirmLabel: 'Supprimer',
    );
    if (confirmed != true || !mounted) return;
    try {
      await _history.delete(conversation);
      if (!mounted) return;
      if (_conversationId == conversation.id) _newConversation();
      AgriSnackBar.show(
        context,
        'Conversation supprimée',
        type: AgriSnackType.success,
      );
    } catch (_) {
      if (!mounted) return;
      AgriSnackBar.show(
        context,
        'La conversation n’a pas pu être supprimée.',
        type: AgriSnackType.error,
      );
    }
  }

  void _sendTyped() {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    _controller.clear();
    _ask(questionAboutParcel(text, _parcel?.name));
  }

  void _ask(String question) {
    if (_sending) return;
    // Sur téléphone, fermer le clavier libère la place pour lire la réponse.
    if (MediaQuery.sizeOf(context).width < AppSpacing.wideLayout) {
      _focusNode.unfocus();
    } else {
      _focusNode.requestFocus();
    }
    final exchange = _Exchange(question, parcelId: _parcel?.backendId);
    setState(() {
      _loadError = null;
      _exchanges.add(exchange);
    });
    _request(exchange);
  }

  void _retry(_Exchange exchange) {
    if (_sending) return;
    setState(() => exchange.error = null);
    _request(exchange);
  }

  Future<void> _request(_Exchange exchange) async {
    final view = _view;
    _showLastQuestion();
    try {
      final result = await _api.ask(
        exploitantId: widget.user.id,
        exploitationId: widget.exploitation.id,
        question: exchange.question,
        conversationId: _conversationId,
        parcelId: exchange.parcelId,
      );
      if (!mounted) return;
      unawaited(_history.load());
      if (view != _view) return;
      setState(() {
        _conversationId = result.conversationId;
        exchange.answer = result.answer;
      });
      _showLastQuestion();
    } catch (error) {
      if (!mounted || view != _view) return;
      setState(() {
        exchange.error = error is ChatbotApiException
            ? error.message
            : 'L’assistant est injoignable. Vérifiez votre connexion.';
      });
    }
  }

  /// Place la dernière question en haut : la réponse se lit depuis son début.
  void _showLastQuestion({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _lastQuestionKey.currentContext;
      if (target == null || !target.mounted) return;
      final still = !animate || MediaQuery.disableAnimationsOf(target);
      Scrollable.ensureVisible(
        target,
        duration: still ? Duration.zero : const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _copy(String answer) async {
    try {
      await Clipboard.setData(ClipboardData(text: answerPlainText(answer)));
      if (!mounted) return;
      AgriSnackBar.show(context, 'Réponse copiée', type: AgriSnackType.success);
    } catch (_) {
      if (!mounted) return;
      AgriSnackBar.show(
        context,
        'Copie impossible. Sélectionnez le texte à la main.',
        type: AgriSnackType.warning,
      );
    }
  }

  Future<void> _showHistory() async {
    final chosen = await showAgriSheet<ChatbotConversation>(
      context,
      builder: (sheetContext) => AgriSheet(
        title: 'Conversations',
        children: [
          _conversationList(
            shrinkWrap: true,
            onSelect: (item) => Navigator.of(sheetContext).pop(item),
          ),
        ],
      ),
    );
    if (chosen != null && mounted) await _openConversation(chosen);
  }

  Widget _conversationList({
    required ValueChanged<ChatbotConversation> onSelect,
    bool shrinkWrap = false,
  }) {
    return ListenableBuilder(
      listenable: _history,
      builder: (context, _) => ConversationList(
        conversations: _history.items,
        activeId: _conversationId,
        loading: _history.loading,
        error: _history.error,
        onSelect: onSelect,
        onDelete: _deleteConversation,
        onRetry: _history.load,
        shrinkWrap: shrinkWrap,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final sideList = constraints.maxWidth >= _sideListLayout;
            return Column(
              children: [
                AgriAppBar(
                  title: 'Assistant',
                  actions: [
                    if (!sideList)
                      IconButton(
                        tooltip: 'Conversations passées',
                        onPressed: _showHistory,
                        icon: const Icon(
                          Icons.history,
                          color: AppColors.primaryDark,
                        ),
                      ),
                    if (_started)
                      TextButton.icon(
                        onPressed: _newConversation,
                        icon: const Icon(Icons.add, size: 20),
                        label: const Text('Nouvelle'),
                      ),
                  ],
                ),
                const Divider(height: 1),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (sideList) ...[
                        SizedBox(width: 290, child: _sideColumn()),
                        const VerticalDivider(width: 1),
                      ],
                      Expanded(
                        child: Column(
                          children: [
                            Expanded(child: _content(sideList: sideList)),
                            _composer(),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _sideColumn() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text('Conversations', style: AppTextStyles.titleLarge),
        ),
        Expanded(child: _conversationList(onSelect: _openConversation)),
      ],
    );
  }

  Widget _centered(Widget child) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _readingWidth),
        child: child,
      ),
    );
  }

  Widget _composer() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      // Le centrage ne doit pas étirer la zone sur toute la hauteur.
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _readingWidth),
          child: AssistantComposer(
            controller: _controller,
            focusNode: _focusNode,
            sending: _sending,
            parcels: _parcels,
            parcel: _parcel,
            onParcelChanged: (parcel) => setState(() => _parcel = parcel),
            onSend: _sendTyped,
          ),
        ),
      ),
    );
  }

  Widget _content({required bool sideList}) {
    if (_loadingMessages) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }
    if (!_started) return _start(sideList: sideList);
    return SingleChildScrollView(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      child: _centered(
        SelectionArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_loadError != null)
                _Problem(
                  message: _loadError!,
                  onRetry: () {
                    final id = _conversationId;
                    for (final item in _history.items) {
                      if (item.id == id) _openConversation(item);
                    }
                  },
                ),
              for (final exchange in _exchanges)
                _ExchangeView(
                  questionKey: identical(exchange, _exchanges.last)
                      ? _lastQuestionKey
                      : null,
                  exchange: exchange,
                  onCopy: () => _copy(exchange.answer!),
                  onRetry: () => _retry(exchange),
                ),
              if (_exchanges.isNotEmpty && _exchanges.last.answer != null)
                _followUps(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _start({required bool sideList}) {
    final prompts = assistantSuggestions(parcelName: _parcel?.name).take(4);
    return ListenableBuilder(
      listenable: _history,
      builder: (context, _) {
        final recent = sideList
            ? const <ChatbotConversation>[]
            : _history.items.take(3).toList();
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          child: _centered(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Que voulez-vous savoir ?',
                  style: AppTextStyles.displayMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  'L’assistant répond avec les données de '
                  '${widget.exploitation.name}. Vérifiez les chiffres '
                  'importants avant de décider.',
                  style: AppTextStyles.bodyLarge,
                ),
                const SizedBox(height: 20),
                AgriPanel(
                  dividerIndent: 52,
                  children: [
                    for (final prompt in prompts)
                      _PromptRow(
                        suggestion: prompt,
                        onTap: () => _ask(prompt.text),
                      ),
                  ],
                ),
                if (recent.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  const AgriPanelTitle('Reprendre une conversation'),
                  AgriPanel(
                    children: [
                      for (final item in recent)
                        ConversationRow(
                          conversation: item,
                          onTap: () => _openConversation(item),
                        ),
                      if (_history.items.length > recent.length)
                        TextButton(
                          onPressed: _showHistory,
                          child: Text(
                            'Voir les ${_history.items.length} conversations',
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _followUps() {
    final next = assistantSuggestions(
      parcelName: _parcel?.name,
      asked: _exchanges.map((exchange) => exchange.question),
    ).take(3).toList();
    if (next.isEmpty) return const SizedBox.shrink();
    return SelectionContainer.disabled(
      child: Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Demander aussi', style: AppTextStyles.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final suggestion in next)
                  OutlinedButton(
                    onPressed: () => _ask(suggestion.text),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AppColors.white,
                      minimumSize: const Size(44, 44),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      textStyle: AppTextStyles.labelLarge,
                    ),
                    child: Text(suggestion.text),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Une question et ce qui lui répond : attente, réponse ou erreur.
class _Exchange {
  _Exchange(this.question, {this.answer, this.parcelId});

  final String question;
  final int? parcelId;
  String? answer;
  String? error;

  bool get waiting => answer == null && error == null;
}

class _PromptRow extends StatelessWidget {
  const _PromptRow({required this.suggestion, required this.onTap});

  final AssistantSuggestion suggestion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
        child: Row(
          children: [
            Icon(suggestion.icon, size: 21, color: AppColors.primary),
            const SizedBox(width: 15),
            Expanded(
              child: Text(suggestion.text, style: AppTextStyles.titleSmall),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExchangeView extends StatelessWidget {
  const _ExchangeView({
    required this.questionKey,
    required this.exchange,
    required this.onCopy,
    required this.onRetry,
  });

  final Key? questionKey;
  final _Exchange exchange;
  final VoidCallback onCopy;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          key: questionKey,
          alignment: Alignment.centerRight,
          child: Container(
            // La marge du haut reste visible quand la page défile jusqu'ici.
            margin: const EdgeInsets.only(left: 48, top: 14, bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            decoration: const BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(AppSpacing.cardRadius),
                topRight: Radius.circular(AppSpacing.cardRadius),
                bottomLeft: Radius.circular(AppSpacing.cardRadius),
                bottomRight: Radius.circular(2),
              ),
            ),
            child: Text(
              exchange.question,
              style: AppTextStyles.titleSmall.copyWith(
                color: AppColors.white,
                height: 1.4,
              ),
            ),
          ),
        ),
        if (exchange.error != null)
          _Problem(message: exchange.error!, onRetry: onRetry)
        else if (exchange.answer != null)
          _answer(exchange.answer!)
        else
          const _Waiting(),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _answer(String answer) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 4),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AssistantAnswer(text: answer),
          const SizedBox(height: 6),
          SelectionContainer.disabled(
            child: Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onCopy,
                icon: const Icon(Icons.copy, size: 17),
                label: const Text('Copier'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Attente : une réponse prend de 5 à 30 secondes, le texte le dit.
class _Waiting extends StatefulWidget {
  const _Waiting();

  @override
  State<_Waiting> createState() => _WaitingState();
}

class _WaitingState extends State<_Waiting> {
  static const _steps = [
    'Recherche dans les données de votre ferme…',
    'La réponse arrive, encore quelques secondes…',
    'C’est plus long que d’habitude. Vous pouvez consulter une autre page '
        'en attendant.',
  ];
  final List<Timer> _timers = [];
  int _step = 0;

  @override
  void initState() {
    super.initState();
    for (final (step, seconds) in const [(1, 9), (2, 25)]) {
      _timers.add(
        Timer(Duration(seconds: seconds), () => setState(() => _step = step)),
      );
    }
  }

  @override
  void dispose() {
    for (final timer in _timers) {
      timer.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(_steps[_step], style: AppTextStyles.bodyMedium),
            ),
          ),
        ],
      ),
    );
  }
}

class _Problem extends StatelessWidget {
  const _Problem({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      decoration: BoxDecoration(
        color: AppColors.errorLight,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        border: Border.all(color: AppColors.errorBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(
                message,
                style: AppTextStyles.titleSmall.copyWith(
                  color: AppColors.error,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SelectionContainer.disabled(
            child: TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              child: const Text('Réessayer'),
            ),
          ),
        ],
      ),
    );
  }
}
