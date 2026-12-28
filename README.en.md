<div align="center">
  <img src="native/game/art/emblem.svg" width="80" height="80" alt="Xiaoman">
  <h1>Xiaoman at the Window</h1>
  <p><strong>The sticker is still there. The paw, however, is spotless.</strong></p>
  <p>A little 3D cat with a daily routine of its own, built in Godot and Blender.</p>
  <p>
    <a href="https://github.com/liugedragon/xiaoman-cat/releases/download/v0.8.0/Xiaoman-v0.8-Windows-x64.zip"><strong>Download for Windows x64</strong></a> ·
    <a href="https://github.com/liugedragon/xiaoman-cat/releases/tag/v0.8.0">Release files</a> ·
    <a href="README.md">简体中文</a>
  </p>
  <p>
    <img src="docs/media/pet.gif" width="32%" alt="A ginger cat leans into a cheek rub">
    <img src="docs/media/sticker.gif" width="32%" alt="A tabby pauses to lick its paw while trying to remove a sticker">
    <img src="docs/media/window.gif" width="32%" alt="A tabby jumps up to watch a sparrow through the rain">
  </p>
  <sub>Gameplay from v0.8 · <a href="https://github.com/liugedragon/xiaoman-cat/releases/download/v0.8.0/Xiaoman-Petting-v0.8.mp4">Petting and purring, 16s</a> · <a href="https://github.com/liugedragon/xiaoman-cat/releases/download/v0.8.0/Xiaoman-Dusk-v0.8.mp4">Dusk at the window, 18s</a></sub>
</div>

## Meet Xiaoman

Play offline in a single apartment with one cat. Pick one of nine looks and three temperaments. Leave the room quiet and watch the cat make its own plans. The journal tracks 32 little moments, including the times two instincts collide.

[Download the ZIP](https://github.com/liugedragon/xiaoman-cat/releases/download/v0.8.0/Xiaoman-v0.8-Windows-x64.zip), extract it, and run **`Xiaoman.exe`**. The current build has a Simplified Chinese interface and requires 64-bit Windows and a Vulkan-capable GPU. No editor or account is required. The executable is unsigned. [SHA-256 checksum](https://github.com/liugedragon/xiaoman-cat/releases/download/v0.8.0/Xiaoman-v0.8-Windows-x64.zip.sha256)

- **Lend a hand.** Hold the left mouse button on a cheek and move slowly. Stop under the chin and listen for the purr. Try touching a front paw and letting go.
- **Interrupt a routine.** Press **B** and stick a note on a visible part of the cat. There are 15 reaction zones. Try the forehead, watch the paw detour to the mouth, then press **L** to loop the attempt or **X** to peel the note off.
- **Chase something elusive.** Hold **T** to wave a feather. Release it and press **Q** to move a spot of light. See what happens when the cat catches something it cannot hold.

Please keep sticker play in the game.

![The in-game appearance picker](release/v0.8/review/02_profile.png)

## Controls

| Action | Input |
| --- | --- |
| Profile, journal, settings | Tab, J, Esc |
| Walk to a spot, throw the yarn ball | Click the floor, drag and release the ball |
| Call, pet, toss a ball, feed | 1, 2, 3, 4 |
| Nap, box, fish for a lid, dig | 5, 6, 7, 8 |
| Forehead sticker, back sticker | 9, 0 |
| Watch birds, knead, toggle rain, hiss | W, K, Y, G |
| Orbit, pan, zoom, reset | Drag empty space, right-drag, wheel, R |
| Photo mode, shutter, hide UI, pause, fullscreen | F, P, H, Space, F11 |

Profiles and photos live in `%APPDATA%\XiaomanWindow`.

## Run from source

```sh
git clone https://github.com/liugedragon/xiaoman-cat.git
cd xiaoman-cat
```

Import [`native/game/project.godot`](native/game/project.godot) in Godot 4.7.2 Standard, wait for the first import, and press **F5**. The game assets are already baked. For the character pipeline, see the [editable rig](native/sources/Xiaoman07.blend), [180-frame motion study](native/sources/Xiaoman07-Motion.blend) and [build notes in Chinese](native/构建说明.md).

[Report a bug](https://github.com/liugedragon/xiaoman-cat/issues/new) with the coat, action and camera angle that reproduce it. [Asset credits and reuse](CREDITS.md)
