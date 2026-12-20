import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:employee_app/core/domain/entities/user_role.dart';
import 'package:employee_app/core/theme/app_colors.dart';
import 'package:employee_app/core/theme/app_theme.dart';
import 'package:employee_app/core/widgets/widgets.dart';

void main() {
  group('AppTheme role selection', () {
    test(
      'returns EmployeeTheme for null/employee and AdminTheme for admin',
      () {
        final defaultTheme = AppTheme.forRole(null);
        final employeeTheme = AppTheme.forRole(UserRole.employee);
        final adminTheme = AppTheme.forRole(UserRole.admin);

        expect(defaultTheme.colorScheme.primary, AppColors.employeePrimary);
        expect(employeeTheme.colorScheme.primary, AppColors.employeePrimary);
        expect(adminTheme.colorScheme.primary, AppColors.adminPrimary);
      },
    );
  });

  group('Core reusable widgets', () {
    testWidgets(
      'CrmStatusBadge renders all five CRM statuses with expected colors',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.forRole(UserRole.employee),
            home: const Scaffold(
              body: Wrap(
                children: [
                  CrmStatusBadge(status: CrmStatusType.pending),
                  CrmStatusBadge(status: CrmStatusType.called),
                  CrmStatusBadge(status: CrmStatusType.followUp),
                  CrmStatusBadge(status: CrmStatusType.completed),
                  CrmStatusBadge(status: CrmStatusType.overdue),
                ],
              ),
            ),
          ),
        );

        expect(find.text('Pending'), findsOneWidget);
        expect(find.text('Called'), findsOneWidget);
        expect(find.text('Follow-up'), findsOneWidget);
        expect(find.text('Completed'), findsOneWidget);
        expect(find.text('Overdue'), findsOneWidget);

        expect(CrmStatusType.pending.foregroundColor, AppColors.statusPending);
        expect(CrmStatusType.called.foregroundColor, AppColors.statusCalled);
        expect(
          CrmStatusType.followUp.foregroundColor,
          AppColors.statusFollowUp,
        );
        expect(
          CrmStatusType.completed.foregroundColor,
          AppColors.statusCompleted,
        );
        expect(CrmStatusType.overdue.foregroundColor, AppColors.statusOverdue);
      },
    );

    testWidgets('AppPrimaryButton disables taps while loading', (tester) async {
      var taps = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.forRole(UserRole.employee),
          home: Scaffold(
            body: AppPrimaryButton(
              label: 'Submit',
              isLoading: true,
              onPressed: () => taps++,
            ),
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Submit'), findsNothing);
      await tester.tap(find.byType(FilledButton));
      expect(taps, 0);
    });

    testWidgets('StatSummaryCard and AppErrorView trigger callbacks cleanly', (
      tester,
    ) async {
      var cardTapped = false;
      var retried = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.forRole(UserRole.employee),
          home: Scaffold(
            body: Column(
              children: [
                StatSummaryCard(
                  value: '12',
                  label: 'My Leads',
                  icon: Icons.people_outline,
                  onTap: () => cardTapped = true,
                ),
                AppErrorView(
                  message: 'Failed to load data',
                  onRetry: () => retried = true,
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.text('12'));
      await tester.tap(find.text('Retry'));

      expect(cardTapped, isTrue);
      expect(retried, isTrue);
    });
  });
}
