# Galliard Bullet Storm Game

Galliard is a planned open-source, vampire- and werewolf-inspired survival
action game for Windows and macOS. The project is in early development.

## Current state

This repository contains an initial Godot 4 project and a playable combat
prototype with AI-generated arena, werewolf, enemy, and boss artwork. Choose
one of four werewolves, then move with WASD or the numeric keypad,
hold Shift to run, aim with the mouse, shoot with the left mouse button, and
use a character-specific power with the right mouse button: Kyle fires a flame
burst, Johnny emits a sonic shockwave, Shanny fires a powerful sniper shot, and
Santiago summons seeking wraiths. Survive each stage and defeat its boss;
choose an upgrade after each of the first five stages. Stages last 2, 4, 6, 8,
10 and 12 minutes before their bosses appear. Press Escape to pause and open settings, or R to restart after
winning or losing. The pause menu provides fullscreen, separate music and
effects volume/mute controls, and primary key or mouse-button reassignment.
Keypad movement remains available when the primary movement controls are
reassigned. Escape and R are reserved. Display, audio, control bindings, and
mod selection are saved in Godot's user-data directory between launches. A
procedurally synthesized 8-bit-style score and effects are included; these are
AI-assisted compositions in code, not output from an AI audio model.

The six-stage campaign and upgrades are early prototypes and need playtesting
and balancing. Complete modding support is not yet implemented. Save-game and difficulty
selection are intentionally deferred.

## Mod packs

Put each pack in its own folder inside `mods` next to the executable; when
running from the editor, put `mods` in the project folder instead. On macOS,
place `mods` beside the `.app`, not inside the application bundle. Folders are
discovered at launch. During a game, press Escape and choose a pack in settings.
Select **Default** or **Use default** to restore the built-in assets. Restart
to discover new folders. Reselect a pack to reload changed files.

Supported optional files are `background.png`, `player.png`, `enemy.png`,
`boss.png`, `kyle.png`, `johnny.png`, `shanny.png`, `santiago.png`, and
`music.ogg` (Ogg Vorbis). Character-specific images take precedence over
`player.png`. The background fills the arena and replacement entity images
fill their existing collision-size squares. Music loops. Sound effects can be
replaced with `shot.wav`, `flame.wav`, `sonic.wav`, `sniper.wav`, or
`wraith.wav` (WAV). Missing files use the defaults, but a pack must contain at
least one supported asset or character override.
If a supplied asset cannot be loaded, the previous pack remains active and an
error is shown.

An optional `characters.json` can override character names, descriptions,
colors, power types, and cooldowns. For example:

```json
{
  "kyle": {
    "name": "Crimson Wolf",
    "description": "A swift flame-wielder.",
    "color": "#e04c43",
    "power": "flame",
    "cooldown": 4.5
  }
}
```

Character IDs are `kyle`, `johnny`, `shanny`, and `santiago`; powers are
`flame`, `sonic`, `sniper`, and `wraith`. Cooldowns must be greater than zero
and at most 60 seconds. Omitted fields use defaults. UI and upgrades are not
moddable yet. The included artwork was generated for this project using an AI
image-generation tool.

## Running from source

Install the standard Godot 4.4 editor, open `project.godot`, and run the
project (F5). Alternatively run:

```powershell
godot --path . --editor
```

Run the headless combat checks with:

```powershell
godot --headless --path . res://tests/combat_test.tscn
godot --headless --path . res://tests/mods_test.tscn
```

### Exporting

Install the export templates matching Godot 4.4.1 through the editor's
**Editor > Manage Export Templates** menu. From the project folder, create a
`build` directory and run:

```powershell
New-Item -ItemType Directory -Force build
godot --headless --path . --editor --quit
godot --headless --path . --export-release Windows build\Galliard.exe
godot --headless --path . --export-release macOS build\Galliard-macOS.zip
```

The Windows preset requests an embedded game package. The macOS ZIP contains an
application bundle; it is unsigned and not notarized. A prototype Windows
export started successfully in a headless smoke test; the macOS export has not
been run on a Mac. The current Windows executable is approximately 102.4 MB
and the macOS ZIP is approximately 62.3 MB, both above the 20 MB target.
Export templates are a separate download. The release workflow is still being
developed.

Godot warns that embedding the Windows package can trigger antivirus false
positives and prevents code signing. This prototype preset favors the requested
single executable; revisit that trade-off before distributing a release.

The original design notes are preserved in `design\2026127 galliard game design notes v1.txt`.
Future revisions should retain the numbering and attribution rules in the notes.

## License

The project code and artwork are available under the [MIT License](LICENSE).
The game uses Godot Engine; its license and third-party notices are provided
in [GODOT_COPYRIGHT.txt](GODOT_COPYRIGHT.txt).
