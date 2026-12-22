# Recipes assume the dev shell is active: nix develop --command just <recipe>

# ==============================================================================
# Formatting
# ==============================================================================

fmt:
    nix fmt

fmt-check:
    nix fmt -- --ci

# ==============================================================================
# Lint
# ==============================================================================

clippy:
    cargo clippy --all-targets -- --deny warnings

audit:
    cargo audit

deny:
    cargo deny check

markdownlint:
    markdownlint-cli2 "**/*.md" "#.beads" "#.agents" "#target" "#.direnv" "#mutants.out*" "#AGENTS.md" "#CLAUDE.md"

# The signing key is encrypted to exactly the recipients .sops.yaml names, all post-quantum: a
# classic X25519 copy in this public repository could be recorded now and opened later.
recipient-lint:
    #!/usr/bin/env bash
    set -euo pipefail
    rule=$(grep -oE 'age1[0-9a-z]+' .sops.yaml | sort -u)
    file=$(grep -oE '"recipient": "[^"]+"' extension/signing-key.sops.json | cut -d'"' -f4 | sort -u)
    if classic=$(grep -v '^age1pq1' <<<"$rule"$'\n'"$file"); then
      echo "not a post-quantum recipient: $classic" >&2
      exit 1
    fi
    [[ "$rule" == "$file" ]] || {
      echo "extension/signing-key.sops.json is not encrypted to the recipients in .sops.yaml: run sops updatekeys" >&2
      exit 1
    }
    echo "recipient-lint: $(wc -l <<<"$file") post-quantum recipients, file and rule agree"

lint: fmt-check clippy audit deny markdownlint recipient-lint

# ==============================================================================
# Test
# ==============================================================================

test: test-rust test-extension

test-rust:
    cargo test

test-extension:
    node --test extension/tests/*.test.mjs

# Signs extension/tab-keeper.crx. Needs the e2e shell and an age identity for the key.
pack:
    extension/pack.sh

# The whole install on a fresh NixOS VM, from the flake's own modules. Needs KVM.
vm-test:
    nix build .#vm-test --print-build-logs

# The same on branded Google Chrome, including the memory discard frees. Needs KVM.
vm-test-chrome:
    nix build .#vm-test-chrome --print-build-logs

# Upgrading from the previous release on branded Chrome: Chrome must load the new code. Needs KVM.
vm-test-chrome-upgrade:
    nix build .#vm-test-chrome-upgrade --print-build-logs

# Against real Chromium. Needs its own shell: nix develop .#e2e --command just e2e
e2e *args:
    cargo build
    node --test --test-concurrency=1 --test-timeout=120000 {{args}} tests/e2e/*.test.mjs

mutants *args:
    cargo mutants --jobs 8 --timeout 60 {{args}}

# A release tag has to name the version the binary reports.
check-tag tag:
    #!/usr/bin/env bash
    set -euo pipefail
    tag={{quote(tag)}}
    reported=$(cargo run --quiet -- --version)
    [[ "$tag" == "v${reported#tab-keeper }" ]] || {
      echo "tag $tag does not match the binary, which reports: $reported" >&2
      exit 1
    }
    # Chrome installs a new package only for a higher version, so the extension's must move too.
    extension=$(sed -n 's/^ *"version": "\([^"]*\)",$/\1/p' extension/manifest.json)
    [[ "$tag" == "v$extension" ]] || {
      echo "tag $tag does not match the extension, whose manifest says: ${extension:-no version}" >&2
      exit 1
    }

check: lint test
