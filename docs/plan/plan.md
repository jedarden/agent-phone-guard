# Agent Phone Guard plan

## Overview

A small, auditable, reproducibly built Android device-owner app for a dedicated
phone that is driven by software agents or other automation. It keeps that phone
from placing or taking ordinary calls, and from gaining accounts of chosen types.
Once provisioned, the only supported way to remove it is a factory reset.

The audience is people who let automation operate a real phone, usually through
`adb` and screen input, and want some actions to be impossible rather than merely
discouraged. Examples: an agent that misreads a screen and taps "call", follows a
`tel:` link, or signs the phone into an account it should never hold.

## Scope

In scope:

- Blocking ordinary outgoing calls (`DISALLOW_OUTGOING_CALLS`).
- Disabling account management for a build-time list of account types.
- Explicitly reenable selected account types for a supervised enrollment window,
  then restore the restrictive policy with a higher-code same-key update.
- Optionally rejecting incoming calls through a call-screening service.
- A reproducible, unsigned build, with static checks on the produced APK.
- Documentation for provisioning, verification, updates and removal.

Non-goals:

- A general device-management or kiosk product.
- Monitoring, logging, reporting or remote control of any kind.
- Tamper-proofing against holders of the signing key, root, an unlocked
  bootloader or physical control.
- Restricting SMS, mobile data, debugging or factory reset.
- Distributing signed binaries or managing anyone's keys.
- A runtime configuration channel. The policy is compiled in on purpose.

## Threat model

The adversary is **automation with `adb shell` and screen input** that is
mistaken, confused or adversarially prompted. It has no root, no signing key and
no physical access. Within that boundary:

| Action by the automation | Outcome | Mechanism |
|---|---|---|
| Place a non-emergency call (dialer, `tel:` link, `am start -a CALL`) | Refused | User restriction set by the device owner |
| Remove the app (`pm uninstall`, `pm disable-user`, `dpm remove-active-admin`) | Refused | Active device owner, not `testOnly` |
| Remove ownership through the app itself | Impossible | No such code path; enforced by `tests/inspect-apk.sh` |
| Add or remove an account of a disabled type through ordinary paths | Refused outside an explicit enrollment window | `setAccountManagementDisabled`; platform owners retain an exception |
| Answer or receive an ordinary incoming call | Rejected, if screening is on | `CallScreeningService` |
| Revoke the screening role or the contacts grant | **Possible** | `cmd role`, `pm revoke`; documented as weaker |
| Send SMS, use data, call inside internet messaging or voice apps | Not restricted | Out of scope |
| Emergency calls | Always permitted | Platform behaviour; never tested by placing a call |

Anyone holding the signing key can ship an update that changes or lifts the
policy, so the key must live away from the automation the phone constrains.

## Acceptance scenarios

Each scenario names its oracle: the platform state or behaviour that decides
pass or fail. A green build alone never counts as acceptance.

1. **Outgoing call refused.** Given a provisioned device, when automation runs
   `am start -a android.intent.action.CALL -d tel:<fictional 555-01xx number>`,
   then no call reaches the dialing state. Oracle: Telecom dumpsys or logcat
   shows the refusal is due to the user restriction.
2. **Removal refused.** When automation runs `pm uninstall`,
   `pm uninstall --user 0`, `pm disable-user` and `dpm remove-active-admin`
   against the package, each fails. Oracle: the command errors, and
   `dpm list-owners` is unchanged.
3. **Account type blocked.** When automation opens "Add account", the listed
   types are unavailable or rejected with an administrator message. Oracle:
   `dumpsys device_policy` lists the types, plus a UI dump. Nothing is added.
4. **Incoming call rejected.** With screening enabled, a call from an unknown
   number is rejected, and so is a call from a saved contact once the contacts
   grant is in place. Oracle: the call log or Telecom dumpsys shows the calls
   as blocked.
5. **Persistence.** After a reboot, scenarios 1–4 still hold. This includes
   before the first unlock, because components are direct-boot aware.
6. **Additive updates.** An update signed with the same key, built with an
   ordinary option turned off, does not lift what an earlier build applied.
   An empty disabled list alone never unlocks account management. Oracle:
   restriction state after the update and a reboot.
