# rsg-arcade: documentation

Version 1.3.2. The doors, the room, the cabinet places and the machines come from the game's scripts (`am_mp_arcade.c`, `am_mp_arc_cab_manager.c` and the scripts of the machines). Prices and income are made for this framework, not the game's. The server decides about money, prizes, popularity and places; the client shows them.

## Files
| File | What it does |
|---|---|
| `shared/config.lua`, `shared/places.lua` | Settings; the arcades, the room, the places of cabinets and machines |
| `server/main.lua` | State, visitors, breakdowns, items, exports, staff command |
| `server/room.lua` | Going in and out (routing buckets 50001 to 50006, one for each arcade) |
| `server/company.lua` | The page: buying, selling, cabinets, decoration, safe, team, repairs |
| `server/machines.lua` | Claw crane, strength test, love meter, fortune teller |
| `client/*.lua`, `html/` | Doors, room, cabinets, visitors, the machines, the page |

## Settings
| Setting | Meaning |
|---|---|
| `MaxPerPlayer`, `SellBack`, `MaxTeam`, `BlockedJobs` | One arcade for each character; half of the price back; 8 workers; police and medics on duty cannot buy or work, but can play |
| `Cabinets`, `CabinetOrder`, `StartCabinets` | Price, earnings, width and models; the order on the page; what every arcade starts with |
| `Trade`, `Popular` | Visitors pay every 10 minutes: earnings of the working cabinets x popularity (40% to 100%) x how busy the arcade is; what raises and lowers popularity |
| `Crowd` | 2 to 9 visitors to see inside |
| `Repair` | 3% chance to break for each cabinet every 10 minutes, never more than 34% of them; 8 seconds; $20 for a worker |
| `DecorPrice` | $5,000 for a floor or a wall painting |
| `Claw` | $5, 25 seconds; a grab within 3.5 cm of the middle holds 45% of the time, within 8 cm 12%, for a rare plushie half of that; an empty place is filled after 150 seconds, with a rare one 6% of the time |
| `Strength`, `Love`, `Fortune` | Prices, times, best score and number of texts |
| `Plushies` | Models and items |

Prices, `busy` and door places of the arcades are in `shared/places.lua`.

## Rules
- The server chooses which plushie hangs where, measures the grab and draws the luck. Whoever has no room for a plushie is told before they pay.
- The score of the strength test comes from the player's own game, so it gives no prize and no money, only a name on the board.
- Popularity counts one paid game for each player every 60 seconds.
- All arcades use one room, each in a world of its own. Everybody can go in, but not into the office and the basement (see 1.1.0).
- Cuffed or jailed players cannot go in or out by script.
- When the owner's character is deleted, the arcade is for sale again.
- Other players see that a plushie is gone, but not the claw moving.

## Money (rsg-economy)
`shop:arcade` (an arcade or a cabinet), `service:arcade` (playing a machine), `service:arcade_decor`, `refund:arcade` (selling an arcade or a cabinet), `business:arcade` (out of the safe, and the pay for a repair).

## Items
`plush_purple`, `plush_green`, `plush_blue`, `plush_orange`, `plush_yellow`, `plush_red`: 250 g. `plush_wasabi` 300 g, `plush_princess` 350 g, `plush_master` 400 g. Stacks of 5. Created when they are missing.

## Tables
`rsg_arcade` (owner, price, state as JSON), `rsg_arcade_team`, `rsg_arcade_log`.

## For other resources
`exports['rsg-arcade']:GetOwner(key)`: citizen ID or nil. `GetRole(src, key)`: `owner`, `team` or nil. `GetTaken()` and `TakeBack(key, owner)`: for rsg-admin.

## Commands
`/arcadeleave`, `/arcade toys | break | popular <0-100> | release | doors` (`rsg.admin`; from the server console the key of the arcade comes last).

## Discord log
Channel `arcade`: `set rsg_webhook_arcade "..."`. Events: `bought`, `sold`, `released`, `cabinet`, `removed`, `decor`, `hire`, `fire`, `withdraw`, `plushie` (rare ones), `record`, `door`, `admin`. Switches: `Config.LogOwner`, `LogDoors`, `LogMoney`, `LogRare`, `LogRecords`, `LogAdmin`.

## To check in game
Tested outside the game only. Look at:
1. Where you stand outside each door, above all the height at Insert Coin.
2. The attendant behind the bar, and the visitors at the cabinets.
3. Cabinets in all 25 places, above all the wide ones.
4. The claw crane: how low the claw goes, how the plushie hangs, the camera and the sounds.
5. The strength test: the hammer in the hand and the animations.
6. The love meter with two players, and the place of the fortune teller.
7. Changing floors and wall paintings.
8. The icon on the map, the prices and the income.

## 1.0.1: fix
At the fortune teller, the strength test and the love meter the player ended up inside the machine. The animations of the game start from the middle of the machine, and they are now played that way, so that the player stands in front of it.

## 1.0.2: the other machines
Checked against the game's scripts: the places of all four machines, the way they face, and both sides of the love meter are the game's own.
- Strength test: the hammer is in the hand the game's animation uses.
- Claw crane: the player stands where the game puts them and has the game's movements, also for other players. While the camera looks into the crane, players do not see their own body, which stood in front of it.

