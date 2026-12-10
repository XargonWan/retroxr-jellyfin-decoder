# CLAUDE.md -- Jellyfin Decoder (RetroXR mod, id `xargon.jellyfin`)

A VCR-like decoder that signs in to a Jellyfin server (Quick Connect or user + password) and
shows its libraries on the TV as a Teletext / Televideo service, then plays the pick.

**Not a Godot project on its own.** It is authored inside a RetroXR checkout, through a symlink:
`RetroXR/mods/xargon.jellyfin -> /home/xargon/gits/retroxr-jellyfin-decoder` (`RetroXR/mods/` is
gitignored there). Scenes only resolve with the game's real classes and autoloads.

## Renamed from `xenu.jellyfin` (2026-12-08)

The id is `xargon.jellyfin` now, and it is written into the player's things: object types in saved rooms, the data folder, the room folders. `scripts/legacy_ids.gd` (called first in `register`, once, marked by `.legacy_ids_done`) moves them: the data folder is renamed whole, the `"xenu.jellyfin:"` and `res://mods/xenu.jellyfin/` strings in `user://scenes/**.json` are rewritten, room folders named by id are renamed. `user://mods.json` is the game's and is left alone: the renamed mod arrives switched off. The old pack, if still installed, is a SECOND mod: it must be removed. `tests/legacy_ids_tests.gd` (pure, a scratch folder). Do not write the old id anywhere else; the `XENU_*` environment variables of the probes are not ids and kept their names.

## Plan

`~/.claude/plans/pasted-content-id-74c9-fammi-un-tingly-dragon.md` (Italian). Phase 1 is this
mod; phase 2 (only if the RetroXR developer approves) moves it into the base game on branch
`feat/jellyfin-decoder`.

## Layout

- `scripts/jf_api.gd` -- pure: URLs, auth header, parsing of Jellyfin JSON into rows, tracks (incl. SDH),
  `latest_rows` (a season that gained episodes is ONE row, "+N EP"), `now_playing_of`.
- `scripts/jf_pages.gd` -- pure: teletext pages, cursor, Fastext colours, 3-digit page entry, track overlay
  (pages 777 subtitles / 778 audio), renders 24 lines of 40 columns.
- `scripts/jf_subtitles.gd` -- pure: WebVTT/SRT cues, `line_at(t)` / `recent(t)`.
- `scripts/jf_config.gd` (settings file, never the password), `jf_client.gd` (REST + Quick Connect).
- `scripts/jf_central.gd` -- **the game's own connection** (2026-12-09): a RetroXR whose ModApi has `media_servers()` signs in to Jellyfin
  once, in OPTIONS > Connectors, and answers for every object (`account/request/download/open_url`; the token never leaves it).
  `mod_main.gd` hands it to `Central.adopt(api)`; with it, `JfClient.configure_central` routes every call through the game, the
  decoder connects by itself (`need_connector` while Jellyfin is not set up there; it looks again every 3 s), opens streams with
  `ms.open_url(path)` (`Api.stream_path` / `hls_path`, no key in them) and its menu has NO server, Quick Connect or password
  (`decoder_options_2d.gd` shows a note). A RetroXR without `media_servers()` keeps all of that exactly as before: the own
  sign-in is the old-build fallback, do not remove it. `tests/central_tests.tscn`, `client_tests` `central:` cases, `pure_tests`.
  `decoder_tests` sets `Central.ms = null` first (the mounted mod has adopted the player's REAL connection otherwise).
- `scripts/jf_player.gd` (the engine seam) + `jf_vlc_player.gd` (libVLC). ExoPlayer comes behind the same seam.
- `scripts/teletext_canvas.gd` + `teletext_view.gd` -- the page as a 512x384 SubViewport texture (UPDATE_ONCE).
- `scripts/jellyfin_decoder.gd` -- the object: a `MediaTransport` on the VCR's own scene (`scenes/jellyfin_decoder.tscn`
  inherits `vcr_player.tscn`, swaps the script, frees the tape slot). `now_playing()` is what other mods ask.
- `scripts/decoder_remote.gd` -- what the decoder tells the game's TV remote through `RemoteTarget` (layout, enabled cells,
  state faces, activation; the set's keys forwarded to `connected_tv`). `scenes/jellyfin_remote.tscn` is the game's own
  `tv_remote.tscn` plus a child running `remote_livery.gd` (the logo); no clone, no script override. Needs a game build with
  `RemoteTarget` (RetroXR commit 86a794ab or later).
- `scripts/decoder_livery.gd` + `logo_mesh.gd` + `assets/jellyfin_logo.json` -- what makes it not a VCR: parts hidden
  (Door, CassetteHolder, TapeCarrier), the print atlas wiped where RETRO XR / VIDEO CASSETTE RECORDER were (in a COPY, as
  a material override: never the GLB), a faceplate over the bay AND the old display, the logo (a quarter of the strip)
  and the LED display (three quarters). Only the close model level is drawn (LOD1/2 have the door baked in).
  `tools/make_logo_mesh.py logo.svg` rebuilds the mesh (flatten, nest, triangulate with holes, extrude; checks areas).
  The logo is the official Jellyfin one (supplied by the user): check its licence/trademark terms before publishing.
