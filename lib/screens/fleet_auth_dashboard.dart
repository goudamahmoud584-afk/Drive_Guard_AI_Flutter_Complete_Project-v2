import 'dart:async';
import 'package:flutter/material.dart';

/// تحكم عام في وضع الليل والنهار للتطبيق بالكامل
final ValueNotifier<ThemeMode> fleetThemeNotifier =
    ValueNotifier<ThemeMode>(ThemeMode.dark);

class _FleetPalette {
  final bool isDark;
  const _FleetPalette(this.isDark);

  Color get canvasBg =>
      isDark ? const Color(0xFF050607) : const Color(0xFFF4F6F9);

  Color get cardBg => isDark
      ? const Color(0xFF0D0F12).withValues(alpha: 0.94)
      : Colors.white.withValues(alpha: 0.95);

  Color get cardBorder => isDark
      ? Colors.white.withValues(alpha: 0.09)
      : Colors.black.withValues(alpha: 0.08);

  Color get inputBg =>
      isDark ? const Color(0xFF14171C) : const Color(0xFFF6F7F9);

  Color get inputBorder => isDark
      ? Colors.white.withValues(alpha: 0.11)
      : Colors.black.withValues(alpha: 0.13);

  Color get textPrimary =>
      isDark ? Colors.white : const Color(0xFF0C0F14);

  Color get textSecondary =>
      isDark ? const Color(0xFF9BA3AF) : const Color(0xFF5C6573);

  Color get textMuted =>
      isDark ? const Color(0xFF6B7280) : const Color(0xFF7B8494);

  Color get buttonBg =>
      isDark ? Colors.white : const Color(0xFF0C0F14);

  Color get buttonFg =>
      isDark ? const Color(0xFF050607) : Colors.white;

  Color get errorColor => const Color(0xFFEF4444);
  Color get safeDot => const Color(0xFF22C55E);
}

enum _AuthView {
  signIn,
  forgotPassword,
  checkEmail,
  setNewPassword,
}

class FleetAuthDashboardScreen extends StatefulWidget {
  const FleetAuthDashboardScreen({super.key});

  @override
  State<FleetAuthDashboardScreen> createState() =>
      _FleetAuthDashboardScreenState();
}

class _FleetAuthDashboardScreenState extends State<FleetAuthDashboardScreen> {
  _AuthView _currentView = _AuthView.signIn;

  final _emailController =
      TextEditingController(text: 'mona.adel@nilefleet.com');
  final _passwordController = TextEditingController(text: '123456789012');
  final _newPasswordController = TextEditingController(text: '12345678');
  final _confirmPasswordController = TextEditingController(text: '12345678');

  bool _keepSignedIn = false;
  bool _isSigningIn = false;
  String? _passwordError;
  int _resendSeconds = 45;
  Timer? _resendTimer;

