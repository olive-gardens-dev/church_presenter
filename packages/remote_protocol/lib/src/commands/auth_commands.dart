import '../models/remote_command.dart';

/// Command sent from the iPad to the Mac to request pairing using the 6-digit PIN
class PairDeviceCommand extends RemoteCommand {
  PairDeviceCommand({
    required super.protocolVersion,
    required super.messageId,
    required super.timestamp,
    required String pin,
    required String deviceName,
    required String deviceId,
  }) : super(
    command: 'auth.pair',
    payload: {
      'pin': pin,
      'deviceName': deviceName,
      'deviceId': deviceId,
    },
  );
}