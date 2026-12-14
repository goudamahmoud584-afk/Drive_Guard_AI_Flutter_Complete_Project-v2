import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import '../l10n/tr.dart';
import '../services/ai_session.dart';

class TopTripCameraPreview extends StatefulWidget {
  const TopTripCameraPreview({
    super.key,
    this.size = 84,
    this.height,
    this.lensDirection = CameraLensDirection.front,
    this.onStatusChanged,
  });

  /// Width of the tile. [height] defaults to the same value (square).
  final double size;
  final double? height;
  final CameraLensDirection lensDirection;
  final ValueChanged<String>? onStatusChanged;

  @override
  State<TopTripCameraPreview> createState() => _TopTripCameraPreviewState();
}

class _TopTripCameraPreviewState extends State<TopTripCameraPreview>
    with WidgetsBindingObserver {
  CameraController? _controller;
  bool _isInitializing = true;
  bool _isStarting = false;
  String? _statusLabel;

  void _reportStatus(String status) {
    widget.onStatusChanged?.call(status);
  }

  /// With the real-camera engine (AI_SOURCE=camera) this tile shows the
  /// engine's camera and never opens or closes one itself: Android cannot
  /// open the camera twice.
  bool get _shared => AiSession.usesCamera;

  @override
  void initState() {
    super.initState();
    if (_shared) {
      AiSession.camera.addListener(_onSharedCamera);
      AiSession.error.addListener(_onSharedCamera);
      _onSharedCamera();
      return;
    }
    WidgetsBinding.instance.addObserver(this);
    unawaited(_delayedStart());
  }

  void _onSharedCamera() {
    if (!mounted) return;
    final c = AiSession.camera.value;
    final failed = AiSession.error.value != null;
    setState(() {
      _controller = c;
      _isInitializing = c == null && !failed;
      _statusLabel = failed ? 'Camera off' : null;
    });
    _reportStatus(c != null ? 'Camera on · not recording' : 'Camera off');
  }

  Future<void> _delayedStart() async {
    await Future.delayed(const Duration(milliseconds: 250));
    if (!mounted) return;
    await _initCamera();
  }

  Future<void> _initCamera() async {
    if (_isStarting) return;
    _isStarting = true;

    if (mounted) {
      setState(() {
        _isInitializing = true;
        _statusLabel = null;
      });
    }
    _reportStatus('Starting camera...');

    try {
      final cameras = await availableCameras().timeout(
        const Duration(seconds: 4),
      );

      if (cameras.isEmpty) {
        if (!mounted) return;
        setState(() {
          _statusLabel = 'No camera';
          _isInitializing = false;
        });
        _reportStatus('Camera off');
        return;
      }

      final selectedCamera = cameras.firstWhere(
        (cam) => cam.lensDirection == widget.lensDirection,
        orElse: () => cameras.first,
      );

      final previousController = _controller;
      _controller = null;
      if (previousController != null) {
        try {
          await previousController.dispose();
        } catch (_) {}
      }

      final controller = CameraController(
        selectedCamera,
        ResolutionPreset.low,
        enableAudio: false,
      );

      await controller.initialize().timeout(
        const Duration(seconds: 4),
      );

      if (!mounted) {
        try {
          await controller.dispose();
        } catch (_) {}
        return;
      }

      setState(() {
        _controller = controller;
        _isInitializing = false;
        _statusLabel = null;
      });
      _reportStatus('Camera on · not recording');
    } on TimeoutException {
      debugPrint('TopTripCameraPreview: timeout while opening camera');
      if (!mounted) return;
      setState(() {
        _statusLabel = 'Retry';
        _isInitializing = false;
      });
      _reportStatus('Camera off');
    } catch (e) {
      debugPrint('TopTripCameraPreview: error -> $e');
      if (!mounted) return;
      setState(() {
        _statusLabel = 'Retry';
        _isInitializing = false;
      });
      _reportStatus('Camera off');
    } finally {
      _isStarting = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      final controller = _controller;
      _controller = null;
      if (controller != null) {
        unawaited(controller.dispose());
      }
      _reportStatus('Camera off');
    } else if (state == AppLifecycleState.resumed) {
      if (_controller == null && mounted) {
        unawaited(_delayedStart());
      }
    }
  }

  @override
  void dispose() {
    if (_shared) {
      AiSession.camera.removeListener(_onSharedCamera);
      AiSession.error.removeListener(_onSharedCamera);
      _controller = null; // the engine owns it
      super.dispose();
      return;
    }
    WidgetsBinding.instance.removeObserver(this);
    final controller = _controller;
    _controller = null;
    if (controller != null) {
      unawaited(controller.dispose());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        if (!_shared &&
            !_isInitializing &&
            (_controller == null || !_controller!.value.isInitialized)) {
          unawaited(_initCamera());
        }
      },
      child: Container(
        width: widget.size,
        height: widget.height ?? widget.size,
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
        ),
        clipBehavior: Clip.antiAlias,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_isInitializing) {
      return const Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    if (_statusLabel != null ||
        _controller == null ||
        !_controller!.value.isInitialized) {
      return Center(
        child: Text(
          tr(_statusLabel ?? 'Retry'),
          style: const TextStyle(color: Colors.white70, fontSize: 12),
          textAlign: TextAlign.center,
        ),
      );
    }

    return FittedBox(
      fit: BoxFit.cover,
      child: SizedBox(
        width: _controller!.value.previewSize?.height ?? 100,
        height: _controller!.value.previewSize?.width ?? 100,
        child: CameraPreview(_controller!),
      ),
    );
  }
}