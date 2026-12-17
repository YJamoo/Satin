local ADDON, NS = ...

--------------------------------------------------------------------------
-- API shims.  Forever (1.60.1) carries the modern namespaces, but every
-- call here is guarded so a missing one degrades instead of erroring.
--------------------------------------------------------------------------
local C_CI    = _G.C_CurrencyInfo
local C_Con   = _G.C_Container
local GetSlotInfo = (C_Con and C_Con.GetContainerItemInfo) or _G.GetContainerItemInfo
local GetNumSlots = (C_Con and C_Con.GetContainerNumSlots) or _G.GetContainerNumSlots

local function after(sec, fn)
    if _G.C_Timer and _G.C_Timer.After then _G.C_Timer.After(sec, fn) else fn() end
end

local function say(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff9b6ef3Satin|r " .. tostring(msg))
end
NS.say = say

local function comma(n)
    n = math.floor(tonumber(n) or 0)
    local s, sign = tostring(math.abs(n)), n < 0 and "-" or ""
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    out = out:gsub("^,", "")
    return sign .. out
end
NS.comma = comma

--------------------------------------------------------------------------
-- Saved data
--------------------------------------------------------------------------
local function ensureDB()
    _G.SatinTrackerCharDB = _G.SatinTrackerCharDB or {}
    local db = _G.SatinTrackerCharDB
    db.totals   = db.totals   or {}   -- [bgKey] = {runs, rank, honor, name}
    db.history  = db.history  or {}   -- most recent first
    db.currency = db.currency or {}   -- {rankSource, rank = id, honor = id, scanned}
    db.ui       = db.ui       or {}

    -- Migrations run here, not in discovery: discovery is skipped once a
    -- source is stored, which is exactly when a bad one needs replacing.
    db.version = db.version or 1
    if db.version < 2 then
        -- v1 auto-picked UnitHonor, which answers for a different, unused
        -- system on this client (Rank 1, 0/5500) rather than Forever's ranks.
        if db.currency.rankSource == "unithonor" and not db.currency.manual then
            db.currency.rankSource = nil
            db.currency.rankName = nil
        end
        db.version = 2
    end

    if db.version < 4 then
        -- The rank's number used to be read from any font string in the
        -- interface, so another addon's "Rank 4 - something" could be stored
        -- as the player's own. Forget it and read it again.
        if db.rank then db.rank.level = nil end
        db.version = 4
    end

    if db.version < 3 then
        -- The tabs were reordered, so a stored index now names a different
        -- page. Opening where the addon chooses beats opening somewhere
        -- the player never asked for.
        db.ui.tab = nil
        db.version = 3
    end

    return db
end
NS.ensureDB = ensureDB

--------------------------------------------------------------------------
-- Currencies.  Nothing is hardcoded: the addon finds the ids by name and
-- remembers them, so a renamed or renumbered currency only needs a rescan.
--------------------------------------------------------------------------

-- Returns quantity, name, max for a currency id, across both the table-
-- returning and the multiple-return forms of GetCurrencyInfo.
local function currencyById(id)
    if not (C_CI and C_CI.GetCurrencyInfo and id) then return nil end
    local ok, a, b = pcall(C_CI.GetCurrencyInfo, id)
    if not ok then return nil end
    if type(a) == "table" then
        return a.quantity, a.name, a.maxQuantity
    elseif type(a) == "string" and a ~= "" then
        return b, a, nil
    end
    return nil
end
NS.currencyById = currencyById

-- The player's own currency list: short, and the first place worth looking.
local function currencyList()
    local out = {}
    if not (C_CI and C_CI.GetCurrencyListSize and C_CI.GetCurrencyListInfo) then return out end
    local okSize, size = pcall(C_CI.GetCurrencyListSize)
    if not okSize or not size then return out end
    for i = 1, size do
        local ok, info = pcall(C_CI.GetCurrencyListInfo, i)
        if ok and type(info) == "table" and not info.isHeader and info.name then
            local id
            if C_CI.GetCurrencyListLink then
                local ok2, link = pcall(C_CI.GetCurrencyListLink, i)
                if ok2 and type(link) == "string" then
                    id = tonumber(link:match("currency:(%d+)"))
                end
            end
            out[#out + 1] = { id = id, name = info.name, quantity = info.quantity }
        end
    end
    return out
end

-- Brute sweep, used only when the list gives nothing usable.
local function currencySweep(limit)
    local out = {}
    if not (C_CI and C_CI.GetCurrencyInfo) then return out end
    for id = 1, (limit or 3000) do
        local qty, name, max = currencyById(id)
        if name and name ~= "" then
            out[#out + 1] = { id = id, name = name, quantity = qty or 0, max = max }
        end
    end
    return out
end

local function nameMatches(name, patterns)
    local lower = tostring(name):lower()
    for _, pat in ipairs(patterns) do
        if lower:find(pat) then return true end
    end
    return false
end

-- Calls a global by name if it exists, returning its number result or nil.
-- Defined above discoverCurrencies because that function uses it.
local function tryCall(fnName, arg)
    local fn = _G[fnName]
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn, arg)
    if ok and type(v) == "number" then return v end
    return nil
end
NS.tryCall = tryCall

-- Finds the rank and honor currency ids. Returns the candidate list it saw.
local function discoverCurrencies(force)
    local db = ensureDB()
    local candidates = currencyList()
    local haveIds = false
    for _, c in ipairs(candidates) do
        if c.id then haveIds = true break end
    end
    if force or not haveIds or #candidates == 0 then
        local swept = currencySweep(3000)
        if #swept > 0 then candidates = swept end
    end

    for _, c in ipairs(candidates) do
        if c.id then
            if not db.currency.rank and nameMatches(c.name, NS.CURRENCY_MATCH.rank) then
                db.currency.rank = c.id
                db.currency.rankName = c.name
            end
            if not db.currency.honor and nameMatches(c.name, NS.CURRENCY_MATCH.honor) then
                db.currency.honor = c.id
                db.currency.honorName = c.name
            end
        end
    end
    -- An earlier version auto-picked UnitHonor. On this client that function
    -- answers for a different, unused system (Rank 1, 0/5500) rather than the
    -- Rank Points the game shows, so drop it unless it was chosen by hand.
    if db.currency.rankSource == "unithonor" and not db.currency.manual then
        db.currency.rankSource = nil
    end

    if db.currency.rank then
        db.currency.rankSource = "currency"
    elseif not db.currency.rankSource then
        db.currency.rankSource = "pvpui"
        db.currency.rankName = "Rank Points (PvP window)"
    end

    db.currency.scanned = true
    return candidates
end
NS.discoverCurrencies = discoverCurrencies

--------------------------------------------------------------------------
-- Rank Points.  Forever's rank system is its own: it is not a currency, and
-- it is not the retail honor-level system that UnitHonor reports (that one
-- exists on this client but sits unused at Rank 1).  The value the game
-- actually shows lives on the PvP window, so that is where this reads it.
--
-- Sources, in the order they are tried:
--   "currency" - a currency id found by name, if some realm does use one
--   "pvpui"    - the PvP window's own text, plus gains overheard in chat
--------------------------------------------------------------------------

-- Live references. Frames cannot be saved between sessions, so these are
-- found again on demand; the PvP window may not exist until it is opened.
local rankFS, totalFS, levelFS = nil, nil, nil
-- The font string that says the player has no rank at all, which is a
-- statement in its own right and not the same thing as nothing being read.
local zeroFS = nil
local ZERO_WORD = string.lower(NS.RANK_ZERO or "Civilian")
local hooked = {}

-- Pulls "605 / 1500" out of a line, ignoring thousands separators.
-- Colour reaches the screen two ways here: the old |cAARRGGBB, and a newer
-- |cnNAMED_COLOR: form this client uses for the very lines being read. Both
-- sit between a label and its figures, and both carry letters and digits of
-- their own, so neither can be left in before a line is matched or parsed.
local function stripColour(s)
    if type(s) ~= "string" then return s end
    s = s:gsub("|[cC][nN][^:|]*:", "")
    s = s:gsub("|[cC]%x%x%x%x%x%x%x%x", "")
    s = s:gsub("|[rR]", "")
    return s
end
NS.stripColour = stripColour

local function parsePair(s)
    if type(s) ~= "string" then return nil end
    s = stripColour(s)
    local a, b = s:match("([%d][%d,%.%s]*)%s*/%s*([%d][%d,%.%s]*)")
    if not a then return nil end
    a = tonumber((a:gsub("[^%d]", "")))
    b = tonumber((b:gsub("[^%d]", "")))
    if a and b then return a, b end
    return nil
end
NS.parsePair = parsePair

-- What a font string holds: "total", "rank", "level" or nil.
--
-- Some font strings carry values the client marks secret - action bar
-- cooldowns, for one. Reading such a value is allowed, but comparing or
-- matching it is not, and the error lands on the comparison rather than on
-- the read. So every operation that touches the text happens inside this
-- pcall, and a secret string simply fails it and is skipped.
local function classify(rg)
    local ok, kind, strict = pcall(function()
        local t = rg:GetText()
        if type(t) ~= "string" or t == "" then return nil, false end
        -- Colours sit between the label and its figures in the window's own
        -- lines, so they come out before anything is matched against them.
        local lt = string.lower(stripColour(t))
        if parsePair(t) then
            -- The window writes a label and its figures as one line, the
            -- label first and nothing between: "Rank Points: 1465 / 1950".
            -- Words in between mean this is a line *about* the figures
            -- rather than the figures themselves -- this addon's own
            -- reporting, for one, which reads "Rank Points line: 1,330 /
            -- 1,950" and is otherwise indistinguishable from its source.
            if lt:find("total rank progress%s*:?%s*%d") then return "total", true end
            if lt:find("rank%s+points?%s*:?%s*%d") then return "rank", true end
            if lt:find("total rank progress") then return "total", false end
            if lt:find("rank point") then return "rank", false end
            return nil, false
        end
        -- "Rank 5 - First Sergeant". The dash keeps the guild panel's
        -- "Rank 1:" lines out of this.
        if lt:find("^rank%s+%d+%s*[%-%–]") then return "level", false end
        -- A character who has never ranked has no such line at all: the
        -- window states the absence in words, and those words are the only
        -- evidence that the rank is zero rather than simply unread.
        if lt == ZERO_WORD then return "zero" end
        return nil, false
    end)
    if not ok then return nil, false end
    return kind, strict
end

-- This addon's own window shows the words "Rank Points" beside a number, so
-- without this it reads its own display back and reports whatever it last
-- printed. Its frames are skipped everywhere font strings are searched.
local function isOwnFrame(fr)
    -- Up the parents as well as the frame itself: this addon's own font
    -- strings sit on unnamed children, which carry no name to match on, and
    -- only their ancestors say whose they are.
    local guard = 0
    while fr and guard < 12 do
        guard = guard + 1
        local ok, n = pcall(fr.GetName, fr)
        if ok and type(n) == "string" and n:find("^SatinTracker") then
            return true
        end
        local okP, parent = pcall(fr.GetParent, fr)
        if not okP then return false end
        fr = parent
    end
    return false
end
NS.isOwnFrame = isOwnFrame

-- Chat windows, tooltips and message frames hold font strings whose text is
-- whatever last passed through them, and those rows are reused as they
-- scroll. A line of this addon's own reporting -- "Rank Points line:
-- 1,330 / 1,950" -- reads exactly like the window it was quoting, so it can
-- be mistaken for the source, and the row it sits on then becomes whatever
-- scrolls in behind it. Nothing in any of them is worth reading.
local function isRecycledText(fr)
    local okT, kind = pcall(fr.GetObjectType, fr)
    if okT and (kind == "ScrollingMessageFrame" or kind == "GameTooltip") then
        return true
    end
    local okN, n = pcall(fr.GetName, fr)
    if okN and type(n) == "string" and n ~= "" then
        local l = string.lower(n)
        if l:find("chat") or l:find("tooltip") or l:find("message")
           or l:find("combatlog") then
            return true
        end
    end
    return false
end
NS.isRecycledText = isRecycledText

-- The real figures live inside the PvP window, so a candidate found under a
-- frame of that window is believed over one found loose in the interface.
local function underPvP(fr)
    local guard = 0
    while fr and guard < 12 do
        guard = guard + 1
        local ok, n = pcall(fr.GetName, fr)
        if ok and type(n) == "string" and string.lower(n):find("pvp") then
            return true
        end
        local okP, parent = pcall(fr.GetParent, fr)
        if not okP then return false end
        fr = parent
    end
    return false
end

-- Keeps the last good reading, so the window still shows a figure during a
-- session where the PvP window has not been opened yet.
local function cacheRank(pts, max, total, totalMax, level)
    local db = ensureDB()
    local r = db.rank or {}
    if pts   then r.pts,   r.max      = pts,   max      end
    if total then r.total, r.totalMax = total, totalMax end
    if level then r.level = level end
    if pts or total then r.when = time() end
    db.rank = r
end

-- The named ancestors of a frame, innermost first. Frames cannot be saved
-- between sessions, but their names can, and a name is enough to find the
-- frame again after a reload.
local function frameChain(fr)
    local names, guard = {}, 0
    while fr and guard < 12 do
        guard = guard + 1
        local okN, n = pcall(fr.GetName, fr)
        if okN and type(n) == "string" and n ~= "" then names[#names + 1] = n end
        local okP, parent = pcall(fr.GetParent, fr)
        if not okP or not parent then break end
        fr = parent
    end
    return names
end

-- Walks every frame looking for the lines the PvP window shows.
-- "Total Rank Progress" is the valuable one: it never resets on a rank up.
local function findRankStrings(collect)
    rankFS, totalFS, levelFS = nil, nil, nil
    if not _G.EnumerateFrames then return 0 end
    local db = ensureDB()
    local fr, seen = EnumerateFrames(), 0
    local best = {}
    local found = collect and {} or nil
    while fr and seen < 20000 do
        seen = seen + 1
        local ok, regions = false, nil
        if not isOwnFrame(fr) and not isRecycledText(fr) then
            ok, regions = pcall(function() return { fr:GetRegions() } end)
        end
        if ok and regions then
            local okN, frName = pcall(fr.GetName, fr)
            frName = (okN and frName) or "<unnamed>"
            local inPvP = underPvP(fr)
            for _, rg in ipairs(regions) do
                if rg and rg.GetObjectType and rg:GetObjectType() == "FontString" then
                    local kind, strict = classify(rg)
                    if kind == "total" or kind == "rank" then
                        -- Scored rather than taken first come: a line that
                        -- reads like the window's own, inside the window,
                        -- beats one that only half resembles it somewhere
                        -- else on screen.
                        local score = (strict and 4 or 0) + (inPvP and 2 or 0)
                        if found then
                            local okT, txt = pcall(rg.GetText, rg)
                            found[#found + 1] = {
                                kind = kind, name = frName, pvp = inPvP,
                                strict = strict, score = score,
                                text = (okT and type(txt) == "string") and txt or "",
                            }
                        end
                        local cur = best[kind]
                        if (not cur) or score > cur.score then
                            best[kind] = { fs = rg, name = frName,
                                           frame = fr, score = score }
                        end
                    end
                end
            end
        end
        -- A full sweep when collecting, so the report shows every candidate
        -- and not merely the ones found before the first good pair. The
        -- sweep also runs on until a line scores full marks, since a better
        -- one further along is the whole point of scoring them.
        if not found and best.rank and best.total
           and best.rank.score >= 6 and best.total.score >= 6 then
            break
        end
        fr = EnumerateFrames(fr)
    end
    local rk, tt = best.rank, best.total
    if rk then
        rankFS, db.rankFSOn = rk.fs, rk.name
        db.rankChain = frameChain(rk.frame)
    end
    if tt then
        totalFS, db.totalFSOn = tt.fs, tt.name
        if not db.rankChain then db.rankChain = frameChain(tt.frame) end
    end
    NS.lastRankCandidates = found
    return seen
end
NS.findRankStrings = findRankStrings

-- The rank's number and its title live in the same window as its figures, so
-- the search for them starts at that window rather than at the interface.
-- Swept globally, a line reading "Rank 4 - Senior Sergeant" in any other
-- addon on screen was taken for the player's own rank.
local lastLevelScan = 0
local function findLevelStrings(force)
    local db = ensureDB()
    local now = (_G.GetTime and GetTime()) or 0
    if (not force) and lastLevelScan > 0 and (now - lastLevelScan) < 5 then return end
    lastLevelScan = now

    -- The chain runs innermost first and ends at UIParent, so taking its
    -- last entry put the whole interface back in scope and let another
    -- addon's "Rank 5 - First Sergeant" win again. Walk outwards only as
    -- far as a frame that names itself part of the PvP window, and settle
    -- for the font string's own frame when none of them does.
    local chain = db.rankChain
    local name = nil
    if type(chain) == "table" and #chain > 0 then
        for i = #chain, 1, -1 do
            local n = chain[i]
            if type(n) == "string" then
                local lk = string.lower(n)
                if lk:find("pvp") or lk:find("rank") or lk:find("honor")
                   or lk:find("season") then
                    name = n
                    break
                end
            end
        end
        name = name or chain[1]
    end
    name = name or db.rankWindow
    local root = (type(name) == "string") and _G[name] or nil
    if type(root) ~= "table" then return end
    db.levelRoot = name

    local foundLevel, foundZero, foundOn = nil, nil, nil
    local budget = { n = 400 }
    local function walk(fr, depth)
        if depth > 7 or budget.n <= 0 or foundLevel then return end
        -- This addon prints a rank of its own. Reading that back would make
        -- whatever it last displayed look like a fresh reading.
        if isOwnFrame(fr) then return end
        budget.n = budget.n - 1
        local okN, frName = pcall(fr.GetName, fr)
        frName = (okN and frName) or "<unnamed>"
        local ok, regions = pcall(function() return { fr:GetRegions() } end)
        if ok and regions then
            for _, rg in ipairs(regions) do
                if rg and rg.GetObjectType and rg:GetObjectType() == "FontString" then
                    local kind = classify(rg)
                    if kind == "level" and not foundLevel then
                        foundLevel, foundOn = rg, frName
                    elseif kind == "zero" and not foundZero then
                        foundZero = rg
                    end
                end
            end
        end
        local okC, kids = pcall(function() return { fr:GetChildren() } end)
        if okC and kids then
            for _, kid in ipairs(kids) do walk(kid, depth + 1) end
        end
    end
    pcall(walk, root, 0)

    -- A sweep that found nothing leaves a good earlier reading alone; the
    -- Civilian line is replaced either way, because its going is the news.
    if foundLevel then levelFS, db.levelFSOn = foundLevel, foundOn end
    zeroFS = foundZero
end
NS.findLevelStrings = findLevelStrings

-- Checks one frame and its descendants, rather than the whole interface.
-- Cheap enough to run once per candidate window.
local function scanTree(fr, depth, budget)
    if depth > 7 or budget.n <= 0 then return end
    budget.n = budget.n - 1
    local db = ensureDB()
    local okN, frName = pcall(fr.GetName, fr)
    frName = (okN and frName) or "<unnamed>"
    local ok, regions = false, nil
    if not isOwnFrame(fr) and not isRecycledText(fr) then
        ok, regions = pcall(function() return { fr:GetRegions() } end)
    end
    if ok and regions then
        for _, rg in ipairs(regions) do
            if rg and rg.GetObjectType and rg:GetObjectType() == "FontString" then
                local kind = classify(rg)
                if kind == "total" and not totalFS then
                    totalFS, db.totalFSOn = rg, frName
                elseif kind == "rank" and not rankFS then
                    rankFS, db.rankFSOn = rg, frName
                end
            end
        end
    end
    local okC, kids = pcall(function() return { fr:GetChildren() } end)
    if okC and kids then
        for _, kid in ipairs(kids) do scanTree(kid, depth + 1, budget) end
    end
end

-- Names that are plainly a part rather than a window.
local NOT_A_WINDOW = {
    "button", "tab", "texture", "icon", "popup", "dialog", "banner",
    "tooltip", "checkbox", "swatch", "string", "ring", "background",
    "border", "arena", "rolecheck", "ready", "scoreboard", "font",
}

local function looksLikeWindow(name)
    local lk = name:lower()
    if not (lk:find("pvp") or lk:find("rank") or lk:find("honor")
            or lk:find("season")) then
        return false
    end
    for _, part in ipairs(NOT_A_WINDOW) do
        if lk:find(part, 1, true) then return false end
    end
    return true
end

-- Makes the window build its own text without it ever appearing on screen.
-- A frame shown and hidden inside one execution block is never drawn: the
-- client renders between frames, not between statements. Showing it is what
-- runs the code that fills the font strings, which is the whole point.
--
-- The winner is remembered, so this costs one pass ever rather than one a
-- session. Combat is skipped because protected frames cannot be shown there.
local hunted = false
local function conjureRankText(force)
    local db = ensureDB()
    if db.ui.noConjure then return nil end
    if _G.InCombatLockdown and InCombatLockdown() then return nil end

    local names = {}
    if type(db.rankWindow) == "string" and _G[db.rankWindow] then
        -- One known frame rather than forty, so the retry is cheap. It is
        -- still a show and a hide, so only hunt-allowed callers reach it.
        names[1] = db.rankWindow
    else
        -- The full hunt shows up to forty windows to themselves, so it runs
        -- once a session off the timer. /satin conjure forces another.
        if hunted and not force then return nil end
        hunted = true
        for k, v in pairs(_G) do
            if type(k) == "string" and type(v) == "table" and rawget(v, 0) ~= nil
               and not k:find("^SatinTracker") and looksLikeWindow(k) then
                names[#names + 1] = k
            end
        end
        table.sort(names)
    end

    for i = 1, math.min(#names, 40) do
        local name = names[i]
        local fr = _G[name]
        local okT, kind = pcall(fr.GetObjectType, fr)
        local okS, shown = pcall(fr.IsShown, fr)
        -- Only frames that are currently hidden: one already on screen is
        -- the player's business, and hiding it afterwards would be rude.
        if okT and kind == "Frame" and okS and not shown and fr.Show and fr.Hide then
            if pcall(fr.Show, fr) then
                scanTree(fr, 0, { n = 400 })
                pcall(fr.Hide, fr)
                if rankFS or totalFS then
                    db.rankWindow = name
                    return name, #names
                end
            end
        end
    end
    return nil, #names
end
NS.conjureRankText = conjureRankText

-- Nothing in this client exposes Rank Points to Lua. Every rank, honor and
-- season identifier the executable registers was checked: there is no getter,
-- and the window's own wording is not in the binary either, so its text is
-- built by FrameXML. That text is therefore the only source there is.
--
-- FrameXML fills it in an update function, and calling that directly fills
-- the font strings without the window ever being shown. The names are found
-- rather than guessed: anything called PVP*_Update* is a display refresher.
-- Showing the window is what fills its text, because the work happens in an
-- OnShow handler. That handler can be called straight out, which does the
-- same job with no frame shown, no flicker and nothing for the panel manager
-- to argue with. The frames to try are the ones the text was found on last
-- time, remembered by name across reloads.
local function pokeRememberedFrames()
    local db = ensureDB()
    local chain = db.rankChain
    if type(chain) ~= "table" or #chain == 0 then
        -- No chain saved yet, but an earlier version recorded the frame each
        -- line was found on. That is the innermost frame of the chain, which
        -- is the one most worth poking, so seed from it rather than making
        -- the player open the window again just to learn what is known.
        chain = {}
        if type(db.rankFSOn) == "string" then chain[#chain + 1] = db.rankFSOn end
        if type(db.totalFSOn) == "string" and db.totalFSOn ~= db.rankFSOn then
            chain[#chain + 1] = db.totalFSOn
        end
        if #chain == 0 then return 0 end
    end
    local poked = 0
    for _, name in ipairs(chain) do
        -- PvP-ish frames only, innermost first, and at most three of them.
        -- An outer ancestor such as CharacterFrame or UIParent can play a
        -- sound or reshuffle panels in its OnShow, and this runs on a timer.
        local lk = name:lower()
        if lk:find("pvp") or lk:find("rank") or lk:find("honor") then
            local fr = _G[name]
            if type(fr) == "table" and fr.GetScript then
                local okG, handler = pcall(fr.GetScript, fr, "OnShow")
                if okG and type(handler) == "function" and pcall(handler, fr) then
                    poked = poked + 1
                    if poked >= 3 then break end
                end
            end
        end
    end
    return poked
end

local updaters = nil
local function populatePvPWindow()
    -- Re-scanned while empty: FrameXML pieces can load after this addon does.
    if not updaters or #updaters == 0 then
        updaters = {}
        for k, v in pairs(_G) do
            if type(k) == "string" and type(v) == "function"
               and k:find("^PVP") and k:find("_Update") then
                updaters[#updaters + 1] = k
            end
        end
        table.sort(updaters)
    end
    local ran = 0
    for _, name in ipairs(updaters) do
        -- No arguments: these refresh from the player's own state. Guarded,
        -- because one that wants a frame argument simply errors and is skipped.
        if pcall(_G[name]) then ran = ran + 1 end
    end
    return ran, updaters, pokeRememberedFrames()
end
NS.populatePvPWindow = populatePvPWindow

-- The PvP window's font strings do not exist until it has been opened once,
-- and the search is only worth repeating while something is still missing.
--
-- Hunting is expensive: it walks every frame in the interface, runs the
-- FrameXML refreshers and may show a window to itself. So only the callers
-- that are worth that cost ask for it - the poll timer, the window's own
-- OnShow and the slash commands - and they pass true. Everything that merely
-- wants to display a number reads what has already been found, or falls back
-- to the cached figure, which is what it would show anyway.
local lastHunt = 0
local function ensureRankStrings(allowHunt)
    if rankFS and totalFS then
        -- The figures can be in hand before the number and the title are:
        -- those are looked for in the window the figures came from, which is
        -- only known once they have been found.
        if allowHunt and not levelFS then findLevelStrings() end
        return
    end
    if not allowHunt then return end
    -- A floor under the hunt rate, so a burst of windows opening at once
    -- cannot stack several sweeps into one frame.
    local now = (_G.GetTime and GetTime()) or 0
    if lastHunt > 0 and (now - lastHunt) < 5 then return end
    lastHunt = now
    populatePvPWindow()
    findRankStrings()
    -- Last resort, and the one that needs nothing from the player: show the
    -- window to itself for the length of a statement.
    if not (rankFS and totalFS) then conjureRankText() end
    findLevelStrings(true)
end

-- Hooking the window's OnShow means the addon picks the strings up the moment
-- they appear, instead of waiting for the next poll.
local function hookPvPFrames()
    for _, name in ipairs({ "PVPFrame", "PVPParentFrame", "PVPRankFrame",
                            "PVPHelperFrame", "PVPUIFrame", "HonorFrame",
                            "CharacterFrame", "PVPScoreFrame" }) do
        local fr = _G[name]
        if fr and not hooked[name] and type(fr) == "table" and fr.HookScript then
            local ok = pcall(fr.HookScript, fr, "OnShow", function()
                after(0.25, function()
                    -- Worth the hunt: the window going up is the one moment
                    -- the strings are certain to exist.
                    ensureRankStrings(true)
                    if NS.ReadRankNow then NS.ReadRankNow() end
                    if NS.Refresh then NS.Refresh() end
                end)
            end)
            if ok then hooked[name] = true end
        end
    end
end
NS.hookPvPFrames = hookPvPFrames

-- Rank point gains announced in chat, e.g. "You have earned 25 Rank Points."
-- This works whether or not the PvP window has ever been opened.
local function rankPointsInMessage(msg)
    if type(msg) ~= "string" then return nil end
    -- Cheap gate first: lowering every combat message allocates a string per
    -- line, and in a battleground there are a great many lines.
    if not msg:find("[Rr]ank") then return nil end
    if not msg:lower():find("rank point") then return nil end
    local digits = msg:match("([%d][%d,]*)%s*[Rr]ank%s*[Pp]oint")
                or msg:match("[Rr]ank%s*[Pp]oints?[^%d]*([%d][%d,]*)")
    if not digits then return nil end
    local n = tonumber((digits:gsub("[^%d]", "")))
    if n and n > 0 then return n end
    return nil
end
NS.rankPointsInMessage = rankPointsInMessage

-- Same guard as classify: the match, not the read, is what a secret string
-- refuses, so the match happens inside the pcall too.
local function fsPair(fs)
    if not fs then return nil end
    local ok, a, b = pcall(function() return parsePair(fs:GetText()) end)
    if ok then return a, b end
    return nil
end

-- "Rank 5 - First Sergeant" -> 5, and the Civilian line -> 0.
local function fsLevel()
    if levelFS then
        local ok, n = pcall(function()
            local t = levelFS:GetText()
            if type(t) ~= "string" then return nil end
            return tonumber(t:lower():match("^rank%s+(%d+)"))
        end)
        if ok and n and n >= 1 and n <= 14 then return n end
    end
    if zeroFS then
        -- Read afresh rather than remembered: the same font string carries
        -- the real title the moment the character earns one.
        local ok, isZero = pcall(function()
            local t = zeroFS:GetText()
            return type(t) == "string" and string.lower(t) == ZERO_WORD
        end)
        if ok and isZero then return 0 end
    end
    return nil
end

-- The cumulative figure, used for per-match differences. Deliberately returns
-- nil rather than a remembered value: a stale total would make a match look
-- like it earned nothing, where nil lets a better source take over.
local function readRankTotal()
    local db = ensureDB()
    if db.currency.rankSource == "currency" then
        return currencyById(db.currency.rank)
    end
    ensureRankStrings()
    local a, b = fsPair(totalFS)
    if a then
        -- A window left closed since the last match still shows the figure
        -- from before it. This total only ever climbs, so a reading below
        -- what was carried forward is simply out of date.
        local r = db.rank
        if r and r.carried and r.total and a < r.total then
            return r.total, r.totalMax or b
        end
        cacheRank(nil, nil, a, b, nil)
        return a, b
    end
    return nil
end
NS.readRankTotal = readRankTotal

-- What the window displays: points, max, level.
local function readRankFull()
    local db = ensureDB()
    if db.currency.rankSource == "currency" then
        return currencyById(db.currency.rank)
    end
    if db.currency.rankSource == "unithonor" then
        local pts = tryCall("UnitHonor", "player")
        if pts then
            return pts, tryCall("UnitHonorMax", "player"), tryCall("UnitHonorLevel", "player")
        end
        return nil
    end
    ensureRankStrings()
    local a, b = fsPair(rankFS)
    local lvl = fsLevel()
    if a then
        local r = db.rank
        -- The same staleness as above. Points do not fall inside a week, so
        -- a window showing less than what was carried forward has not been
        -- opened since the match that earned it.
        --
        -- They do legitimately fall when the standing is recalculated, and
        -- that is not always visible as a change of rank: a bar can go from
        -- 1,430 / 1,950 to 1,075 / 2,350 and still call itself rank 8, the
        -- target having moved underneath it. So a bar of a different length
        -- counts as a recalculation just as a different rank does, and in
        -- both cases the window is believed over anything carried.
        if r and r.carried and r.pts and a < r.pts
           and ((not lvl) or (not r.level) or lvl == r.level)
           and ((not b) or (not r.max) or b == r.max) then
            return r.pts, r.max or b, r.level or lvl
        end
        cacheRank(a, b, nil, nil, lvl)
        -- The window has caught up, so there is nothing left to carry.
        if r then r.carried = nil end
        return a, b, lvl or (db.rank and db.rank.level)
    end
    -- Nothing on screen: show the last reading rather than a blank, flagged
    -- as remembered by the fourth return so the display can say so.
    local r = db.rank
    if r and r.pts then return r.pts, r.max, r.level, r.when end
    return nil
end

-- Forces a fresh read of everything the PvP window shows, caching as it goes.
-- Every caller of this is a deliberate act - the window opening, the minimap
-- button being right clicked, a slash command - so it may hunt. Nothing that
-- runs off an event calls it.
function NS.ReadRankNow()
    -- A deliberate read, so whatever the window says is the truth of it and
    -- any figure carried forward from chat stands aside. This is also the
    -- way out if chat ever over-reported: the readers prefer a carried
    -- figure to a smaller one, and without this they would go on doing so.
    local fdb = ensureDB()
    if fdb.rank then fdb.rank.carried = nil end
    ensureRankStrings(true)
    findLevelStrings(true)
    readRankTotal()
    readRankFull()
end

local function readRank()
    local pts = readRankFull()
    return pts
end

local function readHonor()
    local db = ensureDB()
    local qty = currencyById(db.currency.honor)
    return qty
end

NS.readRank, NS.readHonor, NS.readRankFull = readRank, readHonor, readRankFull
NS.ensureRankStrings = ensureRankStrings

--------------------------------------------------------------------------
-- Bags: marks held, and which Satin pieces are already owned
--------------------------------------------------------------------------

-- Returns hyperlink, stackCount for a bag slot, across both API shapes.
-- Returns hyperlink, stackCount, icon. The old API hands the icon back first
-- and the link seventh; the newer one puts both on a table.
local function bagSlot(bag, slot)
    if not GetSlotInfo then return nil, 0, nil end
    local a, b, _, _, _, _, g = GetSlotInfo(bag, slot)
    if type(a) == "table" then
        return a.hyperlink, a.stackCount or 1, a.iconFileID
    end
    return g, b or 1, a
end

-- One pass over bags and equipped slots: item name -> count.
--
-- Cached, because a single refresh asks for it twice - once for the marks and
-- once for the owned pieces - and because bag and equipment events arrive in
-- bursts. The events below clear the cache the moment either actually
-- changes; the few seconds' life is only a backstop for a change that fires
-- no event at all.
local invHave, invIcons, invWhen = nil, nil, 0
-- The same scan keyed by item id, which is the half that answers
-- before the server has told the client what anything is called.
local invById, invIconById = nil, nil

local function invalidateInventory()
    invHave, invIcons, invWhen = nil, nil, 0
    invById, invIconById = nil, nil
end
NS.invalidateInventory = invalidateInventory

local function collectInventory()
    local now = (_G.GetTime and GetTime()) or 0
    if invHave and (now - invWhen) < 5 then
        return invHave, invIcons, invById, invIconById
    end
    local have, icons = {}, {}
    -- The same contents again, keyed by item id. A link carries its id
    -- whether or not the client has heard of the item yet, where the name
    -- in it is filled in from the server and is missing for the first
    -- seconds of a session.
    local haveId, iconsById = {}, {}
    for bag = 0, 4 do
        local slots = GetNumSlots and GetNumSlots(bag) or 0
        for slot = 1, slots do
            local link, count, icon = bagSlot(bag, slot)
            if link then
                local name = link:match("%[(.-)%]")
                if name then
                    have[name] = (have[name] or 0) + (count or 1)
                    if icon then icons[name] = icon end
                end
                local id = tonumber(link:match("item:(%d+)"))
                if id then
                    haveId[id] = (haveId[id] or 0) + (count or 1)
                    if icon then iconsById[id] = icon end
                end
            end
        end
    end
    for _, p in ipairs(NS.SET) do
        -- Worn pieces, by id. This call answers from the character's own
        -- equipment and needs nothing fetched.
        local id = nil
        if _G.GetInventoryItemID then
            local ok, got = pcall(GetInventoryItemID, "player", p.slotId)
            if ok and got then id = got end
        end
        if not id then
            local link = GetInventoryItemLink("player", p.slotId)
            if link then id = tonumber(link:match("item:(%d+)")) end
        end
        if id then haveId[id] = math.max(haveId[id] or 0, 1) end
    end
    invHave, invIcons, invById, invIconById, invWhen =
        have, icons, haveId, iconsById, now
    return have, icons, haveId, iconsById
end

function NS.GetMarks()
    local have, icons = collectInventory()
    local counts, names, art = {}, {}, {}
    for _, bg in ipairs(NS.BGS) do counts[bg.key] = 0 end
    for name, count in pairs(have) do
        if name:lower():find("mark of honor") then
            for _, bg in ipairs(NS.BGS) do
                if name:lower():find(bg.markWord:lower(), 1, true) then
                    counts[bg.key] = (counts[bg.key] or 0) + count
                    names[bg.key] = name
                    art[bg.key] = icons[name]
                end
            end
        end
    end
    return counts, names, art
end

-- Spending a seal does not change the piece: it replaces it. The slot that
-- held a Satin Waist comes back holding a Premier Legionnaire's Satin Cinch,
-- a different item with a different id, and nothing in the client links the
-- two. So the worn item is judged on what it says about itself: the tier
-- word the panel prints over the grid, the name of the set on show, and a
-- quality the blue piece never reaches.
local function wornUpgrade(slotId)
    if type(slotId) ~= "number" then return false end
    local set = NS.CURRENT_SET
    local setWord = set and set.name
    if type(setWord) ~= "string" or setWord == "" then return false end
    local ok, name, quality = pcall(function()
        local link = _G.GetInventoryItemLink
            and GetInventoryItemLink("player", slotId) or nil
        if not link then return nil, nil end
        if _G.C_Item and C_Item.GetItemInfo then
            local n, _, q = C_Item.GetItemInfo(link)
            return n, q
        end
        if _G.GetItemInfo then
            local n, _, q = GetItemInfo(link)
            return n, q
        end
        return nil, nil
    end)
    if not ok or type(name) ~= "string" then return false end
    -- Epic is 4. The blue the seal replaces cannot reach it, so quality
    -- alone rules out the piece this is meant to supersede.
    if type(quality) ~= "number" or quality < 4 then return false end
    local lower = string.lower(name)
    local tier = string.lower(NS.TIER_WORD or "Premier")
    return (lower:find(tier, 1, true) ~= nil)
       and (lower:find(string.lower(setWord), 1, true) ~= nil)
end
NS.WornUpgrade = wornUpgrade

function NS.GetOwned()
    local _, _, haveId, iconsById = collectInventory()
    local owned, count, art, upgraded = {}, 0, {}, {}
    for _, p in ipairs(NS.SET) do
        -- Keyed by slot rather than by the piece's own key, because the
        -- seals name the same slots differently: a belt and a waist.
        local up = wornUpgrade(p.slotId)
        if up then upgraded[p.slotId] = true end
        -- A slot already wearing the epic has nothing left to buy, even
        -- though the blue it was made from is nowhere in the bags.
        if (p.id and haveId[p.id]) or up then
            owned[p.key] = true
            count = count + 1
            -- The piece's own picture, for one sitting in a bag rather than
            -- worn, where the character sheet has nothing to offer.
            if p.id and iconsById[p.id] then art[p.key] = iconsById[p.id] end
        end
    end
    return owned, count, art, upgraded
end

--------------------------------------------------------------------------
-- Pictures
--------------------------------------------------------------------------

-- An item's icon straight out of the client's item database, which needs
-- neither the item in a bag nor a visit to the vendor that sells it. Only
-- hits are remembered: a miss is cheap to repeat and may stop being one.
local iconById = {}

function NS.ItemIcon(id)
    if type(id) ~= "number" then return nil end
    if iconById[id] then return iconById[id] end
    local tex
    if _G.C_Item and C_Item.GetItemIconByID then
        local ok, t = pcall(C_Item.GetItemIconByID, id)
        if ok and t then tex = t end
    end
    if not tex and _G.GetItemIcon then
        local ok, t = pcall(GetItemIcon, id)
        if ok and t then tex = t end
    end
    if tex then iconById[id] = tex end
    return tex
end

-- What a piece, a seal and a token actually look like, learned from the shop
-- rather than guessed at. The cost side is the valuable half: a battleground
-- token appears there with its art even for someone holding none of them,
-- which is the only way to picture one that has never been earned.
--
-- Kept in the saved variables, so a single visit to the vendor is enough and
-- the pictures survive a reload.
local function shelf()
    local db = ensureDB()
    db.art = db.art or {}
    db.art.piece = db.art.piece or {}
    db.art.seal  = db.art.seal  or {}
    db.art.mark  = db.art.mark  or {}
    return db.art
end
NS.GetVendorArt = shelf

local function noteCost(art, name, texture)
    if type(name) ~= "string" or not texture then return end
    local lower = name:lower()
    if lower:find("mark of honor", 1, true) then
        for _, bg in ipairs(NS.BGS) do
            if lower:find(bg.markWord:lower(), 1, true) then
                art.mark[bg.key] = texture
            end
        end
    elseif lower:find("honor", 1, true) then
        -- The honor currency itself, which is what a price is paid in.
        art.honor = texture
    end
end

-- The honor currency's picture, for showing a price the way the vendor does.
-- Remembered once found: the answer never changes, and the merchant scan
-- supplies it too for a client whose currency call hands back nothing.
function NS.HonorIcon()
    local art = shelf()
    if art.honor then return art.honor end
    local db = ensureDB()
    local id = db.currency.honor
    if id and C_CI and C_CI.GetCurrencyInfo then
        local ok, a, _, c = pcall(C_CI.GetCurrencyInfo, id)
        if ok then
            if type(a) == "table" and a.iconFileID then
                art.honor = a.iconFileID
            elseif type(a) == "string" and c then
                -- The older shape: name, amount, texture.
                art.honor = c
            end
        end
    end
    return art.honor
end

local function scanMerchant()
    if not (_G.GetMerchantNumItems and _G.GetMerchantItemInfo) then return 0 end
    local art = shelf()
    local okN, n = pcall(GetMerchantNumItems)
    if not okN or type(n) ~= "number" then return 0 end
    local costs = _G.GetMerchantItemCostInfo and _G.GetMerchantItemCostItem

    local learned = 0
    for i = 1, n do
        local ok, name, texture = pcall(GetMerchantItemInfo, i)
        if ok and type(name) == "string" and texture then
            for _, p in ipairs(NS.SET) do
                if name == p.name and art.piece[p.key] ~= texture then
                    art.piece[p.key] = texture
                    learned = learned + 1
                end
            end
            for _, s in ipairs(NS.SEALS) do
                if name == s.name and art.seal[s.key] ~= texture then
                    art.seal[s.key] = texture
                    learned = learned + 1
                end
            end
        end
        -- Every item lists what it costs, and a token shows up there by name
        -- and picture whether or not the player has ever held one.
        if costs then
            local okC, howMany = pcall(GetMerchantItemCostInfo, i)
            if okC and type(howMany) == "number" then
                for c = 1, howMany do
                    local okI, tex, _, link, currency = pcall(GetMerchantItemCostItem, i, c)
                    if okI and tex then
                        local cname = currency
                        if type(link) == "string" then
                            cname = link:match("%[(.-)%]") or currency
                        end
                        noteCost(art, cname, tex)
                    end
                end
            end
        end
    end
    return learned
end
NS.ScanMerchant = scanMerchant

-- How many of each epic upgrade seal are sitting in the bags, with the icon
-- the bag is drawing for it.
function NS.GetSeals()
    local have, icons, haveId, iconsById = collectInventory()
    local held, art = {}, {}
    for _, s in ipairs(NS.SEALS or {}) do
        -- By id first: the bags can answer that before the client has been
        -- told what any of it is called. The name is the older way in.
        local n = (s.id and haveId[s.id]) or have[s.name]
        if n then
            held[s.key] = n
            art[s.key] = (s.id and iconsById[s.id]) or icons[s.name]
        end
    end
    return held, art
end

--------------------------------------------------------------------------
-- Reputation with the battleground factions
--------------------------------------------------------------------------

-- Two shapes of the same call: the namespaced one hands back a table, the
-- old one a run of values. Normalised to one table either way.
local function factionAt(i)
    local C = _G.C_Reputation
    if C and C.GetFactionDataByIndex then
        local ok, d = pcall(C.GetFactionDataByIndex, i)
        if not ok or type(d) ~= "table" then return nil end
        return { name = d.name, standing = d.reaction,
                 min = d.currentReactionThreshold,
                 max = d.nextReactionThreshold,
                 value = d.currentStanding,
                 header = d.isHeader, collapsed = d.isCollapsed }
    end
    if not _G.GetFactionInfo then return nil end
    local ok, name, _, standing, barMin, barMax, barValue, _, _, isHeader, isCollapsed =
        pcall(GetFactionInfo, i)
    if not ok or type(name) ~= "string" then return nil end
    return { name = name, standing = standing, min = barMin, max = barMax,
             value = barValue, header = isHeader, collapsed = isCollapsed }
end

local function numFactions()
    local C = _G.C_Reputation
    if C and C.GetNumFactions then
        local ok, n = pcall(C.GetNumFactions)
        if ok and n then return n end
    end
    if _G.GetNumFactions then
        local ok, n = pcall(GetNumFactions)
        if ok and n then return n end
    end
    return 0
end

local function setHeader(i, open)
    local C = _G.C_Reputation
    local named = open and "ExpandFactionHeader" or "CollapseFactionHeader"
    if C and C[named] then pcall(C[named], i) return end
    if _G[named] then pcall(_G[named], i) end
end

-- The battleground factions sit under one header - Horde Forces on this side,
-- Alliance Forces on the other. A collapsed header hides its own children
-- from the list, so it is opened for the read and put back as it was found.
--
-- Cached for a few seconds: reputation moves slowly, and the expand and
-- collapse fire a faction update of their own that would otherwise invite a
-- refresh straight back into here.
local forcesList, forcesName, forcesWhen = nil, nil, 0

function NS.GetForces()
    local now = (_G.GetTime and GetTime()) or 0
    if forcesList and (now - forcesWhen) < 10 then return forcesList, forcesName end

    local out, header = {}, nil
    local n = numFactions()
    local idx, wasCollapsed = nil, false
    for i = 1, n do
        local fac = factionAt(i)
        if fac and fac.header and type(fac.name) == "string"
           and fac.name:lower():find("forces", 1, true) then
            idx, wasCollapsed, header = i, fac.collapsed and true or false, fac.name
            break
        end
    end

    if idx then
        if wasCollapsed then
            setHeader(idx, true)
            n = numFactions()
        end
        for i = idx + 1, n do
            local fac = factionAt(i)
            if not fac or fac.header then break end
            out[#out + 1] = fac
        end
        if wasCollapsed then setHeader(idx, false) end
    end

    forcesList, forcesName, forcesWhen = out, header, now
    return out, header
end

--------------------------------------------------------------------------
-- Battleground sessions
--------------------------------------------------------------------------
local finishing = false

local function finishSession()
    local db = ensureDB()
    -- Once per battleground, and the figure it produces is the whole point of
    -- the addon, so this reading is worth a hunt even though a display is not.
    ensureRankStrings(true)
    local p = db.pending
    finishing = false
    db.pending = nil
    if not p then return end

    -- A remembered figure is no use for a difference: both ends of the
    -- subtraction would be the same stale number and the match would look
    -- like it earned nothing. Only a live reading counts here.
    local rankNow, maxNow, levelNow, staleRank = readRankFull()
    local liveRank = (rankNow and not staleRank) and rankNow or nil
    local totalNow = readRankTotal()

    -- A figure carried forward from a previous match reads as current, and
    -- for display it is. It is not a reading though, and both ends of the
    -- subtractions below would be the same carried number, which would score
    -- this match as a zero. Chat is checked before either of them and is
    -- unaffected; these two simply stand down.
    if db.rank and db.rank.carried then
        liveRank, totalNow = nil, nil
    end
    local honorNow = readHonor() or 0

    local bg  = NS.BG_BY_ZONE[p.zone]
    local key = bg and bg.key or p.zone

    -- Four ways to tell what the match gave, best first. If none of them can
    -- answer, the gain is unknown - which is reported as unknown, not as zero.
    local dRank, how
    if bg and bg.noRank then
        -- This place awards none at all. Zero is the true figure here, not a
        -- reading that failed, so it must not be counted as one.
        dRank, how = 0, "not awarded here"
    elseif (p.rankChat or 0) > 0 then
        -- Counted as it happened, so the PvP window need never have been open.
        dRank, how = p.rankChat, "chat"
    elseif totalNow and p.total then
        -- The cumulative figure never resets, so a plain difference is safe.
        dRank, how = math.max(0, totalNow - p.total), "total"
    elseif liveRank and levelNow and p.level and levelNow > p.level and p.max then
        -- Ranked up mid-match: the bar reset, so credit the rest of the old one.
        dRank, how = math.max(0, p.max - (p.rank or 0)) + liveRank, "rank up"
    elseif liveRank and p.rank then
        dRank, how = math.max(0, liveRank - p.rank), "points"
    else
        dRank, how = nil, "unreadable"
    end
    db.lastHow = how
    local dHonor = math.max(0, honorNow - (p.honor or 0))

    -- The figures on screen are read out of the PvP window, and that window
    -- does not keep itself up to date while it is closed. Without this the
    -- panel and the strip go on showing the reading from before the match
    -- until it is next opened, even though chat has already said what the
    -- match gave. So the remembered reading is carried forward by that much
    -- instead of waiting to be taken again.
    if dRank and dRank > 0 then
        local r = db.rank
        if r then
            -- The baseline the match was measured from, where there was a
            -- live one: every way of working out the gain above starts from
            -- it, so adding the gain back lands exactly where a fresh
            -- reading would. Otherwise carry the last remembered figure.
            local base = p.rank or r.pts
            if base then
                local pts = base + dRank
                -- The next rank's own bar is not something chat has said, so
                -- a gain that runs past the top of this one is held at full
                -- until the window is opened and read properly.
                if r.max and r.max > 0 and pts > r.max then pts = r.max end
                r.pts = pts
            end
            local baseTotal = p.total or r.total
            if baseTotal then
                local tot = baseTotal + dRank
                if r.totalMax and r.totalMax > 0 and tot > r.totalMax then
                    tot = r.totalMax
                end
                r.total = tot
            end
            -- Carried forward from a source the addon already trusts above
            -- every other, so it is as current as a reading taken now.
            r.when = time()
            -- Flagged, because the window itself still shows the older
            -- figure and the readers would otherwise take it back.
            r.carried = true
        end
    end

    local t = db.totals[key] or { runs = 0, rank = 0, honor = 0, name = p.zone }
    t.runs  = t.runs  + 1
    t.rank  = t.rank  + (dRank or 0)
    -- Counted so the per-instance rank total can say it is an undercount
    -- rather than quietly presenting itself as complete.
    t.missed = (t.missed or 0) + (dRank and 0 or 1)
    t.honor = t.honor + dHonor
    t.name  = p.zone
    db.totals[key] = t

    db.last = {
        zone   = p.zone,
        key    = key,
        rank   = dRank,
        noRank = (bg and bg.noRank) or nil,
        honor = dHonor,
        when  = time(),
        mins  = math.max(0, math.floor((time() - (p.start or time())) / 60)),
    }
    table.insert(db.history, 1, db.last)
    while #db.history > 50 do table.remove(db.history) end

    if bg and bg.noRank then
        say(string.format("%s: |cffea7183+%s|r Honor (%d min). No Rank Points here.",
            p.zone, comma(dHonor), db.last.mins))
    elseif dRank then
        say(string.format("%s: |cff55d6a0+%s|r Rank Points, |cffea7183+%s|r Honor (%d min)",
            p.zone, comma(dRank), comma(dHonor), db.last.mins))
    else
        say(string.format("%s: |cffea7183+%s|r Honor (%d min). Rank Points could not be read -",
            p.zone, comma(dHonor), db.last.mins))
        say("  open your PvP window once and they are counted from then on.")
    end

    if NS.Refresh then NS.Refresh() end
end

local function checkZone()
    local db = ensureDB()
    local _, instType = IsInInstance()
    local zone = GetRealZoneText() or ""

    if instType == "pvp" then
        if not db.pending or db.pending.zone ~= zone then
            -- rank is left nil when the figure is only remembered, so the
            -- match is scored as unreadable instead of as a zero gain. Worth
            -- a hunt for the same reason the finish is: this is the baseline
            -- the whole match is measured against.
            ensureRankStrings(true)
            local pts, max, level, stale = readRankFull()
            db.pending = {
                zone     = zone,
                rank     = (pts and not stale) and pts or nil,
                max      = max,
                level    = level,
                total    = readRankTotal(),
                rankChat = 0,
                honor    = readHonor() or 0,
                start    = time(),
            }
        end
        finishing = false
    elseif db.pending and not finishing then
        -- The end-of-match award can land a moment after the zone change.
        finishing = true
        after(4, finishSession)
    end
    if NS.Refresh then NS.Refresh() end
end
NS.checkZone = checkZone

--------------------------------------------------------------------------
-- Slash commands
--------------------------------------------------------------------------
-- Prints a list of names packed onto as few chat lines as possible, so a
-- long result stays readable instead of scrolling the window away.
local function sayList(label, list, cap)
    if #list == 0 then
        say(string.format("  %s: none", label))
        return
    end
    say(string.format("  %s (%d):", label, #list))
    local line = ""
    for i = 1, math.min(#list, cap or 24) do
        local k = list[i]
        if #line + #k > 66 then say("    " .. line) line = "" end
        line = line .. (line == "" and "" or ", ") .. k
    end
    if line ~= "" then say("    " .. line) end
    if #list > (cap or 24) then
        say(string.format("    ... and %d more", #list - (cap or 24)))
    end
end

local function printScan()
    local db = ensureDB()
    say("--- scan ---")
    say(string.format("Client build: %s  Interface: %s",
        tostring((select(2, GetBuildInfo()))), tostring((select(4, GetBuildInfo())))))

    local list = discoverCurrencies(true)
    say(string.format("Currencies visible: %d", #list))
    local shown = 0
    for _, c in ipairs(list) do
        if c.id and shown < 40 then
            say(string.format("  [%d] %s = %s", c.id, tostring(c.name), comma(c.quantity or 0)))
            shown = shown + 1
        end
    end
    if shown == 0 then
        say("  |cffea7183No currencies could be read on this client.|r")
    end

    local rp, rpMax, rpLevel = readRankFull()
    say(string.format("Rank Points source: %s (%s)  value: %s%s%s",
        tostring(db.currency.rankSource or "none"), tostring(db.currency.rankName or "?"),
        tostring(rp),
        rpMax and (" / " .. tostring(rpMax)) or "",
        rpLevel and ("  rank " .. tostring(rpLevel)) or ""))
    say(string.format("Honor id: %s (%s)  value: %s",
        tostring(db.currency.honor), tostring(db.currency.honorName), tostring(readHonor())))

    local marks, markNames = NS.GetMarks()
    for _, bg in ipairs(NS.BGS) do
        say(string.format("  %s marks: %d  (%s)", bg.short, marks[bg.key] or 0,
            tostring(markNames[bg.key] or "item not in bags")))
    end

    local _, ownedCount = NS.GetOwned()
    say(string.format("Satin pieces detected on this character: %d / 8", ownedCount))

    local pvpFns = { "C_PvP", "C_SeasonInfo", "C_CurrencyInfo", "GetPVPRankProgress", "UnitPVPRank" }
    local present = {}
    for _, n in ipairs(pvpFns) do
        if _G[n] then present[#present + 1] = n end
    end
    say("Present: " .. (#present > 0 and table.concat(present, ", ") or "none"))
    say("--- end scan ---")
end

-- Deep hunt for wherever Forever keeps Rank Points. Run with the PvP window
-- open: if the value is on screen, the frame holding it is the strongest clue.
local function probeRank()
    say("--- probe ---")

    -- 1. The likeliest shape: the retail honor-level system, where points, a
    -- per-rank maximum and a rank number are just what the PvP window shows.
    local pts = tryCall("UnitHonor", "player")
    local max = tryCall("UnitHonorMax", "player")
    local lvl = tryCall("UnitHonorLevel", "player")
    say(string.format("UnitHonor: %s   UnitHonorMax: %s   UnitHonorLevel: %s",
        tostring(pts), tostring(max), tostring(lvl)))
    if pts and max then
        say(string.format("  |cff55d6a0Reads %s / %s|r - does that match your PvP window?",
            comma(pts), comma(max)))
    end

    -- 2. Globals worth seeing: localisation strings are skipped, as the 442
    -- of them drowned everything useful last time.
    local names = {}
    for k, v in pairs(_G) do
        if type(k) == "string" and type(v) ~= "string" and k:lower():find("rank") then
            names[#names + 1] = string.format("%s (%s)", k, type(v))
        end
    end
    table.sort(names)
    say(string.format("Non-string globals matching 'rank': %d", #names))
    for i = 1, math.min(#names, 20) do say("  " .. names[i]) end

    -- 3. Every C_PvP member. The filtered list may have hidden the answer.
    local tbl = _G.C_PvP
    if type(tbl) == "table" then
        local fns = {}
        for k, v in pairs(tbl) do
            if type(v) == "function" then fns[#fns + 1] = k end
        end
        table.sort(fns)
        say(string.format("C_PvP has %d functions:", #fns))
        local line = ""
        for _, k in ipairs(fns) do
            if #line + #k > 68 then say("  " .. line) line = "" end
            line = line .. (line == "" and "" or ", ") .. k
        end
        if line ~= "" then say("  " .. line) end
    else
        say("C_PvP: absent")
    end

    -- 3. Any text on screen that reads "Rank Point".
    if _G.EnumerateFrames then
        local found, seen = 0, 0
        local fr = EnumerateFrames()
        while fr and seen < 20000 and found < 12 do
            seen = seen + 1
            local ok, regions = pcall(function() return { fr:GetRegions() } end)
            if ok and regions then
                for _, rg in ipairs(regions) do
                    if rg and rg.GetObjectType and rg:GetObjectType() == "FontString" then
                        -- classify filters out secret strings, so the text is
                        -- safe to print once it has come back from there.
                        local kind = classify(rg)
                        if kind == "rank" or kind == "total" then
                            local okT, t = pcall(rg.GetText, rg)
                            local n = fr.GetName and fr:GetName() or nil
                            say(string.format("  |cff55d6a0%s|r  on frame: %s",
                                okT and t or "?", tostring(n or "<unnamed>")))
                            found = found + 1
                        end
                    end
                end
            end
            fr = EnumerateFrames(fr)
        end
        say(string.format("Frames searched: %d, 'Rank Point' texts found: %d", seen, found))
        if found == 0 then
            say("  Open the PvP window first, then run |cffffd100/satin probe|r again.")
        end
    else
        say("EnumerateFrames is absent, cannot search on-screen text.")
    end

    say("--- end probe ---")
end

-- Short, focused report on where Rank Points are being read from.
local function reportRank()
    local db = ensureDB()
    local ran, found, poked = populatePvPWindow()
    local seen = findRankStrings(true)
    say(string.format("--- rank points --- (searched %d frames)", seen))

    local rp, rpMax = fsPair(rankFS)
    local tp, tpMax = fsPair(totalFS)
    if rp then
        say(string.format("  Rank Points line: |cff55d6a0%s / %s|r", comma(rp), comma(rpMax)))
    else
        say("  Rank Points line: |cffea7183not found|r")
    end
    if tp then
        say(string.format("  Total Rank Progress: |cff55d6a0%s / %s|r", comma(tp), comma(tpMax)))
    else
        say("  Total Rank Progress: |cffea7183not found|r")
    end
    -- What is remembered, and whether it was carried forward from chat
    -- rather than read. The last line is the one that matters when the
    -- panel and the strip disagree: it is what both of them are handed.
    local r = db.rank
    if r then
        say(string.format("  Remembered: %s / %s, rank %s",
            comma(r.pts or 0), comma(r.max or 0), tostring(r.level or "?")))
        say(string.format("  Remembered total: %s / %s",
            comma(r.total or 0), comma(r.totalMax or 0)))
        say("  Carried from chat: "
            .. (r.carried and "|cff55d6a0yes|r" or "no"))
    else
        say("  Nothing remembered yet.")
    end
    local given, givenMax, givenLvl = readRankFull()
    say(string.format("  Handed to the panel and strip: |cff55d6a0%s / %s|r, rank %s",
        comma(given or 0), comma(givenMax or 0), tostring(givenLvl or "?")))

    -- Every line on screen that reads like one of these figures. More than
    -- one means the wrong one can be picked, and the one inside the PvP
    -- window is the only one worth reading.
    local cands = NS.lastRankCandidates
    if type(cands) == "table" and #cands > 0 then
        say(string.format("  %d line(s) on screen look like this:", #cands))
        for i = 1, math.min(#cands, 8) do
            local c = cands[i]
            local t = stripColour(tostring(c.text or ""))
            if string.len(t) > 46 then t = string.sub(t, 1, 46) .. "..." end
            t = t:gsub("|", "||")
            say(string.format("    %s %s %s  %s  (%s)",
                c.pvp and "|cff55d6a0[PvP]|r" or "|cffea7183[other]|r",
                c.strict and "|cff55d6a0[labelled]|r" or "|cffea7183[loose]|r",
                c.kind, t, tostring(c.name)))
        end
    else
        say("  No lines on screen look like these figures.")
    end

    -- Only when something is missing: on a good read the 124-frame dump is
    -- noise that scrolls the useful lines away.
    if not rp or not tp then
        say(string.format("  Refreshers: %d of %d ran. OnShow handlers poked: %d",
            ran or 0, found and #found or 0, poked or 0))
        if type(db.rankChain) == "table" and #db.rankChain > 0 then
            sayList("Remembered frames", db.rankChain, 12)
        else
            say("  No frame remembered yet - open the PvP window once and")
            say("  this fills itself in, after which it should not be needed.")
        end
        sayList("Refreshers found", found or {}, 12)
    end

    say("  Source in use: " .. tostring(db.currency.rankSource))
    if db.rankFSOn or db.totalFSOn then
        say(string.format("  Read from: %s / %s",
            tostring(db.rankFSOn or "?"), tostring(db.totalFSOn or "?")))
    end
    findLevelStrings(true)
    local lvl = fsLevel()
    say(string.format("  Rank level: %s (from %s)",
        tostring(lvl or "not read"),
        (lvl == 0) and "the Civilian line" or tostring(db.levelFSOn or "?")))
    say("  Searched under: " .. tostring(db.levelRoot or "?"))
    local r = db.rank
    if r and r.when then
        say(string.format("  Remembered: %s / %s, total %s, rank %s (%d min ago)",
            comma(r.pts or 0), comma(r.max or 0), comma(r.total or 0),
            tostring(r.level or "?"), math.floor((time() - r.when) / 60)))
    end
    if db.pending then
        say(string.format("  Heard in chat this match: %s", comma(db.pending.rankChat or 0)))
    end
    if db.lastHow then
        say("  Last match was measured by: " .. tostring(db.lastHow))
    end
end

SLASH_SATINTRACKER1 = "/satin"
SlashCmdList["SATINTRACKER"] = function(msg)
    local db = ensureDB()
    local cmd, arg = (msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")

    if cmd == "scan" then
        printScan()
    elseif cmd == "probe" then
        probeRank()
    elseif cmd == "rp" then
        reportRank()
    elseif cmd == "setrank" then
        local id = tonumber(arg)
        if id then
            db.currency.rank = id
            db.currency.rankSource = "currency"
            db.currency.manual = true
            db.currency.rankName = select(2, currencyById(id)) or "?"
            say("Rank Points currency set to id " .. id .. " (" .. tostring(db.currency.rankName) .. ")")
            if NS.Refresh then NS.Refresh() end
        else
            say("Usage: /satin setrank <currency id>")
        end
    elseif cmd == "sethonor" then
        local id = tonumber(arg)
        if id then
            db.currency.honor = id
            db.currency.honorName = select(2, currencyById(id)) or "?"
            say("Honor currency set to id " .. id .. " (" .. tostring(db.currency.honorName) .. ")")
            if NS.Refresh then NS.Refresh() end
        else
            say("Usage: /satin sethonor <currency id>")
        end
    elseif cmd == "conjure" then
        if arg == "off" then
            db.ui.noConjure = true
            say("Will no longer show the PvP window to itself.")
        elseif arg == "on" then
            db.ui.noConjure = nil
            say("Window conjuring back on.")
        else
            db.rankWindow = nil     -- forget any previous winner and re-hunt
            local found, tried = NS.conjureRankText(true)
            if found then
                say("Rank text conjured from |cff55d6a0" .. found .. "|r.")
                NS.ReadRankNow()
                if NS.Refresh then NS.Refresh() end
            else
                say(string.format("Tried %d candidate windows, none had it.",
                    tried or 0))
                say("|cffffd100/satin conjure off|r stops it trying.")
            end
        end
    elseif cmd == "bar" then
        local what, rest = string.match(arg or "", "^(%S*)%s*(.*)$")
        what = string.lower(what or "")
        if what == "" then
            if NS.ToggleBar then
                say(NS.ToggleBar() and "Top bar shown. Drag it where you like."
                    or "Top bar hidden. |cffffd100/satin bar|r brings it back.")
            end
        elseif what == "scale" then
            local n = tonumber(rest)
            if n and NS.SetBarScale then
                say(string.format("Top bar scale set to %.2f.", NS.SetBarScale(n)))
            else
                local cur = NS.BarSize and NS.BarSize() or 1
                say(string.format("Scale is %.2f. Set it with "
                    .. "|cffffd100/satin bar scale 1.2|r, between 0.5 and 2.5.", cur))
            end
        elseif what == "width" then
            local n = tonumber(rest)
            if n and NS.SetBarWidth then
                say(string.format("Top bar width set to %d.", NS.SetBarWidth(n)))
            else
                -- Written out rather than folded into one line: "and" keeps
                -- only the first value, so the width would never be read.
                local cur = 440
                if NS.BarSize then
                    local _, w = NS.BarSize()
                    cur = w or cur
                end
                say(string.format("Width is %d. Set it with "
                    .. "|cffffd100/satin bar width 600|r, between 160 and 1200.",
                    cur))
            end
        elseif what == "reset" then
            if NS.ResetBarSize then NS.ResetBarSize() end
            say("Top bar back to its usual size.")
        else
            say("Usage: |cffffd100/satin bar|r to show or hide it, "
                .. "|cffffd100scale|r, |cffffd100width|r or |cffffd100reset|r "
                .. "to size it.")
        end
    elseif cmd == "minimap" then
        if NS.ToggleMinimap then
            say(NS.ToggleMinimap() and "Minimap button shown."
                or "Minimap button hidden. |cffffd100/satin minimap|r brings it back.")
            if NS.MinimapKind then say("Using: " .. NS.MinimapKind()) end
        end
    elseif cmd == "nudge" then
        local x, y = arg:match("^(%-?%d+)%s+(%-?%d+)$")
        if x and NS.CentreMinimapIcon then
            local ax, ay = NS.CentreMinimapIcon(tonumber(x), tonumber(y))
            say(string.format("Minimap icon moved to %d, %d.", ax, ay))
        else
            local off = db.ui.iconOff or { x = 0, y = 0 }
            say(string.format("Minimap icon offset is |cff55d6a0%d, %d|r.",
                off.x or 0, off.y or 0))
            say("Usage: |cffffd100/satin nudge 0 1|r - x then y, "
                .. "negative being left and down.")
        end
    elseif cmd == "icon" then
        if arg == "" then
            say("Usage: |cffffd100/satin icon Spell_Holy_SealOfWisdom|r")
            say("Any icon file name works; the Interface\\Icons part is added.")
        elseif NS.SetMinimapIcon then
            -- A bare name is the common case; a full path is passed through.
            local path = arg:find("\\", 1, true) and arg or ("Interface\\Icons\\" .. arg)
            NS.SetMinimapIcon(path)
            say("Minimap icon set to " .. path)
        end
    elseif cmd == "theme" then
        local want = string.lower(arg or "")
        if want == "" then
            local cur = (NS.ActiveTheme and NS.ActiveTheme()) or NS.THEME_DEFAULT
            say("Themes:")
            for _, key in ipairs(NS.THEME_ORDER or {}) do
                local t = NS.THEMES[key]
                local mark = (key == cur) and "|cff8fd47e  (in use)|r" or ""
                say(string.format("  |cffffd100%s|r - %s%s",
                    key, t.note or t.label or key, mark))
            end
            say("Pick one with |cffffd100/satin theme <name>|r")
        elseif NS.THEMES and NS.THEMES[want] then
            if NS.ApplyTheme and NS.ApplyTheme(want) then
                say("Theme set to " .. (NS.THEMES[want].label or want) .. ".")
            end
        else
            say("No theme called |cffffd100" .. arg .. "|r. Type "
                .. "|cffffd100/satin theme|r for the list.")
        end
    elseif cmd == "reset" then
        if arg == "confirm" then
            db.totals, db.history, db.last, db.pending = {}, {}, nil, nil
            say("Per-instance totals cleared.")
            if NS.Refresh then NS.Refresh() end
        else
            say("This clears every per-instance total. Type |cffffd100/satin reset confirm|r to go ahead.")
        end
    elseif cmd == "help" then
        say("/satin - show or hide the window")
        say("/satin scan - list currencies and what the addon found")
        say("/satin rp - where Rank Points are being read from")
        say("/satin probe - deep hunt for where Rank Points live")
        say("/satin conjure - hunt for the window that holds the rank text")
        say("/satin conjure off - stop it showing windows to themselves")
        say("/satin bar - show or hide the strip at the top of the screen")
        say("/satin bar scale <n> / width <n> / reset - size the strip")
        say("/satin minimap - show or hide the minimap button")
        say("/satin nudge x y - move the minimap icon within its ring")
        say("/satin icon <name> - change the minimap icon")
        say("/satin theme - list the themes, or set one with its name")
        say("/satin setrank <id> / sethonor <id> - set a currency by hand")
        say("/satin reset - clear per-instance totals")
    else
        if NS.Toggle then NS.Toggle() end
    end
end

--------------------------------------------------------------------------
-- Events
--------------------------------------------------------------------------

-- The registered events arrive in bursts: one honor tick can fire a currency
-- update, a bag update and a rank update together. Collapsing a burst into a
-- single refresh shortly after costs one pass instead of five.
local refreshQueued = false
local function queueRefresh()
    if refreshQueued then return end
    refreshQueued = true
    after(0.5, function()
        refreshQueued = false
        if NS.Refresh then NS.Refresh() end
    end)
end
NS.QueueRefresh = queueRefresh

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
ev:RegisterEvent("PLAYER_LEAVING_WORLD")
for _, e in ipairs({
    "CURRENCY_DISPLAY_UPDATE", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED",
    -- Chat carries rank point awards, which is the one source that works
    -- without the PvP window ever having been opened.
    "CHAT_MSG_COMBAT_HONOR_GAIN", "CHAT_MSG_SYSTEM", "CHAT_MSG_CURRENCY",
    "CHAT_MSG_COMBAT_FACTION_CHANGE", "CHAT_MSG_COMBAT_MISC_INFO",
    -- Fired when the rank bar moves, on clients that have them.
    "PLAYER_PVP_RANK_CHANGED", "PVP_RANK_UPDATE", "HONOR_XP_UPDATE",
    -- A vendor's list is where the pictures come from.
    "MERCHANT_SHOW", "MERCHANT_UPDATE",
}) do
    pcall(ev.RegisterEvent, ev, e)
end

-- The PvP window builds its font strings the first time it is opened, so the
-- addon keeps looking until it finds them and then stops. Once found the
-- references stay good for the session; only the hunt is expensive.
-- One chain only: PLAYER_ENTERING_WORLD fires again on every loading screen.
local watching, waitFor = false, 10
local function watchForPvPWindow()
    hookPvPFrames()
    if rankFS and totalFS then
        waitFor = 30            -- found: the hook does the work from here
    else
        ensureRankStrings(true)
        if rankFS or totalFS then
            waitFor = 30
            NS.ReadRankNow()
            if NS.Refresh then NS.Refresh() end
        else
            -- Nothing yet. Back off rather than sweeping every frame on a
            -- short timer for a player who never opens the PvP window.
            waitFor = math.min(waitFor * 1.5, 120)
        end
    end
    -- Guarded: without C_Timer the `after` shim runs its function at once,
    -- and rescheduling from in here would recurse forever.
    if _G.C_Timer and _G.C_Timer.After then after(waitFor, watchForPvPWindow) end
end

ev:SetScript("OnEvent", function(_, event, arg1)
    local db = ensureDB()
    if event == "PLAYER_ENTERING_WORLD" then
        invalidateInventory()
        if not db.currency.scanned or not db.currency.rankSource or not db.currency.honor then
            discoverCurrencies(false)
        end
        after(2, checkZone)
        if not watching then
            watching = true
            after(3, watchForPvPWindow)
        end
        if NS.InitMinimap then NS.InitMinimap() end
        if NS.InitBar then NS.InitBar() end
        after(4, function() if NS.Refresh then NS.Refresh() end end)
    elseif event == "ZONE_CHANGED_NEW_AREA" then
        checkZone()
    elseif event == "MERCHANT_SHOW" or event == "MERCHANT_UPDATE" then
        scanMerchant()
        queueRefresh()
    elseif event:sub(1, 9) == "CHAT_MSG_" then
        local n = rankPointsInMessage(arg1)
        if n and db.pending then
            db.pending.rankChat = (db.pending.rankChat or 0) + n
        end
    else
        -- These two are the only events that can change what is in the bags
        -- or worn, so they are also the only ones that need a fresh count.
        if event == "BAG_UPDATE_DELAYED" or event == "PLAYER_EQUIPMENT_CHANGED" then
            invalidateInventory()
        end
        queueRefresh()
    end
end)
