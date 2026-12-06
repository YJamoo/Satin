local ADDON, NS = ...

-- The eight blue PvP cloth pieces, Horde names as the vendor lists them.
-- honor/marks are the vendor costs; mk keys into NS.BGS.
NS.SET = {
    { key = "cowl",      slot = "Head",      slotId = 1,  name = "Premier Satin Cowl",         honor = 9000, marks = 15, mk = "AV"  },
    { key = "shoulders", slot = "Shoulders", slotId = 3,  name = "Premier Satin Shoulderpads", honor = 6350, marks = 10, mk = "AB"  },
    { key = "vestments", slot = "Chest",     slotId = 5,  name = "Premier Satin Vestments",    honor = 9350, marks = 15, mk = "AB"  },
    { key = "sash",      slot = "Waist",     slotId = 6,  name = "Premier Satin Sash",         honor = 6000, marks = 10, mk = "AB"  },
    { key = "trousers",  slot = "Legs",      slotId = 7,  name = "Premier Satin Trousers",     honor = 9000, marks = 15, mk = "WSG" },
    { key = "boots",     slot = "Feet",      slotId = 8,  name = "Premier Satin Boots",        honor = 7500, marks = 10, mk = "DI"  },
    { key = "cuffs",     slot = "Wrist",     slotId = 9,  name = "Premier Satin Cuffs",        honor = 4500, marks = 10, mk = "WSG" },
    { key = "gloves",    slot = "Hands",     slotId = 10, name = "Premier Satin Gloves",       honor = 7500, marks = 10, mk = "WSG" },
}

-- What the panel calls each piece. The slot on its own reads as a character
-- sheet rather than as something you buy.
local SATIN_NAME = {
    Head  = "Satin Head",  Shoulders = "Satin Shoulder", Chest = "Satin Chest",
    Waist = "Satin Waist", Legs      = "Satin Legs",     Feet  = "Satin Feet",
    Wrist = "Satin Wrist", Hands     = "Satin Hands",
}
for _, p in ipairs(NS.SET) do p.label = SATIN_NAME[p.slot] or p.slot end

-- Item ids, so a piece can be pictured from the client's own item database
-- before it has ever been owned or even seen on a vendor.
local SET_ID = {
    cowl   = 272562, trousers  = 272563, vestments = 272564, shoulders = 272565,
    sash   = 272566, cuffs     = 272567, boots     = 272568, gloves    = 272569,
}
for _, p in ipairs(NS.SET) do p.id = SET_ID[p.key] end

NS.SET_HONOR = 0
for _, p in ipairs(NS.SET) do NS.SET_HONOR = NS.SET_HONOR + p.honor end  -- 59200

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

function NS.RankName(level)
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
