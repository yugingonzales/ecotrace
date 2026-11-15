import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../../field_verification/domain/verification_proximity.dart';
import '../../models/map_tree.dart';

/// Live GPS guidance for reaching the selected tree before verification.
class TreeFindingScreen extends StatefulWidget {
  const TreeFindingScreen({
    super.key,
    required this.tree,
    required this.onVerify,
  });

  final MapTree tree;
  final VoidCallback onVerify;

  @override
  State<TreeFindingScreen> createState() => _TreeFindingScreenState();
}

class _TreeFindingScreenState extends State<TreeFindingScreen> {
  static const _defaultCenter = LatLng(12.5105, 124.664);

  final MapController _mapController = MapController();
  StreamSubscription<Position>? _positionSubscription;
  Position? _position;
  String? _locationMessage;
  bool _tracking = false;
  bool _servicesDisabled = false;
  bool _permissionDenied = false;
  bool _permissionDeniedForever = false;

  double? get _distance => _position == null
      ? null
      : Geolocator.distanceBetween(
          _position!.latitude,
          _position!.longitude,
          widget.tree.lat,
          widget.tree.lng,
        );

  bool get _eligible =>
      _position != null &&
      VerificationProximity.isAcceptable(
        meters: _distance!,
        accuracy: _position!.accuracy,
      );

  @override
  void initState() {
    super.initState();
    _startTracking();
  }

  @override
  void dispose() {
    _positionSubscription?.cancel();
    super.dispose();
  }

  Future<void> _startTracking() async {
    setState(() {
      _tracking = true;
      _locationMessage = 'Finding your position…';
      _servicesDisabled = false;
      _permissionDenied = false;
      _permissionDeniedForever = false;
    });

    if (!await Geolocator.isLocationServiceEnabled()) {
      _setLocationError('Turn on location services to guide you.');
      setState(() => _servicesDisabled = true);
      return;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (!mounted) return;
    if (permission == LocationPermission.denied) {
      _setLocationError('Location permission is required to find this tree.');
      setState(() => _permissionDenied = true);
      return;
    }
    if (permission == LocationPermission.deniedForever) {
      _setLocationError(
        'Location permission is blocked. Enable it in Settings.',
      );
      setState(() => _permissionDeniedForever = true);
      return;
    }

    await _positionSubscription?.cancel();
    _positionSubscription =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 1,
          ),
        ).listen(
          _onPosition,
          onError: (_) => _setLocationError(
            'The location signal is unavailable. Try again.',
          ),
        );
  }

  void _onPosition(Position position) {
    if (!mounted) return;
    setState(() {
      _position = position;
      _locationMessage = null;
    });
    _mapController.move(LatLng(position.latitude, position.longitude), 17);
  }

  void _setLocationError(String message) {
    if (!mounted) return;
    setState(() {
      _tracking = false;
      _locationMessage = message;
    });
  }

  Future<void> _stopTracking() async {
    await _positionSubscription?.cancel();
    if (mounted) setState(() => _tracking = false);
  }

  String get _stateLabel {
    if (_position == null) return 'Waiting for GPS';
    if (_position!.accuracy >
        VerificationProximity.maxAccuracyToleranceMeters) {
      return 'GPS accuracy is too low';
    }
    if (_distance! > VerificationProximity.maxDistanceMeters) {
      return 'Move closer to the tree';
    }
    return 'Ready to verify';
  }

  Color get _stateColor =>
      _eligible ? EcoTraceColors.canopy : EcoTraceColors.forest;

  @override
  Widget build(BuildContext context) {
    final treePoint = LatLng(widget.tree.lat, widget.tree.lng);
    final userPoint = _position == null
        ? _defaultCenter
        : LatLng(_position!.latitude, _position!.longitude);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: EcoTraceColors.forest,
        foregroundColor: Colors.white,
        title: Text(
          'Find ${widget.tree.id}',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Recenter',
            onPressed: () => _mapController.move(userPoint, 17),
            icon: const Icon(Icons.my_location_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: treePoint,
                initialZoom: 17,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.ecotrace.ecotrace',
                ),
                if (_position != null)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: [userPoint, treePoint],
                        color: EcoTraceColors.canopy,
                        strokeWidth: 4,
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: treePoint,
                      width: 58,
                      height: 58,
                      child: const Icon(
                        Icons.park_rounded,
                        color: EcoTraceColors.canopy,
                        size: 46,
                      ),
                    ),
                    if (_position != null)
                      Marker(
                        point: userPoint,
                        width: 44,
                        height: 44,
                        child: const Icon(
                          Icons.person_pin_circle_rounded,
                          color: Colors.blue,
                          size: 40,
                        ),
                      ),
                  ],
                ),
                if (_position != null)
                  CircleLayer(
                    circles: [
                      CircleMarker(
                        point: userPoint,
                        radius: _position!.accuracy,
                        useRadiusInMeter: true,
                        color: Colors.blue.withValues(alpha: 0.12),
                        borderColor: Colors.blue,
                        borderStrokeWidth: 1,
                      ),
                    ],
                  ),
              ],
            ),
          ),
          _detailsPanel(),
        ],
      ),
    );
  }

  Widget _detailsPanel() => SafeArea(
    top: false,
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.tree.id,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: EcoTraceColors.forest,
            ),
          ),
          Text(
            '${widget.tree.species} • ${widget.tree.zone}',
            style: const TextStyle(color: EcoTraceColors.muted),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _Metric(
                  label: 'DISTANCE',
                  value: _distance == null
                      ? '—'
                      : '${_distance!.toStringAsFixed(1)} m',
                ),
              ),
              Expanded(
                child: _Metric(
                  label: 'GPS ACCURACY',
                  value: _position == null
                      ? '—'
                      : '${_position!.accuracy.toStringAsFixed(1)} m',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _locationMessage ?? _stateLabel,
            style: TextStyle(color: _stateColor, fontWeight: FontWeight.w800),
          ),
          if (_servicesDisabled ||
              _permissionDenied ||
              _permissionDeniedForever) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _permissionDeniedForever
                  ? Geolocator.openAppSettings
                  : _startTracking,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(
                _permissionDeniedForever ? 'Open Settings' : 'Try again',
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _tracking ? _stopTracking : _startTracking,
                  child: Text(_tracking ? 'Stop tracking' : 'Start tracking'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: _eligible ? widget.onVerify : null,
                  child: const Text('Verify Tree Status'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(
          fontSize: 10,
          letterSpacing: .5,
          color: EcoTraceColors.muted,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(height: 2),
      Text(
        value,
        style: const TextStyle(
          fontSize: 18,
          color: EcoTraceColors.forest,
          fontWeight: FontWeight.w900,
        ),
      ),
    ],
  );
}
