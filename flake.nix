{
  description = "Agent Phone Guard: a minimal Android device-owner app, built unsigned";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/597283ad8aa0b331c788e97c4c262d58877074ef";

  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      # Building through this flake accepts the Android SDK license (see README.md).
      build = args: import ./package.nix ({ inherit pkgs; acceptAndroidSdkLicense = true; } // args);
      apk = build { };
    in
    {
      packages.${system} = {
        default = apk;
        inherit apk;
        tools = apk.tools;
      };
      devShells.${system}.default = pkgs.mkShellNoCC { packages = [ apk.tools ]; };
      checks.${system} = import ./tests/variants.nix { inherit build pkgs; };
    };
}
