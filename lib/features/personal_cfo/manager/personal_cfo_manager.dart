import 'dart:async';
import 'dart:core';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:stack_money/core/constants/app_sizes.dart';
import 'package:stack_money/core/exceptions/exception_scope.dart';
import 'package:stack_money/core/exceptions/stack_money_exception.dart';
import 'package:stack_money/core/l10n/app_localizations.dart';
import 'package:stack_money/core/theme/theme.dart';
import 'package:stack_money/core/utils/sm_logger.dart';
import 'package:stack_money/core/widgets/sm_chip_button.dart';
import 'package:stack_money/core/widgets/sm_dialog.dart';
import 'package:stack_money/core/widgets/sm_snack_bar.dart';
import 'package:stack_money/data/enum/action_status.dart';
import 'package:stack_money/data/enum/cfo_starter_suggestion.dart';
import 'package:stack_money/data/enum/message_sender.dart';
import 'package:stack_money/data/enum/snack_bar_type.dart';
import 'package:stack_money/data/models/chat_message_model.dart';
import 'package:stack_money/data/models/chat_thread_model.dart';
import 'package:stack_money/domain/service/ai_action_service.dart';
import 'package:stack_money/domain/service/chat_service.dart';
import 'package:stack_money/domain/service/export_service.dart';
import 'package:stack_money/features/chats/manager/chats_manager.dart';
import 'package:stack_money/features/error/error_screen.dart';

class PersonalCfoManager {
  final _cfoService = ChatManagementService();
  final _aiActionService = AiActionService();
  late final ChatsManager _chatsManager;

  late ChatThreadModel _thread;
  late final BuildContext _context;

  ChatThreadModel get thread => _thread;

  final ScrollController scrollController = ScrollController();
  final messagesNotifier = ValueNotifier<List<ChatMessageModel>>([]);
  final _isStreaming = ValueNotifier(false);
  final _isArchived = ValueNotifier(false);
  final _isAtBottom = ValueNotifier(true);

  StreamSubscription<List<ChatMessageModel>>? _messagesSubscription;

  List<ChatMessageModel> get messages => messagesNotifier.value;

  ValueListenable<bool> get isStreaming => _isStreaming;

  ValueListenable<bool> get isArchived => _isArchived;

  ValueListenable<bool> get isAtBottom => _isAtBottom;

  late final TextEditingController titleController;
  late final TextEditingController messageController;

  PersonalCfoManager(ChatThreadModel? initialThread, this._context) {
    _chatsManager = ChatsManager(_context);
    _thread = initialThread ?? ChatThreadModel(title: '');
    _isArchived.value = initialThread?.isArchived ?? false;

    titleController = TextEditingController(text: _thread.title);
    messageController = TextEditingController(text: '');

    scrollController.addListener(_onScroll);

    _isStreaming.value = _cfoService.isGenerating(_thread.id);
    _cfoService.activeGenerationsNotifier.addListener(_onActiveGenerationsChanged);

    _cfoService.initRemoteConfig();
    _getMessages();
    _listenToMessages();
    _recoveryDraft();
  }

  void _onActiveGenerationsChanged() {
    _isStreaming.value = _cfoService.isGenerating(_thread.id);
  }

  Future<void> _getMessages() async {
    try {
      final messagesResult = await _cfoService.fetchMessages(_thread.id);
      final messages = messagesResult.getOrThrow();
      messagesNotifier.value = messages;
      scrollToBottom();
    } on StackMoneyException catch (e) {
      if (_context.mounted) {
        _context.go(ErrorScreen.route, extra: e);
      }
    } catch (e, stack) {
      if (_context.mounted) {
        _context.go(
          ErrorScreen.route,
          extra: StackMoneyException(
            message: 'Error fetching thread messages',
            scope: ExceptionScope.business,
            payload: {'threadId': _thread.id},
            exception: e as Exception,
            stackTrace: stack,
          ),
        );
      }
    }
  }

