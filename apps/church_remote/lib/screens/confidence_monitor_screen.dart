import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../services/remote_client_service.dart';

class ConfidenceMonitorScreen extends ConsumerStatefulWidget {
  const ConfidenceMonitorScreen({super.key});

  @override
  ConsumerState<ConfidenceMonitorScreen> createState() => _ConfidenceMonitorScreenState();
}

class _ConfidenceMonitorScreenState extends ConsumerState<ConfidenceMonitorScreen> {

  @override
  void initState() {
    super.initState();
    // 🚨 PHASE 7: Keep the screen awake indefinitely while on this tab!
    WakelockPlus.enable();
  }

  @override
  void dispose() {
    // Release the wakelock when they leave the tab
    WakelockPlus.disable();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(remoteClientProvider);
    final controller = ref.read(remoteClientProvider.notifier);

    // Format texts
    final currentText = (state.activeSlideText ?? '').replaceAll(RegExp(r'<br>', caseSensitive: false), '\n');
    final nextText = (state.nextSlideText ?? '').replaceAll(RegExp(r'<br>', caseSensitive: false), '\n');

    return Scaffold(
      backgroundColor: Colors.black, // Pure OLED black to save iPad battery
      body: SafeArea(
        child: GestureDetector(
          // Invisible touch zones for stealthy advancing
          onTapUp: (details) {
            final screenWidth = MediaQuery.of(context).size.width;
            if (details.globalPosition.dx < screenWidth * 0.3) {
              controller.previousSlide(); // Tap left 30% for Previous
            } else {
              controller.nextSlide(); // Tap right 70% for Next
            }
          },
          child: Container(
            color: Colors.transparent, // Required to catch gestures
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top Status Bar
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                          color: state.isClear ? Colors.redAccent.withOpacity(0.2) : Colors.white10,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: state.isClear ? Colors.redAccent : Colors.transparent)
                      ),
                      child: Text(
                        state.isClear ? "AUDIENCE CLEARED" : "LIVE",
                        style: TextStyle(color: state.isClear ? Colors.redAccent : Colors.greenAccent, fontWeight: FontWeight.bold),
                      ),
                    ),
                    Text(
                      state.totalSlides > 0 ? '${state.currentSlideIndex + 1} / ${state.totalSlides}' : '',
                      style: const TextStyle(color: Colors.white54, fontSize: 18, fontWeight: FontWeight.bold),
                    )
                  ],
                ),

                const SizedBox(height: 32),

                // CURRENT SLIDE (Massive, Bright White)
                Expanded(
                  flex: 3,
                  child: Align(
                    alignment: Alignment.center,
                    child: Text(
                      currentText.isEmpty ? 'No Active Content' : currentText,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 64, // Massive text
                        fontWeight: FontWeight.bold,
                        height: 1.3,
                      ),
                    ),
                  ),
                ),

                const Divider(color: Colors.white24, thickness: 2),

                // NEXT SLIDE (Smaller, Dimmed Gray)
                Expanded(
                  flex: 2,
                  child: Align(
                    alignment: Alignment.center,
                    child: Text(
                      nextText.isEmpty ? 'End of Presentation' : nextText,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white38, // Dimmed
                        fontSize: 32, // Smaller
                        fontWeight: FontWeight.w500,
                        height: 1.3,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}