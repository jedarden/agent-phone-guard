# Design notes

## Constraints

- No activities, no user interface, no network access, no stored data, no logging.
- Policy is compiled in. There is no runtime configuration channel to tamper with.
- Ordinary policy options only add restrictions. The default-empty
  `reenabledAccountTypes` list is the sole exception: an explicit account-type
  enrollment migration. It is disjoint from `disabledAccountTypes`; simply omitting
  a block never lifts it. No user restriction is lifted. The code cannot clear
  ownership, remove the administrator, wipe the device or change its own permissions.
  APK inspection and stateful host behavior tests protect these boundaries.
- Not `testOnly`, so the shell cannot casually remove the administrator.

## Decisions

- **Waiting in `onEnabled`.** When ownership is assigned from the shell, the
  platform enables the administrator first and records ownership second. The
  enable broadcast can therefore arrive early, so the receiver polls for ownership
  for up to eight seconds. A reboot applies the policy in any case.
- **Direct boot.** Each receiver and service explicitly sets `directBootAware`;
  the application-level flag alone did not make components aware on a tested
  device. The policy is re-applied and calls can be screened before the first
  unlock. APK checks require the flags on every component.
- **Apply updates promptly.** The non-exported boot receiver also handles the
  protected `MY_PACKAGE_REPLACED` system action. Only boot and own-package updates
  apply policy; arbitrary actions do not. This makes a signed relock update effective
  without waiting for reboot, though the operator must still verify actual policy.
- **Enrollment is supervised and temporary by procedure.** No new UI, exported
  entry point, runtime configuration, storage or permission is introduced. An
  enrollment build reenables management for every account of the selected type,
  not one address, and does not expire. Prepare the higher-code restrictive build
  first, then restore it immediately on success, cancellation or failure. Calling
  restrictions remain enabled in both. Owner-initiated AccountManager enrollment
  could keep the type blocked, but would need a new trusted launch mechanism and
  still would not enforce an exact address before the authenticator adds it.
- **Unknown call direction is rejected.** Only calls positively identified as
  outgoing are left alone.
- **`READ_CONTACTS` is conditional.** It is declared only with the screening
  service, because without it saved contacts bypass screening. It is granted by the
  person installing the app; the app never grants itself permissions.
- **Disabled screening removes the component,** and with it the contacts
  permission.
- **No Gradle.** `aapt2`, `javac`, `d8`, `zip` and `zipalign` from a pinned nixpkgs
  keep the build small and bit-for-bit repeatable.
- **Signing stays outside the derivation,** so no private key can enter the Nix
  store or this repository.

## Name

The application ID is `io.github.jedarden.agentphoneguard`. Changing it creates a
different app that cannot update an installed one.