  @override
  void dispose() {
    _resendTimer?.cancel();
    _emailController.dispose();
    _passwordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _startResendCountdown() {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = 45);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSeconds <= 0) {
        timer.cancel();
      } else {
        setState(() => _resendSeconds--);
      }
    });
  }

  Future<void> _handleSignIn() async {
    if (_isSigningIn) return;

    setState(() {
      _isSigningIn = true;
      _passwordError = null;
    });

    await Future.delayed(const Duration(milliseconds: 850));
    if (!mounted) return;

    final pass = _passwordController.text;
    final email = _emailController.text.trim();

    if (email.isEmpty || pass.length < 6) {
      setState(() {
        _isSigningIn = false;
        _passwordError = 'Wrong password. Check Caps Lock and try again.';
      });
      return;
    }

    setState(() => _isSigningIn = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text('Signed in as $email'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: fleetThemeNotifier,
      builder: (context, themeMode, _) {
        final platformBrightness = MediaQuery.platformBrightnessOf(context);
        final isDark = themeMode == ThemeMode.dark ||
            (themeMode == ThemeMode.system &&
                platformBrightness == Brightness.dark);

        final palette = _FleetPalette(isDark);
        final size = MediaQuery.of(context).size;
        final isWide = size.width >= 820;

        final heroTitleSize = isWide
            ? (size.width * 0.032).clamp(28.0, 42.0)
            : 27.0;
        final cardWidth = isWide ? 360.0 : double.infinity;

        return Scaffold(
          backgroundColor: palette.canvasBg,
          body: Stack(
            children: [
              // خلفية الطريق الأصلية من الأصول
              Positioned.fill(
                child: IgnorePointer(
                  child: _RoadBackgroundAsset(isDark: isDark),
                ),
              ),
// شريحة Driver awake · Safe في السنتر ومرفوعة لفوق شوية
Positioned(
  left: 0,
  right: 0,
  bottom: isWide ? 85 : 200, 
  child: Center(
    child: Container(
      padding:
          const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: palette.cardBg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.cardBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: palette.safeDot,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 7),
          Text(
            'Driver awake · Safe',
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    ),
  ),
),
              // المحتوى الرئيسي
              SafeArea(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: isWide ? 44 : 18,
                    vertical: 16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // الهيدر العلوي: لوجو DRIVE GUARD من الأصول + زر تبديل الليل والنهار
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _BrandLogoAsset(isDark: isDark),
                          _ThemeSwitchPill(
                            isDark: isDark,
                            palette: palette,
                            onSelectDark: (dark) {
                              fleetThemeNotifier.value =
                                  dark ? ThemeMode.dark : ThemeMode.light;
                            },
                          ),
                        ],
                      ),

                      SizedBox(height: isWide ? 16 : 18),

                      Expanded(
                        child: isWide
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Expanded(
                                    flex: 6,
                                    child: Padding(
                                      padding: const EdgeInsets.only(
                                          bottom: 80, right: 24),
                                      child: _HeroSection(
                                        palette: palette,
                                        titleSize: heroTitleSize,
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: cardWidth,
                                    child: SingleChildScrollView(
                                      child: _buildCard(palette),
                                    ),
                                  ),
                                ],
                              )
                            : SingleChildScrollView(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _HeroSection(
                                      palette: palette,
                                      titleSize: heroTitleSize,
                                    ),
                                    const SizedBox(height: 20),
                                    Center(
                                      child: ConstrainedBox(
                                        constraints:
                                            const BoxConstraints(maxWidth: 360),
                                        child: _buildCard(palette),
                                      ),
                                    ),
                                    const SizedBox(height: 150),
                                  ],
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCard(_FleetPalette palette) {
    switch (_currentView) {
      case _AuthView.signIn:
        return _SignInCard(
          palette: palette,
          emailController: _emailController,
          passwordController: _passwordController,
          keepSignedIn: _keepSignedIn,
          isSigningIn: _isSigningIn,
          passwordError: _passwordError,
          onKeepChanged: (val) => setState(() => _keepSignedIn = val),
          onSignIn: _handleSignIn,
          onForgotPassword: () => setState(() {
            _passwordError = null;
            _currentView = _AuthView.forgotPassword;
          }),
        );

      case _AuthView.forgotPassword:
        return _ForgotPasswordCard(
          palette: palette,
          emailController: _emailController,
          onSendResetLink: () {
            _startResendCountdown();
            setState(() => _currentView = _AuthView.checkEmail);
          },
          onBackToSignIn: () =>
              setState(() => _currentView = _AuthView.signIn),
        );

      case _AuthView.checkEmail:
        return _CheckEmailCard(
          palette: palette,
          email: _emailController.text.trim().isEmpty
              ? 'mona.adel@nilefleet.com'
              : _emailController.text.trim(),
          resendSeconds: _resendSeconds,
          onResendTap: () {
            _startResendCountdown();
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                behavior: SnackBarBehavior.floating,
                content: Text('Reset link sent again.'),
              ),
            );
          },
          onSetNewPassword: () =>
              setState(() => _currentView = _AuthView.setNewPassword),
          onBackToSignIn: () =>
              setState(() => _currentView = _AuthView.signIn),
        );

      case _AuthView.setNewPassword:
        return _SetNewPasswordCard(
          palette: palette,
          newPasswordController: _newPasswordController,
          confirmPasswordController: _confirmPasswordController,
          onSaveAndSignIn: () {
            if (_newPasswordController.text.isNotEmpty) {
              _passwordController.text = _newPasswordController.text;
            }
            setState(() {
              _passwordError = null;
              _currentView = _AuthView.signIn;
            });
          },
        );
    }
  }
}

/// عرض لوجو DRIVE GUARD من الأصول
class _BrandLogoAsset extends StatelessWidget {
  final bool isDark;
  const _BrandLogoAsset({required this.isDark});

  @override
  Widget build(BuildContext context) {
    final logoImage = Image.asset(
      'assets/logo/logo_lockup_dark@4x.png',
      height: 26,
      fit: BoxFit.contain,
    );

    if (isDark) {
      return logoImage;
    }

    // عكس ألوان اللوجو بوضوح في وضع النهار
    return ColorFiltered(
      colorFilter: const ColorFilter.matrix(<double>[
        -1, 0, 0, 0, 255,
        0, -1, 0, 0, 255,
        0, 0, -1, 0, 255,
        0, 0, 0, 1, 0,
      ]),
      child: logoImage,
    );
  }
}

/// عرض خلفية الطريق من الأصول
class _RoadBackgroundAsset extends StatelessWidget {
  final bool isDark;
  const _RoadBackgroundAsset({required this.isDark});

  @override
  Widget build(BuildContext context) {
    final bgImage = Image.asset(
      'assets/images/login_road_background@3x.png',
      fit: BoxFit.cover,
      alignment: const Alignment(-0.5, 1.9),
    );

    if (isDark) {
      return bgImage;
    }

    return Opacity(
      opacity: 0.42,
      child: ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          -1, 0, 0, 0, 255,
          0, -1, 0, 0, 255,
          0, 0, -1, 0, 255,
          0, 0, 0, 1, 0,
        ]),
        child: bgImage,
      ),
    );
  }
}
/// زرار التبديل بين النهار والليل أعلى اليمين
class _ThemeSwitchPill extends StatelessWidget {
  final bool isDark;
  final _FleetPalette palette;
  final ValueChanged<bool> onSelectDark;

  const _ThemeSwitchPill({
    required this.isDark,
    required this.palette,
    required this.onSelectDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        color: palette.cardBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: palette.cardBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ThemeSegment(
            icon: Icons.wb_sunny_outlined,
            active: !isDark,
            palette: palette,
            onTap: () => onSelectDark(false),
          ),
          _ThemeSegment(
            icon: Icons.nightlight_round,
            active: isDark,
            palette: palette,
            onTap: () => onSelectDark(true),
          ),
        ],
      ),
    );
  }
}

