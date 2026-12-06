# Brawlback

Nix package for the x86_64 Linux portable release, including both AppImages,
game configs, the upstream icon, and a Brawlback desktop entry. The AppImages
are extracted during the build, so FUSE is not needed.

Build from the parent directory:

```sh
nix-build -E 'with import <nixpkgs> { config.allowUnfree = true; }; callPackage ./brawlback {}'
./result/bin/brawlback
```

For Home Manager, add this to `home.packages` (adjust the path):

```nix
(pkgs.callPackage /home/afung/Games/brawlback {})
```

For NixOS, use the same expression in `environment.systemPackages`.
Enable `nixpkgs.config.allowUnfree = true` in your configuration if needed.
Installing the package adds Brawlback to the desktop application menu.

The launcher maintains a writable installation in
`${XDG_DATA_HOME:-~/.local/share}/brawlback`. Dolphin settings and saves live
in its `Dolphin/User` folder. Nix package updates refresh bundled files while
preserving that user data and updating the shipped `Launcher` files.
Prefer Nix package updates over the client's built-in updater, which can
replace the Nix-compatible launch scripts. Supply your own game disc images.
