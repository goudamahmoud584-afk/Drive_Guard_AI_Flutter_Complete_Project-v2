import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:geolocator/geolocator.dart';
import '../theme/app_colors.dart';

class TripCameraAndGpsRow extends StatefulWidget {
  const TripCameraAndGpsRow({
    super.key,
    this.cameraStatusText = '',
  });

  final String cameraStatusText;

  @override
  State<TripCameraAndGpsRow> createState() => _TripCameraAndGpsRowState();
}

class _TripCameraAndGpsRowState extends State<TripCameraAndGpsRow> {
  bool _gpsReady = false;
  bool _checkingGps = true;
  StreamSubscription<ServiceStatus>? _serviceSub;

  @override
  void initState() {
    super.initState();
    _refreshGpsStatus();
    _serviceSub = Geolocator.getServiceStatusStream().listen((status) {
      if (!mounted) return;
      setState(() {
        _gpsReady = status == ServiceStatus.enabled;
        _checkingGps = false;
      });
    });
  }

  Future<void> _refreshGpsStatus() async {
    setState(() => _checkingGps = true);
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    var permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    final isAllowed = permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse;

    if (!mounted) return;
    setState(() {
      _gpsReady = serviceEnabled && isAllowed;
      _checkingGps = false;
    });
  }

  Future<void> _handleGpsTap() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      await Geolocator.openLocationSettings();
      await _refreshGpsStatus();
      return;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    } else if (permission == LocationPermission.deniedForever) {
      await Geolocator.openAppSettings();
    }

    await _refreshGpsStatus();
  }

  @override
  void dispose() {
    _serviceSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String gpsLabel = _checkingGps
        ? 'GPS...'
        : (_gpsReady ? 'GPS' : 'GPS off');

    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        GestureDetector(
          onTap: _handleGpsTap,
          child: Row(
            children: [
              SvgPicture.asset(
                'assets/icons/ic_map_pin.svg',
                width: 14,
                height: 14,
                colorFilter: ColorFilter.mode(
                  _gpsReady ? AppColorsDark.textOnSafe : Colors.amberAccent,
                  BlendMode.srcIn,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                gpsLabel,
                style: TextStyle(
                  color: _gpsReady
                      ? AppColorsDark.textOnSafe
                      : Colors.amberAccent,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}