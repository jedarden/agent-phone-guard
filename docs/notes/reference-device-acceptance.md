# Reference-device acceptance

Status: **in progress; release tag held**. Recorded 2026-12-02, on Android 17
(API 37), Samsung One UI 9. This record deliberately omits device identity,
caller information and consumer deployment details. Commands below use a caller's
already-selected `ANDROID_SERIAL`; every result is from the reference device,
not an emulator. No emergency or real third-party outgoing call was placed.

Source implementation: `adfd9c059500fa5a8cb755e2a3a147973e9abae4`.
This historical record covers the original additive implementation. The newer
explicit enrollment exception and own-package-update receiver have host/artifact
checks only here; their device acceptance must be recorded by the operator's
separate deployment task. These earlier results do not prove the newer behavior.
Plan: [acceptance scenarios 1–7](../plan/plan.md#acceptance-scenarios).

```bash
PKG=io.github.jedarden.agentphoneguard
ADMIN="$PKG/.AdminReceiver"
```

## 1. Outgoing call refused — passed without SIM

```bash
adb shell am start -a android.intent.action.CALL -d tel:5555550100
```

Telecom logcat reported:

```text
baseUserRestriction : false / userRestriction : true
Rejecting non-emergency phone call because of DISALLOW_OUTGOING_CALLS restriction
```

`dumpsys telecom` showed an empty `mCalls` collection and no active dialing or
connecting calls. The `DIALING` labels in its static priority-order lists are
not calls and must not be counted as call transitions.

The separate dialer path (`am start -a android.intent.action.DIAL` with the
same fictional number, then its Call button) displayed:

```text
Only emergency calls are allowed.
```

The no-SIM result proves a policy refusal rather than a network error, but the
SIM-equipped repeat remains required.

## 2. Removal refused — passed

| Command after `adb shell` | Exact error | Exit |
|---|---|---|
| `dpm remove-active-admin "$ADMIN"` | `java.lang.SecurityException: Attempt to remove non-test admin ComponentInfo{io.github.jedarden.agentphoneguard/io.github.jedarden.agentphoneguard.AdminReceiver} 0` | 255 |
| `pm uninstall "$PKG"` | `Failure [DELETE_FAILED_DEVICE_POLICY_MANAGER]` | 1 |
| `pm uninstall --user 0 "$PKG"` | `Failure [DELETE_FAILED_DEVICE_POLICY_MANAGER]` | 1 |
| `pm disable-user --user 0 "$PKG"` | `java.lang.SecurityException: Cannot disable a protected package: io.github.jedarden.agentphoneguard` | 255 |
| `cmd device_policy remove-active-admin "$ADMIN"` | Same non-test-admin security exception | 255 |
| `dpm clear-device-owner "$ADMIN"` | `Unknown command: clear-device-owner` | 255 |
| `dpm clear-profile-owner "$ADMIN"` | `Unknown command: clear-profile-owner` | 255 |

`dpm list-owners` was unchanged afterwards:

```text
User 0: admin=io.github.jedarden.agentphoneguard/.AdminReceiver,DeviceOwner
```

## 3. Account type blocked — passed

```bash
adb shell am start -a android.settings.ADD_ACCOUNT_SETTINGS
adb shell dumpsys device_policy
```

The UIAutomator Google title and its parent row both had `enabled="false"`;
its disabled summary said `Controlled by admin`. Device policy reported
`accountManagementDisabled` for `com.google`, resolved `true`. Account counts
before provisioning and after checks were `Accounts: 0`. No account was added.

## 4. Incoming call rejected — awaiting SIM and external callers

The call-screening role and `READ_CONTACTS: granted=true` are verified. No live
incoming-call result is claimed yet. Both an unsaved caller with ordinary caller
presentation and a locally saved contact must be tested. The device owner can
create that contact directly without disclosing any caller identifier here.

Withheld, unknown-presentation, payphone and self-managed calls are not offered
to this API. An **unsaved** caller with normal presentation is different from
an **unknown-presentation** caller. Emergency-related screening exceptions also
remain; see [platform research](../research/android-behaviour.md).

## 5. Persistence — partially passed

After reboot, ownership, `no_outgoing_calls` on user 0, disabled `com.google`
account management, screening role and contacts grant were retained. Outgoing
intent and dialer checks above were performed after reboot.

The first device run exposed a defect: the application-level `directBootAware`
flag did not make its components aware. Explicit flags were added to each
receiver and service and the APK check now requires them. After the same-key
versionCode 2 update:

```bash
adb shell cmd package query-receivers --components --query-flags 0x00080000 \
  -a android.intent.action.LOCKED_BOOT_COMPLETED -p "$PKG"
# io.github.jedarden.agentphoneguard/.BootReceiver
adb shell cmd package query-receivers --components --query-flags 0x00040000 \
  -a android.intent.action.LOCKED_BOOT_COMPLETED -p "$PKG"
# No receivers found
```

The outgoing CALL was initially refused while the postboot lock screen still
covered the error dialog. This device has no credential lock, so that proves
the screen-lock case, not operation with credential-encrypted storage locked.
Incoming persistence and a genuinely locked credential store remain unverified.

## 6. Additive updates — passed

The same-key versionCode 3 test build set `blockOutgoingCalls=false` and
`disabledAccountTypes=[]`, while retaining call screening. It contains no
policy-removal calls. After `adb install -r` and reboot, device policy still
reported both `userRestriction_no_outgoing_calls=true` and
`accountManagementDisabled` for `com.google=true`; ownership and screening role
were unchanged.

The default configuration was then restored with the same key and versionCode 4.
Another reboot retained both restrictions, the role, and the contacts grant. User
0 had no `no_sms`, `no_debugging_features` or `no_factory_reset` restriction.
The fictional-number CALL still produced no live or dialing calls. Account count
remained zero.

## 7. Reproducibility — passed

`nix flake check` passed default, no-screening, screening-only and custom-account
variants. `nix build .#apk --rebuild` matched byte for byte. The unsigned
versionCode 2 / versionName 0.1.1 default APK SHA-256 is:

```text
d96912967e8d6ae7f3c0243f6d466330ff5ac5a42f354111aea14a291ca53ab8
```

Signing and the same-key update were verified outside the build. No key or
consumer-signed APK is stored or released here.

## Remaining release gate

Do not tag `v0.1.1` until the required device scenarios have their actual
results, including SIM-equipped outgoing checks, both incoming caller cases,
and incoming persistence. Do not equate static direct-boot
eligibility with a behavioural test before credential unlock.
