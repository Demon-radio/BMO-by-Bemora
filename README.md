# BMO by Bemora — Desktop Pet (Godot 4.3)

> **Just want to run it?** Download the ready-to-play zip from
> [Releases](https://github.com/Demon-radio/BMO-by-Bemora/releases/latest) →
> unzip → double-click `BMO-by-Bemora.exe`. No Godot needed.

Licensed BMO desktop pet, presented and packaged by **Bemora**.

- Transparent always-on-top buddy that walks, sleeps, laughs, follows your mouse.
- Right-click = menu (`Follow mouse`, `Sing a Song`).
- **Sing a Song = non-repeating jukebox**: shuffles all available songs, never repeats until every song has played once (shuffle-bag in `main.gd`: `song_queue` + `get_next_song()`).
- Songs use a conservative default level (80%, with no gain boost); the live level is shown in the menu and can be adjusted or muted.
- Multi-monitor-aware positioning, screen-edge snapping, safe position restoration, and saved behavior/audio preferences.
- One borderless pet window; the context menu starts hidden, and closing the window exits cleanly.

## Songs (9 playlist entries, no repeats until the queue cycles)

Kept / restored:
- `assets/Audio/song_egg.mp3` — "BMO why so pregnant"
- `assets/Audio/song_horse.mp3` — cowboy/horse
- `assets/Audio/song_comealong.mp3` — "Come Along With Me" (~1.25 MB)

Popular (placeholders — replace with your licensed copies, see `assets/Audio/README_SONGS.md`):
- `assets/Audio/song_pop_bacon_pancakes.wav` — stands in for "Bacon Pancakes"
- `assets/Audio/song_pop_oh_bmo.wav` — stands in for "Oh BMO"

4 long-form mock tracks (~1.3 MB WAV placeholders):
- `assets/Audio/song_big_01_fresh_potatoes.wav`
- `assets/Audio/song_big_02_island_anthem.wav`
- `assets/Audio/song_big_03_adventure_theme.wav`
- `assets/Audio/song_big_04_bmo_party.wav`

Old/unused songs were removed (backup on the author's Desktop in `BMO-OLD-BACKUP/`).

## Controls

- Left-click BMO to pick up; click again to put down (the pet tracks the cursor while picked up)
- Shift+Left-click: pet (hearts)
- Right-click: menu
- Right-click → Help & About: controls and local settings information
- `Sing a Song` toggles singing; song auto-advances to the next unplayed song when one finishes.

## Run from source

1. Install Godot 4.3 (GL Compatibility).
2. Open this folder in Godot, open `node_2d.tscn` (main scene), press F5.

## Run the automated tests
With Godot 4.3 available on `PATH`, run these from the project folder:
```sh
godot --headless --path . --script res://tests/test_song_queue.gd
godot --headless --path . --script res://tests/test_window_behaviors.gd
```
The tests cover the non-repeating song queue, movement timing after a delayed
frame, startup menu state, removal of the redundant child window, multi-monitor
coordinate clamping (including negative coordinates), settings restoration, and
window-close wiring. A Windows GitHub
Actions smoke test runs both scripts on `windows-latest` with Godot 4.3.

## Build the EXE (easy for users)

PowerShell (from this folder):

```powershell
.\tools\export_windows.ps1
```

The script requires Godot 4.3 and matching Windows export templates. It checks the engine version and export result, verifies the EXE and PCK, then builds `../BMO-by-Bemora-Windows-x64.zip` (outside the repo) with a quick-start guide and SHA-256 manifest. It also writes the verified EXE/PCK pair to `../BMO-by-Bemora-Release/`. Existing product artifacts are backed up during replacement so a failed copy can be rolled back; unrelated files in that output folder are left untouched.

Install export templates first: Godot Editor → Manage Export Templates → Download. See `tools/export_windows.ps1` for the checks performed before the files are copied. When an Authenticode certificate is installed in the current Windows user's certificate store, pass `-CodeSigningThumbprint "CERTIFICATE_THUMBPRINT"` to sign and verify the EXE before packaging.

The Windows CI run publishes the verified ZIP and its SHA-256 file as a downloadable 14-day workflow artifact. Before selling a release, follow the [commercial release checklist](docs/COMMERCIAL_RELEASE.md), especially the rights check for each audio recording and a clean Windows acceptance test.

## Publish a release

This project already has a GitHub repository. For a new release, test the exported
Windows build, zip the folder containing the `.exe` and its `.pck`, then attach that
archive to a GitHub Release. Do not include copyrighted audio in a public release
unless you have permission; use the placeholders or audio you have rights to distribute.

## Credits / legal

- BMO / Adventure Time rights belong to their respective owners; Bemora holds a commercial-use license for the BMO character assets used by this product.
- Presentation/packaging: Bemora.
- Include audio recordings in a public release only when their specific rights are covered by the applicable license. The WAV tracks marked as placeholders are mock audio, not official recordings.
