
import '../models/app_build_identity.dart';
import 'remote_version_metadata_service.dart';

enum AppVersionStatus {
  upToDate,
  updateAvailable,
  olderDeployment,
  differentDeployment,
  developmentBuild,
  invalidLocalIdentity,
  invalidRemoteIdentity,
  checkUnavailable,
}

class AppVersionComparisonResult {
  const AppVersionComparisonResult({
    required this.status,
    required this.localIdentity,
    this.remoteMetadata,
    this.remoteStatus,
  });

  final AppVersionStatus status;
  final AppBuildIdentity localIdentity;
  final RemoteDeploymentMetadata? remoteMetadata;
  final RemoteVersionStatus? remoteStatus;

  bool get isUpToDate =>
      status == AppVersionStatus.upToDate;

  bool get isUpdateAvailable =>
      status == AppVersionStatus.updateAvailable;

  bool get hasDifferentDeployment =>
      status == AppVersionStatus.updateAvailable ||
      status == AppVersionStatus.olderDeployment ||
      status == AppVersionStatus.differentDeployment;
}

class AppVersionComparisonService {
  const AppVersionComparisonService();

  AppVersionComparisonResult compare({
    required AppBuildIdentity localIdentity,
    required RemoteVersionResult remoteResult,
  }) {
    AppVersionComparisonResult result(
      AppVersionStatus status,
    ) {
      return AppVersionComparisonResult(
        status: status,
        localIdentity: localIdentity,
        remoteMetadata: remoteResult.metadata,
        remoteStatus: remoteResult.status,
      );
    }

    final isDevelopmentBuild =
        localIdentity.commitSha.isEmpty &&
        localIdentity.buildTimestamp.isEmpty &&
        localIdentity.buildId.isEmpty;

    if (isDevelopmentBuild) {
      return result(
        AppVersionStatus.developmentBuild,
      );
    }

    if (!localIdentity.isValid) {
      return result(
        AppVersionStatus.invalidLocalIdentity,
      );
    }

    if (remoteResult.status ==
        RemoteVersionStatus.invalidMetadata) {
      return result(
        AppVersionStatus.invalidRemoteIdentity,
      );
    }

    final metadata = remoteResult.metadata;

    if (!remoteResult.isSuccess || metadata == null) {
      return result(
        AppVersionStatus.checkUnavailable,
      );
    }

    final remoteIdentity = metadata.identity;

    if (!remoteIdentity.isValid) {
      return result(
        AppVersionStatus.invalidRemoteIdentity,
      );
    }

    if (localIdentity.buildId ==
        remoteIdentity.buildId) {
      if (localIdentity.commitSha !=
              remoteIdentity.commitSha ||
          localIdentity.buildTimestamp !=
              remoteIdentity.buildTimestamp) {
        return result(
          AppVersionStatus.invalidRemoteIdentity,
        );
      }

      return result(
        AppVersionStatus.upToDate,
      );
    }

    final localDate = localIdentity.buildDateTime;
    final remoteDate = remoteIdentity.buildDateTime;

    if (localDate == null) {
      return result(
        AppVersionStatus.invalidLocalIdentity,
      );
    }

    if (remoteDate == null) {
      return result(
        AppVersionStatus.invalidRemoteIdentity,
      );
    }

    if (remoteDate.isAfter(localDate)) {
      return result(
        AppVersionStatus.updateAvailable,
      );
    }

    if (remoteDate.isBefore(localDate)) {
      return result(
        AppVersionStatus.olderDeployment,
      );
    }

    return result(
      AppVersionStatus.differentDeployment,
    );
  }
}
