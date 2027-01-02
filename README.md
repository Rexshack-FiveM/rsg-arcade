# rsg-arcade

Six arcades that players can own, for FiveM for GTA V Enhanced, with the game's own arcade room. The owner buys cabinets, visitors come by themselves and fill the safe, and players use four machines: a claw crane with real plushies, a strength test, a love meter and a fortune teller.

## The arcades
| Arcade | Place | Price before tax |
|---|---|---|
| Pixel Pete's | Paleto Bay | $90,000 |
| Wonderama | Grapeseed | $100,000 |
| Videogeddon | La Mesa | $115,000 |
| Warehouse Arcade | Davis | $125,000 |
| Insert Coin | Rockford Hills | $140,000 |
| Eight-Bit | West Vinewood | $150,000 |

A dearer arcade has more visitors. Every arcade is open to everybody, also while nobody owns it.

## Owning one
- **Cabinets.** Five come with the arcade. Twelve kinds can be bought for $1,500 to $6,000, for 25 places (4 of them for wide cabinets). Each one earns $3 to $7 every 10 minutes when the arcade is full. Players cannot play the screens; the visitors do.
- **Popularity** goes up when players use the machines and when a broken cabinet is repaired, and goes down with time. A popular arcade has more visitors and earns more.
- **Repairs.** Cabinets break now and then and earn nothing until the owner or a worker repairs them. A worker gets $20 for it out of the safe.
- **Safe.** Visitors stop paying when it holds $20,000, so it has to be emptied.
- **Staff and looks.** Up to 8 workers, 8 floors and 8 wall paintings.

## The four machines
- **Claw crane** ($5): steer with W, A, S and D, drop the claw with Space. Nine plushies, three of them rare. They are items without a cash value.
- **Strength test** ($5): press E or Space as fast as you can. The best five of the arcade are on a board.
- **Love meter** ($5): two players stop a swinging hand, and the machine says what they are to each other.
- **Fortune teller** ($3): one of 20 texts.

What players pay goes into the owner's safe, without the sales tax.

## Install
1. Needs rsg-core 2.29.4, rsg-inventory, oxmysql and rsg-ipl (it loads the arcade room). rsg-economy, rsg-police, rsg-target, rsg-anticheat, rsg-admin 1.19.1 and rsg-chat 1.2.20 are used when they run.
2. Add `ensure rsg-arcade` to server.cfg after rsg-inventory and rsg-ipl.
3. The tables and the nine items are created by themselves. Tables by hand: `sql/rsg-arcade.sql`. The pictures of the items are in rsg-inventory 2.27.0.

Settings: `shared/config.lua`, places: `shared/places.lua`. Language: `setr rsg_locale "en"` (en, de, el, es, fr, ja, nl, pl, pt-br, ro).

To try it (permission `rsg.admin`), inside an arcade or at its door: `/arcade toys` fills the claw crane, `/arcade break` breaks a cabinet, `/arcade popular 80` sets the popularity and `/arcade release` takes the arcade away from its owner. `/arcadeleave` brings you outside when the door does not work.

See DOCS.md for details.

## Discord log
Channel `arcade`: `set rsg_webhook_arcade "https://discord.com/api/webhooks/..."` in server.cfg, or the default `rsg_webhook`. See DOCS.md for what is logged.

## 1.0.1: fix
At the fortune teller, the strength test and the love meter the player no longer ends up inside the machine.

## 1.0.2: the other machines
The hammer of the strength test is in the hand its animation uses. At the claw crane the player has the game's movements and no longer stands in the view.

## 1.0.3: the way in
Players come in at the right place in the room, and the way out is there too (`Room.exit` in `shared/places.lua`).

## 1.0.4: name
The arcade in Davis is called Warehouse Arcade (it was Warehouse, its name in the game).

## 1.1.0: the doors of the office and the basement
The manager's office and the secret door to the basement are locked, and only the owner of the arcade can unlock them and lock them again, with the target on the door. Everybody in that arcade then sees the door locked or unlocked. Workers cannot open them, and in an arcade nobody owns they stay locked. Whoever is behind a locked door can open it for 8 seconds to get out (`Config.DoorSeconds`). After a restart the doors are locked. The way into the arcade stays open to everybody.

## 1.1.1: the office door
The lock is on the manager's office only. Before, the door from the arcade to the corridor with the toilet was locked as well, and the spot to unlock them was between the two, where nobody could reach it.

## 1.2.0: plushies in the hands
Use a plushie in the inventory and your character holds it in both hands, and everybody near sees it. You can walk around with it. Use it again or press Backspace to put it away; it stays in your inventory all the time. It also goes away in a vehicle, in water, with a weapon in the hand, while playing a machine, and when the item is given away.

## 1.2.1: fix
The plushie in the hands is the right way up.

## 1.2.2: height
The plushie sits 12 cm higher, with its middle between the hands.

## 1.2.3: the racing cabinets are complete
The Race and Chase cabinets have their cars, trucks and motorcycles, and Badlands Revenge II has its two guns. The game has these as separate objects, and they were missing. Visitors now sit on the racing cabinets instead of standing behind them.

## 1.2.4: repairing every cabinet
The spot to repair a cabinet was a small ball in its middle, which could not be reached on the wide cabinets because of the platform in front. Now the whole cabinet can be aimed at, with its car, motorcycle or gun, from the front, the side or the platform.

## 1.3.0: the owner on the map
The icon on the map shows who owns the business: Videogeddon (Mia Jones). It changes for everybody online as soon as it is bought, sold or taken back. An arcade without an owner reads "For sale:" and its name; before, every arcade was just called "Arcade". `Config.BlipOwner` sets how it is written; `false` leaves the owner out.

## 1.3.1: the Axe of Fury reacts
When the hammer lands, the red bar on the Axe of Fury climbs to your score and drops again, the screen counts up to the score, and the machine sounds. A new best score or the full 1100 points makes the lights and the screen flash. The screen also shows the best score of the arcade, and the hammer rests on the machine when nobody uses it. Everybody in the same arcade sees it.

## 1.3.2: repair by aiming at the cabinet
The repair option is now on the cabinet itself. Hold the target key and aim at any part of a broken cabinet, or at the car, motorcycle or gun on it, and choose "Repair the cabinet". It works from further away too: 3.5 metres, and 4.5 metres at the wide cabinets. Only the owner and the workers of the arcade can repair.

## 1.4.0: plushies on show at home
While you hold a plushie in your own home (or one you have a key for), press G to put it on show there with rsg-gizmo: on a shelf, a table or the floor. It stays there until you pick it up. Needs rsg-housing 1.5.0 and rsg-gizmo; without them nothing changes. Key: `Config.Hold.place`, and its name `placeName`. Not tested in game yet.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store

## License
Copyright (C) 2026 RexShack. Released under the [GNU General Public License v3.0](LICENSE) (GPLv3).
