enum DeviceRole { host, client }

class StaffPermission {
  static bool canManageClients(DeviceRole role) => role == DeviceRole.host;
  static bool canManageCatalog(DeviceRole role) => role == DeviceRole.host;
  static bool canDeleteHardProduct(bool hasTransactions) => !hasTransactions;
}

class AuditLogEntry {
  final String actorRole;
  final String deviceId;
  final String action;
  final String targetId;
  final DateTime timestamp;

  const AuditLogEntry({
    required this.actorRole,
    required this.deviceId,
    required this.action,
    required this.targetId,
    required this.timestamp,
  });
}
