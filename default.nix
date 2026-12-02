# Non-flake entry point, usable from builtins.fetchGit. Accepts the same arguments
# as package.nix; without `pkgs` it uses the nixpkgs revision in flake.lock.
args@{ pkgs ? import ./nix/nixpkgs.nix { }, ... }:
import ./package.nix (args // { inherit pkgs; })
