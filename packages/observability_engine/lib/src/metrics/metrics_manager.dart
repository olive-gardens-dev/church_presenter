import 'dart:async';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Tracks real-time health and performance metrics for the platform.
class MetricsManager {
  // Core metrics
  int _activeClients = 0;
  int _slideChanges = 0;
  double _currentFps = 60.0;

  // Frame timing tracking
  final List<Duration> _frameTimings = [];
  Timer? _metricsTimer;

  MetricsManager() {
    _initializeFrameTracking();
    _startPeriodicReporting();
  }

  /// Taps into Flutter's native SchedulerBinding to monitor frame rendering times.
  void _initializeFrameTracking() {
    SchedulerBinding.instance.addTimingsCallback((List<FrameTiming> timings) {
      for (final timing in timings) {
        _frameTimings.add(timing.totalSpan);
      }

      // Keep only the last 100 frames in memory to prevent bloat
      if (_frameTimings.length > 100) {
        _frameTimings.removeRange(0, _frameTimings.length - 100);
      }

      _calculateFps();
    });
  }

  void _calculateFps() {
    if (_frameTimings.isEmpty) return;

    // Average frame time over recent frames
    final totalMicroseconds = _frameTimings.fold<int>(
        0, (sum, timing) => sum + timing.inMicroseconds
    );

    final averageFrameTime = totalMicroseconds / _frameTimings.length;

    // 1 second (1,000,000 microseconds) divided by average frame time
    if (averageFrameTime > 0) {
      _currentFps = 1000000 / averageFrameTime;
    }
  }

  // --- API for other engines to report metrics ---

  void incrementSlideChanges() => _slideChanges++;
  void updateActiveClients(int count) => _activeClients = count;

  // --- Background Reporting ---

  void _startPeriodicReporting() {
    // Every 10 seconds, this can broadcast health stats to the EventBus or logs
    _metricsTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      // In a full implementation, we'd fire a MetricsUpdatedEvent here
      final safeFps = _currentFps > 60.0 ? 60.0 : _currentFps;
      // Used for internal telemetry without flooding the console
    });
  }

  /// Returns a snapshot of current system health
  Map<String, dynamic> getHealthSnapshot() {
    return {
      'fps': _currentFps.clamp(0.0, 60.0).toStringAsFixed(1),
      'active_clients': _activeClients,
      'slide_changes_this_session': _slideChanges,
    };
  }

  void dispose() {
    _metricsTimer?.cancel();
  }
}

/// Global provider to access the MetricsManager via dependency injection.
final metricsManagerProvider = Provider<MetricsManager>((ref) {
  final manager = MetricsManager();
  ref.onDispose(() => manager.dispose());
  return manager;
});