- `scripts/decoder_keys.gd` -- the five navigation keys (cross + OK, at the faceplate's RIGHT end, on the strip, as big as the model's own
  16 x 8.6 mm keys; the display ends before them): copies of the adopted PLAY VRButton with a box cap and a glyph; the transport row is the model's REW (skip back) / PLAY / FF (skip forward) / STOP caps. EJECT, PAUSE and
  REC are removed (their slots closed by `BlankPlate`). A cap's origin is its FACE: the box is moved back half its depth.
- `mod_main.gd` -- registers both objects on the SPAWN menu's **Electronics** tab when the game has it (`game_has_tab`, read through the
  `SpawnCatalog` script: naming a missing constant would not parse); an older game has one list, so the `tab` key is left out and they land on Objects.
- `scripts/decoder_options_panel.gd` / `decoder_options_2d.gd` -- the TAB menu.

## Tests (run_all.py = everything, 260 cases)

Godot does not run in the Claude sandbox; go through the host (the user allows `flatpak-spawn --host`).
**The host's `/tmp` is not the sandbox's**: anything the host must write for you to read (screenshots) goes in the home
dir (`~/.cache/jf-shots`). Redirect to a file, do not pipe into grep.

```
python3 tests/run_all.py                                  # pure, client, register, decoder, remote
python3 tests/run_net_tests.py --scene tests/decoder_tests.tscn   # one of them (a .gd runs as --script)
```

`run_net_tests.py` starts `tests/fake_jellyfin.py` (sign-in both ways, views, latest, next up, seasons, episodes, an
item with 2 audio + 3 subtitle streams, the WebVTT, the video from a 12 s file ffmpeg makes), points the mod's settings
at a scratch file (`XENU_JF_SETTINGS`) and runs Godot. **Always run a decoder scene through it**: a decoder that finds
the player's real settings goes looking for their real server.

