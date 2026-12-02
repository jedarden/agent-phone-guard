# The single toolchain pin is flake.lock; this reads it for non-flake use.
args:
let
  lock = (builtins.fromJSON (builtins.readFile ../flake.lock)).nodes.nixpkgs.locked;
in
import
  (builtins.fetchTarball {
    url = "https://github.com/${lock.owner}/${lock.repo}/archive/${lock.rev}.tar.gz";
    sha256 = lock.narHash;
  })
  ({ config = { }; overlays = [ ]; } // args)
