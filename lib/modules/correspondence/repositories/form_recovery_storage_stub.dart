// Non-browser builds intentionally do not retain input.
String? readRecoveryValue(String key) => null;
bool writeRecoveryValue(String key, String value) => false;
void removeRecoveryValue(String key) {}