Visual probes are windowed (never `--headless`; a dummy renderer returns blank images) and draw into their own
SubViewport (the game's loading overlay sits over the main window): `teletext_render_probe`, `options_render_probe`,
`decoder_render_probe` (`OUT=dir`, `--resolution 320x240 --position 20,20`).

`SCRIPT ERROR` lines about `PokeWake` / `VRSlider` / `AsyncTextureRead` come from a stale class cache in the checkout:
`flatpak-spawn --host godot --headless --path RetroXR --editor --quit` regenerates it, and **dirties some `.import`
files** (the TV, AV switch and cassette GLBs are Git LFS pointers in this checkout): `git checkout` those afterwards.

## Git, packing and releases (rules for every RetroXR mod repo)

- `build/` and `dist/` exist locally and are **gitignored**; pack into them freely, never commit them.
- Commits are **semantic and in English** (`feat(scope): ...`, `fix: ...`, `chore:`, `docs:`, `test:`, `res:`) and carry
  **no `Co-Authored-By`** trailer and no session link.
- Rules of the whole RetroXR mod family live in `/home/xargon/gits/RetroXR-xargon/TODO-mods-prompt.md` (Italian): read it and
  reference it whenever a mod is created on mod.io. A mod never alters RetroXR's code: if it needs an API and would have to
  work around it, write a technical request in English for the developer, and explain it to the user in simple Italian.
- Develop on `main`. **Never push unless the user says so directly** (the VS Code flatpak prints credential-helper errors on
  push but it works: check with `git fetch` and `git status -sb`). `[skip ci]` at the end of a message keeps a push from
  releasing; the commit still counts for the computed version.
- A push to main runs `.github/workflows/release.yml` (copied from `retroxr-mod-synth`; keep it in step with it):
  1. the version is COMPUTED from the commits since the last release (`tools/release_notes.py --next-version`): `feat` = minor,
     `fix`/`perf` = patch, `!` or `BREAKING CHANGE:` = major (minor while 0); `chore`/`docs`/`ci`/`test`/`res` release nothing.
     **Do not bump `mod.json` by hand** (it counts only for a first release);
  2. it tests the publisher (`tests/publish_modio_test.py`, `tests/release_version_test.py`), packs `dist/xargon.jellyfin-<v>.zip`,
     writes the changelog, creates the GitHub release `v<v>`, then publishes the same zip + changelog on mod.io
     (`tools/publish_modio.py`, secret `MODIO_PAT`; never changes visibility; a mod that does not exist there is created
     PRIVATE with the README as description and `res/thumbnail.png` as logo; game id fixed, https://mod.io/g/retroxr/;
     slug override: repository variable `MODIO_MOD_SLUG`). A mod.io failure is only a warning in the run summary.
  **Secrets are per repository**: `MODIO_PAT` (and `MODIO_MOD_SLUG` if the slug differs) must be set with `gh secret set` /
  `gh variable set`; without it the run is GREEN and only warns "MODIO_PAT is not set". Retry mod.io alone, once the secret
  is set, with `gh workflow run release.yml` (manual start: zip and notes are taken from the existing release; a version
  mod.io already has is not added twice).
  Watch the first release in the log: `flatpak-spawn --host /home/linuxbrew/.linuxbrew/bin/gh run list --repo XargonWan/retroxr-jellyfin-decoder`, `gh run view <id> --log`.
- `res/` holds `thumbnail.png` (16:9, >= 512x288; `pack_mod.py` puts it at the zip's root and leaves the rest of `res/` out) and
  `screenshotN.png`. The README.md starts with the thumbnail (before the title) and has a Screenshots section.
  Make a screenshot during tests (windowed probe, see above) whenever the look changes.
- Pack locally: `python3 tools/pack_mod.py --version <v> --out build/xargon.jellyfin-<v>.zip` (reads it back the way the loader
  does). **After every implementation cycle deploy the zip to `~/retroxr/mods/xargon.jellyfin.zip`** so the user can test.
  Never publish to mod.io from here (the CI does).

## Rules that bit before

- `const VlcPlayer = preload(...)` shadows the native class: it is `VlcEngine`. A script that calls through an
  untyped `RefCounted` cannot use `:=` on the result: type the member (`var _player: PlayerBase`).
- A remote that is not held drops its target every frame (`_process`): a test re-assigns `_target` after each `await`.
- A node that carries its size as a SCALE (the logo) loses it if you assign `transform`: build the basis as `turn * Basis.from_scale(node.scale)`.
- Positions on the VCR model (front z = 0.135, bay y -0.0014..0.0299, big RETRO XR quad 66 x 8 mm) come from
  `tests/print_locate_probe.gd` (BodyPrint UVs), not from guessing.
- What is on is ASKED (`now_playing()`), never announced into the world as text; the TAB menu shows it.

- Who owns which effect: the TV owns the CRT tube (scanlines, mask, curvature: every source gets it); a DECK owns the VHS
  look and hands it over with `get_video_stage()` ({shader, params}; the VCR's `vcr_effect.gdshader`). The decoder gives it
  for the film only (not the pages, not the film under a chooser), switch `vhs_effect` in its menu.
- Playback reports (`/Sessions/Playing`, `/Progress`, `/Stopped`) are what make Continue watching and the watched mark work:
  `_report()` / `_report_stopped()` in the decoder, one PlaySessionId per item, a transcoded stream has its own clock
  (`_pos_offset`) so ALWAYS use `_position_s()` / `_length_s()`, never the player's. The fake server records them
  (`/_test/reports`). Not reported: a box taken out of the room mid-film (the node dies with its requests).
- A mesh built outside Godot must be wound CLOCKWISE from the front (right-hand normal AGAINST the stored one): the first logo
  had it the other way, its front faces were culled, and the letters showed as thin outlines (the walls' insides) -- misread as
  "too thin / too dim" for a while and "fixed" with brightness. `_logo()` in pure_tests checks it. Rasterise the mesh against
  `rsvg-convert` of the SVG when a shape looks wrong, before touching materials.
- The game tone-maps with Filmic (`tonemap_mode = 2`): a plain white comes out ~0.8 grey even unshaded; the logo's lettering
  is driven to 1.15, the icon left at 1.0 (two surfaces; `word_from` in the JSON; 1.8 bloomed into a halo). The probe uses the same tone mapper.
- A film that "keeps stopping" is read from the log (`~/.local/share/godot/app_userdata/RetroXR/logs/`, 5 files kept: do not
  run tests in between): `stream check` (Range honoured? speed), `no new picture for N s at T`, `the player is buffering`,
  `the player reports STOPPED`, `switching to a transcoded stream`. A seek on a direct HTTP stream needs the server to honour
  Range; behind some proxies it does not (`tests/resume_tests.tscn --no-range` is that case; the test video needs
  `+faststart` or VLC cannot even open it without Range).
- A teletext SubViewport is `UPDATE_ONCE`, never `UPDATE_ALWAYS` (hangs headless runs).
- The password is never written to disk; only the access token (`api.store()`), never in the room
  save (slots get shared).
- Log a stream URL only through `JfApi.redact()`; the token rides in `api_key=` because libVLC
  cannot send a header.
- Mutation-test new cases: break the code, watch the case go red.

## Debt on purpose

The video player: libVLC here, ExoPlayer (Media3) as a phase-2 Android backend behind the same `jf_player` interface
(a mod cannot ship an Android plugin). The remote is no longer a debt: it was a 1,747-line clone of `tv_remote.gd` until the
game gained `RemoteTarget`, and the decoder now just answers it.
