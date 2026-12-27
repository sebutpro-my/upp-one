import '../../correspondence/models/correspondence_models.dart';
import '../../correspondence/models/correspondence_request_models.dart';

/// Exact file membership, not a free-text reference-number match.
/// Authorization remains the responsibility of the existing RPCs.
class FileContentsQuery {
  const FileContentsQuery(this.fileId, this.fileNumber);

  final String fileId;
  final String fileNumber;

  bool matchesFile(FileReference file) =>
      file.id == fileId && file.fileNumber == fileNumber;

  bool includesLetter(CorrespondenceRecord record) =>
      record.fileReferenceId == fileId;

  CorrespondenceRequest verifyRequest(CorrespondenceCursor? cursor) =>
      CorrespondenceRequest.listFiles(
        search: fileNumber, activeOnly: false, limit: 100, cursor: cursor,
      );

  CorrespondenceRequest lettersRequest(CorrespondenceCursor? cursor) =>
      CorrespondenceRequest.list(
        fileReferenceId: fileId, archiveFilter: ArchiveFilter.all, cursor: cursor,
      );
}
