import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/responsive/screen_type.dart';
import '../../../models/employee.dart';
import '../../../repositories/employee_repository.dart';
import '../../../widgets/common/action_button.dart';
import '../../../widgets/common/empty_state.dart';
import '../../../widgets/common/search_input.dart';
import '../../../widgets/common/shimmer_loading.dart';
import '../widgets/add_employee_dialog.dart';
import '../widgets/employee_card.dart';
import '../widgets/employee_profile_dialog.dart';
import '../widgets/employee_table.dart';

class EmployeesScreen extends StatefulWidget {
  final EmployeeRepository employeeRepo;

  const EmployeesScreen({super.key, required this.employeeRepo});

  @override
  State<EmployeesScreen> createState() => _EmployeesScreenState();
}

class _EmployeesScreenState extends State<EmployeesScreen> {
  void _openAddEmployeeDialog() {
    final messenger = ScaffoldMessenger.of(context);
    showDialog(
      context: context,
      builder: (context) => AddEmployeeDialog(
        onEmployeeAdded: (newEmp) async {
          try {
            await widget.employeeRepo.addEmployee(newEmp);
            messenger.showSnackBar(
              SnackBar(
                backgroundColor: AppColors.primary,
                content: Text(
                  'Employee ${newEmp.name} (${newEmp.id}) added successfully!',
                  style: AppTextStyles.body(color: Colors.white),
                ),
              ),
            );
          } catch (e) {
            messenger.showSnackBar(
              SnackBar(
                backgroundColor: AppColors.error,
                content: Text(
                  'Failed to add employee: $e',
                  style: AppTextStyles.body(color: Colors.white),
                ),
              ),
            );
          }
        },
      ),
    );
  }

