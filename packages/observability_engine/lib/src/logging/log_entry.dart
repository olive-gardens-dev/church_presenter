/// The severity level of a system log.
enum LogLevel {
  trace,
  debug,
  info,
  warning,
  error,
  critical,
}

/// A structured log entry for the Observability Engine.
class LogEntry {
  final DateTime timestamp;
  final LogLevel level;
  final String message;
  final String sourceEngine;
  final Object? error;
  final StackTrace? stackTrace;

  LogEntry({
    required this.level,
    required this.message,
    required this.sourceEngine,
    this.error,
    this.stackTrace,
  }) : timestamp = DateTime.now();

  /// Formats the log into a clean, readable console string.
  @override
  String toString() {
    final time = '${timestamp.hour.toString().padLeft(2, '0')}:'
        '${timestamp.minute.toString().padLeft(2, '0')}:'
        '${timestamp.second.toString().padLeft(2, '0')}';

    final prefix = '[$time] [${level.name.toUpperCase()}] [$sourceEngine]';

    if (error != null) {
      return '$prefix $message\nERROR: $error\n$stackTrace';
    }
    return '$prefix $message';
  }
}