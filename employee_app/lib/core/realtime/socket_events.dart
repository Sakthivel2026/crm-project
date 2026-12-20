/// Confirmed Socket.IO event names from backend (`backend/src/sockets/index.ts`).
abstract final class SocketEvents {
  static const String leadAssigned = 'lead:assigned';
  static const String leadsAssigned = 'leads:assigned';
  static const String taskAssigned = 'task:assigned';
  static const String followUpUpdated = 'follow_up:updated';
  static const String reviewAdded = 'review:added';
  static const String notificationNew = 'notification:new';
}
