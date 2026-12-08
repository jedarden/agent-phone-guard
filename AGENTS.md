# Agent instructions

This repository is **public**, and every push is mirrored publicly at once.
Treat each commit, bead note and file as published the moment you push.

## Public-repository rules

- **Generic content only.** Never write details of any particular deployment:
  hostnames, IP addresses, network names, device serials, account names,
  secret-store paths, private repository names, cluster names or what a
  deployment is used for. That applies to code, docs, commit messages and
  **bead notes**: `.beads/checkpoint` is tracked, so bead text is public too.
- **No keys or credentials,** not even test ones. Signing happens outside this
  repository and outside the Nix store.
- **Run `scripts/check-public-hygiene.sh` before every commit,** and fix what it
  reports. It names only the file, line and rule; it never prints the match.
  On the maintainer's machines it also reads a private denylist kept outside the
  repository. Never copy that list's contents into the repository.
- **No `.github/workflows`.** CI is the maintainer's Argo Workflows, configured
  elsewhere.
- Never force-push. Work on `main` and stage exact paths; never use `git add -A`.

## Engineering rules

- Ordinary policy options only **add** restrictions. The sole lifting exception
  is an explicit, default-empty compile-time `reenabledAccountTypes` list for an
  operator-authorized, supervised enrollment window. It must be disjoint from
  `disabledAccountTypes`; never infer an unlock from an omitted block. This is
  account-type management, not an address allowlist. Keep calls restricted and
  document immediate same-key relock on success, cancellation or failure.
- Never clear device ownership, remove the administrator, wipe the device, lift
  user restrictions or grant the app permissions. Keep `tests/inspect-apk.sh`'s
  protections and the meaningful policy-behavior tests intact.
- Keep it UI-less, network-less and data-less. Every new permission or
  component must be justified in the README's Privacy section.
- Keep the build Gradle-free and reproducible. `nix build .#apk --rebuild` must
  still reproduce the same bytes.
- Never change the application ID. Raise `versionCode` for every release.
- **No device actions from this repository.** Installing, provisioning and
  testing on a phone are done by the maintainer's own tasks, never by a bead
  here. Do not run `adb` against any device.

## Before closing a bead

1. `nix flake check` passes.
2. `scripts/check-public-hygiene.sh` passes.
3. The README, the design notes and `docs/plan/plan.md` still match the code.
4. The bead's notes record the commands you ran and their results, with no
   deployment details.

Read [`docs/plan/plan.md`](docs/plan/plan.md) before starting work.
