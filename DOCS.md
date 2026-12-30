# rsg-arcade: documentation

Version 1.0.4. The doors, the room, the cabinet places and the machines come from the game's scripts (`am_mp_arcade.c`, `am_mp_arc_cab_manager.c` and the scripts of the machines). Prices and income are made for this framework, not the game's. The server decides about money, prizes, popularity and places; the client shows them.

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
- All arcades use one room, each in a world of its own. It is no place to hide: everybody can go in.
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
`/arcadeleave`, `/arcade toys | break | popular <0-100> | release` (`rsg.admin`; from the server console the key of the arcade comes last).

## Discord log
Channel `arcade`: `set rsg_webhook_arcade "..."`. Events: `bought`, `sold`, `released`, `cabinet`, `removed`, `decor`, `hire`, `fire`, `withdraw`, `plushie` (rare ones), `record`, `admin`. Switches: `Config.LogOwner`, `LogMoney`, `LogRare`, `LogRecords`, `LogAdmin`.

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

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store
