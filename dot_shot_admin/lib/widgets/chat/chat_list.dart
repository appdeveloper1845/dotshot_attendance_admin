import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_text_styles.dart';
import '../../features/chat/controllers/chat_controller.dart';
import '../common/employee_avatar.dart';
import '../common/shimmer_loading.dart';
import 'chat_list_item.dart';

class ChatList extends StatelessWidget {
  final ChatController controller;
  final ValueChanged<String> onSelectConversation;
  final VoidCallback? onBack;

  const ChatList({
    super.key,
    required this.controller,
    required this.onSelectConversation,
    this.onBack,
  });

  void _showNewChatDialog(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenWidth = MediaQuery.sizeOf(context).width;

    showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        String query = '';
        return StatefulBuilder(
          builder: (ctx, setState) {
            final q = query.trim().toLowerCase();
            final employees = controller.employees.where((e) {
              if (q.isEmpty) return true;
              return e.name.toLowerCase().contains(q) ||
                  e.id.toLowerCase().contains(q) ||
                  e.department.toLowerCase().contains(q);
            }).toList();

            return AlertDialog(
              backgroundColor:
                  isDark ? AppColors.darkCard : AppColors.lightCard,
              shape: RoundedRectangleBorder(
                borderRadius: AppDimensions.roundedLarge,
                side: BorderSide(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'New Conversation',
                      style: AppTextStyles.h2(
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.pop(dialogCtx),
                  ),
                ],
              ),
              content: SizedBox(
                width: (screenWidth - 96).clamp(0.0, 440.0),
                height: 380,
                child: Column(
                  children: [
                    TextField(
                      autofocus: true,
                      onChanged: (val) => setState(() => query = val),
                      style: AppTextStyles.body(
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Search employee by name, ID, department...',
                        prefixIcon: Icon(Icons.search, size: 18),
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: employees.isEmpty
                          ? Center(
                              child: Text(
                                'No matching employees found',
                                style: AppTextStyles.body(
                                  color: isDark
                                      ? AppColors.darkTextMuted
                                      : AppColors.lightTextMuted,
                                ),
                              ),
                            )
                          : ListView.builder(
                              itemCount: employees.length,
                              itemBuilder: (context, index) {
                                final emp = employees[index];
                                return ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  leading: EmployeeAvatar(
                                    initials: emp.initials,
                                    photoUrl: emp.photoUrl,
                                    size: 38,
                                    isCircle: true,
                                  ),
                                  title: Text(
                                    emp.name,
                                    style: AppTextStyles.bodyMedium(
                                      color: isDark
                                          ? AppColors.darkTextPrimary
                                          : AppColors.lightTextPrimary,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${emp.id} • ${emp.department}',
                                    style: AppTextStyles.caption(
                                      color: isDark
                                          ? AppColors.darkTextMuted
                                          : AppColors.lightTextMuted,
                                    ),
                                  ),
                                  trailing: const Icon(
                                    Icons.chat_bubble_outline,
                                    size: 18,
                                    color: AppColors.primary,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: AppDimensions.roundedMedium,
                                  ),
                                  onTap: () {
                                    Navigator.pop(dialogCtx);
                                    controller
                                        .startConversationWithEmployee(emp);
                                    final id = controller
                                        .selectedConversationId.value;
                                    if (id != null) {
                                      onSelectConversation(id);
                                    }
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildFilterTab(
    String label,
    String filterValue,
    int? count,
    bool isDark,
  ) {
    final isSelected = controller.filter.value == filterValue;

    return GestureDetector(
      onTap: () => controller.setFilter(filterValue),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primaryTint
              : (isDark ? AppColors.darkBackground : const Color(0xFFF1F5F9)),
          borderRadius: AppDimensions.roundedMedium,
          border: Border.all(
            color: isSelected ? AppColors.primaryBorder : Colors.transparent,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: AppTextStyles.caption(
                color: isSelected
                    ? AppColors.primary
                    : (isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary),
                weight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            if (count != null && count > 0) ...[
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color:
                      isSelected ? AppColors.primary : AppColors.darkTextMuted,
                  borderRadius: AppDimensions.roundedFull,
                ),
                child: Text(
                  '$count',
                  style: AppTextStyles.caption(
                    color: Colors.white,
                    weight: FontWeight.w800,
                  ).copyWith(fontSize: 10),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Obx(() {
      final conversations = controller.filteredConversations;
      final unreadTotal = controller.totalUnreadCount;
      final isSearchActive = controller.searchQuery.value.isNotEmpty;
      final error = controller.errorMessage.value;
      final selectedId = controller.selectedConversationId.value;

      return Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : AppColors.lightSidebar,
          border: Border(
            right: BorderSide(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              width: 1,
            ),
          ),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color:
                        isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    width: 0.8,
                  ),
                ),
              ),
              child: Row(
                children: [
                  if (onBack != null)
                    GestureDetector(
                      onTap: onBack,
                      child: Container(
                        width: 36,
                        height: 36,
                        margin: const EdgeInsets.only(right: 10),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkBackground
                              : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isDark
                                ? AppColors.darkBorder
                                : AppColors.lightBorder,
                          ),
                        ),
                        child: Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 15,
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary,
                        ),
                      ),
                    ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            Text(
                              'Messages',
                              style: AppTextStyles.h2(
                                color: isDark
                                    ? AppColors.darkTextPrimary
                                    : AppColors.lightTextPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (unreadTotal > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  borderRadius: AppDimensions.roundedFull,
                                ),
                                child: Text(
                                  '$unreadTotal new',
                                  style: AppTextStyles.caption(
                                    color: Colors.white,
                                    weight: FontWeight.w700,
                                  ).copyWith(fontSize: 10),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 1),
                        Text(
                          'Manage conversations',
                          style: AppTextStyles.caption(
                            color: isDark
                                ? AppColors.darkTextMuted
                                : AppColors.lightTextMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (controller.canAccessChats)
                    Tooltip(
                      message: 'New Conversation',
                      child: InkWell(
                        onTap: () => _showNewChatDialog(context),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AppColors.primary.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.add_comment_outlined,
                                size: 16,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'New',
                                style: AppTextStyles.caption(
                                  color: AppColors.primary,
                                  weight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.12),
                    borderRadius: AppDimensions.roundedMedium,
                    border: Border.all(
                      color: AppColors.error.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        size: 16,
                        color: AppColors.error,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          error,
                          style: AppTextStyles.caption(
                            color: AppColors.error,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: controller.refreshConversations,
                        child: const Text(
                          'Retry',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
              child: SizedBox(
                height: 40,
                child: TextField(
                  onChanged: controller.setSearchQuery,
                  style: AppTextStyles.body(
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Search by name, ID or email...',
                    hintStyle: AppTextStyles.body(
                      color: isDark
                          ? AppColors.darkTextMuted
                          : AppColors.lightTextMuted,
                    ).copyWith(fontSize: 13),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      size: 18,
                      color: isDark
                          ? AppColors.darkTextMuted
                          : AppColors.lightTextMuted,
                    ),
                    suffixIcon: isSearchActive
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 16),
                            color: isDark
                                ? AppColors.darkTextMuted
                                : AppColors.lightTextMuted,
                            onPressed: () => controller.setSearchQuery(''),
                          )
                        : null,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    filled: true,
                    fillColor: isDark
                        ? AppColors.darkBackground
                        : const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(
                        color: isDark
                            ? AppColors.darkBorder
                            : AppColors.lightBorder,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(
                        color: isDark
                            ? AppColors.darkBorder
                            : AppColors.lightBorder,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(
                        color: AppColors.primary,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  _buildFilterTab('All', 'all', null, isDark),
                  const SizedBox(width: 8),
                  _buildFilterTab('Unread', 'unread', unreadTotal, isDark),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: controller.isLoading.value &&
                      controller.allConversations.isEmpty
                  ? const ChatListSkeleton()
                  : conversations.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color: AppColors.primary
                                        .withValues(alpha: 0.1),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppColors.primary
                                          .withValues(alpha: 0.25),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.chat_bubble_outline_rounded,
                                    size: 26,
                                    color: AppColors.primary,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  isSearchActive
                                      ? 'No results found'
                                      : 'No conversations yet',
                                  style: AppTextStyles.h3(
                                    color: isDark
                                        ? AppColors.darkTextPrimary
                                        : AppColors.lightTextPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  isSearchActive
                                      ? 'No chats matched "${controller.searchQuery.value}".'
                                      : 'Start a direct chat with an employee to discuss attendance and updates.',
                                  style: AppTextStyles.bodySmall(
                                    color: isDark
                                        ? AppColors.darkTextMuted
                                        : AppColors.lightTextMuted,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          itemCount: conversations.length,
                          itemBuilder: (context, index) {
                            final conv = conversations[index];
                            return ChatListItem(
                              conversation: conv,
                              isSelected: conv.id == selectedId,
                              onTap: () => onSelectConversation(conv.id),
                            );
                          },
                        ),
            ),
          ],
        ),
      );
    });
  }
}