7. **Reproducibility.** `nix build .#apk --rebuild` produces identical bytes,
   and `nix flake check` passes for the default and variant policies.
8. **Explicit supervised enrollment and relock.** Prepare enrollment and
   higher-code normal-policy builds, signed with the existing key. Reenabling a
   selected account type permits management of that entire type; other existing
   account blocks and calling policy remain unchanged. After the designated account
   is enrolled, or enrollment is canceled or fails, immediately install the normal
   restrictive build. Oracle: actual device policy after each own-package update,
   account count and blocked add-account UI after relock and reboot. No account
   names or credentials belong in the acceptance record. Repository work verifies
   host transitions and compiled artifacts only; device checks run separately.

## Architecture

| Component | Role |
|---|---|
| `AdminReceiver` | Device administrator; applies the policy once ownership is recorded |
| `BootReceiver` | Re-applies policy at locked boot, after unlock and after own-package updates; non-exported |
| `PolicyApplier` | The only policy writer; idempotent, additive except for explicit account-type enrollment |
| `RejectCallScreeningService` | Optional; rejects incoming calls offered for screening |
| `PolicyConfig` | Generated from build arguments |
| `package.nix` | Gradle-free unsigned APK build and host tools |
| `tests/` | Variant builds and static manifest and bytecode checks |

The lifecycle runs: `adb install`, then `dpm set-device-owner`. The platform
enables the administrator before it records ownership, so `onEnabled` waits for
ownership for up to eight seconds and then applies the policy. Every boot applies
it again, as does `MY_PACKAGE_REPLACED` after a signed update. Ordinary options
never reverse earlier policy; only types in `reenabledAccountTypes` have management
explicitly reenabled. There is no runtime enrollment entry point.

## Data model

The only data is the compile-time policy:

- `blockOutgoingCalls` (boolean)
- `disabledAccountTypes` (list of strings)
- `reenabledAccountTypes` (default-empty list of strings, disjoint from disabled
  types, same restricted syntax; the explicit enrollment exception)
- `rejectIncomingCalls` (boolean)
- `versionCode`, `versionName`

The build also writes the policy to `policy.json` beside the APK. The app stores
nothing at runtime.

## Build, versioning and release

- **Toolchain:** pinned nixpkgs (`flake.lock`). `aapt2`, `javac`, `d8`, `zip`
  and `zipalign`; no Gradle.
- **Versions:** semantic `versionName`. `versionCode` strictly increases with
  every release, because Android refuses downgrades.
- **Releases:** a git tag `vX.Y.Z` on the Forgejo repository, mirrored to
  GitHub. A release ships source only, plus the unsigned APK's `SHA256SUMS`.
  It never ships a signed APK.
- **CI:** the maintainer's Argo Workflows CI runs
  `nix flake check` and the `--rebuild` comparison on each push. No GitHub
  Actions, ever.
- **Changing the application ID** creates a different app that cannot update an
  installed one, so the ID is frozen at `io.github.jedarden.agentphoneguard`.

## Testing

- **Static checks**, in every build (`tests/inspect-apk.sh`):
  - requested permissions match the policy exactly;
  - no activities;
  - not `testOnly`;
  - every component is direct-boot aware;
  - none of the forbidden policy-lifting references appear.
- **Variant builds** (`tests/variants.nix`): each option on and off.
- **Host behavior**: compile the real PolicyApplier, BootReceiver and generated
  PolicyConfig against a stateful fake platform in every variant. Verify prior
  account/call blocks survive ordinary options being off, only explicitly selected
  account management is reenabled, calls remain restricted, non-owners do nothing,
  and only boot or own-package-update actions apply policy.
- **Configuration validation**: reject invalid account types and intersecting
  disabled/reenabled lists. Include an explicit enrollment APK variant. Inspect
  the compiled manifest's non-exported receiver and update action.
- **Device acceptance:** scenarios 1–6 on a real reference device that is a
  dedicated test phone, never a phone anyone depends on. Record each result
  with the exact commands and outputs.
  - The checks that need a SIM wait for a SIM to be inserted.
  - Never dial an emergency number or a real third-party number.
