import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import '../models/render_payload.dart';

class OutputWindowManager extends ChangeNotifier {
  final Map<String, int> _activeWindows = {};
  final Map<String, RenderPayload> _lastPayloads = {};

  OutputWindowManager() {
    DesktopMultiWindow.setMethodHandler(_handleMainAppMethodCall);
  }

  Future<dynamic> _handleMainAppMethodCall(MethodCall call, int fromWindowId) async {
    if (call.method == 'request_initial_state') {
      final displayType = call.arguments as String;
      if (_lastPayloads.containsKey(displayType)) {
        DesktopMultiWindow.invokeMethod(
          fromWindowId,
          'update_frame',
          _lastPayloads[displayType]!.toJson(),
        );
      }
    }
  }

  Future<void> toggleDisplay(String displayType) async {
    if (_activeWindows.containsKey(displayType)) {
      final window = WindowController.fromWindowId(_activeWindows[displayType]!);
      await window.close();
      _activeWindows.remove(displayType);
      notifyListeners();
      return;
    }

    // 1. Simply ask the system to spawn the window.
    // We are no longer calculating bounds here. Swift takes over instantly.
    final window = await DesktopMultiWindow.createWindow('projector_$displayType');
    _activeWindows[displayType] = window.windowId;
    notifyListeners();

    // 2. Tell it to show. The native Swift interceptor will move it and make it borderless.
    window.show();
  }

  Future<void> dispatchPayload(String displayType, RenderPayload payload) async {
    _lastPayloads[displayType] = payload;
    final windowId = _activeWindows[displayType];

    if (windowId != null) {
      DesktopMultiWindow.invokeMethod(
        windowId,
        'update_frame',
        payload.toJson(),
      );
    }
  }

  bool isDisplayActive(String displayType) {
    return _activeWindows.containsKey(displayType);
  }
}

final outputWindowManagerProvider = ChangeNotifierProvider<OutputWindowManager>((ref) => OutputWindowManager());