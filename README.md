# Agent Phone Guard

A minimal Android device-owner app for a dedicated phone that is driven by software
agents or other automation, and that should not place or take ordinary phone calls
or gain new accounts of certain types.

It has no activities and no user interface. The policy is fixed when the APK is
built. Read [Limits](#limits) before relying on it: this reduces what can happen
by accident, and is not an absolute barrier.

## What it does

| Build argument | Default | Effect |
|---|---|---|
| `blockOutgoingCalls` | `true` | Adds the `DISALLOW_OUTGOING_CALLS` user restriction |
| `disabledAccountTypes` | `[ "com.google" ]` | Disables account management for each listed account type |
| `rejectIncomingCalls` | `true` | Includes a call-screening service that rejects incoming calls offered to it |
| `versionCode`, `versionName` | `2`, `"0.1.1"` | Raise `versionCode` for each update |

The restrictions are applied when the administrator is enabled and again at each
boot (`LOCKED_BOOT_COMPLETED` and `BOOT_COMPLETED`). Applying them repeatedly is
harmless. Outgoing calls are never refused by the screening service.

The app only ever adds restrictions. It has no code that lifts one, gives up device
ownership, removes the administrator or wipes the device, and it is not marked
`testOnly`. Building an update with an option turned off therefore does not undo
what an earlier build applied. A policy added by an update takes effect at the next
boot.

Requires Android 10 (API 29) or later; built against and targeting API 37.

## Emergency calls

The platform still permits emergency calls under the outgoing-call restriction, and
it skips incoming-call screening in some emergency situations, such as emergency
callback mode. The app does not try to change either. Do not place a test call to
an emergency number.

## Privacy

No monitoring and no data collection. The app requests no network, call-log, SMS or
phone-state permission, stores nothing and writes no log messages of its own. The
screening service reads only whether a call is incoming or outgoing.

Permissions requested:

- `RECEIVE_BOOT_COMPLETED`, to re-apply the policy at boot.
- `READ_CONTACTS`, only when `rejectIncomingCalls` is true. Android offers calls
  from saved contacts to a screening service only if it holds this permission. The
  permission exists solely for that eligibility: the app contains no code that
  reads contacts.

The device-admin and call-screening components are protected by the usual platform
binding permissions.

## Build

Building needs Nix on `x86_64-linux`. The Android SDK is unfree; building through
the flake accepts the [Android SDK license](https://developer.android.com/studio/terms),
so read it first.

```bash
nix build .#apk                 # result/agent-phone-guard-unsigned.apk
nix build .#apk --rebuild       # build again and compare bit for bit
nix flake check                 # default and variant builds, with static APK checks
```

The output holds the unsigned APK, its `SHA256SUMS` and the compiled-in
`policy.json`. The toolchain is pinned by `flake.lock`. There is no Gradle build
and nothing is downloaded outside Nix.

### Custom policy, or use from another Nix project

`default.nix` and `package.nix` take the arguments in the table above, plus `pkgs`
and `acceptAndroidSdkLicense`. Set the latter to `true` unless your `pkgs` already
accepts the license. Pin an exact revision:

```nix
{ pkgs }:
let
  source = builtins.fetchGit {
    url = "<repository URL>";
    rev = "<full commit hash>";
  };
in
import source {
  inherit pkgs;
  acceptAndroidSdkLicense = true;
  blockOutgoingCalls = true;
  disabledAccountTypes = [ "com.google" ];
  rejectIncomingCalls = true;
  versionCode = 2;
  versionName = "0.1.1";
}
```

The result has a `tools` attribute (also `nix build .#tools`, or `nix develop`)
providing `apksigner`, `zipalign`, `aapt2` and `d8`. Passing a different nixpkgs
revision as `pkgs` can change the output bytes.

## Sign with your own key

This repository contains no keys and distributes no signed APK. Create your own,
keep it outside any repository, and keep it away from the automation the phone is
meant to constrain. One way, with OpenSSL:

```bash
umask 077
openssl req -x509 -newkey rsa:4096 -nodes -days 10000 -subj "/CN=agent-phone-guard" \
  -keyout key.pem -out cert.pem
openssl pkcs8 -topk8 -nocrypt -in key.pem -outform DER -out key.pk8

apksigner sign --key key.pk8 --cert cert.pem \
  --out agent-phone-guard.apk result/agent-phone-guard-unsigned.apk
apksigner verify --verbose agent-phone-guard.apk
```

The files above are unencrypted private keys; protect or destroy the intermediate
copies as your key handling requires. Every update must be signed with the same
key. If you lose it you cannot update the installed app.

## Install

**Treat device ownership as one-way.** Because the app is not `testOnly` and has no
release code, `adb` cannot simply remove it. Plan on a factory reset to get rid of
it, and try it only on a device you can afford to reset.

The platform accepts `set-device-owner` only on a device in a suitable state: in
particular, with **zero accounts**, no additional users and no existing device
owner.

```bash
PKG=io.github.jedarden.agentphoneguard

adb shell dumpsys account | grep -m1 'Accounts:'     # expect: Accounts: 0
adb install agent-phone-guard.apk
adb shell dpm set-device-owner "$PKG/.AdminReceiver"

# Only when rejectIncomingCalls is true:
adb shell pm grant "$PKG" android.permission.READ_CONTACTS
adb shell cmd role add-role-holder android.app.role.CALL_SCREENING "$PKG"

adb reboot
```

Then verify on the device; a successful install proves nothing about enforcement:

```bash
adb shell dpm list-owners
adb shell dumpsys user | grep no_outgoing_calls
adb shell dumpsys device_policy                      # look for the account types
adb shell cmd role get-role-holders android.app.role.CALL_SCREENING
adb shell dumpsys package "$PKG" | grep READ_CONTACTS  # expect: granted=true
```

Also confirm behaviour with real non-emergency calls in both directions, including
a call from a saved contact.

## Limits

- **The screening role and the contacts grant are reversible over `adb`**
  (`cmd role remove-role-holder`, `pm revoke`), and another app can be given the
  role. Incoming rejection stops when the role goes; without the contacts grant,
  saved contacts get through. Nothing in the app detects or repairs this.
- **Signed updates are privileged.** Whoever holds the signing key can ship an
  update that changes the policy, lifts it or gives up ownership.
- **No absolute guarantee** against anyone, agent or person, with the signing key,
  root, an unlocked bootloader, or the ability to factory-reset the device.
- Not every incoming call is offered to a screening service. Only `tel:` calls
  are; calls with a withheld, unknown or payphone presentation are not; calls from
  apps that manage their own calling are not. If the service does not answer within
  five seconds, the platform ignores it.
- The service asks to skip the call log, but the platform honours that only for
  carrier and system screening apps. Expect rejected calls to be logged as blocked.
- SMS, MMS, mobile data and calls inside internet messaging or voice apps are not
  restricted.
- Disabling account management stops accounts of the listed types being added or
  removed through the normal paths. It covers only the listed types.
- Behaviour can differ between Android versions and manufacturers. The checks in
  this repository inspect the built APK; they do not run it on a device.

See [design notes](docs/notes/design.md), [platform research](docs/research/android-behaviour.md)
and the [plan](docs/plan/plan.md). The [reference-device acceptance record](docs/notes/reference-device-acceptance.md)
distinguishes verified behaviour from the remaining release gates.

## License

[Apache-2.0](LICENSE).
