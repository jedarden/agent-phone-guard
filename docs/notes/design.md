# Design notes

## Constraints

- No activities, no user interface, no network access, no stored data, no logging.
- Policy is compiled in. There is no runtime configuration channel to tamper with.
- Restrictions are only added. The code deliberately contains no call that lifts a
  restriction, clears ownership, removes the administrator, wipes the device or
  changes its own permissions. `tests/inspect-apk.sh` fails the build if such a
  reference appears.
- Not `testOnly`, so the shell cannot casually remove the administrator.

## Decisions

- **Waiting in `onEnabled`.** When ownership is assigned from the shell, the
  platform enables the administrator first and records ownership second. The
  enable broadcast can therefore arrive early, so the receiver polls for ownership
  for up to eight seconds. A reboot applies the policy in any case.
- **Direct boot.** All components are direct-boot aware, so the policy is re-applied
  and calls can be screened before the first unlock.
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
