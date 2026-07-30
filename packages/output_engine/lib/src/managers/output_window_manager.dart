import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:flutter/material.dart';
import '../models/render_payload.dart';

class OutputWindowManager extends ChangeNotifier {
  final Map<String, int> _activeWindows = {};
  final Map<String, RenderPayload> _lastPayloads = {};

  List<Display> availableDisplays = [];
  // Use String for hardware IDs to prevent any Dart int/num type collisions
  final Map<String, String> routingTable = {};

  OutputWindowManager() {
    DesktopMultiWindow.setMethodHandler(_handleMainAppMethodCall);
    refreshDisplays();
  }

  Future<void> refreshDisplays() async {
    availableDisplays = await screenRetriever.getAllDisplays();
    notifyListeners();
  }

  Future<dynamic> _handleMainAppMethodCall(MethodCall call, int fromWindowId) async {
    if (call.method == 'request_initial_state') {
      final displayType = call.arguments as String;
      if (_lastPayloads.containsKey(displayType)) {
        DesktopMultiWindow.invokeMethod(fromWindowId, 'update_frame', _lastPayloads[displayType]!.toJson());
      }
    }
  }

  // RESTORED: Smart Toggle for the top header buttons
  Future<void> toggleDisplay(String displayType) async {
    // If it is already active, turn it off and unassign it
    if (_activeWindows.containsKey(displayType)) {
      await _closeWindow(displayType);
      routingTable.removeWhere((key, value) => value == displayType);
      notifyListeners();
      return;
    }

    // Smart Assignment: Find the first external monitor that is not currently used
    await refreshDisplays();
    Display? primaryDisplay = await screenRetriever.getPrimaryDisplay();
    Display? targetDisplay;

    for (var display in availableDisplays) {
      if (display.id != primaryDisplay?.id && !routingTable.containsKey(display.id.toString())) {
        targetDisplay = display;
        break;
      }
    }

    // Fallback to the primary monitor if no external monitors are free
    targetDisplay ??= primaryDisplay;

    if (targetDisplay != null) {
      await assignDisplay(targetDisplay, displayType);
    }
  }

  Future<void> assignDisplay(Display targetDisplay, String displayType) async {
    final String displayId = targetDisplay.id.toString();

    if (displayType == 'none') {
      final currentType = routingTable[displayId];
      if (currentType != null) {
        await _closeWindow(currentType);
        routingTable.remove(displayId);
      }
      notifyListeners();
      return;
    }

    final existingDisplayId = routingTable.entries.where((e) => e.value == displayType).map((e) => e.key).firstOrNull;
    if (existingDisplayId != null && existingDisplayId != displayId) {
      routingTable.remove(existingDisplayId);
    }

    final previousTypeOnMonitor = routingTable[displayId];
    if (previousTypeOnMonitor != null && previousTypeOnMonitor != displayType) {
      await _closeWindow(previousTypeOnMonitor);
    }

    routingTable[displayId] = displayType;
    notifyListeners();

    int? windowId = _activeWindows[displayType];
    if (windowId == null) {
      // FIX: Inject the target physical hardware ID directly into the launch string
      final window = await DesktopMultiWindow.createWindow('projector_${displayType}_${targetDisplay.id}');
      windowId = window.windowId;
      _activeWindows[displayType] = windowId;
    }

    // FIX: Removed Dart's unreliable setFrame math entirely. Swift will snap it to the hardware automatically.
    final windowCtrl = WindowController.fromWindowId(windowId);
    windowCtrl.show();
  }
  Future<void> _closeWindow(String displayType) async {
    final windowId = _activeWindows[displayType];
    if (windowId != null) {
      await WindowController.fromWindowId(windowId).close();
      _activeWindows.remove(displayType);
    }
  }

  Future<void> dispatchPayload(String displayType, RenderPayload payload) async {
    _lastPayloads[displayType] = payload;
    final windowId = _activeWindows[displayType];
    if (windowId != null) {
      DesktopMultiWindow.invokeMethod(windowId, 'update_frame', payload.toJson());
    }
  }

  bool isDisplayActive(String displayType) {
    return _activeWindows.containsKey(displayType);
  }
}

final outputWindowManagerProvider = ChangeNotifierProvider<OutputWindowManager>((ref) => OutputWindowManager());