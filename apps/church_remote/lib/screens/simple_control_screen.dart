import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/remote_client_service.dart';
import 'connection_screen.dart';

class SimpleControlScreen extends ConsumerWidget {
  const SimpleControlScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final remoteState = ref.watch(remoteClientProvider);
    final remoteController = ref.read(remoteClientProvider.notifier);

    // If the server goes offline, immediately kick the user back to the connection screen
    ref.listen(remoteClientProvider, (previous, next) {
      if (previous != null && previous.isConnected && !next.isConnected) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const ConnectionScreen()),
        );
      }
    });

    // Format the live text (strip basic HTML tags if any exist)
    String displayLyrics = remoteState.activeSlideText ?? "No Active Content";
    displayLyrics = displayLyrics.replaceAll(RegExp(r'<br>', caseSensitive: false), '\n');

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: remoteState.isConnected ? Colors.greenAccent : Colors.redAccent,
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'LIVE CONTROL',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, letterSpacing: 1.5),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white54),
            onPressed: () {
              remoteController.disconnect();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // ==========================================
          // TOP HALF: Confidence Monitor / Live Status
          // ==========================================
          Expanded(
            flex: 3,
            child: Container(
              width: double.infinity,
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E1E),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: remoteState.isClear ? Colors.redAccent.withOpacity(0.5) : Colors.white10,
                  width: 2,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    remoteState.isClear ? "AUDIENCE SCREEN CLEARED" : "CURRENT SLIDE",
                    style: TextStyle(
                      color: remoteState.isClear ? Colors.redAccent : Colors.white54,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    displayLyrics,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: remoteState.isClear ? Colors.white38 : Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ==========================================
          // MIDDLE ROW: Previous & Clear Buttons
          // ==========================================
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Row(
              children: [
                Expanded(
                  child: _buildActionButton(
                    label: 'PREVIOUS',
                    icon: Icons.skip_previous_rounded,
                    color: const Color(0xFF333333),
                    textColor: Colors.white,
                    height: 80,
                    onTap: () => remoteController.previousSlide(),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildActionButton(
                    label: 'CLEAR',
                    icon: Icons.cancel_presentation_rounded,
                    color: Colors.red.withOpacity(0.2),
                    textColor: Colors.redAccent,
                    borderColor: Colors.redAccent.withOpacity(0.5),
                    height: 80,
                    onTap: () => remoteController.clearAudience(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ==========================================
          // BOTTOM HALF: Massive NEXT Button
          // ==========================================
          Expanded(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
              child: _buildActionButton(
                label: 'NEXT',
                icon: Icons.skip_next_rounded,
                color: const Color(0xFF007AFF), // iOS Blue for high contrast
                textColor: Colors.white,
                height: double.infinity,
                iconSize: 48,
                fontSize: 32,
                onTap: () => remoteController.nextSlide(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Helper to build giant touch targets
  Widget _buildActionButton({
    required String label,
    required IconData icon,
    required Color color,
    required Color textColor,
    Color? borderColor,
    required double height,
    double iconSize = 32,
    double fontSize = 18,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(16),
          border: borderColor != null ? Border.all(color: borderColor, width: 2) : null,
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: textColor, size: iconSize),
              const SizedBox(height: 8),
              Text(
                label,
                style: TextStyle(
                  color: textColor,
                  fontSize: fontSize,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}