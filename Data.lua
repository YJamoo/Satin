local ADDON, NS = ...

-- The eight blue PvP cloth pieces, Horde names as the vendor lists them.
-- The vendor charges by slot, not by class: a Mortarplate Headguard and a
-- Satin Cowl both cost 9000 honor and 15 Alterac Valley marks. One table
-- therefore prices every set in the game. mk keys into NS.BGS.
NS.SLOT_COST = {
    { key = "head",      slot = "Head",      slotId = 1,  honor = 9000, marks = 15, mk = "AV"  },
    { key = "shoulders", slot = "Shoulders", slotId = 3,  honor = 6350, marks = 10, mk = "AB"  },
    { key = "chest",     slot = "Chest",     slotId = 5,  honor = 9350, marks = 15, mk = "AB"  },
    { key = "waist",     slot = "Waist",     slotId = 6,  honor = 6000, marks = 10, mk = "AB"  },
    { key = "legs",      slot = "Legs",      slotId = 7,  honor = 9000, marks = 15, mk = "WSG" },
    { key = "feet",      slot = "Feet",      slotId = 8,  honor = 7500, marks = 10, mk = "DI"  },
    { key = "wrist",     slot = "Wrist",     slotId = 9,  honor = 4500, marks = 10, mk = "WSG" },
    { key = "hands",     slot = "Hands",     slotId = 10, honor = 7500, marks = 10, mk = "WSG" },
}

-- Every set in the game, by class. Forever gives most classes more than
-- one, and the two factions buy differently named mirrors of the same
-- thing, so a set carries the side that sells it. Ids only: the client's
-- own item database supplies each piece's name and icon.
NS.SET_SLOTS = { "head", "shoulders", "chest", "waist", "legs", "feet", "wrist", "hands" }

