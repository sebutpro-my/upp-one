// UPP ONE — Module 3.5D-2B-1. Separate read-only history capability.
import '../../../core/services/supabase_access_profile_service.dart';
import '../models/correspondence_history_models.dart';
import '../models/correspondence_models.dart';
import '../models/correspondence_request_models.dart';

abstract class CorrespondenceHistoryRepository {
  Future<CorrespondencePage<CorrespondenceStatusEvent>> statusHistory(
    CorrespondenceRequest request, {
    required AccessSessionIdentity expectedIdentity,
  });

  Future<CorrespondencePage<CorrespondenceAuditEvent>> auditHistory(
    CorrespondenceRequest request, {
    required AccessSessionIdentity expectedIdentity,
  });
}
