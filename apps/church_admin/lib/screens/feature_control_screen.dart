import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../main.dart';
import '../providers/content_providers.dart';

class FeatureControlScreen extends ConsumerWidget {
  const FeatureControlScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flagsAsync = ref.watch(featureFlagProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Feature Controls', style: TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w200, letterSpacing: -1.0)),
        const SizedBox(height: 8),
        const Text('Global ecosystem toggles. Changes take effect instantly across all devices.', style: TextStyle(color: Colors.white60, fontSize: 16)),
        const SizedBox(height: 40),

        Expanded(
          child: flagsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, stack) => Center(child: Text('Error: $err', style: const TextStyle(color: Colors.redAccent))),
            data: (flags) { // 🚨 FIX: Properly enclosed brackets below
              return ListView.builder(
                itemCount: flags.length,
                itemBuilder: (context, index) {
                  final flag = flags[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 20.0),
                    child: GlassCard(
                      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(color: flag.isEnabled ? const Color(0xFF0F766E) : Colors.white10, borderRadius: BorderRadius.circular(16)),
                            child: Icon(flag.isEnabled ? CupertinoIcons.bolt_fill : CupertinoIcons.bolt_slash_fill, color: flag.isEnabled ? Colors.tealAccent : Colors.white38, size: 28),
                          ),
                          const SizedBox(width: 24),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(flag.name, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                                const SizedBox(height: 6),
                                Text(flag.description, style: const TextStyle(color: Colors.white70, fontSize: 14)),
                                const SizedBox(height: 4),
                                Text('Category: ${flag.category}', style: const TextStyle(color: Colors.white38, fontSize: 12, fontWeight: FontWeight.bold)),
                              ],
                            ),
                          ),
                          CupertinoSwitch(
                            value: flag.isEnabled,
                            activeColor: Colors.blueAccent,
                            onChanged: (val) => ref.read(featureFlagProvider.notifier).toggleFlag(flag.id, flag.isEnabled),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}