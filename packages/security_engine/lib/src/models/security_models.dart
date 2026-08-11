/// Represents an authorized operator in the system.
class AppUser {
  final String id; // e.g., 'usr_123'
  final String name; // e.g., 'Kiran'
  final String roleId; // Links to an AppRole

  AppUser({required this.id, required this.name, required this.roleId});
}

/// Represents a trusted physical device (iPad, iPhone, Mac).
class TrustedDevice {
  final String id; // A hardware UUID or generated token
  final String name; // e.g., "Kiran's iPad"
  final String linkedUserId;
  final bool isRevoked;
  final DateTime pairedAt;

  TrustedDevice({
    required this.id,
    required this.name,
    required this.linkedUserId,
    this.isRevoked = false,
    required this.pairedAt,
  });
}

/// A Role dictates the baseline capabilities of a User (RBAC).
class AppRole {
  final String id; // e.g., 'role_production_operator'
  final String name; // e.g., 'Production Operator'
  final List<String> grantedPermissions; // e.g., ['presentation.next', 'bible.present']

  AppRole({required this.id, required this.name, required this.grantedPermissions});
}