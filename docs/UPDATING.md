# Updating dependencies

There is no single update recipe. Each kind of pin below has its own command, and gets its own commit, so that a red
gate points at one cause.

## The pins

| Pin                                                      | Moved by                                                                                               |
| -------------------------------------------------------- | ------------------------------------------------------------------------------------------------------ |
| Crates, `Cargo.lock`                                     | `cargo update`                                                                                         |
| Rust, Clippy and rustfmt                                 | `nix flake update fenix`. `cargo` never shows this one. `rust-version` in `Cargo.toml` is only a floor |
| Chrome, Chromium, Playwright, Node, `cargo-deny`, `just` | `nix flake update nixpkgs home-manager`                                                                |
| `crane`, `flake-parts`, `treefmt-nix`, `import-tree`     | `nix flake update <name>`                                                                              |
| CI's actions, and through one of them CI's Nix           | `.github/workflows/ci.yml`: the commit hash and the version in the comment beside it                   |

`previousVersion` and its package in `tests/vm/` belong to a release, not to an update ([setup](setup.md), section 7).

## Order

1. **CI's Nix**, by updating `cachix/install-nix-action`. `crane` drops support for older Nix versions, and its
   changelog names the minimum.
1. **`nixpkgs` and `home-manager`, together in one commit.** Home Manager warns when its release differs from the one
   `nixpkgs` is on, and CI evaluates with `abort-on-warn`, so either one alone can fail `nix flake check`.
1. **`Cargo.lock`, `flake-parts` and `treefmt-nix`**, one commit each.
1. **`crane`**, after reading its changelog: breaking changes arrive on its main branch before a release.
1. **Rust, last and alone.** A new Clippy often has new lints. Fix them in a commit before the update, and check that
   the fix still builds on the old toolchain.

## Checking

Run these for every step, and judge each by its exit status:

```bash
nix develop --command just check
NIX_CONFIG=$'abort-on-warn = true\nallow-import-from-derivation = false' nix flake check
nix develop .#e2e --command just e2e
```

The `NIX_CONFIG` line is what CI uses. A plain `nix flake check` passes with warnings that CI rejects.

After `nixpkgs` moves, and once more on the finished set:

1. Run `just vm-test`, `just vm-test-chrome` and `just vm-test-chrome-upgrade`. CI cannot run them. The upgrade test
   takes more than 10 minutes, because the extension looks for an update every 10.
1. Run `nix develop .#e2e --command just pack`, and see that `extension/tab-keeper.crx` did not change. CI makes the
   same comparison only on `main`, so a new Chromium that packs differently would show up only after the merge.
1. Say in [things to keep in mind](things-to-keep-in-mind.md) which facts the VM tests measured again on the new Chrome,
   and only those.
1. Read the `cargo-deny` changelog for changed defaults, which can weaken a check without failing it.
