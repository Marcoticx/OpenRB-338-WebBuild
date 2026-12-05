---
id: TASK-336
title: >-
  UI: Open Random from Collection, Cmd+Shift+I for Mods > Info, the app icon on
  the site's Open button
status: Done
assignee:
  - '@agent-worker'
created_date: '2026-11-30T11:53:00Z'
updated_date: '2026-11-30T13:43:00Z'
labels:
  - ui
  - docs
  - tools
milestone: m-5
dependencies: []
references:
  - crates/orb-ui/src/shortcuts.rs
  - crates/orb-ui/src/menu.rs
  - crates/orb-ui/src/key_help.rs
  - docs/ui_spec.md
  - docs/web.md
priority: medium
type: enhancement
ordinal: 307700
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Why: the user asked for two small menu changes on 2026-11-30.
1. Rename the web page's File menu item "Open from Collection (Random)" to "Open Random from Collection". Its shortcut stays Cmd/Ctrl+Shift+Y (shortcuts.rs OPEN_RANDOM).
2. Give Mods > Info the shortcut Cmd+Shift+I (Ctrl+Shift+I off macOS), defined in crates/orb-ui/src/shortcuts.rs like the others, so the menu shows it and key_help lists it.

3. Site (the user's addition, 2026-11-30): the landing page's web app "Open" button (site/index.html, section id="web", the <a class="button" id="web-link">) shows the app's icon next to its text. Use the icon the web app itself uses: site/img/icon.svg or favicon.svg, whichever is the app's icon (crates/orb-web/index.html takes favicon.svg). Size it to the button's text height and keep it legible on the button's background. The download buttons are a style reference if they carry icons. Check light and dark if the site has both, and phone width. The user reviews the site before merge (tools/build_site.py builds it locally; serve the built folder).

Context and pitfalls:
- The label appears in crates/orb-ui/src/menu.rs, web.rs, key_help.rs (the Keys help), shortcuts.rs comments, the tests (crates/orb-ui/tests/menu.rs), docs/ui_spec.md, docs/web.md, and possibly site/ or README.md. Change every user-visible mention; comments may keep task references.
- File > Info is Cmd+I (shortcuts::INFO). egui's shortcut matching may let Cmd+Shift+I also match Cmd+I, depending on how `consume_shortcut` treats an extra Shift. Make sure Cmd+Shift+I opens only Mods > Info and Cmd+I only File > Info (consume the Shift one first, or match exactly), and test both.
- The plugin's editor shares the menu: check that the shortcut works there or is consistently absent, as the other shortcuts are.
- Web: on Windows and Linux, Ctrl+Shift+I opens the browser's developer tools, and a page cannot stop it. Note this in docs/web.md's shortcut section and the Keys help, as was done for the other browser-reserved keys (docs/web.md 9.4). Don't pick another key unless the user asks.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 The web File menu, the Keys help and the docs say "Open Random from Collection"; no user-visible "Open from Collection (Random)" remains
- [x] #2 Cmd+Shift+I (Ctrl+Shift+I) opens Mods > Info and the menu shows it; Cmd+I still opens File > Info only; tests cover both
- [x] #3 docs/ui_spec.md and docs/web.md list the shortcut (with the browser's developer-tools note); cargo test --workspace, clippy (native and wasm32 orb-web) and nightly fmt pass
- [x] #4 On the landing page the web app's Open button shows the app's icon beside its text (desktop and phone width), and tools/build_site_test.py passes; the user reviewed the site
<!-- AC:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
1. Rename the label everywhere user-visible. 2. Add shortcuts::MODS_INFO (Cmd/Ctrl+Shift+I), consumed before INFO in app.rs, shown in the Mods menu and the Keys help; tests for both keys. 3. Put the Open button's icon (img/favicon.svg) in site/index.html with a .bi rule. 4. Docs (web.md 9.3.1, ui_spec.md). 5. Build web and site, check in Brave, user review, then checks.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Branch: worktree-agent-a7defe4161b471460 (rebased on main 5370b8a).
Evidence: egui consume already refuses an unshifted shortcut while Shift is held (task-324), so only MODS_INFO had to be added and checked first. New tests: tests/menu.rs cmd_shift_i_is_mods_info_and_cmd_i_is_file_info, shortcuts.rs mods_info_is_shift_i; key_help menu_rows test now expects the shifted row; the Cmd+Shift+I entry left the "no shifted twin" loop.
Brave (via the extension), macOS, site built with scripts/build-web.sh + tools/build_site.py --web dist/web: Open button shows the app icon (favicon.svg, 1.6em) at desktop width and in a 390px iframe (the extension cannot resize the viewport); File menu says "Open Random from Collection" (Shift+Cmd+Y); Cmd+Shift+I opens Mod Information only, Cmd+I Song Information only; Mods menu shows Shift+Cmd+I.
User review (2026-11-30, over the LAN): "looks good". Correction from it: Chrome on Windows does not intercept Ctrl+Shift+I, Mods > Info opens. So the planned developer-tools warning in the Keys help was dropped; docs/web.md 9.3.1 and ui_spec.md state the fact; other browsers are not checked.
Checks: cargo test --workspace (no failures), clippy native and wasm32 orb-web, nightly fmt --check, tools/build_site_test.py OK.

Review round 1 (send back, doc fixes): docs/web.md 9.3.1 now says only that Ctrl+Shift+I reaches the page in Chrome on Windows (user's check), other browsers unchecked and may bind it to developer tools (Safari: Cmd+Option+I), the Brave line labeled 'via the extension'; docs/ui_spec.md Mods > Info row carries the same caveat; menu.rs:115 doc comment uses the new label. Reran cargo test -p orb-ui, clippy, nightly fmt: pass. Amended the one commit.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Open Random from Collection label, Cmd/Ctrl+Shift+I for Mods > Info (Cmd+I still File > Info only, tested), and the app icon on the site's Open button, shown at desktop and phone width. The user reviewed the site and web app and approved; Chrome on Windows passes Ctrl+Shift+I to the page, so no warning was added (documented in docs/web.md 9.3.1, other browsers unchecked). Tests: cargo test --workspace, clippy native and wasm32, nightly fmt, build_site_test.py all pass. Branch worktree-agent-a7defe4161b471460, one commit.
<!-- SECTION:FINAL_SUMMARY:END -->