  void _listenToMessages() {
    _messagesSubscription?.cancel();
    _messagesSubscription =
        _cfoService.getMessagesStream(_thread.id).listen((remoteMessages) {
          messagesNotifier.value = remoteMessages;
          scrollToBottom();
        });
  }

  /// Get draft if exists
  void _recoveryDraft() {
    _cfoService.getDraft(_thread.id).then((result) {
      result.fold(
        onSuccess: (text) => messageController.text = text ?? '',
        onFailure: (_) => messageController.text = '',
      );
    });
  }

  /// Has CFO message
  bool hasCfoMessage() {
    return messages.where((m) => m.sender == MessageSender.cfoAi).isNotEmpty;
  }

  /// Draft message saving locally
  void draftMessage() {
    _cfoService.draftMessage(_thread.id, messageController.text);
  }

  void sendSuggestion(CfoStarterSuggestion suggestion) {
    if (_context.mounted) {
      final l10n = AppLocalizations.of(_context)!;
      messageController.text = suggestion.prompt(l10n);
      sendMessage();
    }
  }

  /// Send a new message on the thread
  Future<void> sendMessage({ChatMessageModel? retry}) async {
    final l10n = AppLocalizations.of(_context)!;

    /// Message or controller text
    final cleanText = retry?.text ?? messageController.text.trim();

    if (retry == null) {
      if (cleanText.isEmpty || _isStreaming.value) return;
      messageController.text = '';
    }

    _isArchived.value = false;

    await _cfoService.sendAndGenerateResponse(
      thread: _thread,
      userPrompt: cleanText,
      retryUserMessage: retry,
      l10n: l10n,
    );
  }

  /// Re-send a failed user message without creating a new message document
  Future<void> retrySendMessage(ChatMessageModel failedUserMessage) async {
    final currentList = List<ChatMessageModel>.from(messagesNotifier.value);
    final index = currentList.indexWhere((m) => m.id == failedUserMessage.id);

    if (index != -1 && index + 1 < currentList.length) {
      final nextMsg = currentList[index + 1];
      if (nextMsg.sender == MessageSender.cfoAi) {
        await _cfoService.deleteMessage(_thread.id, nextMsg.id);
      }
    }

    await sendMessage(retry: failedUserMessage.copyWith(failedSend: false));
  }

  Future<bool> changeTitle(String title) async {
    SmLogger.debug('Change title', payload: {'title': title});

    final result = await _cfoService.updateThreadTitle(_thread.id, title);

    result.fold(
      onSuccess: (_) {
        titleController.text = title;
        _thread = _thread.copyWith(title: title);
      },
      onFailure: (_) {
        final l10n = AppLocalizations.of(_context)!;
        SmSnackBar(
          message: l10n.failUpdateThreadTitle,
          type: SnackBarType.error,
        );
      },
    );

    return result.isSuccess;
  }

  Future<void> handleActionResponse(
    String messageId,
    ActionStatus status,
  ) async {
    final index = messages.indexWhere((m) => m.id == messageId);
    if (index == -1) return;

    final message = messages[index];

    if (status == ActionStatus.approved) {
      await _acceptProposedAction(message);
    } else if (status == ActionStatus.rejected) {
      await _rejectProposedAction(message);
    }
  }

  /// Exec proposed action from AI
  Future<void> _acceptProposedAction(ChatMessageModel message) async {
    final action = message.proposedAction;
    if (action == null) return;

    try {
      _aiActionService.handleAction(action);

      /// Update action to "applied" and save
      final updatedAction = action.copyWith(status: ActionStatus.approved);
      final updatedMessage = message.copyWith(proposedAction: updatedAction);

      await _cfoService.saveMessage(_thread.id, updatedMessage);

      /// Update local
      final updatedList = List<ChatMessageModel>.from(messagesNotifier.value);
      final index = updatedList.indexWhere((m) => m.id == message.id);
      if (index != -1) {
        updatedList[index] = updatedMessage;
        messagesNotifier.value = updatedList;
      }
    } catch (e, stack) {
      SmLogger.error(
        'Failed to apply proposed action',
        exception: e,
        payload: action.toJson(),
        stackTrace: stack,
      );
    }
  }

