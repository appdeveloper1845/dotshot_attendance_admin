import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_text_styles.dart';
import '../../repositories/chat_repository.dart';
import '../../repositories/employee_repository.dart';
import '../common/employee_avatar.dart';
import '../common/shimmer_loading.dart';
import 'chat_list_item.dart';

class ChatList extends StatelessWidget {
  final ChatRepository chatRepo;
  final EmployeeRepository? employeeRepo;
  final Function(String conversationId) onSelectConversation;
  final VoidCallback? onBack;

  const ChatList({
    super.key,
    required this.chatRepo,
    this.employeeRepo,
    required this.onSelectConversation,
    this.onBack,
  });

  void _showNewChatDialog(BuildContext context) {
    if (employeeRepo == null) return;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenWidth = MediaQuery.sizeOf(context).width;

    showDialog(
      context: context,
      builder: (context) {
        String query = '';
        return StatefulBuilder(
          builder: (context, setState) {
            final employees = employeeRepo!.employees.where((e) {
              if (query.isEmpty) return true;
              return e.name.toLowerCase().contains(query.toLowerCase()) ||
                  e.id.toLowerCase().contains(query.toLowerCase()) ||
                  e.department.toLowerCase().contains(query.toLowerCase());
            }).toList();

            return AlertDialog(
              backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
              shape: RoundedRectangleBorder(
                borderRadius: AppDimensions.roundedLarge,
                side: BorderSide(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'New Conversation',
                    style: AppTextStyles.h2(
                      color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              content: SizedBox(
                width: (screenWidth - 96).clamp(0.0, 440.0),
                height: 400,
                child: Column(
                  children: [
                    TextField(
                      autofocus: true,
                      onChanged: (val) => setState(() => query = val),
                      style: AppTextStyles.body(
                        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Search employee by name, ID, department...',
                        prefixIcon: const Icon(Icons.search, size: 18),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: employees.isEmpty
                          ? Center(
                              child: Text(
                                'No matching employees found',
                                style: AppTextStyles.body(
                                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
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
                                    Navigator.pop(context);
                                    chatRepo.startConversationWithEmployee(emp);
                                    if (chatRepo.selectedConversationId != null) {
                                      onSelectConversation(chatRepo.selectedConversationId!);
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
    BuildContext context,
    String label,
    String filterValue,
    int? count,
    bool isDark,
  ) {
    final isSelected = chatRepo.filter == filterValue;

    return GestureDetector(
      onTap: () => chatRepo.setFilter(filterValue),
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
                    : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
                weight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            if (count != null && count > 0) ...[
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primary : AppColors.darkTextMuted,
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
    final conversations = chatRepo.conversations;
    final unreadTotal = chatRepo.totalUnreadCount;
    final isSearchActive = chatRepo.searchQuery.isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSidebar : AppColors.lightSidebar,
        border: Border(
          right: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: 1,
          ),
        ),
      ),
      child: Column(
        children: [
          // Professional Page Header
          Container(
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  width: 0.8,
                ),
              ),
            ),
            child: Row(
              children: [
                if (onBack != null) ...[
                  GestureDetector(
                    onTap: onBack,
                    child: Container(
                      width: 36,
                      height: 36,
                      margin: const EdgeInsets.only(right: 10),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF141D30) : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                        ),
                      ),
                      child: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 15,
                        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                      ),
                    ),
                  ),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Messages',
                            style: AppTextStyles.h2(
                              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                            ),
                          ),
                          if (unreadTotal > 0) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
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
                        ],
                      ),
                      const SizedBox(height: 1),
                      Text(
                        'Manage conversations',
                        style: AppTextStyles.caption(
                          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (employeeRepo != null) ...[
                  Tooltip(
                    message: 'New Conversation',
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => _showNewChatDialog(context),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AppColors.primary.withValues(alpha: 0.25),
                              width: 1,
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
                              const SizedBox(width: 5),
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
                  ),
                ],
              ],
            ),
          ),

          // Search Field
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: SizedBox(
              height: 40,
              child: TextField(
                onChanged: (val) => chatRepo.setSearchQuery(val),
                style: AppTextStyles.body(
                  color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                ),
                decoration: InputDecoration(
                  hintText: 'Search by name, ID or email...',
                  hintStyle: AppTextStyles.body(
                    color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                  ).copyWith(fontSize: 13),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: 18,
                    color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                  ),
                  suffixIcon: isSearchActive
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 16),
                          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                          onPressed: () => chatRepo.setSearchQuery(''),
                        )
                      : null,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  filled: true,
                  fillColor: isDark ? const Color(0xFF111928) : const Color(0xFFF8FAFC),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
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

          // Filter Tabs
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Row(
              children: [
                _buildFilterTab(context, 'All', 'all', null, isDark),
                const SizedBox(width: 8),
                _buildFilterTab(context, 'Unread', 'unread', unreadTotal, isDark),
              ],
            ),
          ),

          const SizedBox(height: 6),

          // Conversation List
          Expanded(
            child: chatRepo.isLoading && chatRepo.allConversations.isEmpty
                ? const ChatListSkeleton()
                : conversations.isEmpty
                    ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.1),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.primary.withValues(alpha: 0.25),
                                width: 1.5,
                              ),
                            ),
                            child: const Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 28,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            isSearchActive
                                ? 'No results found'
                                : 'No conversations yet',
                            style: AppTextStyles.h3(
                              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            isSearchActive
                                ? 'No chats matched "${chatRepo.searchQuery}". Try a different name or ID.'
                                : 'Start a direct chat with team employees to discuss attendance and updates.',
                            style: AppTextStyles.bodySmall(
                              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          if (employeeRepo != null && !isSearchActive) ...[
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              ),
                              icon: const Icon(Icons.add_comment_outlined, size: 16),
                              label: const Text('Start New Chat', style: TextStyle(fontWeight: FontWeight.w600)),
                              onPressed: () => _showNewChatDialog(context),
                            ),
                          ],
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    itemCount: conversations.length,
                    itemBuilder: (context, index) {
                      final conv = conversations[index];
                      final isSelected = conv.id == chatRepo.selectedConversationId;

                      return ChatListItem(
                        conversation: conv,
                        isSelected: isSelected,
                        onTap: () {
                          onSelectConversation(conv.id);
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