## 1.0.3: the way in
Players come in at the right place in the room, and the way out is there too (`Room.exit` in `shared/places.lua`).

## 1.0.4: name
The arcade in Davis is called Warehouse Arcade (it was Warehouse, its name in the game).

## 1.1.0: the doors of the office and the basement
The manager's office and the secret door to the basement are locked, and only the owner of the arcade can unlock them and lock them again, with the target on the door. Everybody in that arcade then sees the door locked or unlocked. Workers cannot open them, and in an arcade nobody owns they stay locked. Whoever is behind a locked door can open it for 8 seconds to get out (`Config.DoorSeconds`). After a restart the doors are locked. The way into the arcade stays open to everybody.

- The state is kept on the server for each arcade, because all six use the same room. rsg-doorlock knows one state for each door and is not used here.
- The secret door is the game's own (`ch_prop_arcade_fortune_door_01a`), at the game's place. Players who are not in an arcade never see it.
- The office door is part of the room; the script looks for it at its place (`Doors.office` in `shared/places.lua`). When it finds none, whoever walks into a locked office is put back outside, and the owner locks and unlocks at the laptop on the desk.
- `/arcade doors` (staff, inside an arcade) prints in the F8 console which doors were found, where they are and whether they are locked.
- Discord event: `door` (`Config.LogDoors`).
- To check in game: that the office door opens and stays shut when locked, which way the secret door opens, and where you aim at it (`Doors.basement.middle`).

## 1.1.1: the office door
The lock is on the manager's office only. Before, the door from the arcade to the corridor with the toilet was locked as well, and the spot to unlock them was between the two, where nobody could reach it.

## 1.2.0: plushies in the hands
Use a plushie in the inventory and your character holds it in both hands, and everybody near sees it. You can walk around with it. Use it again or press Backspace to put it away; it stays in your inventory all the time. It also goes away in a vehicle, in water, with a weapon in the hand, while playing a machine, and when the item is given away.

- Settings: `Config.Hold` (pose, place between the hands, key, how far others see it).
- The plushies already in `rsg_items` get their Use button when the resource starts; everything else in them stays as it was.
- Other players' games draw the plushie from the player state bag `rsgPlush`, so no object is sent over the network.
- To check in game: whether the plushie sits between the hands and faces forward. If not, change `pos` and `rot`.

## 1.2.1: fix
The plushie in the hands is the right way up.

## 1.2.2: height
The plushie sits 12 cm higher, with its middle between the hands.

## 1.2.3: the racing cabinets are complete
The Race and Chase cabinets have their cars, trucks and motorcycles, and Badlands Revenge II has its two guns. The game has these as separate objects, and they were missing. Visitors now sit on the racing cabinets instead of standing behind them.

The models and places are the game's own (`CabinetParts` in `shared/places.lua`). To check in game: how the visitors sit.

## 1.2.4: repairing every cabinet
The spot to repair a cabinet was a small ball in its middle, which could not be reached on the wide cabinets because of the platform in front. Now the whole cabinet can be aimed at, with its car, motorcycle or gun, from the front, the side or the platform.

## Owner on the map (1.3.0)
The icon on the map shows who owns the business: Videogeddon (Mia Jones). It changes for everybody online as soon as it is bought, sold or taken back. An arcade without an owner reads "For sale:" and its name; before, every arcade was just called "Arcade". `Config.BlipOwner` sets how it is written; `false` leaves the owner out. The server sends the name saved with the purchase (`owner_name`). Not tested in game yet.

## 1.3.1: the Axe of Fury reacts
When the hammer lands, the red bar on the Axe of Fury climbs to your score and drops again, the screen counts up to the score, and the machine sounds. A new best score or the full 1100 points makes the lights and the screen flash. The screen also shows the best score of the arcade, and the hammer rests on the machine when nobody uses it. Everybody in the same arcade sees it.

- Cause: the game keeps the bar, the lights and the resting hammer as separate objects and draws the bar and the screen itself. They were missing. The sounds of the hit had wrong names, so there was none.
- `client/axe.lua` holds all of it, with the models in `Machines.strength.parts` (`shared/places.lua`). Models, times and heights are the game's own.
- The server tells the others in the same arcade the score (`rsg-arcade:client:axe`). It gives no prize, as before.
- Not tested in game yet. To check: that the bar and the screen are drawn, and that the hammer rests in the right place.

## 1.3.2: repair by aiming at the cabinet
The repair option is now on the cabinet itself. Hold the target key and aim at any part of a broken cabinet, or at the car, motorcycle or gun on it, and choose "Repair the cabinet". It works from further away too: 3.5 metres, and 4.5 metres at the wide cabinets. Only the owner and the workers of the arcade can repair.

- `addLocalEntity` of rsg-target on the cabinet and its parts. A box around it stays as a help for when the game does not say which object was hit.
- `/arcade break` (staff) breaks a cabinet to test with; `/arcade doors` also prints the broken cabinets, how far they are and whether you may repair here.
- Not tested in game yet.

## 1.4.0: plushies on show at home
While you hold a plushie in your own home (or one you have a key for), press G to put it on show there with rsg-gizmo: on a shelf, a table or the floor. It stays there until you pick it up. Needs rsg-housing 1.5.0 and rsg-gizmo; without them nothing changes. Key: `Config.Hold.place`, and its name `placeName`. Not tested in game yet.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store
