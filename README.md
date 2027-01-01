# Project Capitalism: can't let the commie zomboids stop profiteering

Project Zomboid mod (Build 42.23, single player), inspired by the Build 41 "PZ Tycoon Challenge".
Built mod: `ProjectCapitalism\` (never edit by hand). Installed copy: `%USERPROFILE%\Zomboid\mods\ProjectCapitalism`.

## Install
1. On the Steam Workshop, subscribe to [Bell 206 JetRanger](https://steamcommunity.com/sharedfiles/filedetails/?id=3854608005)
   and [Xainner's Hangar](https://steamcommunity.com/sharedfiles/filedetails/?id=3842986397).
2. On this page: Code > Download ZIP. Copy the folder `ProjectCapitalism` (the one with `42` and `common` in it) to `%USERPROFILE%\Zomboid\mods`.
3. Turn the mod on in the game's Mods menu and start a new game.

Needs Build 42.22 or later (tested on 42.23), single player.

## Credits
Helicopter model and rotor sound: Xainner, used from Xainner's own mods, not copied here. Raven Creek for Build 42: BuchoJefe (optional map, not
copied here). Idea: the Build 41 PZ Tycoon Challenge by Koester (Koesterism on Reddit,
[r/KoestersPZthing](https://www.reddit.com/r/KoestersPZthing/)). Project Zomboid belongs to The Indie Stone; this mod is not official.

## License
[MIT](LICENSE) for this mod's own code, texts and tools. It does not cover other people's work: Project Zomboid's art and map belong to The Indie Stone,
and the helicopter in the pictures to Xainner. That concerns `art\`, `poster.png`, `icon.png` and `challenge.png`: ask their owners before reusing those.
Mods must also follow The Indie Stone's [modding policy](https://projectzomboid.com/blog/modding-policy/), which doesn't allow selling them.

## How it plays
1. Enable the mod in the main menu, then New game > Challenges > **Project Capitalism**. (In Sandbox and the other modes: choose the
   starting place **Project Capitalism: rappel onto the mall**.) You slide down a rope onto the helipad
   on the roof of the Grand Ohio Mall in Louisville, with a flashlight, a spare battery and the mall's key.
   The way in: stairs off the pad, stairs down to the parking deck, one door (119 steps).
2. The mall is yours. Looting anywhere else is refused; walking there is not: a red panel then shows where you are and what the deed costs.
3. Right-click > Project Capitalism > call the helicopter. It always answers: when it arrives, or why it isn't coming (storm, last call too recent, landing zone without 7 by 7 free tiles). If the zone gets blocked while it is on its way and you are there, it turns back and can be called again at once. After 45 minutes it hovers over the trading station and lowers
   a crate (holds 100), its shadow growing where it will land. Whoever stays under it is knocked over: scratches on the head and body and some pain, never death. Load it, send it up: what is worth money is sold, the rest is put on the ground. It comes back
   empty until the helicopter leaves after 2 hours; a load still in the crate is sold then.
   It doesn't fly in a thunderstorm, tropical storm or blizzard: no calls, a flight on its way waits, a visit is cut short
   (the load is still paid, and it can be called again right after). Rain alone doesn't matter.
4. Buy deeds of land touching yours, or batteries, food and water. M shows your land (green) and what is for sale.
5. Stock certificates sell for $200. 23 of the 63 companies on them have places on the map: the first one you own
   doubles their shares, all of them make it x5. The mall's GigaMart, Spiffo's, Pharmahug and Palm Travel count from the start. See the Stocks tab.
6. The trading station is marked by a table with an army ham radio at the edge of the landing spot. It can't be picked up, turned, taken apart or smashed; anything that destroys it anyway, it is put back. The station, with its table, moves to any open 7x7 spot you own, on the ground or on a roof: right-click > Move the trading station here.

Goal: every town. 1,324 town sections, $2,393,650 for the deeds, plus roads. 139 of them touch no road:
they need 117 pieces of open land or road, $72,500 together.

## World settings
The challenge sets its own (`source\lua\client\ProjectCapitalism_Challenge.lua`): the game's Apocalypse settings, except
- every kind of loot Rare (x0.6), none coming back;
- zombies Insane (x2.5; the user's choice, as their pockets matter for income), peak on day 7, a fifth coming back every 180 hours;
- no free helicopters to find (`XHangar.WorldSpawns` off): the Bell 206 mod is there for its model;
- its own three intro lines while the world loads (other game modes keep the game's);
- power and water off from the start; whole map known, mini-map allowed; the county, plus Raven Creek when its mod is on (other map mods are left out).

These follow the original challenge, whose settings the user gave. Not taken over: its April start, weather, instant
infection and one-hour days. In every other game mode the mod changes no world setting.

## Decisions
From the user: a challenge in the Challenge menu with its own default settings; no helicopter in a storm; start in the mall by rappelling from a helicopter; crate on a rope for the loot; no looting off your land;
roads can be bought alone; price by building tiles on all floors; supplies get dearer with time and land; 10 silver = 1 gold;
jewellery worth nothing (blacksmithing extracts the value); toothbrush and toothpaste $1, beer $5, wine $20, liquor $50.

Mine, to confirm or change:
- Price formula $400 + $1 a tile up to 5,000, then $0.25, fitted to the original's 825 prices. Travel Stamp left out.
- Silver coin $5 (sandbox option), so gold $50. Other prices are in `source\currency.txt`.
- Stock certificates $200, x2 to x5 with the company's places; no other price changes, so there is nothing to wait for but land.
  A county holds about 350 at normal loot (half in offices), about 1 in the mall. Places: `tools\stocks.py` (named zones, rooms, flyers of the
  game, and coordinates from pzwiki.net, each checked against the rooms on the map; the user pointed to the wiki).
  Left out: Bank of Kentucky (the banks on the map are Knox Bank), and companies without a known place.
- Supplies +2 % a day and +1 % a section owned, compounding (options).
- Foraging, logging, fishing, trapping and harvesting crops only on your land (one option, on; the last three asked for by the user).
  Fishing counts where you stand. Traps and nets of yours left elsewhere can be taken back, not emptied. Cars off your land can't be entered until taken home.
- Outside the challenge, a second starting place is inside the mall.
- The helicopter is a picture over the world, not a vehicle: nothing to steal, crash into or save.
  It is the 3D model of the mod Bell 206 JetRanger (`HangarBell206`, Workshop 3854608005, which needs `XHangarCore`, 3842986397).
  That mod is required (`require=` in mod.info), so the game loads both by itself. Nothing of it is copied. Our own drawing is only
  for the case that the 3D scene fails.

## Files
- `source\lua\shared\ProjectCapitalism_Core.lua`: land, prices, what may be taken. No screen, so testable.
- `source\lua\client\`: `_Rules` (refusals), `_Trade` (visits, window, menu), `_Helicopter` (flight, crate, rappel, drawing), `_Station` (the table with the radio), `_Map`, `_Start`, `_Warning` (the panel while off your land).
- `source\text\EN.json`, `FR.json` (Quebec French), `source\media\sandbox-options.txt` (12 options).
- `tools\`: `mapcut.py` cuts the game's map into sections, `raven.py` does the same for the map mod Raven Creek (Workshop 3484263516) and writes `source\lua\shared\ProjectCapitalism_RavenCreek.lua`, `income.py` estimates loot, `thumbnail.ps1` makes the poster and challenge picture, `icon.py` the icon, `roof.py` + `wayDown.py` check the roof.

## Build and test
After changing code or texts: `tools\pack.py`. After a game update: `mapcut.py`, `income.py`, `roof.py`, `wayDown.py`, `make_mod.py`, `raven.py`
(raise `DATA_VERSION` in it if sections changed: saves find their land again by position). After an update of Raven Creek: `raven.py cut`, `raven.py` (raise its `VERSION`), `pack.py`. Then `test\run.ps1`
(four parts in parallel, about 45 s, uses the game's own classes, touches no save). Python: `C:\llm\venv\Scripts\python.exe`.

## Install and Workshop
`tools\install.ps1` (game closed) copies the built mod to `Zomboid\mods` and to the upload folder `Zomboid\Workshop\ProjectCapitalism`, and uploads nothing.
Always use it: when both exist, the game loads the one in the upload folder. After changing `workshop\description.txt`, add `-text`; the Workshop number and
visibility are kept. Uploading is done by hand in the game: main menu > Workshop.

To look into slowness: the mod writes one line to the game's log (`console.txt`) every in-game hour, and every ten minutes while the helicopter is there: frames a second, slowest frame, zombies near, memory in use. The game's own limit is 3,072 MB unless raised (`-Xmx` in its `ProjectZomboid64.json`).

The test cannot show anything visual, and it uses a stand-in for removing the crate from a loaded map.
