import 'package:flutter/material.dart';
import 'package:stack_money/core/constants/app_sizes.dart';
import 'package:stack_money/core/l10n/app_localizations.dart';
import 'package:stack_money/core/theme/theme.dart';
import 'package:stack_money/core/widgets/glassmorphism_effect.dart';
import 'package:stack_money/data/helper/asset_name.dart';
import 'package:stack_money/data/models/chat_message_model.dart';
import 'package:stack_money/data/models/chat_thread_model.dart';
import 'package:stack_money/features/personal_cfo/manager/personal_cfo_manager.dart';
import 'package:stack_money/features/personal_cfo/widgets/ai_message.dart';
import 'package:stack_money/features/personal_cfo/widgets/cfo_starter_suggestions_grid.dart';
import 'package:stack_money/features/personal_cfo/widgets/chat_header.dart';
import 'package:stack_money/features/personal_cfo/widgets/scroll_to_bottom_icon.dart';
import 'package:stack_money/features/personal_cfo/widgets/send_message.dart';
import 'package:stack_money/features/personal_cfo/widgets/user_message.dart';

class PersonalCfoScreen extends StatefulWidget {
  final ChatThreadModel? thread;

  static const route = '/personal_cfo';

  const PersonalCfoScreen({this.thread, super.key});

  @override
  State<PersonalCfoScreen> createState() => _PersonalCfoScreenState();
}

class _PersonalCfoScreenState extends State<PersonalCfoScreen> {
  late final PersonalCfoManager _manager;
  final _showTitle = ValueNotifier(false);

  @override
  void initState() {
    super.initState();
    _manager = PersonalCfoManager(widget.thread, context);
  }

  @override
  void dispose() {
    _manager.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final textTheme = Theme.of(context).textTheme;

    final double keyboardHeight = MediaQuery.of(context).viewInsets.bottom;
    final bool isKeyboardActive = keyboardHeight > 0;
    final double topSafeArea = MediaQuery.of(context).padding.top;
    final double bottomSafeArea =
        MediaQuery.of(context).padding.bottom + AppSizes.min;

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (_, _) => _manager.draftMessage(),
      child: Scaffold(
        backgroundColor: StackMoneyTheme.background,
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            /// Background
            Positioned.fill(
              child: Image.asset(
                AssetName.chatBackground,
                fit: BoxFit.fill,
                opacity: const AlwaysStoppedAnimation(0.55),
              ),
            ),

            /// Stream Messages
            ValueListenableBuilder<List<ChatMessageModel>>(
              valueListenable: _manager.messagesNotifier,
              builder: (_, messages, _) {
                if (messages.isEmpty) {
                  _showTitle.value = false;
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l10n.chatEmpty,
                          textAlign: TextAlign.center,
                          style: textTheme.labelLarge,
                        ),
                        CfoStarterSuggestionsGrid(
                          onSuggestionSelected: _manager.sendSuggestion,
                        ),
                      ],
                    ),
                  );
                }

                _showTitle.value = true;
                return ListView.builder(
                  controller: _manager.scrollController,
                  padding: EdgeInsets.only(
                    top:
                        topSafeArea +
                        AppSizes.cfoAppBarHeight +
                        AppSizes.sizedBoxMedium,
                    bottom:
                        bottomSafeArea +
                        AppSizes.cfoSendMaxBarHeight +
                        keyboardHeight,
                  ),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final msg = messages[index];

                    if (msg.sender.isUser) {
                      return UserMessage(
                        msg: msg,
                        onRetry: () => _manager.retrySendMessage(msg),
                      );
                    }

                    return AiMessage(
                      msg: msg,
                      handleActionResponse: _manager.handleActionResponse,
                    );
                  },
                );
              },
            ),

            /// Send Message
            Positioned(
              left: AppSizes.min,
              right: AppSizes.min,
              bottom: isKeyboardActive
                  ? keyboardHeight + AppSizes.cfoKeyboardOpen
                  : bottomSafeArea,
              child: ValueListenableBuilder(
                valueListenable: _manager.isStreaming,
                builder: (_, isStreaming, _) {
                  return SendMessage(
                    controller: _manager.messageController,
                    isStreaming: isStreaming,
                    onSend: _manager.sendMessage,
                  );
                },
              ),
            ),

            /// Scroll to bottom
            Positioned(
              right: AppSizes.min,
              bottom: isKeyboardActive
                  ? keyboardHeight + AppSizes.cfoKeyboardOpen + AppSizes.x30
                  : bottomSafeArea + AppSizes.x26,
              child: ScrollToBottomIcon(
                isAtBottom: _manager.isAtBottom,
                onTap: _manager.scrollToBottom,
              ),
            ),

            /// Chat Header
            Positioned(
              left: AppSizes.min,
              right: AppSizes.min,
              top: topSafeArea,
              child: ValueListenableBuilder(
                valueListenable: _manager.titleController,
                builder: (_, title, _) {
                  return ValueListenableBuilder(
                    valueListenable: _manager.isArchived,
                    builder: (_, isArchived, _) {
                      return ValueListenableBuilder(
                        valueListenable: _showTitle,
                        builder: (_, showTitle, _) {
                          return ChatHeader(
                            title: title.text,
                            isArchived: isArchived,
                            showTitle: showTitle,
                            saveTitle: _manager.changeTitle,
                            onAiShare: _manager.shareToAi,
                            onShare: _manager.shareChat,
                            toggleArchive: _manager.toggleArchiveThread,
                            onDelete: _manager.deleteThread,
                          );
                        },
                      );
                    },
                  );
                },
              ),
            ),

            /// Header SafeArea
            Positioned(
              top: 0,
              right: 0,
              left: 0,
              child: GlassmorphismEffect(
                borderRadius: 0,
                containerHeight: topSafeArea - AppSizes.x2,
                backgroundColor: StackMoneyTheme.background,
                borderColor: StackMoneyTheme.background,
                child: SizedBox.shrink(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
