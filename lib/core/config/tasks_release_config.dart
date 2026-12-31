/// Client release control for the Tugasan module. False keeps the menu entry
/// as "Akan datang". Server permissions and RPC checks apply regardless.
const bool tasksReleaseEnabled = bool.fromEnvironment('UPP_ONE_TASKS_RELEASE');
