# Agent Phone Guard plan

## Goal

A small, auditable, reproducibly built device-owner app that keeps a dedicated,
automation-driven phone from making or taking ordinary calls and from managing
accounts of chosen types.

## Non-goals

- A general device-management or kiosk product.
- Monitoring, logging, reporting or remote control.
- Tamper-proofing against holders of the signing key, root or physical control.
- Restricting SMS, debugging or factory reset.
- Distributing signed binaries or managing anyone's keys.

## Architecture

| Component | Role |
|---|---|
| `AdminReceiver` | Device administrator; applies policy once ownership is recorded |
| `BootReceiver` | Re-applies policy at locked boot and after unlock |
| `PolicyApplier` | The only code that changes device policy; additive and idempotent |
| `RejectCallScreeningService` | Optional; rejects incoming calls offered for screening |
| `PolicyConfig` | Generated from build arguments |
| `package.nix` | Gradle-free unsigned APK build and host tools |
| `tests/` | Variant builds and static manifest and bytecode checks |

## Data model

The only data is the compile-time policy: `blockOutgoingCalls` (boolean),
`disabledAccountTypes` (list of strings) and `rejectIncomingCalls` (boolean). It is
also written to `policy.json` beside the APK.

## Phases

1. App, build arguments, reproducible unsigned build, static checks, documentation. Done.
2. Device acceptance by each consumer: ownership, restriction state, account types,
   screening role and contacts grant, persistence across reboot, behaviour of real
   non-emergency calls including from a saved contact.
3. Fold findings from device runs back into the documentation and defaults.

## Acceptance

- `nix build .#apk --rebuild` reproduces the same bytes.
- `nix flake check` passes for default and variant policies.
- Requested permissions match the policy exactly; no activity; not `testOnly`.

## Open questions

- Which manufacturer builds deviate in role assignment, boot delivery or screening?
- How promptly is the policy applied when ownership is first assigned, before any
  reboot, across Android releases?
- Does a SIM-equipped device behave as the platform documentation describes in both
  call directions?
