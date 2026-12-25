import 'package:flutter/material.dart';
import '../../../app/theme/theme_provider.dart';
import '../../../core/services/auth_service.dart';
import 'forgot_password_screen.dart';
import 'login_screen.dart';
import 'signup_screen.dart';

enum AuthView { login, signUp, forgotPassword }

class AuthGate extends StatefulWidget {
  final AuthService authService;
  final ThemeProvider themeProvider;
  final AuthView initialView;

  const AuthGate({
    super.key,
    required this.authService,
    required this.themeProvider,
    this.initialView = AuthView.login,
  });

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late AuthView _currentView;

  @override
  void initState() {
    super.initState();
    _currentView = widget.initialView;
  }

  void _navigateTo(AuthView view) {
    setState(() {
      _currentView = view;
    });
  }

  @override
  Widget build(BuildContext context) {
    Widget activeScreen;

    switch (_currentView) {
      case AuthView.login:
        activeScreen = LoginScreen(
          key: const ValueKey('LoginScreen'),
          authService: widget.authService,
          themeProvider: widget.themeProvider,
          onNavigateToSignUp: () => _navigateTo(AuthView.signUp),
          onNavigateToForgotPassword: () => _navigateTo(AuthView.forgotPassword),
        );
        break;
      case AuthView.signUp:
        activeScreen = SignUpScreen(
          key: const ValueKey('SignUpScreen'),
          authService: widget.authService,
          themeProvider: widget.themeProvider,
          onNavigateToLogin: () => _navigateTo(AuthView.login),
        );
        break;
      case AuthView.forgotPassword:
        activeScreen = ForgotPasswordScreen(
          key: const ValueKey('ForgotPasswordScreen'),
          authService: widget.authService,
          themeProvider: widget.themeProvider,
          onNavigateToLogin: () => _navigateTo(AuthView.login),
        );
        break;
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: animation,
          child: child,
        );
      },
      child: activeScreen,
    );
  }
}