  void _showEmployeeProfile(Employee employee) {
    final messenger = ScaffoldMessenger.of(context);
    showDialog(
      context: context,
      builder: (context) => EmployeeProfileDialog(
        employee: employee,
        onUpdate: (updated) async {
          try {
            await widget.employeeRepo.updateEmployee(updated);
            messenger.showSnackBar(
              SnackBar(
                backgroundColor: AppColors.primary,
                content: Text(
                  'Profile for ${updated.name} updated.',
                  style: AppTextStyles.body(color: Colors.white),
                ),
              ),
            );
          } catch (e) {
            messenger.showSnackBar(
              SnackBar(
                backgroundColor: AppColors.error,
                content: Text(
                  'Failed to update profile: $e',
                  style: AppTextStyles.body(color: Colors.white),
                ),
              ),
            );
          }
        },
        onToggleStatus: () async {
          final nextActive = !employee.isActive;
          try {
            await widget.employeeRepo.toggleEmployeeStatus(
              employee.id,
              nextActive,
            );
            messenger.showSnackBar(
              SnackBar(
                backgroundColor: nextActive
                    ? AppColors.success
                    : AppColors.warning,
                content: Text(
                  'Employee ${employee.name} is now ${nextActive ? "Active" : "Inactive"}.',
                  style: AppTextStyles.body(color: Colors.white),
                ),
              ),
            );
          } catch (e) {
            messenger.showSnackBar(
              SnackBar(
                backgroundColor: AppColors.error,
                content: Text(
                  'Failed to update status: $e',
                  style: AppTextStyles.body(color: Colors.white),
                ),
              ),
            );
          }
        },
        onDelete: () async {
          try {
            await widget.employeeRepo.deleteEmployee(employee.id);
            messenger.showSnackBar(
              SnackBar(
                backgroundColor: AppColors.error,
                content: Text(
                  'Employee ${employee.name} removed from roster.',
                  style: AppTextStyles.body(color: Colors.white),
                ),
              ),
            );
          } catch (e) {
            messenger.showSnackBar(
              SnackBar(
                backgroundColor: AppColors.error,
                content: Text(
                  'Failed to delete employee: $e',
                  style: AppTextStyles.body(color: Colors.white),
                ),
              ),
            );
          }
        },
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.employeeRepo.initStream();
      }
    });
  }

  @override
  void didUpdateWidget(covariant EmployeesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.employeeRepo != widget.employeeRepo) {
      widget.employeeRepo.initStream();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = ResponsiveBreakpoints.isMobile(context);
    final repo = widget.employeeRepo;

    return ListenableBuilder(
      listenable: repo,
      builder: (context, _) {
        if (repo.isLoading && repo.allEmployees.isEmpty) {
          return const EmployeesSkeleton();
        }

        if (repo.errorMessage != null && repo.allEmployees.isEmpty) {
          return Align(
            alignment: Alignment.topCenter,
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: isMobile ? 16 : 28,
                vertical: 16,
              ),
              child: Padding(
                padding: const EdgeInsets.only(top: 10),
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
                      repo.errorMessage!,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.body(color: AppColors.error),
                    ),
                    const SizedBox(height: 20),
                    ActionButton(
                      icon: Icons.refresh,
                      text: 'Retry',
                      variant: ButtonVariant.primary,
                      onPressed: () => repo.refresh(),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final employees = repo.employees;

        return Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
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
                // ============================================================
                // SEARCH / FILTER / ADD EMPLOYEE
                // ============================================================
                _buildFilterBar(context, isDark, isMobile),

                // Small error message while data already exists
                if (repo.errorMessage != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.12),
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
                            repo.errorMessage!,
                            style: AppTextStyles.caption(
                              color: AppColors.error,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => repo.refresh(),
                          child: Text(
                            'Retry',
                            style: AppTextStyles.caption(
                              color: AppColors.error,
                              weight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 16),

                // ============================================================
                // EMPLOYEE CONTENT
                // ============================================================
                if (employees.isEmpty)
                  Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: EmptyState(
                        icon: Icons.people_outline,
                        title: 'No Employees Found',
                        description: repo.allEmployees.isEmpty
                            ? 'There are currently no employees in Firestore.'
                            : 'There are currently no employees matching your search criteria.',
                        actionText: repo.allEmployees.isEmpty
                            ? 'Add Employee'
                            : 'Clear Filters',
                        onAction: () {
                          if (repo.allEmployees.isEmpty) {
                            _openAddEmployeeDialog();
                          } else {
                            repo.setSearchQuery('');
                            repo.setSelectedDepartment('All Departments');
                          }
                        },
                      ),
                    ),
                  )
                else if (isMobile)
                  // ========================================================
                  // MOBILE
                  // ========================================================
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
                        onTap: () => _showEmployeeProfile(emp),
                      );
                    },
                  )
                else
                  // ========================================================
                  // DESKTOP / TABLET
                  // ========================================================
                  EmployeeTable(
                    employees: employees,
                    onEmployeeTap: _showEmployeeProfile,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFilterBar(BuildContext context, bool isDark, bool isMobile) {
    final repo = widget.employeeRepo;
    final searchField = SearchInput(
      hintText: 'Search employee, email or employee ID...',
      initialValue: repo.searchQuery,
      onChanged: repo.setSearchQuery,
    );

    final departmentDropdown = SizedBox(
      width: isMobile ? null : 200,
      height: 42,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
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
            value: repo.selectedDepartment,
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
            items: AppConstants.departments.map((dept) {
              return DropdownMenuItem<String>(value: dept, child: Text(dept));
            }).toList(),
            onChanged: (val) {
              if (val != null) repo.setSelectedDepartment(val);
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
      onPressed: _openAddEmployeeDialog,
    );

    if (isMobile) {
      return Column(
        children: [
          searchField,
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: departmentDropdown),
              const SizedBox(width: 8),
              addEmployeeBtn,
            ],
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: searchField),
        const SizedBox(width: 14),
        departmentDropdown,
        const SizedBox(width: 12),
        addEmployeeBtn,
      ],
    );
  }
}
