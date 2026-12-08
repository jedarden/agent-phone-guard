# CI

Pushes to `main` trigger a self-hosted CI pipeline (Argo Workflows — not
GitHub Actions). A run:

1. checks out the pushed commit,
2. `nix flake check` — builds every variant in `tests/variants.nix`; each
   variant's checkPhase runs `tests/inspect-apk.sh` and stateful host policy and
   broadcast-action tests; configuration checks reject invalid/overlapping types,
3. `nix build .#apk` — pins the build-emitted `SHA256SUMS`,
4. `nix build .#apk --rebuild` — forces the same derivations to build again
   and fails unless `SHA256SUMS` is byte-identical (reproducibility),
5. `scripts/check-public-hygiene.sh` — generic rules only, exactly as a
   stranger would run it (no private denylist).

The Android SDK license is accepted inside the flake itself
(`acceptAndroidSdkLicense`), never out-of-band.
