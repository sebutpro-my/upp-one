/// Client release control for the Projek & Kontrak module. False keeps the
/// menu entry as "Akan datang". Server rules apply regardless.
const bool projectsReleaseEnabled =
    bool.fromEnvironment('UPP_ONE_PROJECTS_RELEASE');
