# Builds the default and non-default policies; each build runs tests/inspect-apk.sh.
{ build }:
{
  defaults = build { };
  no-screening = build { rejectIncomingCalls = false; };
  screening-only = build { blockOutgoingCalls = false; disabledAccountTypes = [ ]; };
  custom-accounts = build {
    disabledAccountTypes = [ "com.google" "com.example.account" ];
    versionCode = 2;
    versionName = "0.1.1";
  };
}
