{ pkgs
  # The Android SDK is unfree. Set this to true to accept its license. When false,
  # `pkgs` must already be configured to accept it.
, acceptAndroidSdkLicense ? false
  # Ordinary policy options only add restrictions. Enrollment is a separate,
  # explicit account-management exception, never inferred from an omitted block.
, blockOutgoingCalls ? true
, disabledAccountTypes ? [ "com.google" ]
, reenabledAccountTypes ? [ ]
, rejectIncomingCalls ? true
  # Raise versionCode for every update installed over an existing one.
, versionCode ? 3
, versionName ? "0.2.0"
}:

let
  inherit (pkgs) lib;

  sdkPkgs =
    if acceptAndroidSdkLicense then
      import pkgs.path
        {
          inherit (pkgs.stdenv.hostPlatform) system;
          overlays = [ ];
          config = { android_sdk.accept_license = true; allowUnfree = true; };
        }
    else pkgs;

  platformVersion = "37.0";
  buildToolsVersion = "37.0.0";
  minSdk = 29;
  targetSdk = 37;

  composition = sdkPkgs.androidenv.composeAndroidPackages {
    platformVersions = [ platformVersion ];
    buildToolsVersions = [ buildToolsVersion ];
    includeEmulator = false;
    includeSystemImages = false;
    includeNDK = false;
  };
  sdk = "${composition.androidsdk}/libexec/android-sdk";
  buildTools = "${sdk}/build-tools/${buildToolsVersion}";
  androidJar = "${sdk}/platforms/android-${platformVersion}/android.jar";
  jdk = pkgs.jdk17_headless;

  # Host tools for inspecting and signing. Keys are always supplied by the caller.
  tools = pkgs.runCommand "agent-phone-guard-tools-${buildToolsVersion}"
    { nativeBuildInputs = [ pkgs.makeWrapper ]; }
    ''
      mkdir -p $out/bin
      ln -s ${buildTools}/aapt2 $out/bin/aapt2
      ln -s ${buildTools}/zipalign $out/bin/zipalign
      makeWrapper ${jdk}/bin/java $out/bin/apksigner \
        --add-flags "-jar ${buildTools}/lib/apksigner.jar"
      makeWrapper ${jdk}/bin/java $out/bin/d8 \
        --add-flags "-cp ${buildTools}/lib/d8.jar com.android.tools.r8.D8"
    '';

  accountTypeIsValid = type:
    builtins.isString type && builtins.match "[A-Za-z0-9_.-]+" type != null;

  policy = { inherit blockOutgoingCalls disabledAccountTypes reenabledAccountTypes rejectIncomingCalls; };

  policyConfig = pkgs.writeText "PolicyConfig.java" ''
    package io.github.jedarden.agentphoneguard;

    /** Generated from the build arguments. */
    final class PolicyConfig {
        static final boolean BLOCK_OUTGOING_CALLS = ${lib.boolToString blockOutgoingCalls};
        static final String[] DISABLED_ACCOUNT_TYPES = {
    ${lib.concatMapStrings (type: "        \"${type}\",\n") disabledAccountTypes}    };
        static final String[] REENABLED_ACCOUNT_TYPES = {
    ${lib.concatMapStrings (type: "        \"${type}\",\n") reenabledAccountTypes}    };

        private PolicyConfig() {}
    }
  '';
in

assert builtins.isBool blockOutgoingCalls;
assert builtins.isBool rejectIncomingCalls;
assert lib.assertMsg (lib.all accountTypeIsValid disabledAccountTypes)
  "disabledAccountTypes entries may contain only letters, digits, '.', '_' and '-'";
assert lib.assertMsg (lib.all accountTypeIsValid reenabledAccountTypes)
  "reenabledAccountTypes entries may contain only letters, digits, '.', '_' and '-'";
assert lib.assertMsg (lib.intersectLists disabledAccountTypes reenabledAccountTypes == [ ])
  "disabledAccountTypes and reenabledAccountTypes must be disjoint";
assert lib.assertMsg (builtins.isInt versionCode && versionCode > 0)
  "versionCode must be a positive integer";
assert lib.assertMsg (builtins.match "[A-Za-z0-9_.+-]+" versionName != null)
  "versionName contains unsupported characters";

pkgs.stdenvNoCC.mkDerivation {
  pname = "agent-phone-guard-unsigned";
  version = versionName;

  src = lib.fileset.toSource {
    root = ./app;
    fileset = ./app;
  };

  nativeBuildInputs = [ jdk pkgs.zip pkgs.unzip ];

  dontConfigure = true;
  dontFixup = true;

  buildPhase = ''
    runHook preBuild
    export TZ=UTC LC_ALL=C

    substitute AndroidManifest.xml.in AndroidManifest.xml \
      --replace-fail '@SCREENING_PERMISSION@' ${
        if rejectIncomingCalls then ''"$(cat screening-permission.xml)"'' else "''"
      } \
      --replace-fail '@SCREENING_SERVICE@' ${
        if rejectIncomingCalls then ''"$(cat screening-service.xml)"'' else "''"
      }
    cp ${policyConfig} java/io/github/jedarden/agentphoneguard/PolicyConfig.java
    ${lib.optionalString (!rejectIncomingCalls)
      "rm java/io/github/jedarden/agentphoneguard/RejectCallScreeningService.java"}

    ${buildTools}/aapt2 compile --dir res -o resources.zip
    ${buildTools}/aapt2 link -o linked.apk -I ${androidJar} \
      --manifest AndroidManifest.xml \
      --min-sdk-version ${toString minSdk} --target-sdk-version ${toString targetSdk} \
      --version-code ${toString versionCode} --version-name ${lib.escapeShellArg versionName} \
      resources.zip

    mkdir classes dex
    javac -source 8 -target 8 -Xlint:-options -encoding UTF-8 \
      -bootclasspath ${androidJar} -classpath ${buildTools}/core-lambda-stubs.jar \
      -d classes $(find java -name '*.java' | sort)
    ${tools}/bin/d8 --release --min-api ${toString minSdk} --lib ${androidJar} \
      --output dex $(find classes -name '*.class' | sort)

    cp linked.apk unaligned.apk
    touch -d @315532800 dex/classes.dex
    (cd dex && zip -X -q ../unaligned.apk classes.dex)
    ${buildTools}/zipalign -p 4 unaligned.apk unsigned.apk
    runHook postBuild
  '';

  doCheck = true;
  checkPhase = ''
    runHook preCheck
    bash ${./tests/inspect-apk.sh} unsigned.apk ${buildTools} \
      ${lib.boolToString rejectIncomingCalls} ${toString targetSdk}
    bash ${./tests/host-behavior.sh} ${./tests/java} java \
      ${lib.boolToString blockOutgoingCalls} \
      ${lib.escapeShellArg (lib.concatStringsSep "," disabledAccountTypes)} \
      ${lib.escapeShellArg (lib.concatStringsSep "," reenabledAccountTypes)}
    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp unsigned.apk $out/agent-phone-guard-unsigned.apk
    cp ${pkgs.writeText "policy.json" (builtins.toJSON policy + "\n")} $out/policy.json
    (cd $out && sha256sum agent-phone-guard-unsigned.apk > SHA256SUMS)
    runHook postInstall
  '';

  passthru = { inherit tools policy; };

  meta = {
    description = "Unsigned Android device-owner app applying a fixed phone-use policy";
    license = lib.licenses.asl20;
    platforms = [ "x86_64-linux" ];
  };
}