  /// Refuse CFO suggestion
  Future<void> _rejectProposedAction(ChatMessageModel message) async {
    final action = message.proposedAction;
    if (action == null) return;

    final updatedAction = action.copyWith(status: ActionStatus.rejected);
    final updatedMessage = message.copyWith(proposedAction: updatedAction);

    await _cfoService.saveMessage(_thread.id, updatedMessage);

    final updatedList = List<ChatMessageModel>.from(messagesNotifier.value);
    final index = updatedList.indexWhere((m) => m.id == message.id);
    if (index != -1) {
      updatedList[index] = updatedMessage;
      messagesNotifier.value = updatedList;
    }
  }

  Future<void> toggleArchiveThread() async {
    await _chatsManager.toggleArchiveThread(thread);
    _isArchived.value = !thread.isArchived;
    if (!_context.mounted) return;
    if (!thread.isArchived) _context.pop();
  }

  Future<void> deleteThread() async {
    final shouldDelete = await _showTerminalConfirmDialog();
    if (shouldDelete == true) {
      _purgeChatThread();
    }
  }

  Future<bool?> _showTerminalConfirmDialog() async {
    await Future.delayed(Duration.zero);
    return _chatsManager.showTerminalConfirmDialog(thread.title);
  }

  Future<void> _purgeChatThread() async {
    await _chatsManager.purgeChatThread(thread.id);
    if (!_context.mounted) return;
    _context.pop();
  }

  Future<void> shareChat() async {
    await ExportService().shareChatMessages(titleController.text, messages);
  }

  Future<void> shareToAi() async {
    final exportModel = await ExportService().exportToLLM(
      chatName: titleController.text,
      messages: messages,
    );

    if (_context.mounted) {
      final l10n = AppLocalizations.of(_context)!;

      showDialog(
        context: _context,
        barrierDismissible: true,
        builder: (dialogContext) => SmDialog(
          color: StackMoneyTheme.cyanNeon,
          title: l10n.exportToAi,
          note: l10n.howToShareLLM,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              SmChipButton(
                l10n.copy,
                icon: Icons.copy_rounded,
                color: StackMoneyTheme.platinumSilver,
                onTap: () {
                  Clipboard.setData(ClipboardData(text: exportModel.toMD()));
                  dialogContext.pop();
                  SmSnackBar(
                    message: l10n.markdownCopied,
                    type: SnackBarType.info,
                  ).show(_context);
                },
              ),
              SmChipButton(
                l10n.share,
                icon: Icons.screen_share_outlined,
                color: StackMoneyTheme.platinumSilver,
                onTap: () {
                  dialogContext.pop();
                  ExportService().shareMarkdownFile(exportModel);
                },
              ),
            ],
          ),
        ),
      );
    }
  }

  void scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scrollController.hasClients) {
        final maxExtent =
            scrollController.position.maxScrollExtent -
            AppSizes.cfoMessagesMaxExtent;

        scrollController.animateTo(
          maxExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _onScroll() {
    if (!scrollController.hasClients) return;

    final position = scrollController.position;

    _isAtBottom.value =
        position.pixels >=
        position.maxScrollExtent - AppSizes.cfoSendMaxBarHeight;
  }

  void dispose() {
    _messagesSubscription?.cancel();
    _cfoService.activeGenerationsNotifier.removeListener(_onActiveGenerationsChanged);
    messagesNotifier.dispose();
    _isStreaming.dispose();
    _isArchived.dispose();
    _isAtBottom.dispose();
    scrollController.dispose();
    titleController.dispose();
    messageController.dispose();
  }
}
