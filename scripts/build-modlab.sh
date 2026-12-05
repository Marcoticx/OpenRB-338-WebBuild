#!/usr/bin/env bash
# Build the small wasm-bindgen bridge used to drive OpenRB's native engine from MOD LAB.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"
want=0.2.129
have="$(wasm-bindgen --version 2>/dev/null || true)"
if [[ "$have" != "wasm-bindgen $want" ]]; then
  echo "$have, expected wasm-bindgen $want (cargo install wasm-bindgen-cli --version $want --locked)" >&2
  exit 1
fi
cargo build --locked --release --target wasm32-unknown-unknown -p orb-worklet
cargo build --locked --release --target wasm32-unknown-unknown -p orb-web-demo
wasm="$root/target/wasm32-unknown-unknown/release"
out="$root/dist/modlab-engine-test"
rm -rf "$out"
mkdir -p "$out/pkg"
cp "$wasm/orb_worklet.wasm" "$out/orb_worklet.wasm"
wasm-bindgen --target web --no-typescript --out-dir "$out/pkg" "$wasm/orb_web_demo.wasm"
cp crates/orb-web-demo/modlab-engine-test.html "$out/index.html"
echo "built $out"
