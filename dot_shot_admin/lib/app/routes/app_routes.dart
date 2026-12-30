/// Centralized named route constants for DotShot Admin.
class AppRoutes {
  AppRoutes._();

  static const String splash = '/';
  static const String login = '/login';
  static const String forgotPassword = '/forgot-password';
  static const String shell = '/admin';

  // Feature routes
  static const String dashboard = '/admin/dashboard';
  static const String employees = '/admin/employees';
  static const String attendance = '/admin/attendance';
  static const String leaves = '/admin/leaves';
  static const String lateArrivals = '/admin/late-arrivals';
  static const String tasks = '/admin/tasks';
  static const String eodReports = '/admin/eod-reports';
  static const String chat = '/admin/chat';
  static const String notifications = '/admin/notifications';
  static const String settings = '/admin/settings';
  static const String profile = '/admin/profile';
  static const String editProfile = '/admin/profile/edit';

  static String forIndex(int index) {
    switch (index) {
      case 0:
        return dashboard;
      case 1:
        return employees;
      case 2:
        return attendance;
      case 3:
        return leaves;
      case 4:
        return tasks;
      case 5:
        return eodReports;
      case 6:
        return chat;
      case 7:
        return notifications;
      case 8:
        return settings;
      case 9:
        return profile;
      case 10:
        return lateArrivals;
      default:
        return dashboard;
    }
  }

  static int indexForRoute(String route) {
    switch (route) {
      case dashboard:
        return 0;
      case employees:
        return 1;
      case attendance:
        return 2;
      case leaves:
        return 3;
      case tasks:
        return 4;
      case eodReports:
        return 5;
      case chat:
        return 6;
      case notifications:
        return 7;
      case settings:
        return 8;
      case profile:
        return 9;
      case lateArrivals:
        return 10;
      default:
        return 0;
    }
  }
}