class _ThemeSegment extends StatelessWidget {
  final IconData icon;
  final bool active;
  final _FleetPalette palette;
  final VoidCallback onTap;

  const _ThemeSegment({
    required this.icon,
    required this.active,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
          decoration: BoxDecoration(
            color: active
                ? (palette.isDark
                    ? Colors.white.withValues(alpha: 0.14)
                    : Colors.black.withValues(alpha: 0.08))
                : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(
            icon,
            size: 13.5,
            color: active ? palette.textPrimary : palette.textMuted,
          ),
        ),
      ),
    );
  }
}

class _HeroSection extends StatelessWidget {
  final _FleetPalette palette;
  final double titleSize;

  const _HeroSection({
    required this.palette,
    required this.titleSize,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'See risk before it becomes\nan accident.',
          style: TextStyle(
            color: palette.textPrimary,
            fontSize: titleSize,
            height: 1.12,
            letterSpacing: -0.7,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Live drowsiness and phone-use alerts for your whole fleet.',
          style: TextStyle(
            color: palette.textSecondary,
            fontSize: 12.5,
            height: 1.35,
          ),
        ),
      ],
    );
  }
}

class _AuthCardContainer extends StatelessWidget {
  final _FleetPalette palette;
  final Widget child;

  const _AuthCardContainer({
    required this.palette,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.cardBorder),
      ),
      child: child,
    );
  }
}

class _SignInCard extends StatelessWidget {
  final _FleetPalette palette;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final bool keepSignedIn;
  final bool isSigningIn;
  final String? passwordError;
  final ValueChanged<bool> onKeepChanged;
  final VoidCallback onSignIn;
  final VoidCallback onForgotPassword;

  const _SignInCard({
    required this.palette,
    required this.emailController,
    required this.passwordController,
    required this.keepSignedIn,
    required this.isSigningIn,
    required this.passwordError,
    required this.onKeepChanged,
    required this.onSignIn,
    required this.onForgotPassword,
  });

  @override
  Widget build(BuildContext context) {
    final hasError = passwordError != null;

    return _AuthCardContainer(
      palette: palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Sign in to your fleet\ndashboard',
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 22,
              height: 1.18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Use your company email.',
            style: TextStyle(color: palette.textSecondary, fontSize: 11.5),
          ),
          const SizedBox(height: 18),

          Text(
            'Work email',
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: emailController,
            keyboardType: TextInputType.emailAddress,
            style: TextStyle(color: palette.textPrimary, fontSize: 12.5),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: palette.inputBg,
              prefixIcon: Icon(Icons.mail_outline,
                  size: 16, color: palette.textMuted),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: palette.inputBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: palette.textPrimary, width: 1.1),
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Your account is set up when your company joins Drive Guard.',
            style: TextStyle(color: palette.textMuted, fontSize: 10),
          ),
          const SizedBox(height: 14),

