-- CONFIG
-- =========================================================
-- Every field is independent. Nothing here turns anything else off.
local CFG = {
    -- ---------- TARGETS ----------
    -- The circuit, in the order it runs. Empty means the species for your
    -- level, alone.
    Targets            = {},

    -- ---------- MAGNET ----------
    Magnet             = true,
    -- Every loaded one of the quest species goes in the pile, however far it
    -- is, and one that spawns while the pile is being hit joins it at once.
    -- The pile sits at the middle of the camp's spawn points: the one spot
    -- where the farthest pull is shortest, so every one stays in its area.
    PullAll            = true,
    -- How far one can be pulled from where it spawned and still take damage.
    -- Nobody publishes the game's number; the hubs pull within 250-350. A camp
    -- wider than this (Port Town) is piled one side at a time. LearnLeash
    -- lowers it per species when a pulled one stops taking damage further out
    -- than others that still do. OFF by default (user, 2026-09-30: "with it
    -- off the pile holds"): it only ever lowers, and a hit that never reached
    -- the back of the pile looked exactly like a limit -- the camp was then
    -- split into sides and piled a few at a time.
    MaxPull            = 300,
    LearnLeash         = false,
    GrabRadius         = 300,    -- PullAll off: spawned this close to the camp = pulled
    GrabMax            = 30,     -- most enemies in one pile
    PileSpread         = 3,      -- the pile is a ring this wide, not one point
    -- Other species on your circuit that spawn IN THIS CAMP go in the pile
    -- too: free kills, and the hit call names them anyway. Only the quest
    -- species counts for the quest.
    PullOthers         = true,
    OthersRadius       = 100,    -- "in this camp" = spawned this close to the pile
    -- An enemy held in the pile and hit this long with no HP change is out
    -- of its own area (or not yours to move). It goes back where it came from
    -- and is left alone for thirty seconds.
    PutBackAfter       = 3,

    -- ---------- WHERE YOU HANG ----------
    -- "auto": high over the pile when the hit reaches from there (remote hit,
    -- fruit skills), close beside it when it does not (keys, melee skills).
    -- "fixed": one spot, whatever is firing.
    HeightMode         = "auto",
    -- On: never down to the close spot -- every attack is fired from HeightSafe
    -- over the highest enemy in the pile. What cannot reach from there (a
    -- sword swing, a short melee skill) will show up as MISSED / nothing landed.
    StayHigh           = true,
    HeightSafe         = 20,
    HeightMelee        = 3,
    MeleeDistance      = 5,      -- close = this far out to the side, pile in front
    HeightFixed        = 12,
    SideFixed          = 0,

    -- ---------- M1 ----------
    -- HOW an M1 lands is never a setting (user, 2026-11-26: "it should be
    -- locked how it lands a hit"): each weapon's own ways are tried against
    -- the pile and the first that takes HP off is kept (M1: THREE WAYS TO
    -- LAND IT); a weapon with none hands its M1 to one that has (THE RHYTHM).
    M1Every            = 0.06,   -- seconds between M1s (user, 2026-10-05: 0.06)
    HitRange           = 60,     -- the remote hit names enemies this close

    -- ---------- RHYTHM (when M1 AND skills are on) ----------
    StartWith          = "Skills", -- "Skills" | "M1"
    M1Between          = 4,      -- M1 swings between skills; 0 = skills whenever ready
    CastWait           = 0.45,   -- after a skill, before the next action
    EquipWait          = 0.12,   -- after a weapon swap, before using it
    -- Skills and clicks fire where the cursor points. On: while the pile is
    -- being hit, the camera is turned every frame so the line through YOUR
    -- cursor -- wherever it is -- goes through the pile. The cursor stays free.
    AimSkills          = true,
    -- On: your camera and cursor are never moved. The aim is put on the
    -- camera only in the part of a frame that is never drawn, right when the
    -- key is read, and your view is back before the frame is drawn.
    -- Off: the view itself turns so the pile is under your cursor.
    AimHidden          = true,
    -- SILENT AIM (user, 2026-10-04: "my mouse should be totally ignored"):
    -- while a skill or an aimed M1 is fired by this script, the game is told
    -- the mouse points AT the target - Mouse.Hit / Target / X / Y / UnitRay.
    -- Hooked only while casting, let go 3 s after; your own clicks never.
    SilentAim          = true,
    CamDistance        = 30,     -- the camera this far from the pile
    CamPitch           = 55,     -- looking down at most this steeply (degrees)

    -- ---------- WEAPONS ----------
    -- [tool name] = { use, M1, Z, X, C, V, F, hold = { Z = seconds, ... } }
    -- Filled from your backpack. Everything off except, on the very first
    -- load, M1 of whatever is in your hand.
    Weapons            = {},
    WeaponOrder        = {},
    -- EVERY WEAPON YOU CARRY: no Attack-page setup - M1 as M1Weapon picks, the
    -- AutoKeys of every weapon you carry. OFF by default (user, 2026-10-05: it
    -- was for the volcano, and two M1s do that now - Hallow Scythe on the
    -- golems, Skull Guitar on the vents). Off: the Attack page's own choices.
    AutoAttack         = false,
    -- WHICH WEAPON SWINGS M1, in every fight (user, 2026-10-05: "I picked the
    -- sword, it still swings the fighting style"). "" = auto: a sword first,
    -- then a fighting style, the fruit, a gun. A name = that one, always.
    M1Weapon           = "",
    AutoKeys           = { Z = true, X = true, C = true, V = false },
    -- FROM YOUR INVENTORY: every carried skill cooling = the next sword or gun
    -- in your inventory is put in your hands (CommF_ "LoadItem" - no menu)
    -- and its skills fired. What you carried goes back when the farm stops.
    InvSwap            = true,
    InvSwapGap         = 1.5,        -- seconds between two loads, at least
    InvSkip            = {},         -- [name] = true: never loaded
    -- THE PANEL'S SIZE (R3, owner 2026-11-22: "it covers a big chunk of the
    -- screen"). Scale: the whole panel zoomed, 0.6 - 1.0. Height: the page
    -- cropped, in unscaled px; 0 = the full height. Both go through the
    -- settings lock and over a hop like any other setting.
    PanelScale         = 1.0,
    PanelHeight        = 0,
    -- THE MASTERY FARM (user, 2026-10-07: Dragonstorm to 500 for Draco v4,
    -- Dragonheart already done). A weapon named here is the ONLY one that
    -- hurts anything, in every fight: its M1 and its AutoKeys (a key not
    -- unlocked yet never fires and is left alone). Nothing else swings,
    -- nothing is loaded from the inventory - a kill another weapon helps
    -- with shares the mastery. Not carried = loaded from your inventory.
    -- The farm stops when it reaches MasteryStop (0 = never). "" = off.
    MasteryWeapon      = "",
    MasteryStop        = 500,
    -- FIGHT WITH (Plan 2 R2, 2026-11-22: "Random with Dragon Talon" could not
    -- be had - the default sword, a mastery pick, an M1 picker and the weapon
    -- order all decided). ONE wheel per mode: [mode id] = a weapon name, and
    -- that weapon alone fights there, M1 and its lit moves; no other setting
    -- can change it. Missing = "MIX" = every other setting as before. A weapon
    -- not carried = the mix, said once. FightGoal[mode] = true: back to MIX
    -- when that weapon reaches MasteryStop.
    FightWith          = {},
    FightGoal          = {},
    -- A GUN'S M1 (user, 2026-10-07: "for the gun to work best it should hold
    -- down"). On: a gun that fires while held (Dragonstorm) gets the button
    -- HELD like a player - the game's own fire loop, every shot silently aimed
    -- at one enemy until it dies. The game caps it: 12.5 shots/s, 3 s of heat,
    -- then 1 s locked. Off: a click per M1 (3 shots).
    GunHold            = true,
    -- PAST THE HEAT: the game's own shot (its validator kept in step), called
    -- every GunFastEvery seconds - no heat, no lockout. What the public hubs
    -- do; the wiki says long gun M1 streams get kills marked suspicious.
    -- OFF by default.
    GunFast            = false,
    GunFastEvery       = 0.08,       -- seconds a shot (0.08 = the gun's own speed)

    -- ---------- RACE V3 / V4 (user, 2026-10-12) ----------
    -- Both ON by default, while the script works: any mode running, or PvP
    -- (loaded and idle = nothing fires; user, 2026-10-12).
    -- V4 (Y) the moment its meter (Character.RaceEnergy) is full. V3 (T) by
    -- the user's clock - it cools about 29-30 s: from the moment it is SEEN
    -- going on, nothing for RaceV3Wait s, then a T every RaceV3Every s until
    -- it is seen going on again. While V4 is on (RaceTransformed) the farm's
    -- fights use EVERY weapon you carry (the V4 gear: "MAX STATS"), not the
    -- Attack page's setup - that is for when you are not transformed.
    RaceV4             = true,
    RaceAll            = true,   -- every weapon while V4 is on
    RaceM1Burst        = 4,      -- in V4: M1s of one weapon before the next one's turn
    RaceV3             = true,
    RaceV3Wait         = 28,     -- seconds of nothing after V3 went on
    RaceV3Every        = 0.5,    -- then a T this often until it goes on again

    -- ---------- TRAVEL ----------
    TravelSpeed        = 330,    -- studs/s. The public hubs all settled on 330.
    InstantHop         = 150,    -- shorter than this: one write, no flight

    -- ---------- RAID MODE ----------
    -- Species and quests forgotten: every living enemy, any kind, within
    -- RaidRadius of the newest raid island (of you, outside a raid) goes in
    -- one pile. Observation is not pressed (raids switch it off).
    -- THE CIRCUIT FARM (the Targets page): a mode like the others, with its
    -- own Off (user, 2026-10-12: "loaded and doing nothing" must be possible).
    -- Off by default: no mode = Start does nothing, nothing runs.
    Circuit            = false,
    -- QUESTS BY YOUR LEVEL (Circuit page): the best quest your level allows in
    -- this sea, asked for from where you stand, its species killed, the next
    -- one. Your Targets wait meanwhile. For leveling a new account.
    Quests             = false,
    -- A quest is asked for from where you stand when its giver is this close
    -- (user, 2026-11-25: "it can take the quest from anywhere on that
    -- island"). Farther: the flight goes to the species' camp, and asks from
    -- there. Refused from afar: to the giver, and asked again there.
    QuestAskFrom       = 1500,
    -- MY LIST takes quests too: the species being fought, its best quest
    -- your level allows, taken and retaken (user, 2026-11-25).
    ListQuests         = true,
    RaidMode           = false,
    RaidRadius         = 450,    -- the public raid scripts' "on this island"
    -- STALE ISLANDS (user, 2026-10-10: the raid over and back at the Castle
    -- on the Sea, it flew off to the raid's islands). An island marker
    -- counts within RaidReach of you (the public hubs: 2500), a farther one
    -- only while the raid timer is up. Outside a raid nothing is fought and
    -- you stay where you are (the loop's own steps excepted).
    RaidReach          = 2500,
    -- THE STUCK FIGHT (user, 2026-10-10: the last island's last enemies
    -- "stuck, not killing"): no kill and no HP off any enemy within
    -- RaidStuckReach of the island for RaidStuckSecs = relocate - the
    -- nearest one fought where it stands from a new spot (over it, then
    -- round it), its skip forgotten; again while it lasts.
    RaidStuckSecs      = 12,
    RaidStuckReach     = 1500,
    -- THE LOOP (user, 2026-10-10): the raid over - a RaidChip chip from the
    -- Mysterious Scientist for your cheapest STORED fruit worth at most
    -- RaidFruitMax (loaded into the backpack, never your hand; none = his
    -- $100,000 way, every 2 h), the raid button pressed, the raid again.
    -- Anything that fails = you stay where you are, tried again later.
    RaidLoop           = true,
    RaidChip           = "Flame",    -- Flame Ice Quake Light Dark Spider Magma Buddha Sand
    RaidFruitMax       = 200000,     -- Beli: the common fruits (Rocket .. Spike)

    -- ---------- RANDOM MODE ----------
    -- Quests forgotten: every living enemy within RandomRadius of you -- at
    -- the Castle on the Sea, of the pirate raid's area -- and EVERY one of
    -- them damaged. Pulled only within its pull limit (a far or diagonal one
    -- gets its own pile after); one that takes no damage when pulled is fought
    -- where it stands, from close if high does not hurt it.
    RandomMode         = false,
    RandomRadius       = 750,

    -- ---------- THE HUNT ----------
    -- ONE hunt at a time, the one you switch on; it does only that, then the
    -- next server. Nothing picks for you.
    Hunt               = false,
    HuntKind           = "elite",    -- "elite" | "fruit" | "berry" | "recipe" | "sword" | "flower" | "ember" | "halloween" | "prehistoric"
                                     -- | "mirage" | "dealer" | "mchest" | "gear" (the four Mirage hunts)
                                     -- | "seaevents" | "sail" (Sea travel: the boat only)
                                     -- | "boss" (one boss, CFG.HuntBoss: a boss's live card)
    -- THE BOSS HUNT (user, 2026-11-25): the one boss a Home card was tapped
    -- for - fought where the game has it, then back to the mode you had.
    -- Never hops; never the raid.
    HuntBoss           = "",
    -- FRUIT HUNT: fruits on the ground, grabbed and STORED, never eaten.
    -- Worth it = the game's own price at least this (0 = any). Player drops
    -- are mostly trades (dropped and picked up within a second): off =
    -- server spawns only.
    FruitMinPrice      = 0,
    -- THE FRUIT MENU (user, 2026-11-07: "a standard limit, then except these
    -- fruits ... both ... it's like a menu card"): [fruit] = "take" (taken
    -- under the limit too), "skip" (never, over it or not); no mark = the
    -- limit decides.
    FruitMenu          = {},
    FruitPlayerDrops   = false,
    -- A spawn whose fruit cannot be read on the ground ("Fruit ", no mesh
    -- name, its look not learned yet): on = gone for whatever the minimum
    -- price. Off since 2026-10-24 (user: "I set 2.6 million and it still
    -- goes for every fruit") - a spawn is named from its look now, and one
    -- still unnamed is left when the minimum is above 0.
    FruitUnknownSpawn  = false,
    -- THE WAY THERE (user, 2026-10-24: "go through the portals rather than
    -- flying long distance"): the game's own portals (requestEntrance - the
    -- Castle on the Sea, the Mansion, Hydra Island in the Third Sea) when one
    -- lands you nearer the fruit and saves at least 5 s of flying.
    FruitPortals       = true,
    -- THE HOME BUTTON on a long trip (user, 2026-10-25: "my home point is the
    -- Castle on the Sea - click Home when that is shorter"): planned with the
    -- pads (ROUTES) when your Home Point is in this sea.
    TravelHome         = true,
    -- EVERY LONG TRIP the shortest way (user, 2026-10-31: "any type of
    -- traveling through the script goes through the portals and the
    -- shortest path" - Tiki to Hydra = Tiki pad, Castle, Hydra pad, not a
    -- 22k flight). Off = only the fruit hunt routes (FruitPortals).
    TravelRoutes       = true,
    -- A DOOR ASKED FROM WHERE YOU STAND (2026-11-13): the game's doors (the
    -- Castle's Mansion and Hydra portals, the Cursed Ship's door) answer a
    -- question - "requestEntrance" - with the spot to go to. On = that
    -- question is asked from wherever you are first (no flight to the door);
    -- a server that does not answer from there = flown to the door and
    -- asked there, and the far ask left 6 h. Off = always at the door.
    TravelFar          = true,
    -- WHERE A PICKED FRUIT GOES (user, 2026-10-12: "collect the fruits in the
    -- backpack, don't store them - the fruit hunt is for raid chips"). Off =
    -- kept in your backpack (the raid loop spends a carried fruit first); on
    -- = stored at once.
    FruitStore         = false,
    -- A fruit in the backpack, not stored, is lost when you leave the server:
    -- on = every one is stored just before a hop (the raid loop can still
    -- load it back for a chip). Off = it is left behind.
    FruitStoreOnHop    = true,
    -- YOUR STORAGE IS FULL OF IT (2026-11-13): with "store at once" on, a
    -- fruit you already hold as many of as your storage takes (the game's
    -- FruitCap - 3 with two Fruit Storage passes) cannot be stored: on = it
    -- is left where it lies, and the hunt says so. One too good to lose is
    -- still taken and held safe. Off = taken anyway.
    FruitSkipFull      = true,
    -- A SPAWN STILL LOADING (2026-11-13): its parts are still streaming in,
    -- so it has no name yet. The hunt waits this many seconds for it to be
    -- named before it decides (take / leave / "unknown spawn").
    FruitLoadWait      = 8,
    -- A FRUIT TOO GOOD TO LOSE (user, 2026-10-25: a Control and a second
    -- Dough picked with no storage slot free - a hop would have left them
    -- behind). Worth at least this on the TRADING MARKET (P.TRADE_VALUES, a
    -- physical fruit's value - not the game's Beli): stored at once,
    -- whatever "Store it at once" says; when it cannot be (no +1 Fruit
    -- Storage, one of it already stored) you are taken to a safe zone and
    -- held there - no hop, no hunt - until it leaves your backpack (traded to
    -- your other account, given away, stored by you) or you press Stop.
    -- 0 = off.
    FruitKeepValue     = 20000000,
    -- BERRY HUNT: the Haki colors. The Barista turns berries into Aura
    -- colors: Snow White 10 White Cloud, Winter Sky 15 Pink Pig, Pure Red 15
    -- Red Cherry (Legendary, + 7,500 fragments each). At most 4 in a server,
    -- a new one every 15 min, gone after an hour, anyone can take one. Only
    -- the ones switched on here are flown to.
    BerryWant          = {
        ["Pink Pig Berry"] = true, ["White Cloud Berry"] = true, ["Red Cherry Berry"] = true,
        ["Blue Icicle Berry"] = true, ["Green Toad Berry"] = true, ["Orange Berry"] = true,
        ["Purple Jelly Berry"] = true, ["Yellow Star Berry"] = true,
    },
    -- AURA RECIPE HUNT: the Barista Cousin (Second and Third Sea) teaches
    -- ONE recipe per server. The ones switched on here are learned when he
    -- teaches them; anything else = the next server. A recipe learned is
    -- switched off by itself. Needs Aura stage 5 ("Iron Man" title).
    RecipeWant         = {
        ["Winter Sky"] = true, ["Snow White"] = true, ["Pure Red"] = true,
    },
    -- LEGENDARY SWORD HUNT (Second Sea, user 2026-10-11): the Legendary
    -- Sword Dealer's three swords for True Triple Katana, $2,000,000 each.
    -- Renamed in Update 24: Shisui = Shizu, Saddi = Saishi, Wando = Oroshi.
    -- One bought (or already yours) goes off by itself.
    SwordWant          = { Shizu = true, Saishi = true, Oroshi = true },
    -- FIRE FLOWER HUNT (Draco V2, Third Sea): Forest + Mythological Pirates
    -- killed one at a time where they stand (no magnet), the flower picked
    -- the moment it lies there, then the next server. None this long after
    -- the FIRST kill in a server (not the join): the next server.
    FlowerGiveUp       = 2.5,        -- minutes, from the first kill (respawn waits count)
    -- BLAZE EMBER HUNT (Third Sea): the Dragon Hunter's quests on Hydra
    -- Island, over and over - 3 Hydra Enforcers / 3 Venomous Assailants /
    -- 10 trees - and the 3 embers each one drops. Needs Dragon Talon 500
    -- mastery + the Dojo's Yellow Belt.
    EmberStopAt        = 99,         -- stop with this many (99 = the most you can hold)
    EmberTreeMax       = 120,        -- trees taller than this are never tried (the two giants)
    -- HALLOWEEN HUNT (2026-10-31 .. 11-15, every sea): the Jack-o'-lanterns
    -- smashed with your fighting style, what jumps out of them killed, and
    -- at every Harvest Moon (XX:00, 10 min) the Halloween doors knocked.
    HalloweenPumpkins  = true,
    HalloweenRareFirst = true,       -- a rare pumpkin (the Cursed Pumpkin Seed) first, from anywhere
    -- (user, 2026-11-13: "I want the Cursed Pumpkin Seeds - only that pumpkin")
    HalloweenRareOnly  = false,      -- ONLY the rare one: the ordinary pumpkins are left; none here = the next server
    HalloweenDoors     = true,       -- knock at the Harvest Moon; the game's teleport there accepted
    HalloweenBoss      = true,       -- a hellfire door: through its portal to the Hell Rider
    -- (user, 2026-11-13: "many conversations - you have to tap or select an option to end it")
    HalloweenTalk      = true,       -- a door's conversation: tapped through, the SAFE option picked
    -- (user, 2026-11-14: "the cloud runs around, hit it 3 times - my character stands still";
    --  "a magnet, or go through all of the candies")
    HalloweenChase     = true,       -- the ghost that stole your treat: followed and hit until it drops it
    HalloweenCandy     = true,       -- candy lying on the floor: walked through, every piece
    HalloweenReturn    = true,       -- the moon over: the game's teleport back accepted
    HalloweenTour      = true,       -- every pumpkin here smashed: the next server (off = wait for them)
    HalloweenWatch     = false,      -- RECORD what you smash by hand (watch only - touches nothing)
    -- PREHISTORIC HUNT (Third Sea): a boat bought at Tiki Outpost's BACK boat
    -- dealer and driven west into Sea Danger 6 until the island comes. None
    -- by SeaSearchTo = the next server. The island up = the hunt's job done;
    -- the Volcano event switch (below) does the event.
    SeaBoat            = "Beast Hunter",
    SeaSpeed           = 300,        -- studs/s, 250-350 (the boat sails ~140 by itself)
    -- THE SEARCH, auto (user, 2026-10-06): out to SeaSearchTo m from Tiki; no
    -- island = a SeaTurnBack-degree turn to the LEFT and SeaLeg2 m more (as
    -- sailed); still none = the next server. The island mostly came late.
    -- (user, 2026-10-10: 17,000 out, 7,000 after the turn)
    SeaSearchTo        = 17000,      -- meters from Tiki: the first leg ends here
    SeaTurnBack        = 120,        -- degrees left at the end of it
    SeaLeg2            = 7000,       -- meters sailed after the turn (0 = the next server at once)
    -- THE SERVER'S CLOCK (user, 2026-10-06): the legs are the plan; this is
    -- the safety cap - whatever goes wrong (back at Tiki, a boat that will
    -- not come, stuck in a loop), no island this many minutes after the hunt
    -- started in this server = the next server. The island up = the clock no
    -- longer counts (the event, the loot, then the hop). 0 = off.
    SeaSearchMinutes   = 21,
    -- THE VOLCANIC MAGNET first (user, 2026-10-06): in your inventory = sail;
    -- not = crafted (15 Blaze Ember + 10 Scrap Metal at the Dragon Hunter),
    -- the materials farmed first when short. The 21 min start at the sail.
    SeaMagnet          = true,
    -- The compass meter in studs, counted from the Tiki boat dealer (user's
    -- compass, 2026-10-04: Danger 6 ~2,600 m = 26.3k studs; the Prehistoric
    -- came ~5,000 m = 50k studs). The panel shows both.
    SeaStudsPerM       = 10,
    -- AUTO STEERING (user, 2026-10-06: not a straight line - "left a little,
    -- then right, then straight"). Every SeaTurnEvery..2x seconds, at random:
    -- left, right or straight on; a turn is SeaTurnMax/2..SeaTurnMax degrees
    -- from where it heads now, never more than 45 off west.
    SeaTurnEvery       = 60,         -- seconds (random up to twice this)
    SeaTurnMax         = 20,         -- degrees a turn, at most (half of it at least)
    -- WHO STEERS. "manual" (user, 2026-10-04: the spawn wants time on the sea,
    -- so you keep the boat where you want): your keys at the wheel - A / D
    -- (or the arrows) turn, W goes (and keeps going), S stops - at SeaSpeed;
    -- never the next server by distance. "auto": west, the heading wandering,
    -- the next server at SeaSearchTo. SEA TRAVEL (the Hunt page; user,
    -- 2026-10-10: "just the boat fast" - for the Leviathan, no island wanted)
    -- is always your keys, never an island, never the next server.
    SeaSteer           = "manual",
    SeaTurnRate        = 60,         -- degrees a second while A / D is held
    -- THE MIRAGE: FOUR HUNTS, each its own switch on the Hunt page (user,
    -- 2026-10-07: "the hunts separated"). A Mirage already up = straight to
    -- the job; none = the same boat and search first.
    --   "mirage"  onto the Mirage - nothing else
    --   "dealer"  in front of the Advanced Fruit Dealer, his shop open
    --   "mchest"  every chest on it, nearest first
    --   "gear"    the Blue Gear: your turn at the moon (a high point, face it,
    --             T - never the script's), the gear picked the moment it shows
    -- Each done = the character is yours and the farm stops, on the Mirage.
    -- Which Mirage the GEAR hunt stops for (it lives 15 min; the gear needs
    -- night; the other three take every one):
    --   "any" every one  ·  "night" one that sees night  ·  "full" a full-moon night
    MirageNeed         = "night",
    -- Which of the four the Mirage row runs when it is switched on (panel,
    -- 2026-10-11: one Mirage mode, its page picks the job) - kept while the
    -- Mirage is off: "mirage" / "dealer" / "mchest" / "gear".
    MirageJob          = "mirage",
    -- SEA EVENTS HUNT (user, 2026-10-09; Third Sea): the same boat ALWAYS
    -- travelling, steered as the Prehistoric and Mirage hunts steer it
    -- (SeaSteer: your keys, or auto - which never ends; user, 2026-10-12: "it
    -- should always travel ... no staying in one place"), and what comes is
    -- FOUGHT or FLED, each its own switch. Ship raids (the pirate brigades,
    -- the Fish Boat and its crew, the haunted ships) are ALWAYS fled - slow,
    -- and they break the boat. The Leviathan: its own switch (LeviFight,
    -- below). Never the next server.
    SeaEvFight         = { ["Sea Beast"] = true, ["Rumbling Waters"] = true, Terrorshark = true,
        Piranha = true, Shark = false },
    -- Every carried weapon fires these at a sea event (the Attack page is for
    -- the normal farm), each the INSTANT it is ready (user, 2026-10-09). NO M1
    -- at a sea event (user, 2026-10-09: an untransformed M1 does nothing to
    -- one - never, not even to test) - only Kitsune's, in Kitsune form.
    -- V is never fired on a transformation fruit (Kitsune's V transforms) -
    -- on everything else it is (Dragon Talon's V).
    SeaEvKeys          = { Z = true, X = true, C = true, V = true, F = true },
    -- DODGING (user, 2026-10-09: "not held on a position to take attacks"):
    -- round a Terrorshark / Piranha / Shark all the time, the direction
    -- changing, the aim locked on it; up DodgeUp the moment it starts an
    -- attack, charges at you or leaps, back down after DodgeTime.
    SeaDodge           = true,
    DodgeRadius        = 30,         -- studs round a Piranha / Shark (and the Leviathan's part)
    DodgeSpeed         = 50,         -- studs/s along that circle
    DodgeUp            = 40,         -- studs up when it attacks
    DodgeTime          = 1.0,        -- seconds up
    -- DODGING PER ATTACKER (user, 2026-10-12: "the dodge should work according
    -- to the attacker - sea beasts are big, dodge more aggressively"): a Sea
    -- Beast (each of Rumbling Waters' three too) and a Terrorshark are circled
    -- at their own speed, the distance kept between their Min and Max (a new
    -- one at random each time the direction flips). Rumbling Waters: the other
    -- two beasts are kept out of the circle.
    BeastDodgeSpeed    = 350,        -- studs/s round a Sea Beast
    BeastDodgeMin      = 40,         -- studs off it (flat), at least
    BeastDodgeMax      = 60,         -- ... at most
    SharkDodgeSpeed    = 350,        -- studs/s round a Terrorshark
    SharkDodgeMin      = 40,
    SharkDodgeMax      = 60,
    BeastHeight        = 90,         -- over the sea while a Sea Beast is fought
    FishHeight         = 30,         -- over a Terrorshark / Piranha / Shark
    BoatLift           = 150,        -- the boat held this high while you fight (0 = left on the water)
    FleeTo             = 1500,       -- a ship raid this near the boat: sailed away until it is this far
    -- THE COUNT (the Spy: after a Frozen Dimension, 20 or more KILLED sea
    -- events before he takes fragments again - the wiki). Kept across joins.
    SeaEvGoal          = 20,
    SeaEvStopAtGoal    = false,      -- on: the hunt stops the moment the count reaches the goal
    -- THE LOADOUT AT SEA (user, 2026-10-09: stats in fruit + melee, Kitsune +
    -- Dragon Talon). "auto": Kitsune FORM first (V pressed for you), its M1
    -- tested on each kind of target (Sea Beasts / Terrorshark-Piranha-Shark):
    -- it hurts that kind = stay in form for it; it does not = untransformed
    -- Kitsune + your fighting style. Re-tested every 5th target. "form" /
    -- "base" force one.
    SeaEvForm          = "auto",
    SeaEvTrial         = 20,         -- seconds in form, at most, for the test
    -- The weapons that fight at sea out of form (your points: fruit + melee).
    SeaEvWeapons       = { ["Blox Fruit"] = true, Melee = true, Sword = false, Gun = false },
    -- THE LEVIATHAN (user, 2026-10-09): its own switch. ON = only the
    -- Leviathan (switch it on inside the Frozen Dimension - it starts the
    -- run): its segments first, the head LAST, fought like a Sea Beast
    -- (every ready key, no M1 out of Kitsune form, round it, the water a
    -- floor), its attacks dodged off the game's own warnings; each segment
    -- until your share (the reward needs 8% of the damage on each); its
    -- heart = the character is yours. No boat is touched.
    LeviFight          = false,
    LeviHeight         = 75,         -- over the part being hit (the hubs: 75)
    LeviShare          = 15,         -- % of a segment's HP before the next (others' hits count in it)

    -- ---------- THE VOLCANO EVENT ----------
    -- Its own switch, any mode: whenever a Prehistoric Island is up in this
    -- server - flown to, started at the relic, the vents closed (the volcano's
    -- pressure points), the Lava Golems killed, then the bones and the egg.
    Volcano            = false,
    -- The keys fired at a vent, every carried weapon's (fruit, melee, sword,
    -- gun). Only moves that break things close one.
    VentKeys           = { Z = true, X = true, C = true, V = false },
    VentDistance       = 12,
    -- THE CRATER (user, 2026-10-06: arriving, the character went to the
    -- island's middle - the volcano - touched the lava and died). Flights on
    -- the island go ROUND this disc (studs from the volcano's middle), never
    -- across it; with only the far marker, the island's edge on your side.
    VolcanoKeepOut     = 220,
    -- THE GOLEM WEAPON (user, 2026-10-06: Cursed Dual Katana hits 4100+ a
    -- swing, Hallow Scythe 3755): its M1 on the Lava Golems. Carried or in
    -- your inventory = loaded at the event and kept. "" = the Attack page's
    -- "M1 with" pick.
    GolemWeapon        = "Cursed Dual Katana",
    -- THE GUN M1 AT THE VENTS (user, 2026-10-04; the wiki: Skull Guitar's M1
    -- has Destructible Physics and a short cooldown, "can be used on the
    -- pressure points"; Bazooka and Cannon too). Carried or in your inventory
    -- = loaded and fired at the vent, stood still, before any skill. Skull
    -- Guitar: its own remote ("TAP", the vent) - no mouse. Its M1 costs 20
    -- energy: under that, the skills until it is back.
    VentGuitar         = true,
    -- THE LOOP (user, 2026-10-05): the Prehistoric hunt runs the event itself
    -- (the relic held, E as a fallback), and when it is over and the bones +
    -- the egg are picked: "hop" = the next server, the hunt goes on there;
    -- "again" = the event again on this island (the wiki: no cooldown).
    VolcanoAfter       = "hop",
    -- AFTER THE LOOT (user, 2026-10-07: bones + an egg lost - the loop left
    -- the server ~3 s after the last bone). A pick counts only when the
    -- game's own count goes up; then the hunt stays this many seconds after
    -- the last pick before the next server, so the game saves it. The next
    -- server checks the count the last one said - less = the hunt stops.
    -- (user, 2026-10-10: 20 s, the inventory checked, then home)
    LootStay           = 20,
    -- THE PICKS, slowly (user, 2026-10-10: bones taken "at light speed"; the
    -- egg goes into the inventory by a ~3 s animation - leave before it ends
    -- and it is not yours). Each bone: BoneMin..BoneMax s (random) stood on
    -- it. The egg: stood still EggStay s after E, whatever the count says.
    BoneMin            = 0.5,
    BoneMax            = 1.0,
    EggStay            = 4,
    -- HOME BY RESPAWN (user, 2026-10-10): the stay over, the character is
    -- reset - the game puts you back at your spawn (Tiki Outpost, where the
    -- sail began), never a flight. No new character in RespawnWait s = the
    -- next server from where you stand. Never with the God's Chalice on you.
    RespawnHome        = true,
    RespawnWait        = 20,
    VentM1Every        = 0.3,        -- seconds between shots
    VentM1Time         = 3,          -- seconds of shots at one vent per turn         -- stand this far out from a vent (and 8 up), aiming at it
    -- Magnet on: every golem is held this far from the relic (away from the
    -- volcano) while the vents are closed - a held golem cannot hit the relic.
    -- Magnet off: golems before vents, fought where they stand.
    GolemCage          = 60,
    GolemLift          = 60,         -- ...and held this high over the relic (up in the air)
    -- THE PRIORITY (user, 2026-10-04: lost on the relic's health). A golem
    -- that is NOT held goes first - it is the one hurting the relic - unless
    -- the pressure is over PressureMax while the relic is still over
    -- RelicMin. Held golems are killed whenever no vent is open.
    RelicMin           = 90,         -- percent
    PressureMax        = 70,         -- percent
    VolcanoLoot        = true,       -- after a win: the bones, then the egg
    -- ELITE PIRATE HUNT (Third Sea). Diablo, Deandre, Urban (and Tyrant of
    -- the Skies while he is up): one per server, back 8 min 45 s after the
    -- last one died. Only the LAST hit gets the drops -- the God's Chalice
    -- among them. Fought where it stands, never pulled.
    -- THE TEAM a new server asks for before you spawn (every hop): picked
    -- for you. Never switches the team you are already on.
    AutoTeam           = true,
    Team               = "Pirates",  -- "Pirates" | "Marines"
    -- LIGHT MODE: in every server the game's Fast Mode on, its camera shake
    -- and music off (P.lightRun). Off: from the next server, left as they are.
    LightMode          = false, -- opt-in via Settings (never strip user map silently)
    -- Nothing worth doing here: the next server. Off: wait in this one.
    -- With the chalice in your backpack or hand there is no hop at all,
    -- whatever this says.
    HuntHop            = true,
    -- THE GOD'S CHALICE HOLDS YOU (user, 2026-11-13: "I don't need the God's
    -- Chalice any more - at least a button"). On = as before: with it in
    -- your backpack or hand no hunt goes on and no hop is made (leaving or
    -- dying loses it). Off = it is ignored: the hunt goes on, hops and all -
    -- and a chalice you carry is LOST at the next hop.
    ChaliceGuard       = true,
    HopOrder           = "fewest",   -- "fewest" (players first) | "most" | "random"
    -- (user, 2026-10-23) PvP mode on: every hop goes to the busiest servers
    -- (most players first), whatever HopOrder says - the hunts keep theirs.
    PvpHopBusy         = true,
    -- (user, 2026-10-24) ...in regions where YOUR ping is at most this (ms):
    -- measured in every server you are in, kept per region at each hop.
    PvpPingMax         = 150,
    -- The Elite Hunter's quest (the cat at the Castle on the Sea): progress
    -- toward Yama (30), money, EXP. The chalice does not need it.
    EliteQuest         = true,
    EliteLook          = 8,          -- seconds after a join to look before leaving
    HopRevisit         = 10,         -- minutes before a server looked at is tried again
    -- AUTO-REJOIN (2026-12-02): the server dropped you while the farm ran
    -- (lost connection, out of memory, shut down, idle) = back in by itself.
    -- Never after a kick, a ban, the account elsewhere or a version mismatch.
    AutoRejoin         = true,

    -- ---------- THE CIRCUIT (Targets page) ----------
    -- One species alone: its camp empty = wait this long for the respawn.
    RespawnMax         = 45,
    -- A boss on the circuit that is up goes before the rest.
    BossFirst          = true,

    -- ---------- SAFETY ----------
    -- There is no real god mode: health lives on the server. What keeps you
    -- alive is height, a pinned pile, Observation, and this.
    EscapeBelow        = 0.35,
    ReturnAt           = 0.80,
    AutoBuso           = true,
    AutoKen            = true,
    KenEvery           = 300,

    -- ---------- PVP (user, 2026-10-11) ----------
    -- Its own switch on Home. You fight with your own hands; the script keeps
    -- the GAME'S OWN Observation view on (yours is V2: the clean one), your
    -- screen clean, and aims what you fire. On = the farm stops.
    Pvp                = false,
    -- FACTORY (user, 2026-11-27: the factory raid, Second Sea - "stay in one
    -- place, swing faster; where I start it, it keeps swinging"). Its own
    -- mode, over yours like PvP: never moves you; your M1 on every enemy
    -- within FactoryReach studs (the Core first), every FactoryEvery s.
    Factory            = false,
    FactoryReach       = 30,
    FactoryEvery       = 0.06,
    -- AUTO-TAP (user, 2026-11-27: "the click on the event has to be
    -- automated, for the events I picked before"). While your mode runs, an
    -- event ticked here is tapped for you - Home's card, the same hunt - and
    -- when that hunt has nothing left on this server, back to your mode (no
    -- hop). fruit / elite / boss (a raid boss) / mirage / prehistoric /
    -- castle (the pirate raid) / frozen (the Leviathan's dimension).
    AutoTap            = { fruit = false, elite = false, boss = false, mirage = false, prehistoric = false,
        castle = false, frozen = false },
    PvpVision          = true,   -- the game's Ken view is never turned off
    PvpClean           = true,   -- other players' screen effects off (Ghoul / Angel V4, Dark)
    -- (user, 2026-10-23: the Pale Scarf gives "10x vision"; in PvP see that
    -- far or farther whatever you wear) The Ken view's reach held at least
    -- this many studs - the scarf on a maxed Observation is 3,000 x 10.
    PvpFar             = true,
    PvpFarTo           = 50000,
    PvpNoShake         = true,   -- no camera shake
    PvpKenBack         = true,   -- Ken itself (the dodges) back: 2 s after, every 0.5 s
    PvpAim             = true,   -- your skills, fruit M1 and gun land on the player
    PvpRange           = 300,    -- a player farther than this is never picked
    -- (user, 2026-10-12, build .8) WHO: the player nearest your MOUSE on the
    -- screen, within this many pixels of the cursor - the aim assist (the
    -- cursor need not be ON him). Nobody that near: your plain aim.
    PvpCatchPx         = 200,
    PvpMark            = true,   -- him highlighted: red over every effect + a marker over his head
    -- (user, 2026-10-12) EVERY attack - M1 of any weapon, Z X C V F, the fox
    -- form too: your body turned to him from the press, while the key is
    -- held and the move plays, and 0.4 s after.
    PvpFace            = true,
    PvpFaceRange       = 100,    -- face him within this
    -- (user, 2026-10-13: "if he is really fast, because of the animation of
    -- my attack it misses - predict his movement") Aim where he WILL be when
    -- the hit lands: your ping + the move's travel, his run / jump / dash.
    -- OFF (user, 2026-10-14, in game: "with it on I cannot hit him a single
    -- time - always in front, beside, above or below him; off I hit him").
    PvpLead            = false,
    -- (user, 2026-10-24) the lead LEARNED per move from your hits on him
    -- (his HP / his Ken dodges): each move keeps the amount that hits most.
    -- Off = the switch above and Lead strength, one for every move.
    PvpLeadAuto        = true,
    -- (user, 2026-10-14) Which of your attacks the aim takes, PER WEAPON: your
    -- sword's Z is not your fruit's or your fighting style's Z. Off = that
    -- attack goes where YOUR mouse points. Keyed by the game's own label on
    -- the tool (ToolTip); a weapon not listed = every attack aimed.
    PvpAimKeys         = {
        ["Blox Fruit"] = { M1 = true, Z = true,  X = true, C = true, V = true, F = true },
        Melee          = { M1 = true, Z = true,  X = true, C = true, V = true, F = true },
        Sword          = { M1 = true, Z = false, X = true, C = true, V = true, F = true },
        Gun            = { M1 = true, Z = true,  X = true, C = true, V = true, F = true },
    },
    PvpLeadScale       = 1.0,    -- 1 = as measured; less if your hits land ahead of him, more if behind
    PvpSkillSpeed      = 300,    -- studs/s a skill travels (guns: the game's own number)
    PvpStream          = true,   -- your aim sent again every frame while a move plays
    -- (user, 2026-10-13: "Dragonstorm M1 should attack them properly") A ray
    -- gun's shot (Dragonstorm and every single-ray gun) goes straight - no
    -- spread - while you aim it at a player.
    PvpNoSpread        = true,
    PvpDash            = true,
    PvpDashX           = 1.5,    -- your Q dash this many times as fast - and as far (it always lasts 0.3 s)
    -- (user, 2026-10-23) the look only: the dash animation this many times
    -- the game's own speed, and the run animation kept at a normal pace
    -- however fast you run
    PvpDashAnim        = 2.0,
    -- (user, 2026-11-27: "2x air jump - height and animation speed, the way
    -- the dash has them; extend my air jumps") The game's own air jump (Space
    -- in the air) rises PvpJumpX as high, its animation PvpJumpAnim x the
    -- game's speed; its jumps spent, PvpJumpExtra more of yours.
    PvpJump            = true,
    PvpJumpX           = 2.0,
    PvpJumpAnim        = 2.0,
    PvpJumpExtra       = 0,
    PvpLegs            = true,
    -- (user, 2026-10-15: chased down over 300-400 m - "they make their
    -- cooldowns shorter; I want mine 0 or half") Both TESTS, off by default:
    PvpSoruCut         = 0,      -- % of Flash Step's (R) cooldown taken off - your client checks it
    PvpCdTest          = false,  -- skills pressed during their cooldown (the server most likely refuses)
    PvpSpeed           = true,
    PvpSpeedTo         = 112.5,  -- Mink V3 + Kitsune 3 tails + Pilot Helmet

    -- WHICH NEWS THE STRIP SHOWS (user, 2026-11-07): one tick each, on the
    -- Breaking news page. Only what is shown: the news is read all the same.
    NewsShow           = { fruit = true, moon = true, mirage = true, prehistoric = true, kitsune = true,
        frozen = true, elite = true, raid = true, castle = true, server = true, trades = true },
    -- WHICH FRUITS ARE NEWS (user, 2026-11-25): the news's own range, like
    -- the fruit menu's - at least this game price (Beli; 0 = every fruit;
    -- 2.5M = the Mythicals, as before) - and its own marks:
    -- [fruit] = "show" (told under the range too) / "hide" (never told).
    NewsFruitMin       = 2500000,
    NewsFruitMenu      = {},

    Debug              = false,
}

-- THE BUILD (user, 2026-10-07: "did you really push it?"): printed at load,
-- on the panel's title, and in the hop carry - bumped with every change.
local P = { running = false, config = CFG, handsOff = false, build = "Nexus Stella v4.0 (BFF 2026-12-03.1 core + Nexus Extras)" }
_G.BFF = P

-- NEXUS STELLA: all modes & hunts open locally (no key server, no pack locks).
P.packState = function(_) return "open" end
function packState(_) return "open" end
function packLines() return "Nexus Stella - every mode open" end
PACK_OF, OWNER_ONLY, PACKS, PACK_ORDER = {}, {}, {}, {}
-- DIALS (Plan 2 R2): a dial step sets several CFG values at once. A step is
-- { name, set = { Key = value, ... }, line, today = true?, short? }.
P.dials = P.dials or {}   -- every dial the panel builds registers its steps here
function dialStepOf(steps, cfg)
    for i, st in ipairs(steps) do
        local same = true
        for k, v in pairs(st.set) do if cfg[k] ~= v then same = false break end end
        if same then return i end
    end
    return nil
end
function dialApply(steps, i, cfg)
    for k, v in pairs(steps[i].set) do cfg[k] = v end
end
function dialToday(steps)
    for i, st in ipairs(steps) do if st.today then return i end end
    return nil
end
ACCENT = {   -- pack accents: tint, text on tint, accent, soft border (RGB)
    farm = { { 15, 33, 24 }, { 143, 227, 181 }, { 63, 208, 126 }, { 31, 74, 51 } },
    raid = { { 42, 20, 18 }, { 240, 138, 126 }, { 232, 92, 78 }, { 74, 36, 32 } },
    sea = { { 12, 30, 44 }, { 159, 203, 239 }, { 74, 163, 232 }, { 29, 62, 87 } },
    prehistoric = { { 42, 28, 11 }, { 247, 196, 119 }, { 240, 166, 60 }, { 74, 52, 22 } },
    pvp = { { 28, 23, 48 }, { 198, 182, 255 }, { 166, 140, 255 }, { 52, 43, 87 } },
    fruits = { { 42, 16, 36 }, { 242, 166, 207 }, { 224, 85, 154 }, { 74, 31, 61 } },
    none = { { 27, 25, 23 }, { 232, 224, 212 }, { 232, 224, 212 }, { 53, 50, 46 } },
}
-- FIGHT WITH (Plan 2 R2): the pure parts (tools/fightwith_test.py).
-- fw = the wheel's value for a mode ("MIX", nil or a weapon name); carried = the
-- tool names you carry; mixList = whatever MIX means to the caller. A carried
-- name = { name }; a name not carried = mixList and true (say so once).
function fightPick(fw, carried, mixList)
    if fw == nil or fw == "" or fw == "MIX" then return mixList, false end
    for _, n in ipairs(carried) do
        if n == fw then return { fw }, false end
    end
    return mixList, true
end
-- The mastery goal is reached (a mastery read and the stop value; 0 = never).
function fightGoalDone(mastery, stop)
    return type(mastery) == "number" and type(stop) == "number" and stop > 0 and mastery >= stop
end
-- Home's Attack row and the kit's "Fights with" rows.
function fightLabel(single)
    if single then return tostring(single) .. " only" end
    return "Mix"
end

-- PANEL SIZE (R3, pure: tools/panelsize_test.py). The panel scales (UIScale,
-- 0.6 - 1.0, top-right pinned) and crops (height from the header plus three
-- rows up to full); these keep every value in range, whatever a settings file
-- or a hop carried in.
PANEL_BASE_W, PANEL_MIN_H, PANEL_SCALE_MIN = 342, 250, 0.6
function panelScaleClamp(s)
    if type(s) ~= "number" or s ~= s then return 1 end
    return math.max(PANEL_SCALE_MIN, math.min(1, s))
end
-- h: the saved crop (0 / nothing / too tall = full); full: the full height.
function panelHeightClamp(h, full, minH)
    if type(full) ~= "number" or full <= 0 then full = PANEL_MIN_H end
    minH = math.min(type(minH) == "number" and minH or PANEL_MIN_H, full)
    if type(h) ~= "number" or h ~= h or h <= 0 or h >= full then return full end
    return math.max(minH, h)
end
-- The bottom-right grip moves the panel's bottom edge on screen: the panel is
-- pinned at the top right, so only the vertical drag counts. curH = the
-- unscaled height now; dy = px the pointer moved down since the press.
function panelScaleDrag(startScale, curH, dy)
    local s = panelScaleClamp(startScale)
    if type(curH) ~= "number" or curH <= 0 or type(dy) ~= "number" then return s end
    return panelScaleClamp(s + dy / curH)
end
-- The bottom-edge grip: the height follows the pointer (dy is screen px).
function panelHeightDrag(startH, dy, scale, full, minH)
    if type(dy) ~= "number" then dy = 0 end
    -- (a drag past zero must land on the minimum, not read as 0 = full)
    local h = math.max(type(minH) == "number" and minH or PANEL_MIN_H, startH + dy / panelScaleClamp(scale))
    return panelHeightClamp(h, full, minH)
end
-- Right edge rx and top ty of the scaled panel (w x h on screen) in a
-- viewport vw x vh: the nearest place where it is all on screen (top-left
-- wins when it is bigger than the screen).
function panelKeepOnScreen(rx, ty, w, h, vw, vh)
    local x = math.min(vw, math.max(rx, math.min(w, vw)))
    local y = math.max(0, math.min(ty, vh - h))
    return x, y
end
-- LIVE CARD (R3 Task 1c, pure: tools/livecard_test.py). Home's "X is up in
-- this server" card: a headline (tone "up") -> the hunt it is. Priority, one
-- card at a time: a fruit, Mirage, Prehistoric, a boss, the pirates in the
-- castle (Random), any other news item that maps to a hunt (the Frozen
-- Dimension = the Leviathan hunt).
-- A BOSS'S CARD FIGHTS THAT BOSS (user, 2026-11-25: "raid bosses are not
-- raids ... raid mode only when I hand-click it"). Each of these is fought
-- by the boss hunt (CFG.HuntKind "boss", CFG.HuntBoss = its name): flown to
-- where the game has it - Cake Prince / Dough King in their dimension, the
-- Soul Reaper at the Haunted Castle, the Tyrant at Tiki Outpost, Darkbeard
-- at the Dark Arena - fought, then back to the mode you had. Raid mode (the
-- fruit raid) is never turned on by a card. An elite pirate's card is still
-- the elite hunt.
LIVE_RAIDBOSS = { ["Dough King"] = true, ["Cake Prince"] = true, ["rip_indra True Form"] = true,
    ["Soul Reaper"] = true, ["Tyrant of the Skies"] = true, Darkbeard = true }
-- THE BOSS THAT FLIES (user, 2026-12-01: "the Tyrant of the Skies ... is not
-- hitting the boss, just stuck in the sky. The magnet should work; even if he
-- flies away, keep him in the distance and attack, the way it attacks
-- rip_indra"). The Tyrant uses the Eagle's flight the whole fight (Fandom /
-- the guides: "highly mobile, dodges single-target moves"). Fought in place
-- like every other boss, the farm stood where he WAS: a gap over InstantHop
-- was a flight to a spot fixed at take-off, and he was gone when it got
-- there. These are held by the magnet where they are (magnetTick's holdOne:
-- frozen, while the server hands us their physics), else followed every
-- frame, and a flight to them chases where they are now.
BOSS_HOLD = { ["Tyrant of the Skies"] = true }
-- fruit = { name, spot } of the dearest fruit lying here (nil = none read).
-- Returns { key, rank, mode, pack, title } or nil: a headline with no hunt.
-- R4 F3: short titles - the card itself means "in this server".
function liveEventOf(it, fruit)
    if type(it) ~= "table" or it.tone ~= "up" or type(it.key) ~= "string" then return nil end
    local boss = string.match(it.key, "^boss:(.+)$")
    if it.key == "fruit" then
        local nm = fruit and fruit.name
        return { key = "fruit:" .. tostring(fruit and fruit.spot or "?"), rank = 1, mode = "fruit", pack = "fruits",
            title = nm and (tostring(nm) .. " fruit is up") or "A fruit spawned" }
    elseif it.key == "mirage" then
        return { key = it.key, rank = 2, mode = "mirage", pack = "sea", title = "Mirage is up" }
    elseif it.key == "prehistoric" then
        return { key = it.key, rank = 3, mode = "prehistoric", pack = "prehistoric",
            title = "Prehistoric is up" }
    elseif boss then
        return { key = it.key, rank = 4, mode = LIVE_RAIDBOSS[boss] and "boss" or "elite", pack = "raid",
            boss = LIVE_RAIDBOSS[boss] and boss or nil, title = boss .. " is up" }
    elseif it.key == "castle" then
        -- R4 F1: the pirate raid at the Castle on the Sea = Random there,
        -- with the strongest M1 you carry unless Random has its own pick.
        return { key = it.key, rank = 5, mode = "random", pack = "farm", title = "Pirates are in the castle",
            strongest = true }
    elseif it.key == "frozen" then
        return { key = it.key, rank = 6, mode = "levi", pack = "sea", title = "Frozen Dimension is up" }
    end
    return nil
end
-- THE CASTLE RAID (R4 F1). The game's signal is the one Random mode uses:
-- a raid pirate is a living enemy within CASTLE_RAID_R studs of the raid
-- centre (randomStep's CASTLE_RAID; the redz hub's own definition). The
-- news counts them (loaded or parked far off) once a second; n = that
-- count, rip_indra left out. Up at the first pirate; over only after
-- CASTLE_GRACE s with none (the gap between two waves is still the raid).
-- st = { up, since, lastSeen }. Returns "up", "gone" or nil.
CASTLE_RAID_R, CASTLE_GRACE = 750, 60
-- WHO IS A RAID PIRATE (user, 2026-11-26: "a false alarm - every time it
-- says pirates are in the castle, there is no raid"). The logs: the alarm
-- at the first look in EVERY server joined (14 of 14, 2026-11-25) - anything
-- alive within 750 studs counted, loaded or parked in ReplicatedStorage
-- (the castle's own NPCs stand inside the circle: the Elite Hunter at
-- -5419, 314, -2826). The raid's horde is SECOND SEA species, which the
-- Third Sea has nowhere else (Fandom, Pirate Raid): these names, or any
-- species the level table files in the Second Sea (lv 700-1499; its bosses
-- too - the raid's last, tankiest enemy). lv = levelOf(name), nil = unknown.
CASTLE_RAIDERS = { ["Horned Warrior"] = true, ["Magma Ninja"] = true, ["Lava Pirate"] = true,
    ["Ship Deckhand"] = true, ["Ship Engineer"] = true, ["Ship Steward"] = true, ["Ship Officer"] = true,
    ["Arctic Warrior"] = true, ["Snow Lurker"] = true, ["Sea Soldier"] = true }
function isCastleRaider(name, lv)
    if type(name) ~= "string" then return false end
    if CASTLE_RAIDERS[name] then return true end
    return type(lv) == "number" and lv >= 700 and lv < 1500
end
function castleRaidFeed(st, n, now)
    if type(n) == "number" and n > 0 then
        st.lastSeen = now
        if not st.up then
            st.up, st.since = true, now
            return "up"
        end
    elseif st.up and now - (st.lastSeen or now) >= CASTLE_GRACE then
        st.up = false
        return "gone"
    end
    return nil
end
-- THE STRONGEST M1 (R4 F1, owner: "fight them with the strongest M1 you
-- have right then"). The script's own M1 ranking (WEAPON ROTATION's
-- M1_RANK: the sword swings hardest - Hallow Scythe 3755 a swing - then a
-- fighting style, the fruit, a gun); the higher mastery breaks a tie, then
-- the name. list = { { name, type, mastery } } of the weapons you carry.
M1_STRENGTH = { Sword = 1, Melee = 2, ["Blox Fruit"] = 3, Gun = 4 }
function strongestM1(list)
    local best, br, bm, bn
    for _, w in ipairs(list or {}) do
        local r = type(w) == "table" and M1_STRENGTH[w.type]
        if r then
            local m = tonumber(w.mastery) or 0
            if not best or r < br or (r == br and (m > bm or (m == bm and tostring(w.name) < bn))) then
                best, br, bm, bn = w.name, r, m, tostring(w.name)
            end
        end
    end
    return best
end
-- The weapon a card start fights with for this start only: nil when the
-- mode has its own pick (CFG.FightWith[mode], never overwritten), else the
-- strongest you carry.
function onceWeaponOf(fightWith, mode, list)
    local own = type(fightWith) == "table" and fightWith[mode] or nil
    if type(own) == "string" and own ~= "" and own ~= "MIX" then return nil end
    return strongestM1(list)
end
-- R4 F3: EVERY live event, not put away (dismissed[key]), best rank
-- first; within a rank, the news's own order. One event per key.
function liveMoments(items, fruit, dismissed)
    dismissed = dismissed or {}
    local out, seen = {}, {}
    for i, it in ipairs(items or {}) do
        local m = liveEventOf(it, fruit)
        if m and not dismissed[m.key] and not seen[m.key] then
            seen[m.key] = true
            m.order = i
            table.insert(out, m)
        end
    end
    table.sort(out, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        return a.order < b.order
    end)
    return out
end
-- The first card: the best rank not put away; the first of a rank wins.
function liveMoment(items, fruit, dismissed)
    return liveMoments(items, fruit, dismissed)[1]
end
-- THE CAROUSEL (R4 F3, pure): the card rolls through every live event,
-- LIVE_ROLL s each, and loops; an arrow or a touch holds it LIVE_PAUSE s.
-- cs = { key, idx, nextAt, pauseUntil }: the event showing is kept by its
-- key, so a list that changes under it keeps showing the same one; when
-- that one is gone, the one now at its place (wrapping) takes over.
LIVE_ROLL, LIVE_PAUSE = 2, 8
function carouselSync(cs, list)
    local n = #(list or {})
    if n < 2 then cs.nextAt = nil end
    if n == 0 then
        cs.key, cs.idx = nil, nil
        return nil
    end
    for i, m in ipairs(list) do
        if m.key == cs.key then
            cs.idx = i
            return m
        end
    end
    local i = cs.idx or 1
    if i > n then i = 1 end
    cs.idx, cs.key = i, list[i].key
    return list[i]
end
-- One step, dir = 1 (next) or -1 (back), wrapping. manual = an arrow:
-- the roll holds LIVE_PAUSE s.
function carouselStep(cs, list, dir, now, manual)
    carouselSync(cs, list)
    local n = #(list or {})
    if n < 2 then return list and list[1] or nil end
    cs.idx = (cs.idx - 1 + dir) % n + 1
    cs.key = list[cs.idx].key
    cs.nextAt = now + LIVE_ROLL
    if manual then carouselTouch(cs, now) end
    return list[cs.idx]
end
-- A touch on the card: the roll holds LIVE_PAUSE s.
function carouselTouch(cs, now)
    cs.pauseUntil = now + LIVE_PAUSE
    cs.nextAt = math.max(cs.nextAt or 0, cs.pauseUntil)
end
-- The driver's tick: the event to show and the step taken (0 or 1). The
-- first look holds LIVE_ROLL s before the first roll.
function carouselTick(cs, list, now)
    local m = carouselSync(cs, list)
    if #(list or {}) < 2 then return m, 0 end
    if cs.nextAt == nil then
        cs.nextAt = now + LIVE_ROLL
        return m, 0
    end
    if now >= cs.nextAt and now >= (cs.pauseUntil or 0) then
        return carouselStep(cs, list, 1, now), 1
    end
    return m, 0
end
-- x: only the event showing goes (for the session); the one now at its
-- place shows next. Returns the new list and the event to show.
function carouselDismiss(cs, list, dismissed)
    local out = {}
    if cs.key then dismissed[cs.key] = true end
    for _, m in ipairs(list or {}) do
        if not dismissed[m.key] then table.insert(out, m) end
    end
    cs.key = nil
    return out, carouselSync(cs, out)
end
-- The arrows and the position marker: only with more than one event.
function carouselChrome(n)
    return (n or 0) > 1
end
-- What a tap does: "cover" (pack not held), "none" (already hunting it),
-- else "hunt". state = packState of the pack's mode. nowBoss: the boss the
-- boss hunt is on (a boss card is "hunting now" only for that one).
function liveTapOf(m, state, running, nowMode, nowBoss)
    if state ~= "open" then return "cover" end
    if running and nowMode == m.mode and (m.boss == nil or m.boss == nowBoss) then return "none" end
    return "hunt"
end
-- The card's sub line, by what a tap does.
-- R4 F3: short, so neither line truncates beside the arrows.
function liveSubOf(action, packName)
    if action == "cover" then return "Look inside · " .. packName end
    if action == "none" then return "Hunting now · " .. packName end
    return "Tap to hunt · " .. packName
end
-- The tap: the hunt = picking the mode (the Library's setMode) and pressing
-- Start when nothing runs; a running farm just switches mode. act = { cover,
-- setMode, start } (the panel's own functions).
function liveTap(m, state, running, nowMode, act)
    local a = liveTapOf(m, state, running, nowMode, act.nowBoss)
    if a == "cover" then act.cover(m.pack)
    elseif a == "hunt" then
        -- A boss: that boss (act.boss), never the raid.
        if m.boss and act.boss then act.boss(m.boss) else act.setMode(m.mode, true) end
        if m.strongest and act.weapon then act.weapon(m.mode) end
        if not running then act.start() end
    end
    return a
end
-- AUTO-TAP (user, 2026-11-27: "it shows the fruit, I click it and fruit mode
-- starts - that click has to be automated, for the events I picked before").
-- An event's kind for its tick: fruit, elite, boss (a raid boss), else its
-- key (mirage, prehistoric, castle, frozen).
function autoTapKind(m)
    if type(m) ~= "table" then return nil end
    if m.mode == "fruit" then return "fruit" end
    if m.boss then return "boss" end
    if m.mode == "elite" then return "elite" end
    return m.key
end
-- The card to tap for you: the first (the card's own order) whose kind you
-- ticked (auto = CFG.AutoTap) and not tapped already (tapped[key]).
function autoTapPick(list, auto, tapped)
    if type(auto) ~= "table" then return nil end
    for _, m in ipairs(list or {}) do
        local k = autoTapKind(m)
        if k and auto[k] and not (tapped and tapped[m.key]) then return m end
    end
    return nil
end
-- NEWS STRIP (R3 Task S, pure: tools/livecard_test.py). The board shows the
-- strip on Home only, and only while something is up: the first headline
-- with tone "up" -> { key, text, item } ("MIRAGE ISLAND IS UP"); nothing up
-- -> nil, and there is no strip at all. .line (user, 2026-11-27: "rolling
-- like TV news, so I can see what is next") = every thing up, in order,
-- NEWS_SEP between: the strip's crawl.
NEWS_SEP = "   •   "
function newsStripOf(items)
    local first, all = nil, {}
    for _, it in ipairs(items or {}) do
        if type(it) == "table" and it.tone == "up" and type(it.title) == "string" then
            local boss = type(it.key) == "string" and string.match(it.key, "^boss:(.+)$")
            local t
            if boss then
                t = string.upper(boss) .. " IS UP"
            else
                t = string.gsub(it.title, " UP$", " IS UP")
                if it.key == "fruit" and type(it.body) == "string" and it.body ~= "" then
                    t = t .. ": " .. string.upper(it.body)
                end
            end
            table.insert(all, t)
            first = first or { key = it.key, text = t, item = it }
        end
    end
    if first then first.line = table.concat(all, NEWS_SEP) end
    return first
end
-- BOARD PX (R3 Task S). Roblox draws Montserrat at TextSize N with an em of
-- N / 1.21 (its line box: ascent + descent = 1.219 em); the boards' CSS px is
-- the em. Measured in game against the board at the same 342 px width
-- (2026-11-23): "Servers & team" at TextSize 15 = 94 px, the board's 15px =
-- 114 px. So a board size of N px is TextSize lookPx(N), and a CSS
-- line-height r is LineHeight r / LOOK_EM.
LOOK_EM = 1.21
function lookPx(css) return math.floor((tonumber(css) or 0) * LOOK_EM + 0.5) end
-- TYPE COLOURS (R3 Task S): a weapon's type borrows a pack accent, as on the
-- Attack board: melee red, sword blue, fruit orange, gun violet.
TYPE_ACCENT = { Melee = "raid", Sword = "sea", ["Blox Fruit"] = "prehistoric", Gun = "pvp" }
-- THE WHEEL'S WEAPONS (R3 Task 3, pure: tools/wheel_test.py). A fight weapon
-- is a tool whose game label (toolType: the ToolTip, else the WeaponType
-- attribute) is one of the four the farm fights with - the same four the
-- race and the sea filters accept. Heightened Senses, Awakening, a Dojo
-- Belt, a fishing rod or a plain "Tool" carry no such label: not a weapon.
FIGHT_TYPES = { Melee = 1, Sword = 2, ["Blox Fruit"] = 3, Gun = 4 }
function fightType(ty)
    if type(ty) == "string" and FIGHT_TYPES[ty] then return ty end
    return nil
end
-- list = { { name, ty }, ... }; keep = names shown even when not weapons
-- (the mode's pick, a tool already in the mix: you can still switch it off).
function fightWeapons(list, keep)
    local out = {}
    for _, w in ipairs(list or {}) do
        if fightType(w.ty) or (keep and keep[w.name]) then table.insert(out, w) end
    end
    return out
end
-- More than WHEEL_ALL weapons: the wheel shows the WHEEL_TOP most used (the
-- pick always among them), in turning order, and a "+N" chip for the rest.
-- weapons = { { name, ty, used } } in turning order. Returns shown, hidden.
WHEEL_ALL, WHEEL_TOP = 6, 5
function wheelShown(weapons, pick)
    weapons = weapons or {}
    if #weapons <= WHEEL_ALL then return weapons, {} end
    local idx = {}
    for i = 1, #weapons do idx[i] = i end
    table.sort(idx, function(a, b)
        local wa, wb = weapons[a], weapons[b]
        local pa, pb = wa.name == pick, wb.name == pick
        if pa ~= pb then return pa end
        local ua, ub = tonumber(wa.used) or 0, tonumber(wb.used) or 0
        if ua ~= ub then return ua > ub end
        return a < b
    end)
    local keep = {}
    for i = 1, WHEEL_TOP do keep[idx[i]] = true end
    local shown, hidden = {}, {}
    for i, w in ipairs(weapons) do table.insert(keep[i] and shown or hidden, w) end
    return shown, hidden
end
-- Where the wheel's labels sit (the board: a 302 x 196 box, the dial's
-- centre at 151,118, 110 across; labels 30 high). widths[1] is MIX, at the
-- top; the rest split into a left column (the first half, top to bottom)
-- and a right one, each label on the wheel's radius at an even angle. Then
-- labels keep WHEEL_GAP apart down a column and clear MIX, and slide out
-- (or shrink) until they clear the dial by WHEEL_DIAL. Returns
-- { { left, top, w, deg } }: deg = where the needle points, the label's centre.
WHEEL_W, WHEEL_H, WHEEL_CX, WHEEL_CY = 302, 196, 151, 118
WHEEL_R, WHEEL_DIAL, WHEEL_PILL, WHEEL_GAP, WHEEL_WMAX = 104, 57, 30, 4, 104
function wheelLayout(widths)
    local out, n = {}, #widths
    if n == 0 then return out end
    local function round(x) return math.floor(x + 0.5) end
    local mw = math.min(widths[1], WHEEL_W)
    out[1] = { left = round(WHEEL_CX - mw / 2), top = 2, w = mw, deg = 0 }
    local mixL, mixR, mixB = out[1].left, out[1].left + mw, 2 + WHEEL_PILL
    local nl = math.ceil((n - 1) / 2)
    for _, col in ipairs({ { 2, 1 + nl, -1 }, { 2 + nl, n, 1 } }) do
        local from, to, sign = col[1], col[2], col[3]
        local cnt = to - from + 1
        if cnt > 0 then
            -- on the radius
            for j = 0, cnt - 1 do
                local a = (cnt == 1 and 90) or (cnt == 2 and 60 + 60 * j) or (50 + 80 * j / (cnt - 1))
                local r = math.rad(sign * a)
                local cx, cy = WHEEL_CX + WHEEL_R * math.sin(r), WHEEL_CY - WHEEL_R * math.cos(r)
                local w = math.max(1, math.min(widths[from + j], WHEEL_WMAX))
                out[from + j] = { left = round(cx - w / 2), top = round(cy - WHEEL_PILL / 2), w = w }
            end
            -- down the column: inside the box, clear of MIX, WHEEL_GAP apart
            for j = 0, cnt - 1 do
                local o = out[from + j]
                local minTop = 0
                if j == 0 and o.left < mixR + WHEEL_GAP and o.left + o.w > mixL - WHEEL_GAP then
                    minTop = mixB + WHEEL_GAP
                elseif j > 0 then
                    minTop = out[from + j - 1].top + WHEEL_PILL + WHEEL_GAP
                end
                o.top = math.max(o.top, minTop)
            end
            for j = cnt - 1, 0, -1 do
                local o = out[from + j]
                local maxTop = WHEEL_H - WHEEL_PILL
                if j < cnt - 1 then maxTop = math.min(maxTop, out[from + j + 1].top - WHEEL_PILL - WHEEL_GAP) end
                o.top = math.min(o.top, maxTop)
            end
            -- across: clear of the dial, inside the box
            for j = 0, cnt - 1 do
                local o = out[from + j]
                local ny = math.max(o.top, math.min(WHEEL_CY, o.top + WHEEL_PILL))
                local dy = math.abs(WHEEL_CY - ny)
                local reach = dy < WHEEL_DIAL and math.sqrt(WHEEL_DIAL * WHEEL_DIAL - dy * dy) or 0
                if sign < 0 then
                    local maxR = math.floor(WHEEL_CX - reach)
                    if o.left + o.w > maxR then o.left = maxR - o.w end
                    if o.left < 0 then o.left = 0 o.w = math.min(o.w, maxR) end
                else
                    local minL = math.ceil(WHEEL_CX + reach)
                    if o.left < minL then o.left = minL end
                    if o.left + o.w > WHEEL_W then
                        o.left = math.max(minL, WHEEL_W - o.w)
                        o.w = math.min(o.w, WHEEL_W - o.left)
                    end
                end
                local cx, cy = o.left + o.w / 2, o.top + WHEEL_PILL / 2
                o.deg = round(math.deg(math.atan2(cx - WHEEL_CX, WHEEL_CY - cy)))
            end
        end
    end
    return out
end
-- COVER MOTION (R3 Task 2, pure: tools/coveranim_test.py). The covers'
-- CSS @keyframes, sampled at a time: one Heartbeat driver per visible cover
-- page sets every moving layer from coverAnimAt(name, t). Stops are
-- { at (0-1), value } with the CSS's own percentages; the easing runs per
-- segment, as CSS does. A value is a number or a list of numbers.
CSS_EASE = { ease = { 0.25, 0.1, 0.25, 1 }, ["ease-in-out"] = { 0.42, 0, 0.58, 1 },
    ["ease-out"] = { 0, 0, 0.58, 1 }, ["ease-in"] = { 0.42, 0, 1, 1 } }
function cssEase(name, u)
    local b = CSS_EASE[name]
    if not b or u <= 0 or u >= 1 then return math.max(0, math.min(1, u)) end
    local x1, y1, x2, y2 = b[1], b[2], b[3], b[4]
    local function bez(p1, p2, s) return 3 * p1 * s * (1 - s) ^ 2 + 3 * p2 * s * s * (1 - s) + s ^ 3 end
    local lo, hi, s = 0, 1, u
    for _ = 1, 24 do                -- bisection: x(s) is monotone on 0-1
        s = (lo + hi) / 2
        if bez(x1, x2, s) < u then lo = s else hi = s end
    end
    return bez(y1, y2, (lo + hi) / 2)
end
function kfAt(stops, u, ease)
    local function mix(a, b, k)
        if type(a) == "table" then
            local o = {}
            for i = 1, #a do o[i] = a[i] + (b[i] - a[i]) * k end
            return o
        end
        return a + (b - a) * k
    end
    if u <= stops[1][1] then return stops[1][2] end
    for i = 2, #stops do
        local a, b = stops[i - 1], stops[i]
        if u <= b[1] then
            local span = b[1] - a[1]
            if span <= 0 then return b[2] end
            return mix(a[2], b[2], cssEase(ease, (u - a[1]) / span))
        end
    end
    return stops[#stops][2]
end
-- dur s, delay s, ease, stops, fill ("both" = the 0% frame during the
-- delay; otherwise the layer's own look, `rest`).
COVER_ANIM = {
    ffWord = { dur = 8, ease = "ease", fill = "both",
        stops = { { 0, { 1, 10 } }, { 0.04, { 0, 0 } }, { 0.21, { 0, 0 } }, { 0.25, { 1, -6 } }, { 1, { 1, -6 } } } },
    ffS1 = { dur = 8, ease = "linear", stops = { { 0, 0 }, { 0.25, 1 }, { 0.999, 1 }, { 1, 0 } } },
    ffS2 = { dur = 8, ease = "linear", stops = { { 0, 0 }, { 0.25, 0 }, { 0.5, 1 }, { 0.999, 1 }, { 1, 0 } } },
    ffS3 = { dur = 8, ease = "linear", stops = { { 0, 0 }, { 0.5, 0 }, { 0.75, 1 }, { 0.999, 1 }, { 1, 0 } } },
    ffS4 = { dur = 8, ease = "linear", stops = { { 0, 0 }, { 0.75, 0 }, { 1, 1 } } },
    ffSwell = { dur = 4, ease = "ease-in-out", rest = 1, stops = { { 0, 1 }, { 0.5, 1.07 }, { 1, 1 } } },
    ffBoat = { dur = 8, ease = "linear", stops = { { 0, -40 }, { 1, 340 } } },
    ffFin = { dur = 8, ease = "ease-in-out",
        stops = { { 0, 22 }, { 0.3, 22 }, { 0.42, 0 }, { 0.6, 0 }, { 0.72, 22 }, { 1, 22 } } },
    frPing = { dur = 2, ease = "ease-out", rest = { 1, 0 }, stops = { { 0, { 0.3, 0.1 } }, { 1, { 1.6, 1 } } } },
    frBob = { dur = 3, ease = "ease-in-out", stops = { { 0, 0 }, { 0.5, -6 }, { 1, 0 } } },
    frYou = { dur = 8, ease = "ease-in-out",
        stops = { { 0, { 0, 0 } }, { 0.22, { 0, 0 } }, { 0.45, { 168, -18 } }, { 0.6, { 168, -18 } },
            { 0.85, { 0, 0 } }, { 1, { 0, 0 } } } },
    frGot = { dur = 8, ease = "ease",
        stops = { { 0, 1 }, { 0.46, 1 }, { 0.5, 0 }, { 0.62, 0 }, { 0.66, 1 }, { 1, 1 } } },
}
-- (ffWord's value is { transparency, y px }; frPing's { scale, transparency };
-- frGot's a transparency: CSS opacity turned into Roblox's 1 - opacity.)
-- The value of animation `name` t s after the page showed, delayed `delay` s.
function coverAnimAt(name, t, delay)
    local a = COVER_ANIM[name]
    if not a then return nil end
    local lt = (tonumber(t) or 0) - (delay or 0)
    if lt < 0 then
        if a.fill == "both" then return a.stops[1][2] end
        if a.rest ~= nil then return a.rest end
        return a.stops[1][2]
    end
    return kfAt(a.stops, (lt % a.dur) / a.dur, a.ease)
end
-- TRIAL RECAP (R3 Task 2, pure: tools/coveranim_test.py). use = { [mode] =
-- seconds } from the trial; names[mode] = its title; packOf[mode] = its pack.
-- -> the 3 modes used most (a minute at least), bars against the first,
-- the packs they sit in (in that order), what those cost a week, and what
-- EVERYTHING ($2.99) saves against them (negative = costs more).
function durWords(s)
    s = math.max(0, math.floor(tonumber(s) or 0))
    local h, m = math.floor(s / 3600), math.floor((s % 3600) / 60)
    if h > 0 then return string.format("%dh %02dm", h, m) end
    return m .. "m"
end
function trialRecapOf(use, names, packOf, packs)
    local rows = {}
    for mode, secs in pairs(use or {}) do
        if type(secs) == "number" and secs >= 60 and packOf[mode] and packs[packOf[mode]] then
            table.insert(rows, { mode = mode, secs = secs })
        end
    end
    table.sort(rows, function(a, b)
        if a.secs ~= b.secs then return a.secs > b.secs end
        return a.mode < b.mode
    end)
    while #rows > 3 do table.remove(rows) end
    local out = { rows = rows, packs = {}, sum = 0 }
    local seen = {}
    for _, r in ipairs(rows) do
        r.name = (names and names[r.mode]) or r.mode
        r.dur = durWords(r.secs)
        r.frac = r.secs / rows[1].secs
        r.pack = packOf[r.mode]
        if not seen[r.pack] then
            seen[r.pack] = true
            table.insert(out.packs, r.pack)
            out.sum += tonumber(string.match(packs[r.pack].price or "", "[%d%.]+")) or 0
        end
    end
    out.sum = math.floor(out.sum * 100 + 0.5) / 100
    out.save = math.floor((out.sum - 2.99) * 100 + 0.5) / 100
    return out
end
-- EXECUTOR (R3 Task 2): the seven things the farm asks of an executor.
-- have[name] = whether it is there -> passed, the names missing.
EXEC_NEEDS = { "writefile", "readfile", "isfile", "queue_on_teleport", "hookmetamethod",
    "fireproximityprompt", "firetouchinterest" }
function execChecks(have)
    local n, miss = 0, {}
    for _, k in ipairs(EXEC_NEEDS) do
        if have[k] then n += 1 else table.insert(miss, k) end
    end
    return n, miss
end
-- PACKS END

-- THE DEFAULTS as written above, kept (SETTINGS LOCK, user 2026-10-14: only
-- what you changed from these is saved - a default changed in a later build
-- still reaches every setting you never touched).
do
    local function copy(v)
        if type(v) ~= "table" then return v end
        local t = {}
        for k, x in pairs(v) do t[k] = copy(x) end
        return t
    end
    P.cfgDefaults = copy(CFG)
end

