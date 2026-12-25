# Packet Works

A first-person networking puzzle game for beginners. Godot 4.7, GDScript.

**Play:** in the browser, or on Windows with `PacketWorks.exe`. The exe is too big for the repository: export it yourself (see Export) or get it from Releases, if there is one.
**Edit:** in Godot 4.7, choose Import, pick `project.godot`, then press F5.

## Controls

| Action | Key |
| --- | --- |
| Walk, look | Click the floor or W A S D, hold and drag the mouse |
| Use, unplug | Click or E, right-click or Q |
| Your computer (settings, shop, tests, notes) | The computer icon at the top right, or Tab |
| Earlier / later step, do it again | , / . / R, or the arrows on Dot's card |
| No idea how to do a step | The flag on Dot's card: she teaches it click by click, or does it |
| Guide / hint | G / H |
| Back, pause | Esc |

All keys can be changed in Settings. "Mouse in the room" there switches between point and click and a mouse that turns the head. "Size of icons and boxes" makes everything on a floor bigger.

## Where things are

| Folder | Contents |
| --- | --- |
| `data/balance.json` | Every price, reward, timer and upgrade |
| `scripts/net/` | Network rules, floors, faults and error texts. No graphics code |
| `scripts/net/tales.gd` | The story of every floor: who calls and what they say |
| `scripts/net/lessons.gd` | Every question Dot asks, with answers, reasons and hint texts |
| `scripts/world/` | The 3D room, player, cables, packet ride. `level.gd` runs a floor, `mentor.gd` decides how much Dot helps, `teach.gd` is what she says when she teaches a step, `doer.gd` does a step while the player watches, `narrator.gd` decides what she says and asks at the bottom of the screen (words in `net/says.gd`, `net/jobs.gd` and `net/lessons.gd`, drawn by `ui/subtitle.gd`) |
| `scripts/ui/` | HUD, tablet, menus, cards |
| `scripts/autoload/` | Look (colors, theme), sound, save and settings |

The save file is `%APPDATA%\Godot\app_userdata\Packet Works\save.json`.

## Tests

Run in Git Bash. Set `GODOT` to the path of your Godot console program if it is somewhere else.

| Command | Checks |
| --- | --- |
| `tests/run_all.sh` | Network rules, that 240 generated endless floors can be solved, and that following the hints finishes every floor |
| `tests/bots.sh 0 1 2 3 4 5 6 9` | A bot finishes these floors |
| `tests/doits.sh` | Floors left in a random mess, finished only with DO IT FOR ME. `FIRST=100 tests/doits.sh 8` tries other messes |
| `tests/inputs.sh` | Menus, saving, the ending, the training played only by following its arrows, also with mistakes, floors 1 to 5 played only by following Dot, once more by a player who gives up on every step (`lazy1` to `lazy5`), looking back and repeating steps, and that every card fits at the largest text; real key and mouse events. Half of the parts use the mouse alone |
| `tests/shots.sh <folder> title tower 1 4` | Screenshots of screens and floors |

## Export

**Browser:** Project > Export > Web writes the folder `web/`. Put that whole folder online (for example on vercel.com/drop). It cannot be opened by double-clicking `index.html`; browsers only run it from a web server. `web_page/shell.html` is the loading page around the game. In a browser the game starts with `scenes/start.tscn`, which prepares the graphics in small portions, because browsers give up when it takes too long at once. The light limits in the project settings are there for the same reason.

**Windows:** Project > Export > Windows. Both presets use the templates in `D:\packet\export_template`.
If you move them, install the 4.7.2 templates through Editor > Manage Export Templates and clear the custom template field.

Credits and licenses are in `CREDITS.md`.