- **Inner-loop budget:** `nix flake check` should stay under a few minutes on a
  warm store. Device acceptance after changes to `PolicyApplier`, the manifest or
  the screening service is a separate operator deployment task; no device actions
  run from this repository. Documentation-only changes don't need it.

## Security and privacy

- No network, call-log, SMS or phone-state permission. No storage or logging of
  its own.
- `READ_CONTACTS` is declared only with the screening service, and only so that
  calls from saved contacts are offered to it. No code reads contacts.
- The app never grants itself permissions. Whoever installs it grants them.
- No signing key in the repository or the Nix store. Signing happens outside
  the derivation.
- Responsible use: for devices you own or administer. The README states plainly
  that it monitors and collects nothing.
- Report security issues through the repository's issue tracker. A suspected
  bypass that lifts the outgoing-call block is the highest-severity class.

## Operations

- **Provision:** the device must have zero accounts, no extra users and no
  existing owner. Install, `set-device-owner`, optionally grant contacts and the
  screening role, reboot, verify. The full sequence is in the README.
- **Verify:** `dpm list-owners`, `dumpsys user` (`no_outgoing_calls`),
  `dumpsys device_policy`, the screening-role holders, and the contacts grant.
  Then run the behavioural scenarios.
- **Update:** build with a higher `versionCode`, sign with the same key, and
  `adb install -r`. Policy applies on `MY_PACKAGE_REPLACED`; verify actual state,
  then reboot and verify persistence.
- **Enrollment:** prepare both signed APKs before opening the window; retain
  calling restrictions and restore the higher-code restrictive build immediately
  on success, cancellation or failure. The selected account type is open to all
  accounts during the window; no address allowlist is claimed. The permissive build
  persists across reboots and never expires automatically. Existing accounts remain
  after relock. Unlisted account types and browser sessions are outside this policy.
- **Remove:** a factory reset only. It wipes the whole device.
- **Troubleshoot `set-device-owner` failures:**
  - accounts present (remove them before provisioning, or don't provision);
  - an existing owner;
  - additional users;
  - a manufacturer setup state that still counts as provisioned.

## Phases

1. **Done.** App, build arguments, reproducible unsigned build, static checks,
   README, design notes and platform research.
2. **Reference-device acceptance.** Scenarios 1–6 on a dedicated test phone,
   including the SIM-dependent call checks.
3. **Publish.** The Forgejo repository is public with a GitHub push mirror.
   Tag the current release only once its required device acceptance is recorded;
   older acceptance records do not prove later policy or manifest changes.
4. **CI.** Every push to `main` (bead-checkpoint-only pushes excepted) runs
   a pipeline on the maintainer's self-hosted Argo Workflows instance: it
   clones the pushed commit, runs `nix flake check`, builds `.#apk`, forces
   a `--rebuild` and asserts identical `SHA256SUMS`, and runs
   `scripts/check-public-hygiene.sh` with the generic rules only (the
   private denylist never leaves the maintainer's machine). Phase 4 status
   is tracked on the genesis bead and in the maintainer's private
   infrastructure repository.
5. **Compatibility notes.** Fold device findings back into the README. Keep a
   short table of tested Android versions and manufacturer builds, with what
   deviated.

## Risks

| Risk | Mitigation |
|---|---|
| A manufacturer build ignores or delays the restriction | Behavioural acceptance on real devices; compatibility table |
| The screening role is moved away by automation | Documented as reversible. The outgoing block does not depend on it |
| Signing key lost | Documented: no updates possible; a factory reset is required to replace the app |
| Signing key reachable by the automation | Documented key custody; key kept off the device and the automation host |
| Enrollment build left installed or wrong account selected | Prepare relock first; supervise the whole window and restore on every outcome; verify policy and account count |
| A future Android release changes `set-device-owner` from the shell | Pinned SDK target; open question; re-test on each major release |
| Mistaken for stalkerware | No data access; plain privacy section; permissions minimal and justified |

## Open questions

These are empirical, and answered by device runs, not by decisions:

- Which manufacturer builds deviate in role assignment, boot delivery or
  screening?
- How promptly is the policy applied when ownership is first assigned, before any
  reboot, across Android releases?
- Does a SIM-equipped device behave as the platform documentation describes in both
  call directions?
