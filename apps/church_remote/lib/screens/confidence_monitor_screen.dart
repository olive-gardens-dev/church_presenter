import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/remote_client_service.dart';

class ConfidenceMonitorScreen extends ConsumerStatefulWidget {
  const ConfidenceMonitorScreen({super.key});
  @override
  ConsumerState<ConfidenceMonitorScreen> createState() => _ConfidenceMonitorScreenState();
}

class _ConfidenceMonitorScreenState extends ConsumerState<ConfidenceMonitorScreen> {
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(remoteClientProvider);
    final controller = ref.read(remoteClientProvider.notifier);

    final currentText = (state.activeSlideText ?? '').replaceAll(RegExp(r'<br>', caseSensitive: false), '\n');
    final nextText = (state.nextSlideText ?? '').replaceAll(RegExp(r'<br>', caseSensitive: false), '\n');

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: GestureDetector(
          onTapUp: (details) {
            final screenWidth = MediaQuery.of(context).size.width;
            if (details.globalPosition.dx < screenWidth * 0.3) {
              controller.previousSlide();
            } else {
              controller.nextSlide();
            }
          },
          child: Container(
            color: Colors.transparent,
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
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
                Expanded(
                  flex: 3,
                  child: Align(
                    alignment: Alignment.center,
                    child: Text(
                      currentText.isEmpty ? 'No Active Content' : currentText,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 64,
                        fontWeight: FontWeight.bold,
                        height: 1.3,
                      ),
                    ),
                  ),
                ),
                const Divider(color: Colors.white24, thickness: 2),
                Expanded(
                  flex: 2,
                  child: Align(
                    alignment: Alignment.center,
                    child: Text(
                      nextText.isEmpty ? 'End of Presentation' : nextText,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white38,
                        fontSize: 32,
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