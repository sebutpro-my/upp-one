/// Client release controls. Backend session, permissions and RPC checks remain
/// mandatory, regardless of these build-time values.
const bool correspondenceReleaseEnabled =
    bool.fromEnvironment('UPP_ONE_CORRESPONDENCE_RELEASE');

/// Explicit development opt-in only. Operational builds never expose fixtures.
const bool correspondenceSimulationEnabled =
    bool.fromEnvironment('UPP_ONE_CORRESPONDENCE_SIMULATION') &&
    !correspondenceReleaseEnabled;
