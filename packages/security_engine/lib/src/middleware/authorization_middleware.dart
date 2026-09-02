import 'package:remote_protocol/remote_protocol.dart';
import '../models/security_models.dart';
import '../managers/device_trust_manager.dart';

class AuthorizationResult {
  final bool isAuthorized;
  final String? denyReason;

  AuthorizationResult.allow() : isAuthorized = true, denyReason = null;
  AuthorizationResult.deny(this.denyReason) : isAuthorized = false;
}

class AuthorizationMiddleware {
  final DeviceTrustManager deviceManager;

  // Simulated local SQLite storage for Roles and Users (We will migrate this to SQLite next!)
  final Map<String, AppRole> _roles = {};
  final Map<String, AppUser> _users = {};

  AuthorizationMiddleware(this.deviceManager) {
    // Seed some default roles for testing
    _roles['role_admin'] = AppRole(
      id: 'role_admin',
      name: 'Administrator',
      grantedPermissions: ['*'], // Can do anything
    );

    _roles['role_lyrics'] = AppRole(
      id: 'role_lyrics',
      name: 'Lyrics Operator',
      grantedPermissions: [
        'presentation.next',
        'presentation.previous',
        'presentation.clear',
        'bible.search',
        'bible.presentVerse',
      ],
    );

    // Seed a test user
    _users['usr_test'] = AppUser(
      id: 'usr_test',
      name: 'Test Operator',
      roleId: 'role_lyrics',
    );
  }

  /// Evaluates if an incoming remote command is authorized to execute.
  // 🚨 FIX: Changed to Future<AuthorizationResult> and added async
  Future<AuthorizationResult> evaluate(RemoteCommand command, String deviceId, String userId) async {

    // 1. Check Device Trust (Is this iPad stolen or revoked?)
    // 🚨 FIX: Added 'await' because SQLite queries take time
    final isTrusted = await deviceManager.isDeviceTrusted(deviceId);

    if (!isTrusted) {
      return AuthorizationResult.deny('Device is not recognized or has been revoked.');
    }

    // 2. Check User Identity
    final user = _users[userId];
    if (user == null) {
      return AuthorizationResult.deny('User identity not found.');
    }

    // 3. Check Role Permissions (RBAC)
    final role = _roles[user.roleId];
    if (role == null) {
      return AuthorizationResult.deny('User role is invalid.');
    }

    // If they are an admin with wildcard access, let them through
    if (role.grantedPermissions.contains('*')) {
      return AuthorizationResult.allow();
    }

    // Does their role specifically grant them the right to execute this command?
    if (!role.grantedPermissions.contains(command.command)) {
      return AuthorizationResult.deny('Permission denied: Missing required capability [${command.command}].');
    }

    return AuthorizationResult.allow();
  }
}