import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../main.dart'; // Uses the flat TonalCard from main.dart
import '../providers/security_providers.dart';

class RoleManagerScreen extends ConsumerWidget {
  const RoleManagerScreen({super.key});

  void _showAddRoleDialog(BuildContext context, WidgetRef ref) {
    String roleName = '';
    final Map<String, bool> availablePermissions = {
      'presentation.next': false,
      'presentation.previous': false,
      'presentation.clear': false,
      'bible.search': false,
      'bible.presentVerse': false,
      'song.search': false,
      'song.present': false,
      'media.play': false,
      'output.toggle': false,
      'obs.action': false,
    };

    showDialog(
        context: context,
        builder: (context) => StatefulBuilder(
            builder: (context, setState) {
              return Center(
                child: Material(
                  color: Colors.transparent,
                  child: SizedBox(
                    width: 450,
                    child: GlassCard(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Create Role', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 24),
                          CupertinoTextField(
                            placeholder: 'Role Name (e.g., Presenter)',
                            placeholderStyle: const TextStyle(color: Color(0xFF717684)),
                            style: const TextStyle(color: Colors.white),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(color: const Color(0xFF131417), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFF2B2E36))),
                            onChanged: (val) => roleName = val,
                          ),
                          const SizedBox(height: 24),
                          const Text('PERMISSIONS', style: TextStyle(color: Color(0xFF717684), fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 300,
                            child: ListView(
                              children: availablePermissions.keys.map((perm) {
                                return Theme(
                                  data: ThemeData(unselectedWidgetColor: const Color(0xFF717684)),
                                  child: CheckboxListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(perm, style: const TextStyle(color: Color(0xFFD4D4D8), fontFamily: 'monospace', fontSize: 13)),
                                    value: availablePermissions[perm],
                                    activeColor: const Color(0xFFE2C974),
                                    checkColor: const Color(0xFF131417),
                                    onChanged: (val) => setState(() => availablePermissions[perm] = val ?? false),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          const SizedBox(height: 24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel', style: TextStyle(color: Color(0xFF8A8F9E)))),
                              const SizedBox(width: 16),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFE2C974), foregroundColor: const Color(0xFF131417), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)), padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16)),
                                onPressed: () {
                                  final selected = availablePermissions.entries.where((e) => e.value).map((e) => e.key).toList();
                                  if (roleName.isNotEmpty && selected.isNotEmpty) {
                                    ref.read(rolesProvider.notifier).addRole(roleName, selected);
                                    Navigator.pop(context);
                                  }
                                },
                                child: const Text('Save Role', style: TextStyle(fontWeight: FontWeight.bold)),
                              ),
                            ],
                          )
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }
        )
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
                Text('Role Management', style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700)),
                SizedBox(height: 8),
                Text('Define operational insights and access tiers.', style: TextStyle(color: Color(0xFF8A8F9E), fontSize: 14)),
              ],
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2B2E36),
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () => _showAddRoleDialog(context, ref),
              icon: const Icon(CupertinoIcons.add, size: 18),
              label: const Text('Create Role', style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ],
        ),
        const SizedBox(height: 32),

        Expanded(
          child: rolesAsync.when(
            loading: () => const Center(child: CircularProgressIndicator(color: Color(0xFFE2C974))),
            error: (err, stack) => Center(child: Text('Error: $err', style: const TextStyle(color: Colors.redAccent))),
            data: (roles) {
              if (roles.isEmpty) return const Center(child: Text('No roles defined.', style: TextStyle(color: Color(0xFF8A8F9E))));

              return ListView.separated(
                itemCount: roles.length,
                separatorBuilder: (context, index) => const SizedBox(height: 16),
                itemBuilder: (context, index) {
                  final role = roles[index];
                  final dotColor = index == 0 ? const Color(0xFF79D5A0) : index == 1 ? const Color(0xFF60A5FA) : const Color(0xFFA855F7);

                  return GlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 200,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Row(
                                children: [
                                  Container(width: 10, height: 10, decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle)),
                                  const SizedBox(width: 12),
                                  // 🚨 FIX: Wrapped Text in Expanded so long role names wrap instead of crashing layout
                                  Expanded(
                                    child: Text(
                                      role.name,
                                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text('${role.permissions.length} active endpoints', style: const TextStyle(color: Color(0xFF8A8F9E), fontSize: 13)),
                            ],
                          ),
                        ),

                        Container(
                          width: 1.5,
                          height: 40,
                          color: const Color(0xFF2B2E36),
                          margin: const EdgeInsets.symmetric(horizontal: 24),
                        ),

                        Expanded(
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: role.permissions.map((perm) {
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF131417),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFF2B2E36), width: 1.5),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(CupertinoIcons.checkmark_alt, color: dotColor.withOpacity(0.8), size: 14),
                                    const SizedBox(width: 6),
                                    Text(perm, style: const TextStyle(color: Color(0xFFD4D4D8), fontFamily: 'monospace', fontSize: 12)),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),

                        IconButton(
                          icon: const Icon(CupertinoIcons.ellipsis_vertical, color: Color(0xFF717684), size: 20),
                          onPressed: () {},
                        )
                      ],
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