import 'package:flutter/foundation.dart';

/// Abstract notification service for mentions, task assignments, and updates.
/// Implement with Firebase Cloud Messaging or Supabase Functions later.
abstract class NotificationsService {
  Future<void> send({required String title, required String body, String? toUserId});
}

/// No-op implementation used without a backend.
class LocalNotificationsService implements NotificationsService {
  @override
  Future<void> send({required String title, required String body, String? toUserId}) async {
    debugPrint('LocalNotificationsService (noop): $title — $body ${toUserId != null ? '(to $toUserId)' : ''}');
  }
}