NS.SETS = {
    DRUID = {
        { name = "Dragonhide", side = "Horde",
          ids = { head = 272471, shoulders = 272469, chest = 272472, waist = 272463, legs = 272470, feet = 272462, wrist = 272582, hands = 272614 } },
        { name = "Kodohide", side = "Horde",
          ids = { head = 272641, shoulders = 272642, chest = 272626, waist = 273367, legs = 272627, feet = 272606, wrist = 272461, hands = 272464 } },
        { name = "Wyrmhide", side = "Horde",
          ids = { head = 273386, shoulders = 273387, chest = 273384, waist = 273388, legs = 273385, feet = 273383, wrist = 273381, hands = 273382 } },
        { name = "Lunarhide", side = "Alliance",
          ids = { head = 272669, shoulders = 272670, chest = 273371, waist = 273369, legs = 272656, feet = 273370, wrist = 272835, hands = 273368 } },
        { name = "Beasthide", side = "Alliance",
          ids = { head = 272733, shoulders = 272732, chest = 272730, waist = 272711, legs = 272731, feet = 272705, wrist = 272707, hands = 272709 } },
        { name = "Dreamhide", side = "Alliance",
          ids = { head = 273374, shoulders = 273375, chest = 273380, waist = 273378, legs = 273373, feet = 273379, wrist = 272834, hands = 273377 } },
    },
    HUNTER = {
        { name = "Chain", side = "Horde",
          ids = { head = 272491, shoulders = 272640, chest = 272490, waist = 272494, legs = 272492, feet = 272496, wrist = 272483, hands = 272495 } },
        { name = "Chainmail", side = "Alliance",
          ids = { head = 272737, shoulders = 272736, chest = 272734, waist = 272712, legs = 272735, feet = 272713, wrist = 272830, hands = 272715 } },
    },
    MAGE = {
        { name = "Magus", side = "Horde",
          ids = { head = 272457, shoulders = 272680, chest = 272459, waist = 272456, legs = 272458, feet = 272453, wrist = 272454, hands = 272455 } },
        { name = "Silk", side = "Alliance",
          ids = { head = 272725, shoulders = 272724, chest = 272722, waist = 272700, legs = 272723, feet = 272701, wrist = 272702, hands = 272703 } },
    },
    PALADIN = {
        { name = "Lamellar", side = "Horde",
          ids = { head = 274246, shoulders = 274247, chest = 274244, waist = 274259, legs = 274245, feet = 274258, wrist = 274257, hands = 274256 } },
        { name = "Scaled", side = "Horde",
          ids = { head = 274231, shoulders = 274233, chest = 274230, waist = 274228, legs = 274232, feet = 274226, wrist = 274229, hands = 274227 } },
        { name = "Chevalier", side = "Alliance",
          ids = { head = 272743, shoulders = 272745, chest = 272742, waist = 272720, legs = 272744, feet = 272718, wrist = 272721, hands = 272719 } },
        { name = "Luminous", side = "Alliance",
          ids = { head = 272854, shoulders = 272855, chest = 272852, waist = 273366, legs = 272853, feet = 273365, wrist = 273364, hands = 273363 } },
    },
    PRIEST = {
        { name = "Satin", side = "Horde",
          ids = { head = 272562, shoulders = 272565, chest = 272564, waist = 272566, legs = 272563, feet = 272568, wrist = 272567, hands = 272569 } },
        { name = "Silken", side = "Horde",
          ids = { head = 272649, shoulders = 272650, chest = 272634, waist = 275437, legs = 272663, feet = 272611, wrist = 273450, hands = 272619 } },
        { name = "Mooncloth", side = "Alliance",
          ids = { head = 272677, shoulders = 272678, chest = 273448, waist = 273449, legs = 273447, feet = 273443, wrist = 273444, hands = 273445 } },
        { name = "Voidcloth", side = "Alliance",
          ids = { head = 272814, shoulders = 272817, chest = 272816, waist = 272813, legs = 272815, feet = 272810, wrist = 272811, hands = 272812 } },
    },
    ROGUE = {
        { name = "Shadowhide", side = "Horde",
          ids = { head = 272474, shoulders = 272475, chest = 272473, waist = 272468, legs = 272476, feet = 272608, wrist = 272465, hands = 272467 } },
        { name = "Leather", side = "Alliance",
          ids = { head = 272727, shoulders = 272729, chest = 272726, waist = 272710, legs = 272728, feet = 272704, wrist = 272706, hands = 272708 } },
    },
    SHAMAN = {
        { name = "Mail", side = "Horde",
          ids = { head = 272486, shoulders = 272648, chest = 272487, waist = 273372, legs = 272636, feet = 272484, wrist = 273353, hands = 272617 } },
        { name = "Linked", side = "Horde",
          ids = { head = 272647, shoulders = 272489, chest = 272625, waist = 273352, legs = 272488, feet = 272609, wrist = 272497, hands = 272485 } },
        { name = "Ringmail", side = "Horde",
          ids = { head = 273356, shoulders = 273360, chest = 273357, waist = 273362, legs = 273359, feet = 273355, wrist = 273361, hands = 273358 } },
        { name = "Scalemail", side = "Alliance",
          ids = { head = 274178, shoulders = 274197, chest = 274179, waist = 274225, legs = 274195, feet = 274176, wrist = 274215, hands = 274193 } },
        { name = "Flatmail", side = "Alliance",
          ids = { head = 274196, shoulders = 274181, chest = 274194, waist = 274214, legs = 274180, feet = 274192, wrist = 274182, hands = 274177 } },
        { name = "Linkmail", side = "Alliance",
          ids = { head = 274218, shoulders = 274222, chest = 274219, waist = 274224, legs = 274221, feet = 274217, wrist = 274223, hands = 274220 } },
    },
    WARLOCK = {
        { name = "Felweave", side = "Horde",
          ids = { head = 272643, shoulders = 272549, chest = 272548, waist = 272550, legs = 272630, feet = 272552, wrist = 272551, hands = 272553 } },
        { name = "Dreadweave", side = "Alliance",
          ids = { head = 272671, shoulders = 272801, chest = 272800, waist = 272797, legs = 272657, feet = 272794, wrist = 272795, hands = 272796 } },
    },
    WARRIOR = {
        { name = "Mortarplate", side = "Horde",
          ids = { head = 272480, shoulders = 272637, chest = 272479, waist = 273324, legs = 272481, feet = 272477, wrist = 272579, hands = 272478 } },
        { name = "Plate", side = "Alliance",
          ids = { head = 272738, shoulders = 272741, chest = 272739, waist = 273325, legs = 272740, feet = 272716, wrist = 272828, hands = 272717 } },
    },
}

-- The set in play. This table is rewritten in place rather than replaced,
-- because the panel builds its cells once and holds references into it.
NS.SET = {}
for i, c in ipairs(NS.SLOT_COST) do
    NS.SET[i] = { key = c.key, slot = c.slot, slotId = c.slotId,
                  honor = c.honor, marks = c.marks, mk = c.mk }
end

NS.SET_HONOR = 0
for _, p in ipairs(NS.SET) do NS.SET_HONOR = NS.SET_HONOR + p.honor end  -- 59200

