Config = {}

Config.AutoDatabase = true   -- create the tables on start (false: import sql/rsg-arcade.sql yourself)
Config.UseTarget = true      -- rsg-target; without it a marker and the E key are used
Config.DoorDistance = 2.5    -- metres from the door
Config.Reach = 2.2           -- metres from the things inside

-- The business. The arcades, their prices and how busy they are: shared/places.lua. Prices are in dollars, before rsg-economy's multipliers and tax.
Config.MaxPerPlayer = 1      -- arcades one character can own
Config.SellBack = 0.5        -- part of the price somebody gets back for an arcade or for a cabinet
Config.MaxTeam = 8           -- workers the owner can hire
Config.BlockedJobs = { 'police', 'ambulance' } -- whoever is working one of these cannot buy an arcade or work in it. Everybody can play
Config.LeaveCommand = 'arcadeleave' -- walks out of the arcade when the door does not work (false for none)
Config.DoorSeconds = 8        -- the office and basement doors: whoever is not the owner but is behind one can open it for so long, to get out
Config.DecorPrice = 5000     -- another floor or another wall painting

-- Cabinets the owner can buy. They stand in the room and visitors who come by themselves play them; players cannot play their screens.
-- earn: dollars each time visitors come (Trade.minutes) in a full arcade. big: a wide cabinet, which needs a wide place. models: one of them is used for each place.
-- Names are the game's own.
Config.Cabinets = {
    street = { label = 'Street Crimes', price = 1500, earn = 3, models = { 'ch_prop_arcade_street_01a', 'ch_prop_arcade_street_01b', 'ch_prop_arcade_street_01c', 'ch_prop_arcade_street_01d' } },
    monkey = { label = "Monkey's Paradise", price = 1800, earn = 3, models = { 'ch_prop_arcade_monkey_01a' } },
    penetrator = { label = 'Penetrator', price = 2000, earn = 3, models = { 'ch_prop_arcade_penetrator_01a' } },
    defender = { label = 'Defender of the Faith', price = 2500, earn = 4, models = { 'ch_prop_arcade_degenatron_01a' } },
    invade = { label = 'Invade and Persuade II', price = 3500, earn = 5, models = { 'ch_prop_arcade_invade_01a' } },
    qub3d = { label = 'QUB3D', price = 3500, earn = 5, models = { 'sum_prop_arcade_qub3d_01a' } },
    space = { label = 'Space Monkey 3', price = 4500, earn = 6, models = { 'ch_prop_arcade_space_01a' } },
    wizard = { label = "The Wizard's Ruin", price = 5000, earn = 6, models = { 'ch_prop_arcade_wizard_01a' } },
    gun = { label = 'Badlands Revenge II', price = 5500, earn = 7, big = true, models = { 'ch_prop_arcade_gun_01a' } },
    car = { label = 'Race and Chase: Street Legal', price = 6000, earn = 7, big = true, models = { 'ch_prop_arcade_race_01a' } },
    truck = { label = "Race and Chase: Get Truckin'", price = 6000, earn = 7, big = true, models = { 'ch_prop_arcade_race_01b' } },
    bike = { label = 'Race and Chase: Crotch Rockets', price = 6000, earn = 7, big = true, models = { 'ch_prop_arcade_race_02a' } },
}
Config.CabinetOrder = { 'street', 'monkey', 'penetrator', 'defender', 'invade', 'qub3d', 'space', 'wizard', 'gun', 'car', 'truck', 'bike' }
Config.StartCabinets = { 'street', 'street', 'street', 'monkey', 'penetrator' } -- they come with every arcade, and stand there too while nobody owns it

-- Visitors who come by themselves. An arcade nobody has heard of (popularity 0) earns the part low of what a full one earns.
Config.Trade = { minutes = 10, low = 0.4, safe = 20000 } -- they stop paying when the safe holds this much
Config.Popular = { start = 20, min = 5, play = 0.6, playSeconds = 60, repair = 1.0, lose = 0.5 } -- a player who pays for a machine (counted once in playSeconds for each player), a repair, and what is lost each time (Trade.minutes)
Config.Crowd = { low = 2, high = 9 }  -- visitors you see inside, at popularity 0 and 100

-- Cabinets break now and then and earn nothing until the owner or a worker repairs them.
Config.Repair = { chance = 0.03, most = 0.34, seconds = 8, pay = 20 } -- for each cabinet each time (Trade.minutes); never more than this part of them; dollars out of the safe for a worker (not for the owner)

