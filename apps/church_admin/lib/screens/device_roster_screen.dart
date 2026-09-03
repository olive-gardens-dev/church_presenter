import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../main.dart';
import '../providers/security_providers.dart';

class DeviceRosterScreen extends ConsumerWidget {
  const DeviceRosterScreen({super.key});

  void _showPairingPinDialog(BuildContext context, WidgetRef ref) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Center(
        child: Material(
          color: Colors.transparent,
          child: GlassCard(
            padding: const EdgeInsets.all(40),
            child: FutureBuilder<String>(
              future: ref.read(deviceTrustManagerProvider.future).then((manager) => manager.generatePairingPin()),
              builder: (context, snapshot) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(CupertinoIcons.device_phone_portrait, size: 48, color: Colors.blueAccent),
                    const SizedBox(height: 24),
                    const Text('Pair New Device', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    const Text('Enter this one-time PIN in the Olive Remote App', style: TextStyle(color: Colors.white60, fontSize: 14)),
                    const SizedBox(height: 32),

                    if (snapshot.connectionState == ConnectionState.waiting)
                      const CircularProgressIndicator()
                    else if (snapshot.hasError)
                      Text('Error generating PIN: ${snapshot.error}', style: const TextStyle(color: Colors.redAccent))
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                        decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white10)),
                        child: Text(
                          snapshot.data!,
                          style: const TextStyle(color: Colors.white, fontSize: 48, fontWeight: FontWeight.w900, letterSpacing: 8.0),
                        ),
                      ),

                    const SizedBox(height: 32),
                    CupertinoButton(
                      color: Colors.white10,
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Close', style: TextStyle(color: Colors.white)),
                    )
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  void _showRenameDialog(BuildContext context, WidgetRef ref, PairedDevice device) {
    final controller = TextEditingController(text: device.deviceName);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1C1E24),
        title: const Text('Rename Device', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Assign a recognizable label for this hardware:', style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 13)),
            const SizedBox(height: 16),
            CupertinoTextField(
              controller: controller,
              placeholder: "e.g., Kiran's iPhone",
              placeholderStyle: const TextStyle(color: Color(0xFF717684)),
              style: const TextStyle(color: Colors.white),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF131417),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF2B2E36)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Color(0xFF8A8F9E))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2563EB)),
            onPressed: () {
              final newName = controller.text.trim();
              if (newName.isNotEmpty) {
                ref.read(deviceRosterProvider.notifier).renameDevice(device.deviceId, newName);
              }
              Navigator.pop(context);
            },
            child: const Text('Save Name', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteDialog(BuildContext context, WidgetRef ref, String deviceId, String deviceName) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1C1E24),
        title: const Text('Delete Device Record?', style: TextStyle(color: Colors.redAccent, fontSize: 18, fontWeight: FontWeight.bold)),
        content: Text(
          'Are you sure you want to remove "$deviceName"? This device will be forced to re-pair with a new PIN to regain access.',
          style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Color(0xFF8A8F9E))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () {
              ref.read(deviceRosterProvider.notifier).deleteDevice(deviceId);
              Navigator.pop(context);
            },
            child: const Text('Delete Permanently', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final devicesAsync = ref.watch(deviceRosterProvider);
    final rolesAsync = ref.watch(rolesProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text('Device Roster', style: TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w200, letterSpacing: -1.0)),
                SizedBox(height: 8),
                Text('Manage and assign roles for all physical hardware paired to the ecosystem.', style: TextStyle(color: Colors.white60, fontSize: 16)),
              ],
            ),
            CupertinoButton(
              color: const Color(0xFF2563EB),
              borderRadius: BorderRadius.circular(14),
              onPressed: () => _showPairingPinDialog(context, ref),
              child: const Row(
                children: [
                  Icon(CupertinoIcons.qrcode_viewfinder, size: 20),
                  SizedBox(width: 8),
                  Text('Pair New Device', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 40),

        Expanded(
          child: devicesAsync.when(
            loading: () => const Center(child: CircularProgressIndicator(color: Colors.blueAccent)),
            error: (err, stack) => Center(child: Text('Error loading devices: $err', style: const TextStyle(color: Colors.redAccent))),
            data: (devices) {
              if (devices.isEmpty) return const Center(child: Text('No devices paired yet. Click "Pair New Device" to start.', style: TextStyle(color: Colors.white54)));

              return ListView.builder(
                itemCount: devices.length,
                itemBuilder: (context, index) {
                  final device = devices[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 20.0),
                    child: GlassCard(
                      padding: const EdgeInsets.all(24),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: device.isBlocked ? const Color(0xFF7F1D1D) : const Color(0xFF0F766E),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: device.isBlocked ? Colors.redAccent.withOpacity(0.5) : Colors.tealAccent.withOpacity(0.5), width: 1.5),
                              boxShadow: [BoxShadow(color: device.isBlocked ? Colors.redAccent.withOpacity(0.2) : Colors.tealAccent.withOpacity(0.2), blurRadius: 20)],
                            ),
                            child: Icon(
                              device.deviceType.contains('iPad') || device.deviceType.contains('Apple')
                                  ? CupertinoIcons.device_phone_landscape
                                  : CupertinoIcons.device_phone_portrait,
                              color: Colors.white,
                              size: 32,
                            ),
                          ),
                          const SizedBox(width: 24),

                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(device.deviceName, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                                    const SizedBox(width: 8),
                                    IconButton(
                                      icon: const Icon(CupertinoIcons.pencil, color: Color(0xFF8A8F9E), size: 16),
                                      onPressed: () => _showRenameDialog(context, ref, device),
                                      tooltip: 'Rename Device',
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text('${device.deviceType}  •  IP: ${device.ipAddress}', style: const TextStyle(color: Colors.white70, fontSize: 14)),
                                const SizedBox(height: 4),
                                Text(
                                  'ID: ${device.deviceId}  •  Paired: ${device.pairedAt.month}/${device.pairedAt.day}/${device.pairedAt.year}',
                                  style: const TextStyle(color: Colors.white38, fontSize: 13),
                                ),
                              ],
                            ),
                          ),

                          // Dynamic Role Dropdown
                          if (!device.isBlocked)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              margin: const EdgeInsets.only(right: 16),
                              decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white10)),
                              child: rolesAsync.when(
                                loading: () => const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                                error: (_, __) => const Text('Error', style: TextStyle(color: Colors.white54)),
                                data: (roles) {
                                  return DropdownButtonHideUnderline(
                                    child: DropdownButton<String>(
                                      dropdownColor: const Color(0xFF1E1E1E),
                                      value: roles.any((r) => r.id == device.linkedUserId) ? device.linkedUserId : null,
                                      style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                                      hint: const Text('Assign Role', style: TextStyle(color: Colors.white54)),
                                      onChanged: (newRoleId) {
                                        if (newRoleId != null) {
                                          ref.read(deviceRosterProvider.notifier).assignOperator(device.deviceId, newRoleId);
                                        }
                                      },
                                      items: roles.map((role) {
                                        return DropdownMenuItem(value: role.id, child: Text(role.name));
                                      }).toList(),
                                    ),
                                  );
                                },
                              ),
                            ),

                          // Revoke / Restore Toggle
                          if (!device.isBlocked)
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.redAccent.withOpacity(0.15),
                                foregroundColor: Colors.redAccent,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: Colors.redAccent.withOpacity(0.4))),
                              ),
                              onPressed: () => ref.read(deviceRosterProvider.notifier).toggleBlock(device.deviceId, true),
                              icon: const Icon(CupertinoIcons.nosign, size: 18),
                              label: const Text('Revoke', style: TextStyle(fontWeight: FontWeight.bold)),
                            )
                          else
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white.withOpacity(0.08),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: Colors.white.withOpacity(0.15))),
                              ),
                              onPressed: () => ref.read(deviceRosterProvider.notifier).toggleBlock(device.deviceId, false),
                              icon: const Icon(CupertinoIcons.refresh_circled, size: 18),
                              label: const Text('Restore', style: TextStyle(fontWeight: FontWeight.bold)),
                            ),

                          const SizedBox(width: 12),

                          // 🚨 DELETE BUTTON: Permanently removes duplicate/ghost records
                          IconButton(
                            icon: const Icon(CupertinoIcons.trash, color: Colors.redAccent, size: 20),
                            onPressed: () => _confirmDeleteDialog(context, ref, device.deviceId, device.deviceName),
                            tooltip: 'Delete Device',
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.redAccent.withOpacity(0.1),
                              padding: const EdgeInsets.all(14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(color: Colors.redAccent.withOpacity(0.3)),
                              ),
                            ),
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