-- The sets this character can actually walk up to a vendor and buy.
function NS.SetsForPlayer()
    local _, token = UnitClass("player")
    local side = UnitFactionGroup("player")
    local all = NS.SETS[token or ""] or {}
    local mine = {}
    for _, s in ipairs(all) do
        if (not side) or s.side == side then mine[#mine + 1] = s end
    end
    -- Neutral or unknown should still show something rather than a blank tab.
    if #mine == 0 then mine = all end
    return mine
end

-- Point NS.SET at one of them. Slot, cost and order never change between
-- sets; only the item filling each slot and what the panel calls it.
function NS.ApplySet(def)
    if not def then return false end
    NS.CURRENT_SET = def
    for _, p in ipairs(NS.SET) do
        p.id = def.ids[p.key]
        p.label = def.name .. " " .. p.slot
        p.name = nil
    end
    return true
end

-- Names come from the client's item database, so 240 of them need not be
-- carried here. An uncached item answers nil and is asked for again later.
function NS.ResolveNames()
    local all = true
    for _, p in ipairs(NS.SET) do
        if (not p.name) and p.id then
            local ok, got = pcall(function()
                if _G.C_Item and C_Item.GetItemInfo then return (C_Item.GetItemInfo(p.id)) end
                if _G.GetItemInfo then return (GetItemInfo(p.id)) end
            end)
            if ok and got then p.name = got else all = false end
        end
    end
    return all
end

-- Something must be in place before the saved choice is read back at login.
NS.ApplySet((NS.SetsForPlayer() or {})[1])

-- The word every upgraded piece carries in its own name, which is how one
-- worn in a slot is told apart from anything else that could fill it. The
-- panel already prints it over the grid.
NS.TIER_WORD = "Premier"

-- The epic upgrades, bought with honor alone and gated behind a PvP rank.
-- Ordered by the rank they ask for, which is the order they become reachable.
-- rankName is the Horde title; rankFull is the vendor's own wording.
NS.SEALS = {
    { key = "wrist",     slot = "Wrist",     slotId = 9,  honor = 1200, rank = 8,
      name = "Premier Emboldened Wrist Seal",
      rankName = "Legionnaire",      rankFull = "Knight-Captain / Legionnaire"      },
    { key = "belt",      slot = "Waist",     slotId = 6,  honor = 1500, rank = 8,
      name = "Premier Emboldened Belt Seal",
      rankName = "Legionnaire",      rankFull = "Knight-Captain / Legionnaire"      },
    { key = "feet",      slot = "Feet",      slotId = 8,  honor = 1500, rank = 9,
      name = "Premier Emboldened Feet Seal",
      rankName = "Centurion",        rankFull = "Knight-Champion / Centurion"       },
    { key = "hands",     slot = "Hands",     slotId = 10, honor = 2250, rank = 10,
      name = "Premier Emboldened Hands Seal",
      rankName = "Champion",         rankFull = "Lieutenant Commander / Champion"   },
    { key = "shoulders", slot = "Shoulders", slotId = 3,  honor = 2250, rank = 12,
      name = "Premier Emboldened Shoulder Seal",
      rankName = "General",          rankFull = "Marshal / General"                 },
    { key = "legs",      slot = "Legs",      slotId = 7,  honor = 2650, rank = 12,
      name = "Premier Emboldened Legs Seal",
      rankName = "General",          rankFull = "Marshal / General"                 },
    { key = "head",      slot = "Head",      slotId = 1,  honor = 2650, rank = 13,
      name = "Premier Emboldened Head Seal",
      rankName = "Warlord",          rankFull = "Field Marshal / Warlord"           },
    { key = "chest",     slot = "Chest",     slotId = 5,  honor = 2650, rank = 13,
      name = "Premier Emboldened Chest Seal",
      rankName = "Warlord",          rankFull = "Field Marshal / Warlord"           },
}

NS.SEAL_HONOR = 0
for _, s in ipairs(NS.SEALS) do NS.SEAL_HONOR = NS.SEAL_HONOR + s.honor end  -- 16650

local SEAL_ID = {
    shoulders = 275229, chest = 275238, hands = 275239, wrist = 275240,
    head      = 275241, legs  = 275242, feet  = 275243, belt  = 275244,
}
for _, s in ipairs(NS.SEALS) do s.id = SEAL_ID[s.key] end

-- Battlegrounds, keyed by the short code used elsewhere.
-- zone is matched against GetRealZoneText(); markWord against the mark item's name.
-- noRank marks a place that awards honor but no Rank Points at all, so a run
-- there scores a true zero rather than counting as a reading that failed.
NS.BGS = {
    { key = "AB",  zone = "Arathi Basin",      markWord = "Arathi Basin",      short = "AB"  },
    { key = "WSG", zone = "Warsong Gulch",     markWord = "Warsong",           short = "WSG" },
    { key = "AV",  zone = "Alterac Valley",    markWord = "Alterac Valley",    short = "AV",
      noRank = true },
    -- markArt is the picture to fall back on for a token the player has
    -- never held, where neither the bags nor the vendor can supply one.
    { key = "DI",  zone = "Darkspear Islands", markWord = "Darkspear",         short = "DI",
      markArt = "Interface\\Icons\\INV_Misc_Rune_14" },
}

-- The tokens themselves, so one can be drawn for a battleground the player
-- has never set foot in.
local MARK_ID = { AB = 20559, WSG = 20558, AV = 20560, DI = 274895 }
for _, bg in ipairs(NS.BGS) do bg.markId = MARK_ID[bg.key] end

NS.BG_BY_ZONE = {}
NS.BG_BY_KEY = {}
for _, bg in ipairs(NS.BGS) do
    NS.BG_BY_ZONE[bg.zone] = bg
    NS.BG_BY_KEY[bg.key] = bg
end

--------------------------------------------------------------------------
-- The fourteen PvP ranks
--------------------------------------------------------------------------

-- The window names the rank you are on, but the one you are climbing towards
-- has to come from somewhere, and this client exposes no call for it.
NS.RANKS = {
    Horde = {
        "Scout", "Grunt", "Sergeant", "Senior Sergeant", "First Sergeant",
        "Stone Guard", "Blood Guard", "Legionnaire", "Centurion", "Champion",
        "Lieutenant General", "General", "Warlord", "High Warlord",
    },
    Alliance = {
        "Private", "Corporal", "Sergeant", "Master Sergeant", "Sergeant Major",
        "Knight", "Knight-Lieutenant", "Knight-Captain", "Knight-Champion",
        "Lieutenant Commander", "Commander", "Marshal", "Field Marshal",
        "Grand Marshal",
    },
}

-- Before the first rank the game calls you a Civilian. That is the absence
-- of a rank rather than one of the fourteen, so it is kept out of the table
-- above and answered here instead.
NS.RANK_ZERO = "Civilian"

function NS.RankName(level)
    if level == 0 then return NS.RANK_ZERO end
    if type(level) ~= "number" or level < 1 or level > 14 then return nil end
    local side = "Horde"
    if _G.UnitFactionGroup then
        local ok, faction = pcall(UnitFactionGroup, "player")
        if ok and faction == "Alliance" then side = "Alliance" end
    end
    return NS.RANKS[side][level]
end

-- The insignia the game draws for a rank. Faction neutral art: the title
-- changes sides, the badge does not.
function NS.RankBadge(level)
    if type(level) ~= "number" or level < 1 or level > 14 then return nil end
    return string.format("Interface\\PvPRankBadges\\PvPRank%02d", level)
end

-- The whole reward track, worded as the reward list itself words it. This is
-- datamined and carries a subject-to-change warning, but the one rank the
-- game will state out loud - the next one, in the PvP window - matches, and
-- so do the elite upgrades at 8, 9, 10, 12 and 13 against the seals the
-- vendor actually sells.
NS.RANK_REWARDS = {
    { "Faction Tabard" },
    { "Insignia Trinket" },
    { "Faction Cloak" },
    { "Faction Necklace" },
    { "Combat Potions" },
    { "Elite Faction Tabard" },
    { "Battle Standard" },
    { "Elite Wrist Upgrade", "Elite Waist Upgrade" },
    { "Elite Boot Upgrade" },
    { "Elite Glove Upgrade" },
    { "Black War Mounts" },
    { "Elite Shoulder Upgrade", "Elite Leg Upgrade" },
    { "Elite Helmet Upgrade", "Elite Chest Upgrade" },
    { "Weapon Arsenal" },
}

-- Rank Points needed in total to stand at each rank. The season's own cap is
-- quoted in these same terms, which is what makes the figures useful: a
-- maximum of 12,150 on the progress bar is not an arbitrary ceiling, it is
-- Rank 9, and that is this week's limit rather than the end of the track.
NS.RANK_TOTALS = {
    750, 1650, 2700, 3900, 5250, 6750, 8400,
    10200, 12150, 14250, 16600, 19100, 21750, 24750,
}

-- The highest rank a cumulative figure reaches.
function NS.RankAtTotal(total)
    if type(total) ~= "number" then return nil end
    local best
    for i = 1, 14 do
        if total >= NS.RANK_TOTALS[i] then best = i end
    end
    return best
end

function NS.RankRewards(level)
    if type(level) ~= "number" then return {} end
    return NS.RANK_REWARDS[level] or {}
end

-- Patterns the currency sweep uses to recognise the two currencies that matter.
-- Checked in order; the first currency whose name matches wins.
NS.CURRENCY_MATCH = {
    rank  = { "rank%s*point", "^rank$", "ranked%s*point" },
    honor = { "^honor$", "honor%s*point", "^honour$" },
}