-- The four machines. They stand in every arcade, also in one that nobody owns. What players pay goes into the owner's safe, without the sales tax.
Config.PayWith = 'cash'
Config.Claw = {
    price = 5, seconds = 25,   -- dollars; time to steer
    speed = 0.15,              -- metres a second
    good = 0.035, near = 0.08, -- metres from the middle of a plushie: a good grab, and one that may still hold
    luck = { good = 0.45, near = 0.12 },          -- how often the claw holds on after such a grab
    rareLuck = 0.5,            -- so much of it for a rare plushie
    refill = 150,              -- seconds until an empty place has a plushie again
    rare = { plush_wasabi = 0.03, plush_princess = 0.02, plush_master = 0.01 }, -- how often a filled place gets one of these
}
Config.Strength = { price = 5, seconds = 6, max = 1100, top = 5 } -- seconds to build up power; the best score; names on the board
Config.Love = { price = 5, wait = 45, seconds = 12 }              -- the one who starts pays; seconds to wait for a partner; seconds to answer
Config.Fortune = { price = 3, texts = 20 }                        -- the texts are fortune_1 to fortune_20 in the locale files

-- The plushies. They are created in rsg-inventory when they are missing. Weight in grams. Nobody buys them, so the crane cannot be used to make money.
Config.Plushies = {
    plush_purple = { model = 'ch_prop_arcade_claw_plush_01a', item = { label = 'Purple plushie', weight = 250, stack = 5, description = 'Won in the claw crane of an arcade.' } },
    plush_green = { model = 'ch_prop_arcade_claw_plush_02a', item = { label = 'Green plushie', weight = 250, stack = 5, description = 'Won in the claw crane of an arcade.' } },
    plush_blue = { model = 'ch_prop_arcade_claw_plush_03a', item = { label = 'Blue plushie', weight = 250, stack = 5, description = 'Won in the claw crane of an arcade.' } },
    plush_orange = { model = 'ch_prop_arcade_claw_plush_04a', item = { label = 'Orange plushie', weight = 250, stack = 5, description = 'Won in the claw crane of an arcade.' } },
    plush_yellow = { model = 'ch_prop_arcade_claw_plush_05a', item = { label = 'Yellow plushie', weight = 250, stack = 5, description = 'Won in the claw crane of an arcade.' } },
    plush_red = { model = 'ch_prop_arcade_claw_plush_06a', item = { label = 'Red plushie', weight = 250, stack = 5, description = 'Won in the claw crane of an arcade.' } },
    plush_princess = { model = 'ch_prop_princess_robo_plush_07a', rare = true, item = { label = 'Princess Robot plushie', weight = 350, stack = 5, description = 'A rare one from the claw crane.' } },
    plush_wasabi = { model = 'ch_prop_shiny_wasabi_plush_08a', rare = true, item = { label = 'Shiny Wasabi plushie', weight = 300, stack = 5, description = 'A rare one from the claw crane.' } },
    plush_master = { model = 'ch_prop_master_09a', rare = true, item = { label = 'Master plushie', weight = 400, stack = 5, description = 'The rarest one from the claw crane.' } },
}

-- A plushie in the hands: use it in the inventory. bone: the chest; pos: where the middle of the plushie is from there (up, forward, to the side), in metres. An estimate.
Config.Hold = {
    dict = 'impexp_int-0', clip = 'mp_m_waremech_01_dual-0', bone = 24817, pos = vector3(-0.08, 0.44, 0.0), rot = vector3(180.0, 90.0, 0.0),
    key = 194, keyName = '~INPUT_FRONTEND_RRIGHT~', -- Backspace, B on a controller: puts it away. Change keyName with it
    place = 47, placeName = '~INPUT_DETONATE~',      -- G, in a home of rsg-housing: put the plushie on show there
    view = 40.0,                                    -- metres: players farther away do not see it
}

Config.Blip = { sprite = 740, colour = 27, scale = 0.8 } -- everybody sees it. false for none
Config.BlipOwner = '%s (%s)' -- name on the map once it has an owner: the business, then the owner. false leaves the owner out

Config.LogRows = 30          -- lines of history on the page
Config.LogKeepDays = 30
Config.Ace = 'rsg.admin'
Config.TestCommand = 'arcade' -- staff: toys, break, popular or release (false for none)

-- Discord (channel arcade of rsg-core)
Config.LogOwner = true       -- buying, selling, cabinets, decoration and team
Config.LogDoors = true       -- the owner locks or unlocks the office or the basement
Config.LogMoney = true       -- the safe
Config.LogRare = true        -- rare plushies
Config.LogRecords = true     -- a new best score at the strength test
Config.LogAdmin = true
