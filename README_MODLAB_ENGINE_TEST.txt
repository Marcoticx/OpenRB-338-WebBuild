REBIRTH 338 MOD LAB - OpenRB engine adapter test

This patch adds a small wasm-bindgen bridge to the existing orb-web-demo crate and a dedicated
browser test page. It does NOT replace or alter the existing MOD LAB v1.4 interface yet.

What the test exercises:
- OpenRB's own AudioWorklet and remote Player transport
- An empty native OpenRB song with the built-in Standard kit
- Sending a complete 98-byte TB-303 pattern to the engine
- TB-303 note, accent and rest fields
- Native TB-303 tune/cutoff/resonance/env/decay controller messages
- Tempo, Play, Stop, master level and engine state polling

Files added/changed:
- crates/orb-web-demo/src/lib.rs (adds ModLabEngine and start_modlab exports)
- crates/orb-web-demo/modlab-engine-test.html (first pattern test page)
- scripts/build-modlab.sh (builds the bridge and test page)
- .github/workflows/main.yml (builds both the OpenRB web app and the test page)

Build output:
- dist/web/                  original OpenRB web application
- dist/modlab-engine-test/   isolated MOD LAB -> OpenRB engine test page

After GitHub Actions succeeds, download the OpenRB-338-WebBuild artifact, extract it, and serve
its dist/modlab-engine-test folder over HTTP (for example: python -m http.server 8000 from that
folder). Then open http://localhost:8000 in Chrome. Audio starts only after clicking PLAY.

This is the engine-connection proof step. The production MOD LAB UI is deliberately unchanged
until the first 303 pattern is confirmed audible through OpenRB.
