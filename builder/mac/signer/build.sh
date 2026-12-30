#!/bin/bash
# Builds cartouche-signer for Apple silicon, as the Mac's Cartouche carries it
# (../bundle.sh), from the crates of its Cargo.lock, and prints where it is.
# Beside it, cartouche-signer-licences.json has the licences of those crates,
# which the app's page Licences shows (app/licences/collect.py).
#
#   builder/mac/signer/build.sh
#
# Or prints the key of the one these sources build: what goes into it, this
# recipe included, as git has it.
#
#   builder/mac/signer/build.sh --key
#
# The Builder workflow keeps the one it built under that key, and a pull
# request that changes none of this takes it, instead of a second Mac to build
# it again (.github/workflows/builder.yml). builder/tests/test_signer.py checks
# that the key leaves out no file the helper is built from.

set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)

if [ "${1:-}" = --key ]; then
  cd "$here/../../.."
  git ls-files --stage --error-unmatch -- \
    builder/mac/signer \
    installer/src-tauri/src/anisette.rs \
    installer/src-tauri/src/repository.rs \
    installer/src-tauri/src/update_signature.rs \
    app/licences/collect.py \
    app/licences/texts \
    app/licences/works.json \
    app/repository.env \
    app/update-signing.env \
    | shasum -a 256 | cut -c1-64
  exit 0
fi

target=aarch64-apple-darwin
if command -v rustup >/dev/null 2>&1; then
  rustup target add "$target" >/dev/null
fi
cargo build --release --locked --manifest-path "$here/Cargo.toml" --target "$target" >&2
signer="$here/target/$target/release/cartouche-signer"

# A release build reads none of the tests' variables (src/main.rs): neither
# the fake Apple's and GitHub's addresses nor the key the tests sign
# Cartouche's releases with (docs/update-signing.md).
if grep -a -q CARTOUCHE_SIGNER_TEST_ "$signer"; then
  echo "build.sh: cartouche-signer's release build reads a variable of the tests" >&2
  exit 1
fi
python3 "$here/../../../app/licences/collect.py" --cargo "$here/Cargo.toml" --target "$target" \
  --out "$(dirname "$signer")/cartouche-signer-licences.json" >&2
echo "$signer"
