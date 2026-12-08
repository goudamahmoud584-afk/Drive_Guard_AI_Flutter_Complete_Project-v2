import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:permission_handler/permission_handler.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'main_dashboard_and_tabs.dart';
import 'verify_phone_screen.dart';
import 'onboarding_and_login_flow.dart';
import 'package:flutter/services.dart';

// 05 Register Screen
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}
 class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _inviteController = TextEditingController();
  bool _agreedToTerms = true;


  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _inviteController.dispose();
   
    super.dispose();
  }

  void _submitRegistration() {
    final isFormValid = _formKey.currentState?.validate() ?? false;
    if (!isFormValid) return;

    if (!_agreedToTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please agree to the Terms and Privacy Policy first.'),
        ),
      );
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VerifyPhoneScreen(
          phoneNumber: _phoneController.text.trim(),
          onVerified: () {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (_) => const LoginScreen()),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColorsDark.bgCanvas,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.spaceLg),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: AppSpacing.spaceMd),
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: SvgPicture.asset(
                    'assets/icons/ic_chevron_left.svg',
                    width: 22,
                    height: 22,
                    colorFilter: const ColorFilter.mode(
                      AppColorsDark.textPrimary,
                      BlendMode.srcIn,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.spaceLg),
                Text('Create account', style: AppTextStyles.headingH1),
                const SizedBox(height: AppSpacing.spaceXs),
                GestureDetector(
                  onTap: () => Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                  ),
                  child: RichText(
                    text: TextSpan(
                      style: AppTextStyles.bodySmall,
                      children: const [
                        TextSpan(text: 'Already have an account? '),
                        TextSpan(
                          text: 'Sign in',
                          style: TextStyle(
                            color: AppColorsDark.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.spaceLg),
                _LabeledField(
                  label: 'Full name',
                  controller: _nameController,
                  iconAsset: 'assets/icons/ic_user.svg',
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter your full name';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.spaceMd),
                _LabeledField(
                  label: 'Email',
                  controller: _emailController,
                  iconAsset: 'assets/icons/ic_mail.svg',
                  keyboardType: TextInputType.emailAddress,
                  validator: (value) {
                    final text = value?.trim() ?? '';
                    if (text.isEmpty) {
                      return 'Please enter your email';
                    }
                    if (!text.contains('@') || !text.contains('.')) {
                      return 'Enter a valid email address';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.spaceMd),
                _LabeledField(
                  label: 'Phone',
                  controller: _phoneController,
                  iconAsset: 'assets/icons/ic_smartphone.svg',
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(11),
                  ],
                  validator: (value) {
                    final digitsOnly =
                        (value ?? '').replaceAll(RegExp(r'\D'), '');
                    if (digitsOnly.isEmpty) {
                      return 'Please enter your phone number';
                    }
                    if (!RegExp(r'^(010|011|012|015)\d{8}$')
                        .hasMatch(digitsOnly)) {
                      return 'Enter a valid 11-digit number starting with 010, 011, 012, or 015';
                    }
                    return null;
                  },
                ),
               
                

                  
                  
                
                const SizedBox(height: AppSpacing.spaceMd),
                _LabeledField(
                  label: 'Password',
                  controller: _passwordController,
                  iconAsset: 'assets/icons/ic_lock.svg',
                  obscureText: true,
                  validator: (value) {
                    final text = value ?? '';
                    if (text.trim().isEmpty) {
                      return 'Please enter your password';
                    }
                    if (text.length < 6) {
                      return 'Password must be at least 6 characters';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.spaceMd),
                _LabeledField(
                  label: 'Company invite code (optional)',
                  controller: _inviteController,
                  iconAsset: 'assets/icons/ic_users.svg',
                ),
                const SizedBox(height: AppSpacing.spaceMd),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 20,
                      height: 20,
                      child: Checkbox(
                        value: _agreedToTerms,
                        onChanged: (val) =>
                            setState(() => _agreedToTerms = val ?? false),
                        activeColor: AppColorsDark.accentDefault,
                        checkColor: AppColorsDark.textOnAccent,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.spaceSm),
                    Expanded(
                      child: Text(
                        'I agree to the Terms and Privacy Policy. Only trip summaries are shared, never video.',
                        style: AppTextStyles.caption,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.spaceLg),
                SizedBox(
                  height: AppSizes.tapMin + 4,
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColorsDark.accentDefault,
                      foregroundColor: AppColorsDark.textOnAccent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      elevation: 0,
                    ),
                    onPressed: _submitRegistration,
                    child: Text(
                      'Create account',
                      style: AppTextStyles.bodyStrong.copyWith(
                        color: AppColorsDark.textOnAccent,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.spaceLg),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
 class _LabeledField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String iconAsset;
  final bool obscureText;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final String? Function(String?)? validator;

  const _LabeledField({
    required this.label,
    required this.controller,
    required this.iconAsset,
    this.obscureText = false,
    this.keyboardType,
    this.inputFormatters,
    this.validator,
  });


  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.labelDefault),
        const SizedBox(height: AppSpacing.spaceXs),
        TextFormField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          validator: validator,
          style: AppTextStyles.bodySmall.copyWith(
            color: AppColorsDark.textPrimary,
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: AppColorsDark.bgSurface,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.spaceMd,
              vertical: AppSpacing.spaceSm + 2,
            ),
            prefixIcon: Padding(
              padding: const EdgeInsets.all(12),
              child: SvgPicture.asset(
                iconAsset,
                width: 16,
                height: 16,
                colorFilter: const ColorFilter.mode(
                  AppColorsDark.textSecondary,
                  BlendMode.srcIn,
                ),
              ),
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: const BorderSide(color: AppColorsDark.borderDefault),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: const BorderSide(color: AppColorsDark.borderDefault),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: const BorderSide(color: AppColorsDark.accentDefault),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: const BorderSide(color: AppColorsDark.dangerDefault),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: const BorderSide(color: AppColorsDark.dangerDefault),
            ),
          ),
        ),
      ],
    );
  }
}

// 06 Permissions Screen
class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({super.key});

  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen>
    with WidgetsBindingObserver {
  bool _cameraAllowed = false;
  bool _locationAllowed = false;
  bool _isRequesting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkAndRequestInitialPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshPermissionStatuses();
    }
  }

  Future<void> _refreshPermissionStatuses() async {
    final camStatus = await Permission.camera.status;
    final locStatus = await Permission.locationWhenInUse.status;

    if (!mounted) return;
    setState(() {
      _cameraAllowed = camStatus.isGranted;
      _locationAllowed = locStatus.isGranted;
    });
  }

  Future<void> _checkAndRequestInitialPermissions() async {
    await _refreshPermissionStatuses();

    if (!_cameraAllowed && mounted) {
      final camResult = await Permission.camera.request();
      if (!mounted) return;
      setState(() {
        _cameraAllowed = camResult.isGranted;
      });
    }
  }

  Future<void> _requestCameraPermission() async {
    if (_isRequesting) return;
    setState(() => _isRequesting = true);

    try {
      var status = await Permission.camera.status;
      if (!status.isGranted) {
        status = await Permission.camera.request();
      }

      if (!mounted) return;
      if (status.isPermanentlyDenied) {
        setState(() => _cameraAllowed = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'Camera permission is permanently denied. Enable it in Settings.',
            ),
            action: SnackBarAction(
              label: 'Settings',
              onPressed: openAppSettings,
            ),
          ),
        );
      } else {
        setState(() => _cameraAllowed = status.isGranted);
      }
    } finally {
      if (mounted) {
        setState(() => _isRequesting = false);
      }
    }
  }

  Future<void> _requestLocationPermission() async {
    if (_isRequesting) return;
    setState(() => _isRequesting = true);

    try {
      var status = await Permission.locationWhenInUse.status;
      if (!status.isGranted) {
        status = await Permission.locationWhenInUse.request();
      }

      if (!mounted) return;

      if (status.isGranted) {
        setState(() => _locationAllowed = true);
      } else if (status.isPermanentlyDenied) {
        setState(() => _locationAllowed = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'Location permission is permanently denied. Please enable it in App Settings.',
            ),
            action: SnackBarAction(
              label: 'Settings',
              onPressed: openAppSettings,
            ),
          ),
        );
      } else {
        setState(() => _locationAllowed = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Location permission is required to continue.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isRequesting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool canContinue = _cameraAllowed && _locationAllowed;

    return Scaffold(
      backgroundColor: AppColorsDark.bgCanvas,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.spaceLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: AppSpacing.spaceXl),
              Text(
                'Two permissions to keep you safe',
                style: AppTextStyles.headingH1,
              ),
              const SizedBox(height: AppSpacing.spaceXs),
              Text(
                'We ask once. You can change this later in Settings.',
                style: AppTextStyles.bodySmall,
              ),
              const SizedBox(height: AppSpacing.spaceXl),
              Container(
                padding: const EdgeInsets.all(AppSpacing.spaceMd),
                decoration: BoxDecoration(
                  color: AppColorsDark.bgSurface,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(
                    color: _cameraAllowed
                        ? AppColorsDark.safeSolid
                        : AppColorsDark.borderDefault,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SvgPicture.asset(
                      'assets/icons/ic_camera.svg',
                      width: 20,
                      height: 20,
                      colorFilter: const ColorFilter.mode(
                        AppColorsDark.textSecondary,
                        BlendMode.srcIn,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.spaceSm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Camera', style: AppTextStyles.bodyStrong),
                          const SizedBox(height: 4),
                          Text(
                            'Watches your eyes and head to spot drowsiness and phone use. Video stays on this phone.',
                            style: AppTextStyles.caption,
                          ),
                          const SizedBox(height: AppSpacing.spaceSm),
                          GestureDetector(
                            onTap: _cameraAllowed ? null : _requestCameraPermission,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _cameraAllowed
                                    ? AppColorsDark.safeSubtle
                                    : AppColorsDark.warningSubtle,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.full),
                                border: Border.all(
                                  color: _cameraAllowed
                                      ? AppColorsDark.safeSolid
                                      : AppColorsDark.warningSolid,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _cameraAllowed ? 'Allowed' : 'Allow camera',
                                    style: AppTextStyles.caption.copyWith(
                                      color: _cameraAllowed
                                          ? AppColorsDark.safeDefault
                                          : AppColorsDark.warningDefault,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  SvgPicture.asset(
                                    _cameraAllowed
                                        ? 'assets/icons/ic_check_circle.svg'
                                        : 'assets/icons/ic_alert_triangle.svg',
                                    width: 12,
                                    height: 12,
                                    colorFilter: ColorFilter.mode(
                                      _cameraAllowed
                                          ? AppColorsDark.safeDefault
                                          : AppColorsDark.warningDefault,
                                      BlendMode.srcIn,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.spaceMd),
              Container(
                padding: const EdgeInsets.all(AppSpacing.spaceMd),
                decoration: BoxDecoration(
                  color: AppColorsDark.bgSurface,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(
                    color: _locationAllowed
                        ? AppColorsDark.safeSolid
                        : AppColorsDark.borderDefault,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SvgPicture.asset(
                      'assets/icons/ic_map_pin.svg',
                      width: 20,
                      height: 20,
                      colorFilter: const ColorFilter.mode(
                        AppColorsDark.textSecondary,
                        BlendMode.srcIn,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.spaceSm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Location (GPS)',
                            style: AppTextStyles.bodyStrong,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Records your route so your trip summary shows where each alert happened.',
                            style: AppTextStyles.caption,
                          ),
                          const SizedBox(height: AppSpacing.spaceSm),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: _locationAllowed
                                  ? AppColorsDark.safeSubtle
                                  : AppColorsDark.warningSubtle,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.full),
                              border: Border.all(
                                color: _locationAllowed
                                    ? AppColorsDark.safeSolid
                                    : AppColorsDark.warningSolid,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _locationAllowed ? 'Allowed' : 'Required',
                                  style: AppTextStyles.caption.copyWith(
                                    color: _locationAllowed
                                        ? AppColorsDark.safeDefault
                                        : AppColorsDark.warningDefault,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                SvgPicture.asset(
                                  _locationAllowed
                                      ? 'assets/icons/ic_check_circle.svg'
                                      : 'assets/icons/ic_alert_triangle.svg',
                                  width: 12,
                                  height: 12,
                                  colorFilter: ColorFilter.mode(
                                    _locationAllowed
                                        ? AppColorsDark.safeDefault
                                        : AppColorsDark.warningDefault,
                                    BlendMode.srcIn,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.spaceMd),
              GestureDetector(
                onTap: _requestLocationPermission,
                child: Container(
                  height: AppSizes.tapMin,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: AppColorsDark.bgRaised,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: AppColorsDark.borderDefault),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SvgPicture.asset(
                        'assets/icons/ic_map_pin.svg',
                        width: 16,
                        height: 16,
                        colorFilter: const ColorFilter.mode(
                          AppColorsDark.textPrimary,
                          BlendMode.srcIn,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.spaceXs),
                      Text(
                        _isRequesting ? 'Requesting...' : 'Allow location',
                        style: AppTextStyles.labelDefault,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.spaceMd),
              Row(
                children: [
                  SvgPicture.asset(
                    'assets/icons/ic_lock.svg',
                    width: 13,
                    height: 13,
                    colorFilter: const ColorFilter.mode(
                      AppColorsDark.safeDefault,
                      BlendMode.srcIn,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Video never leaves this phone.',
                    style: AppTextStyles.caption,
                  ),
                ],
              ),
              const Spacer(),
              SizedBox(
                height: AppSizes.tapMin + 4,
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: canContinue
                        ? AppColorsDark.accentDefault
                        : AppColorsDark.bgRaised,
                    foregroundColor: canContinue
                        ? AppColorsDark.textOnAccent
                        : AppColorsDark.textSecondary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    elevation: 0,
                  ),
                  onPressed: () async {
                    if (!_cameraAllowed) {
                      await _requestCameraPermission();
                      if (!_cameraAllowed) return;
                    }

                    if (!_locationAllowed) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Please enable location first to continue.',
                          ),
                        ),
                      );
                      return;
                    }

                    if (!context.mounted) return;
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const CalibrationScreen(),
                      ),
                    );
                  },
                  child: Text(
                    'Continue',
                    style: AppTextStyles.bodyStrong.copyWith(
                      color: canContinue
                          ? AppColorsDark.textOnAccent
                          : const Color.fromARGB(255, 175, 182, 176),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.spaceLg),
            ],
          ),
        ),
      ),
    );
  }
}

// 07 Calibration Screen
class CalibrationScreen extends StatefulWidget {
  const CalibrationScreen({super.key});

  @override
  State<CalibrationScreen> createState() => _CalibrationScreenState();
}

class _CalibrationScreenState extends State<CalibrationScreen> {
  CameraController? _cameraController;
  Future<void>? _initializeCameraFuture;
  String? _cameraError;

  Timer? _countdownTimer;
  int _secondsLeft = 4;
  static const int _totalSeconds = 4;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _initializeCameraFuture = _initFrontCamera();
    _startCalibrationTimer();
  }

  Future<void> _initFrontCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (!mounted) return;
        setState(() {
          _cameraError = 'No camera available on this device.';
        });
        return;
      }

      final frontCamera = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );

      final controller = CameraController(
        frontCamera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );

      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _cameraController = controller;
      });
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() {
        _cameraError = e.description ?? 'Unable to access front camera.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _cameraError = 'Failed to initialize camera.';
      });
    }
  }

  void _startCalibrationTimer() {
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (_secondsLeft > 1) {
        setState(() => _secondsLeft--);
      } else {
        setState(() => _secondsLeft = 0);
        timer.cancel();
        _goToDashboard();
      }
    });
  }

  void _goToDashboard() {
    if (_navigated || !mounted) return;
    _navigated = true;
    _countdownTimer?.cancel();

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const MainDashboardShell()),
      (route) => false,
    );
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _cameraController?.dispose();
    super.dispose();
  }

  Widget _buildCameraPreviewBox() {
    return FutureBuilder<void>(
      future: _initializeCameraFuture,
      builder: (context, snapshot) {
        final isReady = _cameraController != null &&
            _cameraController!.value.isInitialized &&
            snapshot.connectionState == ConnectionState.done;

        if (isReady) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            child: SizedBox(
              height: 230,
              width: double.infinity,
              child: FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: _cameraController!.value.previewSize?.height ?? 1,
                  height: _cameraController!.value.previewSize?.width ?? 1,
                  child: CameraPreview(_cameraController!),
                ),
              ),
            ),
          );
        }

        if (_cameraError != null) {
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(
                'assets/images/face_guide_aligned@3x.png',
                height: 170,
                fit: BoxFit.contain,
              ),
              const SizedBox(height: AppSpacing.spaceXs),
              Text(
                _cameraError!,
                textAlign: TextAlign.center,
                style: AppTextStyles.caption.copyWith(
                  color: AppColorsDark.dangerDefault,
                ),
              ),
            ],
          );
        }

        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              'assets/images/face_guide_aligned@3x.png',
              height: 190,
              fit: BoxFit.contain,
            ),
            const SizedBox(height: AppSpacing.spaceXs),
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final elapsed = _totalSeconds - _secondsLeft;
    final double progress = (elapsed / _totalSeconds).clamp(0.0, 1.0);
    final int progressPercent = (progress * 100).round();

    return Scaffold(
      backgroundColor: AppColorsDark.bgCanvas,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.spaceLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: AppSpacing.spaceMd),
              Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: SvgPicture.asset(
                      'assets/icons/ic_chevron_left.svg',
                      width: 22,
                      height: 22,
                      colorFilter: const ColorFilter.mode(
                        AppColorsDark.textPrimary,
                        BlendMode.srcIn,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.spaceSm),
                  Text('Calibration', style: AppTextStyles.headingH2),
                ],
              ),
              const SizedBox(height: AppSpacing.spaceXs),
              Text(
                'Sit as you drive and look at the road for 10 seconds.',
                style: AppTextStyles.bodySmall,
              ),
              const SizedBox(height: AppSpacing.spaceLg),
              Container(
                height: 360,
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.spaceLg),
                decoration: BoxDecoration(
                  color: AppColorsDark.bgSurface,
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                  border: Border.all(color: AppColorsDark.borderDefault),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildCameraPreviewBox(),
                    const SizedBox(height: AppSpacing.spaceMd),
                    Text(
                      _cameraError != null
                          ? 'Camera unavailable'
                          : 'Hold still · face found',
                      style: AppTextStyles.labelDefault.copyWith(
                        color: _cameraError != null
                            ? AppColorsDark.warningDefault
                            : AppColorsDark.safeDefault,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.spaceLg),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Learning your face', style: AppTextStyles.labelDefault),
                  Text(
                    '$progressPercent%',
                    style: AppTextStyles.labelDefault.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.spaceXs),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.full),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: AppColorsDark.bgRaised,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    AppColorsDark.accentDefault,
                  ),
                ),
              ),
              const Spacer(),
              SizedBox(
                height: AppSizes.tapMin + 4,
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color.fromARGB(255, 78, 76, 76),
                    foregroundColor: AppColorsDark.textSecondary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    elevation: 0,
                  ),
                  onPressed: _goToDashboard,
                  child: Text(
                    'Calibrating... $_secondsLeft s left ',
                    style: AppTextStyles.bodyStrong.copyWith(
                      color: const Color.fromARGB(255, 7, 7, 7),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.spaceLg),
              const SizedBox(height: 50),
            ],
          ),
        ),
      ),
    );
  }
}