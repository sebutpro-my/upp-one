// UPP ONE — Module 2.3B-2. Typed correspondence repository contract.
import '../../../core/services/supabase_access_profile_service.dart';
import '../models/correspondence_models.dart';
import '../models/correspondence_request_models.dart';
import '../models/correspondence_result_models.dart';

abstract class CorrespondenceRepository {
  Future<CorrespondencePage<CorrespondenceRecord>> list(
    CorrespondenceRequest request, {required AccessSessionIdentity expectedIdentity});
  Future<CorrespondenceRecord> get(
    CorrespondenceRequest request, {required AccessSessionIdentity expectedIdentity});
  Future<CorrespondencePage<FileReference>> listFiles(
    CorrespondenceRequest request, {required AccessSessionIdentity expectedIdentity});
  Future<CorrespondenceWorkflow> workflow(
    CorrespondenceRequest request, {required AccessSessionIdentity expectedIdentity});
  Future<List<CorrespondenceAssignee>> listAssignees(
    CorrespondenceRequest request, {required AccessSessionIdentity expectedIdentity});
  Future<CorrespondenceMutationResult> mutate(
    CorrespondenceRequest request, {required AccessSessionIdentity expectedIdentity});
}
