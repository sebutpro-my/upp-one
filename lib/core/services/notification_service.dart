import '../models/app_notification.dart';
import 'supabase_service.dart';
import 'supabase_session_identity_service.dart';

/// Authenticated access to own notifications only.
/// Server-side authorization remains authoritative.
/// No caching, background polling, or automatic mutation retries.
class NotificationService {
  const NotificationService();

  Future<Map<String, dynamic>> _request(
    String function, {
    Map<String, dynamic>? params,
  }) async {
    final client = SupabaseService.client;
    final userId = client.auth.currentUser?.id;
    final sessionId = SupabaseSessionIdentityService.currentSessionId;

    if (userId == null ||
        sessionId == null ||
        SupabaseSessionIdentityService.sessionExists != true) {
      throw StateError('Authenticated session required.');
    }

    final response = await client
        .rpc(function, params: params)
        .timeout(const Duration(seconds: 20));

    if (client.auth.currentUser?.id != userId ||
        SupabaseSessionIdentityService.currentSessionId != sessionId ||
        SupabaseSessionIdentityService.sessionExists != true) {
      throw StateError('Session changed during notification request.');
    }

    if (response is! Map) {
      throw const FormatException('Invalid notification response.');
    }
    return Map<String, dynamic>.from(response);
  }

  Future<NotificationSummary> fetchSummary() async {
    final json = await _request('get_my_notification_summary');
    return NotificationSummary.fromJson(json);
  }

  Future<NotificationPageResult> fetchNotifications({
    int limit = 20,
    bool unreadOnly = false,
    NotificationCategory? category,
    NotificationCursor? cursor,
  }) async {
    if (limit < 1 || limit > 100) {
      throw ArgumentError.value(limit, 'limit', 'Expected 1 to 100.');
    }
    final json = await _request(
      'list_my_notifications',
      params: {
        'p_limit': limit,
        'p_unread_only': unreadOnly,
        'p_category': category?.code,
        'p_before_created_at': cursor?.createdAtRaw,
        'p_before_id': cursor?.id,
      },
    );
    final page = NotificationPageResult.fromJson(json);
    if (page.items.length > limit ||
        (page.hasMore && page.items.length != limit) ||
        page.items.any((item) =>
            (unreadOnly && item.isRead) ||
            (category != null && item.category != category))) {
      throw const FormatException('Invalid notification page response.');
    }
    return page;
  }

  Future<NotificationReadResult> markAsRead(String notificationId) async {
    if (notificationId.length != 36 ||
        !RegExp(
          r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
        ).hasMatch(notificationId)) {
      throw const FormatException('Invalid notification identifier.');
    }
    final json = await _request(
      'mark_my_notification_read',
      params: {'p_notification_id': notificationId},
    );
    final result = NotificationReadResult.fromJson(json);
    if (result.id.toLowerCase() != notificationId.toLowerCase()) {
      throw const FormatException('Notification identifier mismatch.');
    }
    return result;
  }

  Future<NotificationBulkReadResult> markAllAsRead() async {
    final json = await _request('mark_all_my_notifications_read');
    return NotificationBulkReadResult.fromJson(json);
  }
}
