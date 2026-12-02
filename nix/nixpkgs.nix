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
  # An explicit system keeps this usable under pure evaluation.
  ({ system = "x86_64-linux"; config = { }; overlays = [ ]; } // args)
