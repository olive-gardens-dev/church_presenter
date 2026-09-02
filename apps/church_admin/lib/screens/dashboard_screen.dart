import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../main.dart';
import '../providers/security_providers.dart';
import '../providers/content_providers.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 🚨 Reactively pulls from both SQLite databases
    final devices = ref.watch(deviceRosterProvider).value ?? [];
    final operators = ref.watch(operatorsProvider).value ?? [];
    final logs = ref.watch(auditLogsProvider).value ?? [];
    final sermons = ref.watch(sermonProvider).value ?? [];
    final flags = ref.watch(featureFlagProvider).value ?? [];

    final activeOpsCount = operators.where((o) => o.isActive).length;
    final securityFlagsCount = logs.where((l) => l.isFlagged).length;
    final activeFeatures = flags.where((f) => f.isEnabled).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text('Command Center', style: TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w200, letterSpacing: -1.0)),
                SizedBox(height: 8),
                Text('System telemetry and live ecosystem status.', style: TextStyle(color: Colors.white60, fontSize: 16)),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(color: Colors.greenAccent.withOpacity(0.1), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.greenAccent.withOpacity(0.3))),
              child: const Row(children: [Icon(CupertinoIcons.circle_filled, color: Colors.greenAccent, size: 12), SizedBox(width: 8), Text('SYSTEM HEALTHY', style: TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 1.0))]),
            )
          ],
        ),
        const SizedBox(height: 40),

        // Live Database Metrics
        Row(
          children: [
            _buildMetricCard('Total Sermons', sermons.length.toString(), CupertinoIcons.book_fill, Colors.blueAccent),
            const SizedBox(width: 24),
            _buildMetricCard('Active Operators', activeOpsCount.toString(), CupertinoIcons.person_2_fill, Colors.tealAccent),
            const SizedBox(width: 24),
            _buildMetricCard('Active Features', activeFeatures.toString(), CupertinoIcons.bolt_fill, Colors.purpleAccent),
            const SizedBox(width: 24),
            _buildMetricCard('Security Flags', securityFlagsCount.toString(), CupertinoIcons.shield_lefthalf_fill, securityFlagsCount > 0 ? Colors.amberAccent : Colors.white54),
          ],
        ),
        const SizedBox(height: 24),

        Expanded(
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: GlassCard(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Recent Operations', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 24),
                      Expanded(
                        child: logs.isEmpty ? const Center(child: Text('No recent activity.', style: TextStyle(color: Colors.white54)))
                            : ListView.builder(
                            itemCount: logs.length > 5 ? 5 : logs.length,
                            itemBuilder: (context, index) {
                              final log = logs[index];
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 16.0),
                                child: Row(
                                  children: [
                                    Icon(log.isFlagged ? CupertinoIcons.exclamationmark_triangle_fill : CupertinoIcons.check_mark_circled_solid, color: log.isFlagged ? Colors.amberAccent : Colors.white38, size: 18),
                                    const SizedBox(width: 12),
                                    Expanded(child: Text('${log.operatorId} executed ${log.command}', style: const TextStyle(color: Colors.white70, fontFamily: 'monospace', fontSize: 13))),
                                  ],
                                ),
                              );
                            }
                        ),
                      )
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                flex: 1,
                child: GlassCard(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('System Alerts', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 24),
                      if (securityFlagsCount > 0)
                        _buildAlertTile('Unauthorized access attempts detected in Audit Logs.', Colors.amberAccent)
                      else
                        const Text('No active alerts.', style: TextStyle(color: Colors.white54)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        )
      ],
    );
  }

  Widget _buildMetricCard(String title, String value, IconData icon, Color color) {
    return Expanded(
      child: GlassCard(
        padding: const EdgeInsets.all(28),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(12), border: Border.all(color: color.withOpacity(0.3))),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 20),
            // 🚨 FIX: Wrapped the Column in an Expanded widget so it doesn't overflow!
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value, style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold, height: 1.0)),
                  const SizedBox(height: 6),
                  Text(
                    title,
                    style: const TextStyle(color: Colors.white60, fontSize: 14, fontWeight: FontWeight.w600),
                    maxLines: 2, // Allow it to wrap if necessary
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
  Widget _buildAlertTile(String message, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(12), border: Border.all(color: color.withOpacity(0.3))),
      child: Row(
        children: [
          Icon(CupertinoIcons.exclamationmark_triangle_fill, color: color, size: 20),
          const SizedBox(width: 12),
          Expanded(child: Text(message, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 13))),
        ],
      ),
    );
  }
}