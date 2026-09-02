import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../main.dart'; // GlassCard
import '../providers/security_providers.dart';

class UserDirectoryScreen extends ConsumerWidget {
  const UserDirectoryScreen({super.key});

  void _showAddOperatorDialog(BuildContext context, WidgetRef ref, List<OperatorRole> availableRoles) {
    String name = '';
    String username = '';
    String? selectedRoleId = availableRoles.isNotEmpty ? availableRoles.first.id : null;

    showDialog(
        context: context,

        // backgroundColor: Colors.transparent,
        builder: (context) => StatefulBuilder(
            builder: (context, setState) {
              return Center(
                child: Material(
                  color: Colors.transparent,
                  child: SizedBox(
                    width: 400,
                    child: GlassCard(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Add Operator', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 24),
                          CupertinoTextField(
                            placeholder: 'Full Name',
                            placeholderStyle: const TextStyle(color: Colors.white38),
                            style: const TextStyle(color: Colors.white),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white10)),
                            onChanged: (val) => name = val,
                          ),
                          const SizedBox(height: 16),
                          CupertinoTextField(
                            placeholder: 'Username',
                            placeholderStyle: const TextStyle(color: Colors.white38),
                            style: const TextStyle(color: Colors.white),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white10)),
                            onChanged: (val) => username = val,
                          ),
                          const SizedBox(height: 24),
                          const Text('ASSIGN ROLE', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white10)),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                dropdownColor: const Color(0xFF1E1E1E),
                                isExpanded: true,
                                value: selectedRoleId,
                                style: const TextStyle(color: Colors.white, fontSize: 16),
                                onChanged: (val) => setState(() => selectedRoleId = val),
                                items: availableRoles.map((role) {
                                  return DropdownMenuItem(value: role.id, child: Text(role.name));
                                }).toList(),
                              ),
                            ),
                          ),
                          const SizedBox(height: 32),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              CupertinoButton(child: const Text('Cancel', style: TextStyle(color: Colors.white54)), onPressed: () => Navigator.pop(context)),
                              const SizedBox(width: 16),
                              CupertinoButton(
                                color: Colors.blueAccent,
                                child: const Text('Add User', style: TextStyle(fontWeight: FontWeight.bold)),
                                onPressed: () {
                                  if (name.isNotEmpty && username.isNotEmpty && selectedRoleId != null) {
                                    ref.read(operatorsProvider.notifier).addOperator(name, username, selectedRoleId!);
                                    Navigator.pop(context);
                                  }
                                },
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
    final operatorsAsync = ref.watch(operatorsProvider);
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
                Text('Operator Directory', style: TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w200, letterSpacing: -1.0)),
                SizedBox(height: 8),
                Text('Manage local accounts and access privileges.', style: TextStyle(color: Colors.white60, fontSize: 16)),
              ],
            ),
            Container(
              decoration: BoxDecoration(boxShadow: [BoxShadow(color: Colors.blueAccent.withOpacity(0.3), blurRadius: 16)], borderRadius: BorderRadius.circular(14)),
              child: CupertinoButton(
                color: const Color(0xFF2563EB),
                borderRadius: BorderRadius.circular(14),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                onPressed: () {
                  if (rolesAsync.value != null) {
                    _showAddOperatorDialog(context, ref, rolesAsync.value!);
                  }
                },
                child: const Row(
                  children: [
                    Icon(CupertinoIcons.person_add_solid, size: 20),
                    SizedBox(width: 10),
                    Text('Add Operator', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 40),

        Expanded(
          child: GlassCard(
            padding: EdgeInsets.zero,
            child: operatorsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator(color: Colors.blueAccent)),
                error: (err, stack) => Center(child: Text('Error: $err', style: const TextStyle(color: Colors.redAccent))),
                data: (operators) {
                  if (operators.isEmpty) return const Center(child: Text('No operators found.', style: TextStyle(color: Colors.white54)));

                  return ListView.separated(
                    itemCount: operators.length,
                    separatorBuilder: (_, __) => const Divider(color: Colors.white10, height: 1),
                    itemBuilder: (context, index) {
                      final op = operators[index];

                      String roleName = 'Unknown Role';
                      if (rolesAsync.value != null) {
                        final roleMatch = rolesAsync.value!.where((r) => r.id == op.roleId).firstOrNull;
                        if (roleMatch != null) roleName = roleMatch.name;
                      }

                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 20),
                        leading: CircleAvatar(
                          radius: 24,
                          backgroundColor: op.isActive ? const Color(0xFF1E3A8A) : Colors.white10,
                          child: Icon(CupertinoIcons.person_solid, color: op.isActive ? Colors.blueAccent : Colors.white54, size: 24),
                        ),
                        title: Text(op.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 6.0),
                          child: Text('@${op.username}  •  $roleName', style: const TextStyle(color: Colors.white60, fontSize: 14)),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            GestureDetector(
                              onTap: () => ref.read(operatorsProvider.notifier).toggleStatus(op.id, op.isActive), // 🚨 Toggles DB status!
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                decoration: BoxDecoration(
                                  color: op.isActive ? Colors.greenAccent.withOpacity(0.1) : Colors.redAccent.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: op.isActive ? Colors.greenAccent.withOpacity(0.3) : Colors.redAccent.withOpacity(0.3)),
                                ),
                                child: Text(
                                  op.isActive ? 'ACTIVE' : 'DISABLED',
                                  style: TextStyle(color: op.isActive ? Colors.greenAccent : Colors.redAccent, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.0),
                                ),
                              ),
                            ),
                            const SizedBox(width: 24),
                            IconButton(
                              icon: const Icon(CupertinoIcons.ellipsis_circle, color: Colors.white54, size: 28),
                              onPressed: () {},
                            ),
                          ],
                        ),
                      );
                    },
                  );
                }
            ),
          ),
        ),
      ],
    );
  }
}