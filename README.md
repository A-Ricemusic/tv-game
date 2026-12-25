# TV Game

You're trapped in a television, and every 20 seconds someone changes the channel.
Each channel has its own rule. Survive six of them, then beat the Test Pattern.
1 to 4 players on one screen. Built with Godot 4.8.

**Play:** double-click `Play TV Game.command`, or run `godot --path .`

| | Move | Dash | Pause |
|---|---|---|---|
| Keyboard 1 | WASD | Space | P |
| Keyboard 2 | Arrows | Enter | P |
| Controller | Left stick or D-pad | A, X or RB | Start |

Dashing makes you invincible and destroys blobs. Each kill refunds the dash, so you can chain them.
M mutes, F toggles full screen, Esc goes back.

## Code

- `scripts/game.gd`: flow, rules, input, collisions
- `scripts/channel.gd`: one class per channel. To add one, write a class, list it in `lineup()`, and give it a song in `next_channel()`
- `scripts/view.gd`: drawing. `scripts/sound.gd`: synthesised music and effects
- `godot --headless --path . -s tests/playthrough.gd`: bots play full runs
- `godot --path . --windowed -s tests/screenshots.gd -- <folder>`: pictures of every screen

Blender files and 3D exports are ignored by Git on purpose. They move directly between computers.
