import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../navigation/main_navigation_screen.dart';
import '../services/app_session_storage.dart';
import '../state/auth_state.dart';
import '../state/main_navigation_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../widgets/agripilot_logo.dart';
import 'login_screen.dart';

class StartupScreen extends StatefulWidget {
  const StartupScreen({super.key});

  @override
  State<StartupScreen> createState() => _StartupScreenState();
}

class _StartupScreenState extends State<StartupScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;
  final _sessionStorage = AppSessionStorage();
  bool _manualNavigationStarted = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _fadeAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 1.0, curve: Curves.easeOut),
    );
    _slideAnim = Tween<Offset>(begin: const Offset(0, 0.18), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _controller,
            curve: const Interval(0.0, 1.0, curve: Curves.easeOutCubic),
          ),
        );
    _controller.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _resumePreviousSession();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _resumePreviousSession() async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted || _manualNavigationStarted) return;

    final session = await _sessionStorage.readValidSession();
    if (!mounted || _manualNavigationStarted || session == null) return;

    context.read<AuthState>().updateUser(session.user);
    context.read<MainNavigationState>().setIndex(
      session.activeIndex,
      remember: false,
    );
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => MainNavigationScreen(
          user: session.user,
          exploitation: session.exploitation,
        ),
      ),
    );
  }

  void _goNext(BuildContext context) {
    _manualNavigationStarted = true;
    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute(builder: (_) => const LoginScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primaryDark,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/brand/agripilot_start_background.png',
            fit: BoxFit.cover,
            alignment: Alignment.center,
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.primaryDark.withValues(alpha: 0.38),
                  AppColors.primaryDark.withValues(alpha: 0.08),
                  AppColors.primaryDark.withValues(alpha: 0.66),
                ],
                stops: const [0, 0.45, 1],
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final top = constraints.maxHeight * 0.16;
                final bottom = constraints.maxHeight * 0.19;

                return Stack(
                  children: [
                    Positioned(
                      top: top.clamp(86.0, 150.0),
                      left: 0,
                      right: 0,
                      child: FadeTransition(
                        opacity: _fadeAnim,
                        child: SlideTransition(
                          position: _slideAnim,
                          child: _Brand(),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: bottom.clamp(86.0, 152.0),
                      child: FadeTransition(
                        opacity: _fadeAnim,
                        child: SlideTransition(
                          position: _slideAnim,
                          child: Center(
                            child: _StartButton(
                              onPressed: () => _goNext(context),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final sloganWidth = (MediaQuery.sizeOf(context).width - 56).clamp(
      240.0,
      520.0,
    );

    return SizedBox(
      width: double.infinity,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const AgriPilotLogo(size: 78, withBackground: true),
          SizedBox(height: 15),
          Text(
            'AgriPilot',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 31,
              fontWeight: FontWeight.w800,
              height: 1,
              letterSpacing: 0,
            ),
          ),
          SizedBox(height: 8),
          SizedBox(
            width: sloganWidth,
            child: Text(
              'Pilotez votre exploitation,\nmaîtrisez votre rentabilité',
              textAlign: TextAlign.center,
              softWrap: true,
              maxLines: 2,
              overflow: TextOverflow.clip,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.white.withValues(alpha: 0.85),
                fontWeight: FontWeight.w600,
                height: 1.25,
                letterSpacing: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StartButton extends StatelessWidget {
  const _StartButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final buttonWidth = (MediaQuery.sizeOf(context).width - 80).clamp(
      240.0,
      320.0,
    );

    return SizedBox(
      width: buttonWidth,
      height: 54,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.white.withValues(alpha: 0.22),
          foregroundColor: AppColors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: AppColors.white.withValues(alpha: 0.35),
              width: 1,
            ),
          ),
          textStyle: AppTextStyles.button.copyWith(
            fontSize: 16,
            color: AppColors.white,
          ),
        ),
        child: const Text('Commencez !'),
      ),
    );
  }
}
