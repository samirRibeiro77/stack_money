import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:stack_money/core/constants/app_sizes.dart';
import 'package:stack_money/core/helpers/stack_money_string.dart';
import 'package:stack_money/core/l10n/app_localizations.dart';
import 'package:stack_money/core/theme/theme.dart';
import 'package:stack_money/core/widgets/glass_popup_menu.dart';
import 'package:stack_money/core/widgets/glassmorphism_effect.dart';
import 'package:stack_money/core/widgets/sm_dialog.dart';
import 'package:stack_money/data/enum/personal_cfo_actions.dart';
import 'package:stack_money/domain/service/export_service.dart';
import 'package:stack_money/features/plan_edit/widgets/editable_title.dart';

class ChatHeader extends StatelessWidget {
  final String title;
  final bool isArchived;
  final bool hasCfoResponse;
  final ValueChanged<String> saveTitle;
  final VoidCallback onAiShare;
  final VoidCallback onShare;
  final VoidCallback toggleArchive;
  final VoidCallback onDelete;

  const ChatHeader({
    required this.title,
    required this.isArchived,
    required this.hasCfoResponse,
    required this.saveTitle,
    required this.onAiShare,
    required this.onShare,
    required this.toggleArchive,
    required this.onDelete,
    super.key,
  });

  void _handleAction(PersonalCfoActions action, BuildContext context) {
    switch (action) {
      case PersonalCfoActions.exportToAi:
        onAiShare();
        break;
      case PersonalCfoActions.share:
        onShare();
        break;
      case PersonalCfoActions.currentData:
        _showCurrentData(context);
        break;
      case PersonalCfoActions.archive:
        toggleArchive();
        break;
      case PersonalCfoActions.unarchive:
        toggleArchive();
        break;
      case PersonalCfoActions.delete:
        onDelete();
        break;
    }
  }

  void _showCurrentData(BuildContext context) async {
    final data = await ExportService().extractDataToAI();

    if (context.mounted) {
      final l10n = AppLocalizations.of(context)!;

      final until = StackMoneyString.formatDate(
        data.history.first.date.toDate(),
        showYear: true,
        fullYear: true,
        hideSameYear: false,
      );

      final from = StackMoneyString.formatDate(
        data.history.last.date.toDate(),
        showYear: true,
        fullYear: true,
        hideSameYear: false,
      );

      final message = l10n.contextMessage(
        data.buckets.length,
        from,
        data.currentPlan?.name ?? l10n.noCurrentPlan,
        until,
      );

      showDialog(
        context: context,
        builder: (dialogContext) => SmDialog(
          color: StackMoneyTheme.platinumSilver,
          title: l10n.context,
          message: message,
        ),
      );
    }
  }

  List<PersonalCfoActions> get filteredActions => PersonalCfoActions.values
      .where(
        (a) =>
            a !=
            (isArchived
                ? PersonalCfoActions.archive
                : PersonalCfoActions.unarchive),
      )
      .toList();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: AppSizes.sizedBoxSmall),
      child: Row(
        children: [
          /// Leading
          GestureDetector(
            onTap: () => context.pop(),
            child: GlassmorphismEffect(
              borderRadius: AppSizes.avatarRadius,
              borderColor: StackMoneyTheme.cyanNeon,
              borderWidth: AppSizes.min,
              containerHeight: AppSizes.cfoAppBarHeight,
              child: SizedBox.square(
                dimension: AppSizes.cfoAppBarBackButton,
                child: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: StackMoneyTheme.cyanNeon,
                  size: AppSizes.x10,
                ),
              ),
            ),
          ),

          if (title.isNotEmpty || hasCfoResponse) ...[
            /// Title
            SizedBox(width: AppSizes.sizedBoxSmall),
            Expanded(
              child: GlassmorphismEffect(
                borderColor: StackMoneyTheme.cyanNeon,
                borderWidth: AppSizes.min,
                containerHeight: AppSizes.cfoAppBarHeight,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: AppSizes.min),
                  child: EditableTitle(
                    title,
                    removeUnderlineBorder: true,
                    onSave: saveTitle,
                  ),
                ),
              ),
            ),
            SizedBox(width: AppSizes.sizedBoxSmall),

            /// Actions
            GlassmorphismEffect(
              borderRadius: AppSizes.avatarRadius,
              borderColor: StackMoneyTheme.cyanNeon,
              borderWidth: AppSizes.min,
              containerHeight: AppSizes.cfoAppBarHeight,
              child: SizedBox.square(
                dimension: AppSizes.cfoAppBarActionButton,
                child: GlassPopupMenu<PersonalCfoActions>(
                  iconColor: StackMoneyTheme.cyanNeon,
                  iconSize: AppSizes.x10,
                  onSelected: (action) => _handleAction(action, context),
                  items: filteredActions,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
