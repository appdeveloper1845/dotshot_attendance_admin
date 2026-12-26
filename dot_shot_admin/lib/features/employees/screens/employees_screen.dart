import 'package:flutter/material.dart';
import 'package:get/get.dart' hide ScreenType;
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/responsive/screen_type.dart';
import '../../../models/employee.dart';
import '../../../widgets/common/action_button.dart';
import '../../../widgets/common/empty_state.dart';
import '../../../widgets/common/search_input.dart';
import '../../../widgets/common/shimmer_loading.dart';
import '../controllers/employee_controller.dart';
import '../widgets/add_employee_dialog.dart';
import '../widgets/employee_card.dart';
import '../widgets/employee_profile_dialog.dart';
import '../widgets/employee_table.dart';

/// Pure GetX Employees screen. Contains ZERO legacy ChangeNotifier dependencies.
class EmployeesScreen extends StatelessWidget {
  final EmployeeController? controller;

  const EmployeesScreen({super.key, this.controller});

  void _showFeedback(
    BuildContext context, {
    required bool ok,
    required String message,
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: ok ? AppColors.primary : AppColors.error,
        content: Text(message, style: AppTextStyles.body(color: Colors.white)),
      ),
    );
  }

  void _openAddEmployeeDialog(BuildContext context, EmployeeController ctrl) {
    final messenger = ScaffoldMessenger.of(context);
    showDialog(
      context: context,
      builder: (_) => AddEmployeeDialog(
        onEmployeeAdded: (newEmp) async {
          final result = await ctrl.addEmployee(newEmp);
          messenger.showSnackBar(
            SnackBar(
              backgroundColor: result.ok ? AppColors.primary : AppColors.error,
              content: Text(
                result.message,
                style: AppTextStyles.body(color: Colors.white),
              ),
            ),
          );
        },
      ),
    );
  }

  void _showEmployeeProfile(
    BuildContext context,
    EmployeeController ctrl,
    Employee employee,
  ) {
    showDialog(
      context: context,
      builder: (_) => EmployeeProfileDialog(
        employee: employee,
        canEdit: ctrl.canEditEmployees,
        canManageRoles: ctrl.canManageRoles,
        canDelete: ctrl.canDeleteEmployees,
        onUpdate: (updated) async {
          final res = await ctrl.updateEmployee(updated);
          if (context.mounted) {
            _showFeedback(context, ok: res.ok, message: res.message);
          }
        },
        onToggleStatus: () async {
          final nextActive = !employee.isActive;
          final res = await ctrl.toggleEmployeeStatus(employee, nextActive);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                backgroundColor: res.ok
                    ? (nextActive ? AppColors.success : AppColors.warning)
                    : AppColors.error,
                content: Text(
                  res.message,
                  style: AppTextStyles.body(color: Colors.white),
                ),
              ),
            );
          }
        },
        onDelete: () async {
          final res = await ctrl.deleteEmployee(employee);
          if (context.mounted) {
            _showFeedback(context, ok: res.ok, message: res.message);
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = controller ?? EmployeeController.to;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = ResponsiveBreakpoints.isMobile(context);

    return Obx(() {
      if (ctrl.isLoading.value && ctrl.allEmployees.isEmpty) {
        return const EmployeesSkeleton();
      }

      final errorMsg = ctrl.errorMessage.value;
      if (errorMsg != null && ctrl.allEmployees.isEmpty) {
        return Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 16 : 28,
              vertical: 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline,
                  color: AppColors.error,
                  size: 48,
                ),
                const SizedBox(height: 16),
                Text(
                  'Failed to load employees',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.h3(
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  errorMsg,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body(color: AppColors.error),
                ),
                const SizedBox(height: 20),
                ActionButton(
                  icon: Icons.refresh,
                  text: 'Retry',
                  variant: ButtonVariant.primary,
                  onPressed: ctrl.refreshEmployees,
                ),
              ],
            ),
          ),
        );
      }

      final employees = ctrl.filteredEmployees;

      return RefreshIndicator(
        color: AppColors.primary,
        backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
        onRefresh: ctrl.refreshEmployees,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.only(
            left: isMobile ? 16 : 28,
            right: isMobile ? 16 : 28,
            top: 16,
            bottom: isMobile ? 16 : 28,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildFilterBar(context, ctrl, isDark, isMobile),

              if (errorMsg != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.errorTint,
                    borderRadius: AppDimensions.roundedSmall,
                    border: Border.all(
                      color: AppColors.error.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        color: AppColors.error,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          errorMsg,
                          style: AppTextStyles.caption(color: AppColors.error),
                        ),
                      ),
                      TextButton(
                        onPressed: ctrl.refreshEmployees,
                        child: Text(
                          'Retry',
                          style: AppTextStyles.caption(
                            color: AppColors.primary,
                            weight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 16),

              if (employees.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: EmptyState(
                    icon: Icons.people_outline,
                    title: 'No Employees Found',
                    description: ctrl.allEmployees.isEmpty
                        ? 'There are currently no employees in the directory.'
                        : 'No employees match your current search or department filter.',
                    actionText: ctrl.allEmployees.isEmpty
                        ? 'Add Employee'
                        : 'Clear Filters',
                    onAction: () {
                      if (ctrl.allEmployees.isEmpty) {
                        _openAddEmployeeDialog(context, ctrl);
                      } else {
                        ctrl.clearFilters();
                      }
                    },
                  ),
                )
              else if (isMobile)
                ListView.separated(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: employees.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final emp = employees[index];
                    return EmployeeCard(
                      employee: emp,
                      onTap: () => _showEmployeeProfile(context, ctrl, emp),
                    );
                  },
                )
              else
                EmployeeTable(
                  employees: employees,
                  onEmployeeTap: (emp) =>
                      _showEmployeeProfile(context, ctrl, emp),
                ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildFilterBar(
    BuildContext context,
    EmployeeController ctrl,
    bool isDark,
    bool isMobile,
  ) {
    final searchField = SearchInput(
      hintText: 'Search employee, email or employee ID...',
      initialValue: ctrl.searchQuery.value,
      onChanged: ctrl.setSearchQuery,
    );

    final depts = ctrl.availableDepartments;
    final currentDept = depts.contains(ctrl.selectedDepartment.value)
        ? ctrl.selectedDepartment.value
        : 'All Departments';

    final departmentDropdown = SizedBox(
      width: isMobile ? null : 190,
      height: 42,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : AppColors.lightCard,
          borderRadius: AppDimensions.roundedMedium,
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: 1,
          ),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: currentDept,
            isExpanded: true,
            icon: Icon(
              Icons.keyboard_arrow_down,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
            dropdownColor: isDark ? AppColors.darkCard : AppColors.lightCard,
            style: AppTextStyles.body(
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
            items: depts
                .map((d) => DropdownMenuItem<String>(value: d, child: Text(d)))
                .toList(),
            onChanged: (val) {
              if (val != null) ctrl.setSelectedDepartment(val);
            },
          ),
        ),
      ),
    );

    final sortDropdown = SizedBox(
      width: isMobile ? 130 : 145,
      height: 42,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : AppColors.lightCard,
          borderRadius: AppDimensions.roundedMedium,
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: 1,
          ),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<EmployeeSortOption>(
            value: ctrl.sortOption.value,
            isExpanded: true,
            icon: Icon(
              Icons.sort_rounded,
              size: 18,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
            dropdownColor: isDark ? AppColors.darkCard : AppColors.lightCard,
            style: AppTextStyles.bodySmall(
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
            items: const [
              DropdownMenuItem(
                value: EmployeeSortOption.nameAsc,
                child: Text('Name A–Z'),
              ),
              DropdownMenuItem(
                value: EmployeeSortOption.nameDesc,
                child: Text('Name Z–A'),
              ),
              DropdownMenuItem(
                value: EmployeeSortOption.idAsc,
                child: Text('Employee ID'),
              ),
              DropdownMenuItem(
                value: EmployeeSortOption.newest,
                child: Text('Newest'),
              ),
            ],
            onChanged: (val) {
              if (val != null) ctrl.setSortOption(val);
            },
          ),
        ),
      ),
    );

    final addEmployeeBtn = ActionButton(
      icon: Icons.person_add_alt_1_outlined,
      text: 'Add Employee',
      variant: ButtonVariant.primary,
      height: 42,
      onPressed: () => _openAddEmployeeDialog(context, ctrl),
    );

    if (isMobile) {
      return Column(
        children: [
          searchField,
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: departmentDropdown),
              const SizedBox(width: 8),
              sortDropdown,
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, child: addEmployeeBtn),
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: searchField),
        const SizedBox(width: 12),
        departmentDropdown,
        const SizedBox(width: 10),
        sortDropdown,
        const SizedBox(width: 12),
        addEmployeeBtn,
      ],
    );
  }
}
