/// Client release control for the Peruntukan & Kewangan module. False keeps
/// the menu entry as "Akan datang". Server rules apply regardless.
const bool financeReleaseEnabled =
    bool.fromEnvironment('UPP_ONE_FINANCE_RELEASE');