          Text(
            'Password',
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: passwordController,
            obscureText: true,
            style: TextStyle(color: palette.textPrimary, fontSize: 12.5),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: palette.inputBg,
              prefixIcon: Icon(
                Icons.lock_outline,
                size: 16,
                color: hasError ? palette.errorColor : palette.textMuted,
              ),
              suffixIcon: hasError
                  ? Icon(Icons.warning_amber_rounded,
                      size: 16, color: palette.errorColor)
                  : null,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(
                  color: hasError ? palette.errorColor : palette.inputBorder,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(
                  color: hasError ? palette.errorColor : palette.textPrimary,
                  width: 1.1,
                ),
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            ),
          ),
          if (hasError) ...[
            const SizedBox(height: 5),
            Text(
              passwordError!,
              style: TextStyle(color: palette.errorColor, fontSize: 10.5),
            ),
          ],

          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 34,
                    height: 20,
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: Switch(
                        value: keepSignedIn,
                        onChanged: onKeepChanged,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Keep me signed in',
                    style:
                        TextStyle(color: palette.textSecondary, fontSize: 11),
                  ),
                ],
              ),
              InkWell(
                onTap: onForgotPassword,
                child: Text(
                  'Forgot password?',
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 11,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 38,
            child: ElevatedButton(
              onPressed: isSigningIn ? null : onSignIn,
              style: ElevatedButton.styleFrom(
                elevation: 0,
                backgroundColor: palette.buttonBg,
                foregroundColor: palette.buttonFg,
                disabledBackgroundColor: palette.isDark
                    ? const Color(0xFF6B7280)
                    : const Color(0xFFCBD5E1),
                disabledForegroundColor: palette.isDark
                    ? const Color(0xFF111317)
                    : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                isSigningIn ? 'Signing in...' : 'Sign in',
                style:
                    const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ForgotPasswordCard extends StatelessWidget {
  final _FleetPalette palette;
  final TextEditingController emailController;
  final VoidCallback onSendResetLink;
  final VoidCallback onBackToSignIn;

  const _ForgotPasswordCard({
    required this.palette,
    required this.emailController,
    required this.onSendResetLink,
    required this.onBackToSignIn,
  });

  @override
  Widget build(BuildContext context) {
    return _AuthCardContainer(
      palette: palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Reset your password',
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 21,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            "Enter your work email and we'll send you a link to set a new password.",
            style: TextStyle(
                color: palette.textSecondary, fontSize: 11.5, height: 1.35),
          ),
          const SizedBox(height: 16),
          Text(
            'Work email',
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: emailController,
            style: TextStyle(color: palette.textPrimary, fontSize: 12.5),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: palette.inputBg,
              prefixIcon:
                  Icon(Icons.mail_outline, size: 16, color: palette.textMuted),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: palette.inputBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: palette.textPrimary),
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 38,
            child: ElevatedButton(
              onPressed: onSendResetLink,
              style: ElevatedButton.styleFrom(
                elevation: 0,
                backgroundColor: palette.buttonBg,
                foregroundColor: palette.buttonFg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text(
                'Send reset link',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Center(
            child: InkWell(
              onTap: onBackToSignIn,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.chevron_left,
                      size: 15, color: palette.textSecondary),
                  const SizedBox(width: 2),
                  Text(
                    'Back to sign in',
                    style:
                        TextStyle(color: palette.textSecondary, fontSize: 11.5),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckEmailCard extends StatelessWidget {
  final _FleetPalette palette;
  final String email;
  final int resendSeconds;
  final VoidCallback onResendTap;
  final VoidCallback onSetNewPassword;
  final VoidCallback onBackToSignIn;

  const _CheckEmailCard({
    required this.palette,
    required this.email,
    required this.resendSeconds,
    required this.onResendTap,
    required this.onSetNewPassword,
    required this.onBackToSignIn,
  });

  @override
  Widget build(BuildContext context) {
    final formattedTime =
        '0:${resendSeconds.toString().padLeft(2, '0')}';

    return _AuthCardContainer(
      palette: palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: palette.inputBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: palette.inputBorder),
            ),
            child:
                Icon(Icons.mail_outline, size: 15, color: palette.textPrimary),
          ),
          const SizedBox(height: 14),
          Text(
            'Check your email',
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 21,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'We sent a reset link to $email. It works for 30 minutes.',
            style: TextStyle(
                color: palette.textSecondary, fontSize: 11.5, height: 1.35),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 36,
            child: OutlinedButton(
              onPressed: resendSeconds == 0 ? onResendTap : null,
              style: OutlinedButton.styleFrom(
                backgroundColor: palette.inputBg,
                side: BorderSide(color: palette.inputBorder),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                'Resend link in $formattedTime',
                style: TextStyle(color: palette.textPrimary, fontSize: 11.5),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: InkWell(
              onTap: onSetNewPassword,
              child: Text(
                'Set new password →',
                style: TextStyle(color: palette.textSecondary, fontSize: 11),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            "Can't find it? Check your spam folder or ask your company admin.",
            style: TextStyle(color: palette.textMuted, fontSize: 10),
          ),
          const SizedBox(height: 14),
          Center(
            child: InkWell(
              onTap: onBackToSignIn,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.chevron_left,
                      size: 15, color: palette.textSecondary),
                  const SizedBox(width: 2),
                  Text(
                    'Back to sign in',
                    style:
                        TextStyle(color: palette.textSecondary, fontSize: 11.5),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SetNewPasswordCard extends StatelessWidget {
  final _FleetPalette palette;
  final TextEditingController newPasswordController;
  final TextEditingController confirmPasswordController;
  final VoidCallback onSaveAndSignIn;

  const _SetNewPasswordCard({
    required this.palette,
    required this.newPasswordController,
    required this.confirmPasswordController,
    required this.onSaveAndSignIn,
  });

  @override
  Widget build(BuildContext context) {
    final pass = newPasswordController.text;
    final hasLength = pass.length >= 8;
    final hasNumber = RegExp(r'[0-9]').hasMatch(pass);
    final hasSymbol = RegExp(r'[!@#\$%^&*(),.?":{}|<>]').hasMatch(pass);
    final matches =
        pass.isNotEmpty && pass == confirmPasswordController.text;

    return _AuthCardContainer(
      palette: palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Set a new password',
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 21,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            "Choose a password you don't use anywhere else.",
            style: TextStyle(color: palette.textSecondary, fontSize: 11.5),
          ),
          const SizedBox(height: 14),
          Text(
            'New password',
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          TextField(
            controller: newPasswordController,
            obscureText: true,
            style: TextStyle(color: palette.textPrimary, fontSize: 12.5),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: palette.inputBg,
              prefixIcon:
                  Icon(Icons.lock_outline, size: 16, color: palette.textMuted),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: palette.inputBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: palette.textPrimary),
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Confirm password',
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          TextField(
            controller: confirmPasswordController,
            obscureText: true,
            style: TextStyle(color: palette.textPrimary, fontSize: 12.5),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: palette.inputBg,
              prefixIcon:
                  Icon(Icons.lock_outline, size: 16, color: palette.textMuted),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: palette.inputBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: palette.textPrimary),
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            ),
          ),
          const SizedBox(height: 12),
          _PassRule(text: 'At least 8 characters', ok: hasLength, palette: palette),
          _PassRule(text: 'Includes a number', ok: hasNumber, palette: palette),
          _PassRule(
              text: 'Includes a symbol (!@#...)',
              ok: hasSymbol,
              palette: palette),
          _PassRule(text: 'Both passwords match', ok: matches, palette: palette),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 38,
            child: ElevatedButton(
              onPressed: onSaveAndSignIn,
              style: ElevatedButton.styleFrom(
                elevation: 0,
                backgroundColor: palette.buttonBg,
                foregroundColor: palette.buttonFg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),   
              child: const Text(
                'Save and sign in',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PassRule extends StatelessWidget {
  final String text;
  final bool ok;
  final _FleetPalette palette;

  const _PassRule({
    required this.text,
    required this.ok,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(
            ok ? Icons.check : Icons.error_outline,
            size: 13,
            color: ok ? palette.safeDot : palette.textMuted,
          ),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              color: ok ? palette.textSecondary : palette.textMuted,
              fontSize: 10.5,
            ),
          ),
        ],
      ),
    );
  }
}