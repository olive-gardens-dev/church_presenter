import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../main.dart';
import '../providers/security_providers.dart';

class AuditLogScreen extends ConsumerWidget {
  const AuditLogScreen({super.key});

  String _formatCommand(String rawCommand) {
    switch (rawCommand) {
      case 'presentation.next': return 'Advanced to Next Slide';
      case 'presentation.previous': return 'Returned to Previous Slide';
      case 'presentation.clear': return 'Cleared Audience Screen';
      case 'auth.pair': return 'Paired to Ecosystem';
      case 'media.play': return 'Played Media Asset';
      case 'media.stop': return 'Stopped Media Playback';
      case 'bible.presentVerse': return 'Presented Scripture on Screen';
      case 'song.present': return 'Presented Song on Screen';
      case 'output.toggle': return 'Toggled Display Matrix';
      case 'obs.action': return 'Triggered OBS Studio Action';
      case 'obs.changeScene': return 'Changed OBS Camera Scene';
      default: return rawCommand;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logsAsync = ref.watch(auditLogsProvider);
    final roles = ref.watch(rolesProvider).value ?? [];
    final devices = ref.watch(deviceRosterProvider).value ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Ecosystem Audit Logs', style: TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w200, letterSpacing: -1.0)),
        const SizedBox(height: 8),
        const Text('Live chronological feed of every command fired across the local network.', style: TextStyle(color: Colors.white60, fontSize: 16)),
        const SizedBox(height: 40),

        Expanded(
          child: GlassCard(
            padding: EdgeInsets.zero,
            child: logsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator(color: Colors.blueAccent)),
              error: (err, stack) => Center(child: Text('Error: $err', style: const TextStyle(color: Colors.redAccent))),
              data: (logs) {
                if (logs.isEmpty) return const Center(child: Text('No audit logs recorded yet.', style: TextStyle(color: Colors.white54)));

                return ListView.separated(
                  itemCount: logs.length,
                  separatorBuilder: (_, __) => const Divider(color: Colors.white10, height: 1),
                  itemBuilder: (context, index) {
                    final log = logs[index];

                    // 🚨 MAP RAW IDs TO RICH HARDWARE INFO
                    final devMatch = devices.where((d) => d.deviceId == log.deviceId).firstOrNull;
                    final roleMatch = roles.where((r) => r.id == log.operatorId).firstOrNull; // We mapped linkedUserId to Roles

                    final devName = devMatch?.deviceName ?? log.deviceId;
                    final devIp = devMatch?.ipAddress ?? 'Unknown IP';
                    final roleName = roleMatch?.name ?? log.operatorId;
                    final friendlyCommand = _formatCommand(log.command);

                    IconData icon;
                    Color iconColor = Colors.white70;

                    if (log.command.contains('obs')) { icon = CupertinoIcons.antenna_radiowaves_left_right; iconColor = const Color(0xFFA855F7); }
                    else if (log.command.contains('bible')) { icon = CupertinoIcons.book_fill; iconColor = const Color(0xFF3B82F6); }
                    else if (log.command.contains('presentation.clear')) { icon = CupertinoIcons.clear_circled_solid; iconColor = const Color(0xFFEF4444); }
                    else { icon = CupertinoIcons.forward_end_fill; }

                    if (log.isFlagged) iconColor = const Color(0xFFF59E0B);

                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 20),
                      leading: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: iconColor.withOpacity(0.15), shape: BoxShape.circle, border: Border.all(color: iconColor.withOpacity(0.3))),
                        child: Icon(icon, color: iconColor, size: 24),
                      ),
                      title: Text(friendlyCommand, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 8.0),
                        child: Row(
                          children: [
                            const Icon(CupertinoIcons.shield_fill, color: Colors.white38, size: 16),
                            const SizedBox(width: 6),
                            Text(roleName, style: const TextStyle(color: Colors.white60, fontSize: 14)), // Shows Tagged Role
                            const SizedBox(width: 24),
                            const Icon(CupertinoIcons.device_desktop, color: Colors.white38, size: 16),
                            const SizedBox(width: 6),
                            Text('$devName ($devIp)', style: const TextStyle(color: Colors.white60, fontFamily: 'monospace', fontSize: 13)), // Shows exact device
                          ],
                        ),
                      ),
                      trailing: Text(
                        '${log.timestamp.hour.toString().padLeft(2, '0')}:${log.timestamp.minute.toString().padLeft(2, '0')}:${log.timestamp.second.toString().padLeft(2, '0')}',
                        style: const TextStyle(color: Colors.white54, fontFamily: 'monospace', fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}