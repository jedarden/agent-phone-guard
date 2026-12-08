# Builds the default and non-default policies; each build runs tests/inspect-apk.sh.
{ build, pkgs }:
{
  defaults = build { };
  no-screening = build { rejectIncomingCalls = false; };
  screening-only = build { blockOutgoingCalls = false; disabledAccountTypes = [ ]; };
  custom-accounts = build {
    disabledAccountTypes = [ "com.google" "com.example.account" ];
    versionCode = 3;
    versionName = "0.2.0";
  };
  enrollment = build {
    disabledAccountTypes = [ "com.example.blocked" ];
    reenabledAccountTypes = [ "com.google" ];
  };
  validation =
    let
      accepts = args: (builtins.tryEval ((build args).drvPath)).success;
    in
    assert !accepts { reenabledAccountTypes = [ "com.google" ]; };
    assert !accepts { reenabledAccountTypes = [ "invalid/type" ]; };
    assert !accepts { disabledAccountTypes = [ "invalid/type" ]; };
    assert !accepts { reenabledAccountTypes = [ "" ]; };
    assert !accepts { reenabledAccountTypes = [ 1 ]; };
    pkgs.runCommand "account-policy-validation" { } ''
      touch $out
    '';
}
