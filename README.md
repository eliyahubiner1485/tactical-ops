# Tactical Ops

Realistic mobile tactical shooter built with Godot 4.3 (Mobile renderer).

- One desert-base map, rifle with recoil and reloads, enemy soldiers with AI and a boss
- 3 story missions (Hebrew)
- Red dot and 4x scope aiming, recoil and sway
- Generated gunshot sounds, no audio files needed
- Touch controls: left stick to move, drag on the right to aim, FIRE / R / JUMP / AIM buttons

The APK is built in the cloud by Codemagic (`codemagic.yaml`).

## Which file to edit

Files that start with a number (for example `4-main.gd`) replace the file without the number
(`main.gd`) during the cloud build. If several share a name, the highest number wins.

| Part | Edit this file |
| --- | --- |
| Level and missions flow | `4-main.gd` |
| Player and weapon | `1-player.gd` |
| Enemies | `2-enemy.gd` |
| Screen and buttons | `3-hud.gd` |
| Story and sounds | `0-game.gd` |
| Pickups | `4-pickup.gd` |

`0-hud.gd` and `1-main.gd` are older copies that the build does not use.
The app version is in `export_presets.cfg` (now 3.0).
