local ADDON, NS = ...

local comma = NS.comma

--------------------------------------------------------------------------
-- Palette and small helpers that work whichever widget API this client has
--------------------------------------------------------------------------
-- The live theme. Every one of these is filled in by applyTheme below and
-- refilled when the theme changes: the strings are upvalues, so reassigning
-- one changes it for every closure already written against it, and the
-- tables are never replaced, only written into, so a texture painted from
-- one can simply be painted again.
local PURPLE, GREEN, RED, GOLD, GREY, WHITE, EPIC
local R      = "|r"

-- Surfaces, darkest first.
local PANEL   = { 0, 0, 0, 1 }
local TITLE   = { 0, 0, 0, 1 }
local BANNER  = { 0, 0, 0, 1 }
local CARD    = { 0, 0, 0, 1 }
local CARD_UP = { 0, 0, 0, 1 }   -- the same card, under the cursor
local EDGE    = { 0, 0, 0, 1 }
local TROUGH  = { 0, 0, 0, 1 }

local ACCENT  = { 0, 0, 0 }   -- rank, and the set bar
local ACCENT2 = { 0, 0, 0 }   -- the season bar
local PURPLEB = { 0, 0, 0 }   -- the epic upgrades

-- Geometry. The window is a fixed width; its height follows whichever page
-- is on show, which is the point of splitting it into pages at all.
local W        = 460
local PAGE_TOP = -188
local FOOT     = 26

-- The engraved serif the game uses for quest and zone titles. Guarded: if
-- the client cannot load it the font string keeps whatever its template gave.
local function serif(fs, size)
    pcall(fs.SetFont, fs, "Fonts\\MORPHEUS.TTF", size, "")
    return fs
end

local function setSize(frame, w, h)
    if frame.SetSize then frame:SetSize(w, h) else frame:SetWidth(w) frame:SetHeight(h) end
end

-- Every texture ever painted, against the table it was painted from.
-- Keyed by the texture, so a card repainted on every hover replaces its
-- entry rather than adding one.
local painted = {}

local function solid(tex, c, a)
    painted[tex] = c
    local alpha = a or c[4] or 1
    if tex.SetColorTexture then tex:SetColorTexture(c[1], c[2], c[3], alpha)
    else tex:SetTexture(c[1], c[2], c[3], alpha) end
end

local function bg(parent, c, layer)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND")
    t:SetAllPoints(parent)
    solid(t, c)
    return t
end

-- A one-pixel border drawn as four thin textures, so no backdrop API is needed.
local function border(parent, c, inset)
    inset = inset or 0
    local e = {}
    for i = 1, 4 do
        e[i] = parent:CreateTexture(nil, "BORDER")
        solid(e[i], c)
    end
    e[1]:SetPoint("TOPLEFT", inset, -inset)
    e[1]:SetPoint("TOPRIGHT", -inset, -inset)
    e[1]:SetHeight(1)
    e[2]:SetPoint("BOTTOMLEFT", inset, inset)
    e[2]:SetPoint("BOTTOMRIGHT", -inset, inset)
    e[2]:SetHeight(1)
    e[3]:SetPoint("TOPLEFT", inset, -inset)
    e[3]:SetPoint("BOTTOMLEFT", inset, inset)
    e[3]:SetWidth(1)
    e[4]:SetPoint("TOPRIGHT", -inset, -inset)
    e[4]:SetPoint("BOTTOMRIGHT", -inset, inset)
    e[4]:SetWidth(1)
    return e
end

-- A palette colour at a different strength. The table it hands back is
-- remembered against the one it came from, so a theme change refills it
-- too and every texture drawn from it comes along.
local tints = {}
local function tint(c, a)
    local t = { c[1], c[2], c[3], a }
    tints[#tints + 1] = { t, c, a }
    return t
end

local activeTheme = nil

local function fill(dst, src)
    dst[1], dst[2], dst[3], dst[4] = src[1], src[2], src[3], src[4]
end

-- Write a theme into the live palette and paint the window again. Safe to
-- call before anything exists: there is simply nothing to repaint yet.
local function applyTheme(key)
    local t = NS.ThemeByKey and NS.ThemeByKey(key)
    if type(t) ~= "table" then return false end
    activeTheme = key

    PURPLE = "|cff" .. t.text.heading
    GREEN  = "|cff" .. t.text.green
    RED    = "|cff" .. t.text.red
    GOLD   = "|cff" .. t.text.gold
    GREY   = "|cff" .. t.text.grey
    WHITE  = "|cff" .. t.text.white
    EPIC   = "|cff" .. t.text.epic

    fill(PANEL,   t.surface.panel)
    fill(TITLE,   t.surface.title)
    fill(BANNER,  t.surface.banner)
    fill(CARD,    t.surface.card)
    fill(CARD_UP, t.surface.cardUp)
    fill(EDGE,    t.surface.edge)
    fill(TROUGH,  t.surface.trough)
    fill(ACCENT,     t.accent)
    fill(ACCENT2,    t.accent2)
    fill(PURPLEB,    t.accentEpic)

    -- Derived shades first, since textures are painted out of them.
    for i = 1, #tints do
        local e = tints[i]
        local dst, src = e[1], e[2]
        dst[1], dst[2], dst[3] = src[1], src[2], src[3]
    end
    for tex, c in pairs(painted) do
        local alpha = c[4] or 1
        if tex.SetColorTexture then tex:SetColorTexture(c[1], c[2], c[3], alpha)
        else tex:SetTexture(c[1], c[2], c[3], alpha) end
    end
    return true
end

-- Something must be in the palette before the first texture is drawn.
applyTheme(NS.THEME_DEFAULT)

NS.ApplyTheme = function(key)
    if type(NS.THEMES) ~= "table" or not NS.THEMES[key or ""] then return false end
    -- Written down before anything is repainted, because Refresh reads the
    -- saved choice back and would otherwise undo this one.
    local db = NS.ensureDB and NS.ensureDB() or nil
    if db and db.ui then db.ui.theme = key end
    if not applyTheme(key) then return false end
    if NS.ThemeBar then NS.ThemeBar() end
    if NS.Refresh then NS.Refresh() end
    if NS.RefreshBar then NS.RefreshBar() end
    if NS.RefreshMinimap then NS.RefreshMinimap() end
    return true
end
NS.ActiveTheme = function() return activeTheme end

local function text(parent, template, justify)
    local fs = parent:CreateFontString(nil, "ARTWORK", template or "GameFontHighlightSmall")
    fs:SetJustifyH(justify or "LEFT")
    return fs
end

-- Text that sits over a coloured fill needs a shadow to stay readable.
local function shadowed(fs)
    if fs.SetShadowColor then
        fs:SetShadowColor(0, 0, 0, 0.9)
        fs:SetShadowOffset(1, -1)
    end
    return fs
end

-- An icon with a thin frame, the way the game draws them in bag slots.
-- Deliberately unanchored: the caller places it, so no holder ever ends up
-- with two conflicting points on it.
local function framedIcon(parent, size)
    local holder = CreateFrame("Frame", nil, parent)
    setSize(holder, size, size)
    bg(holder, { 0, 0, 0, 0.6 })
    border(holder, tint(EDGE, 0.55))
    local tex = holder:CreateTexture(nil, "ARTWORK")
    tex:SetPoint("TOPLEFT", 1, -1)
    tex:SetPoint("BOTTOMRIGHT", -1, 1)
    -- Icons carry their own border in the image; this crop removes it.
    tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    return holder, tex
end

-- One place for "what picture goes here". Anything not yet earned is drawn
-- in grey rather than swapped for a different image: an empty slot
-- silhouette reads as another item altogether, which is misleading. When
-- there is genuinely no art to show, an honest question mark says so.
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"

local function paint(tex, art, earned)
    if art then
        tex:SetTexture(art)
        tex:SetAlpha(earned and 1 or 0.75)
        pcall(tex.SetDesaturated, tex, not earned)
    else
        tex:SetTexture(QUESTION)
        tex:SetAlpha(0.4)
        pcall(tex.SetDesaturated, tex, true)
    end
end

-- A battleground's token, in order of how much it can be trusted: one in
-- the bags, then the client's own art for the item, then whatever a vendor
-- taught us, then the path this one is known to use.
local function tokenArt(def, live, vend)
    if live then return live end
    if not def then return nil end
    if def.markId and NS.ItemIcon then
        local got = NS.ItemIcon(def.markId)
        if got then return got end
    end
    return (vend and vend.mark and vend.mark[def.key]) or def.markArt
end

local function ago(when)
    if not when then return "" end
    local secs = time() - when
    if secs < 90 then return "just now" end
    local mins = math.floor(secs / 60)
    if mins < 60 then return mins .. " min ago" end
    local hrs = math.floor(mins / 60)
    if hrs < 24 then return hrs .. (hrs == 1 and " hour ago" or " hours ago") end
    local days = math.floor(hrs / 24)
    return days .. (days == 1 and " day ago" or " days ago")
end

-- Column positions, as offsets from the page's right edge.
local COL_HONOR, COL_RANK, COL_RUNS = -14, -104, -184

-- Two columns of cells, for the grids of marks, pieces and seals.
local COL_X = { 14, 236 }
local CELL_W = 210

--------------------------------------------------------------------------
-- The window
--------------------------------------------------------------------------
local f = CreateFrame("Frame", "SatinTrackerFrame", UIParent)
setSize(f, W, 486)
f:SetPoint("CENTER")
f:SetMovable(true)
f:EnableMouse(true)
f:RegisterForDrag("LeftButton")
f:SetClampedToScreen(true)
f:SetScript("OnDragStart", function(self) self:StartMoving() end)
f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local db = NS.ensureDB()
    -- Kept as a top left corner rather than whatever point the drag left
    -- behind, so that a taller or shorter page grows downwards and the title
    -- bar stays exactly where it was put.
    local left, top = self:GetLeft(), self:GetTop()
    if left and top then
        db.ui.pos = { point = "TOPLEFT", rel = "BOTTOMLEFT", x = left, y = top }
    end
end)
f:Hide()

bg(f, PANEL)

-- A faint stone grain over the flat fill, so the panel has a surface rather
-- than being a block of colour. Harmless if the texture is ever missing.
local grain = f:CreateTexture(nil, "BACKGROUND", nil, 1)
grain:SetAllPoints(f)
pcall(grain.SetTexture, grain, "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
    "REPEAT", "REPEAT")
pcall(grain.SetHorizTile, grain, true)
pcall(grain.SetVertTile, grain, true)
grain:SetAlpha(0.30)

-- Two rules rather than one: a dark outer line and a gold inner one gives
-- the edge depth without any corner artwork to stretch.
border(f, { 0.03, 0.025, 0.018, 1 }, 0)
border(f, EDGE, 2)

-- Corner pips, which read as the tooling on a carved frame.
for _, corner in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
    local pip = f:CreateTexture(nil, "OVERLAY")
    solid(pip, tint(ACCENT, 0.85))
    setSize(pip, 7, 7)
    pip:SetPoint(corner, corner:find("LEFT") and 2 or -2,
        corner:find("TOP") and -2 or 2)
end

-- title bar
local title = CreateFrame("Frame", nil, f)
title:SetPoint("TOPLEFT", 3, -3)
title:SetPoint("TOPRIGHT", -3, -3)
setSize(title, 1, 28)
bg(title, TITLE)

local accentLine = f:CreateTexture(nil, "ARTWORK")
solid(accentLine, tint(ACCENT, 0.8))
accentLine:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, 0)
accentLine:SetPoint("TOPRIGHT", title, "BOTTOMRIGHT", 0, 0)
accentLine:SetHeight(2)

local crestHolder, crest = framedIcon(title, 20)
crestHolder:SetPoint("LEFT", 6, 0)
crest:SetTexture("Interface\\Icons\\Spell_Holy_SealOfWisdom")

local titleText = serif(text(title, "GameFontNormal"), 17)
titleText:SetPoint("LEFT", 32, 0)
titleText:SetText(GOLD .. "Satin Tracker" .. R)

local close = CreateFrame("Button", nil, title)
setSize(close, 22, 22)
close:SetPoint("RIGHT", -5, 0)
local closeText = text(close, "GameFontNormal", "CENTER")
closeText:SetAllPoints(close)
closeText:SetText(GREY .. "x" .. R)
close:SetScript("OnClick", function() f:Hide() end)
close:SetScript("OnEnter", function() closeText:SetText(WHITE .. "x" .. R) end)
close:SetScript("OnLeave", function() closeText:SetText(GREY .. "x" .. R) end)

--------------------------------------------------------------------------
-- The rank band.  Where you stand on the left, where you are headed on the
-- right, each with its own insignia, and underneath them the honor you hold
-- and what the next rank will open up.  This sits above the tabs, so it is
-- in sight whichever page is on show.
--------------------------------------------------------------------------

-- The band shows one rank's worth of rewards; the rest of the track lives
-- here, on either insignia, with everything already earned ticked off.
local function showLadder(self)
    local db = NS.ensureDB()
    local level = db.rank and db.rank.level
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Rank rewards")
    for i = 1, 14 do
        local names = table.concat(NS.RankRewards(i), ", ")
        if names ~= "" then
            local title = i .. "   " .. (NS.RankName(i) or "")
            if level and i <= level then
                GameTooltip:AddDoubleLine(title, names,
                    0.56, 0.83, 0.49, 0.56, 0.83, 0.49)
            else
                GameTooltip:AddDoubleLine(title, names,
                    0.88, 0.80, 0.60, 1, 1, 1)
            end
        end
    end
    GameTooltip:AddLine("Bought at the Hall of Legends in Orgrimmar",
        0.6, 0.58, 0.52, true)
    GameTooltip:Show()
end

-- The badges are insignia rather than item icons: no frame round them, and
-- no crop, since the art carries its own shape. Each sits in a small frame
-- of its own only so that it can be hovered.
local function rankBadge(point, xOff)
    local holder = CreateFrame("Frame", nil, f)
    setSize(holder, 34, 34)
    holder:SetPoint(point, xOff, -40)
    holder:EnableMouse(true)
    holder:SetScript("OnEnter", showLadder)
    holder:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local tex = holder:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints(holder)
    tex:Hide()
    return tex
end

local nowBadge  = rankBadge("TOPLEFT", 12)
local nextBadge = rankBadge("TOPRIGHT", -12)

local nowRank = serif(text(f, "GameFontNormal"), 16)
nowRank:SetPoint("TOPLEFT", 52, -41)

local nowName = text(f, "GameFontHighlightSmall")
nowName:SetPoint("TOPLEFT", 52, -61)

local nextRank = serif(text(f, "GameFontNormal", "RIGHT"), 16)
nextRank:SetPoint("TOPRIGHT", -52, -41)

local nextName = text(f, "GameFontHighlightSmall", "RIGHT")
nextName:SetPoint("TOPRIGHT", -52, -61)

local honorLabel = text(f, "GameFontNormalSmall")
honorLabel:SetPoint("TOPLEFT", 14, -80)

local rewardLine = text(f, "GameFontDisableSmall", "RIGHT")
rewardLine:SetPoint("TOPRIGHT", -14, -80)

--------------------------------------------------------------------------
-- Progress bars.  Flat fills: the old UI-StatusBar art is a glossy gradient
-- that fights every other surface here.  Captions sit at the two ends
-- rather than the middle, so the text never collides with the fill's edge
-- wherever that edge happens to be.
--------------------------------------------------------------------------
local function progressBar(parent, yOff, height, colour, template)
    local back = CreateFrame("Frame", nil, parent)
    back:SetPoint("TOPLEFT", 12, yOff)
    back:SetPoint("TOPRIGHT", -12, yOff)
    setSize(back, 1, height)
    bg(back, TROUGH)
    border(back, tint(EDGE, 0.7))

    local fill = CreateFrame("StatusBar", nil, back)
    fill:SetPoint("TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMRIGHT", -1, 1)
    local tex = fill:CreateTexture(nil, "ARTWORK")
    solid(tex, tint(colour, 0.9))
    fill:SetStatusBarTexture(tex)
    fill:SetMinMaxValues(0, 1)
    fill:SetValue(0)

    -- A brighter line along the top of the fill, so it reads as lit rather
    -- than as a flat block of colour.
    local sheen = fill:CreateTexture(nil, "OVERLAY")
    solid(sheen, { 1, 1, 1, 0.10 })
    sheen:SetPoint("TOPLEFT", tex, "TOPLEFT", 0, 0)
    sheen:SetPoint("TOPRIGHT", tex, "TOPRIGHT", 0, 0)
    sheen:SetHeight(math.max(1, math.floor(height / 3)))

    local tmpl = template or "GameFontHighlightSmall"
    local caption = shadowed(back:CreateFontString(nil, "OVERLAY", tmpl))
    caption:SetPoint("LEFT", back, "LEFT", 7, 0)
    local value = shadowed(back:CreateFontString(nil, "OVERLAY", tmpl))
    value:SetPoint("RIGHT", back, "RIGHT", -7, 0)

    return { back = back, fill = fill, caption = caption, value = value, tex = tex }
end

local function setBar(bar, value, maximum, caption, valueText)
    local frac = 0
    if value and maximum and maximum > 0 then
        frac = math.min(1, math.max(0, value / maximum))
    end
    bar.fill:SetValue(frac)
    bar.caption:SetText(caption or "")
    bar.value:SetText(valueText or "")
end

local rankBar  = progressBar(f, -100, 18, ACCENT)

-- A caption between the two bars, naming the lower one and marking the two
-- ends of the climb it draws. The bar beneath carries only its figures, so
-- the words live here instead of inside it.
local totalTitle = serif(text(f, "GameFontNormalSmall", "CENTER"), 12)
totalTitle:SetPoint("TOP", f, "TOP", 0, -122)
totalTitle:SetText(PURPLE .. "Total Rank Progress" .. R)

local spanStart = text(f, "GameFontDisableSmall")
spanStart:SetPoint("TOPLEFT", 14, -122)
spanStart:SetText(GREY .. "Rank 1" .. R)

local spanEnd = text(f, "GameFontDisableSmall", "RIGHT")
spanEnd:SetPoint("TOPRIGHT", -14, -122)
spanEnd:SetText(GREY .. "Rank 14" .. R)

local totalBar = progressBar(f, -138, 13, ACCENT2, "GameFontDisableSmall")

--------------------------------------------------------------------------
-- A filled strip rather than a word over a rule: it gives each section a
-- shoulder to sit on, which is what makes a list of figures read as a panel.
--------------------------------------------------------------------------
local function sectionHeader(parent, label, yOff, accent)
    local banner = CreateFrame("Frame", nil, parent)
    banner:SetPoint("TOPLEFT", 10, yOff + 4)
    banner:SetPoint("TOPRIGHT", -10, yOff + 4)
    setSize(banner, 1, 20)
    bg(banner, BANNER)
    border(banner, tint(EDGE, 0.5))

    local c = accent or ACCENT
    local pip = banner:CreateTexture(nil, "ARTWORK")
    solid(pip, tint(c, 0.9))
    pip:SetPoint("TOPLEFT", 1, -1)
    pip:SetPoint("BOTTOMLEFT", 1, 1)
    pip:SetWidth(3)

    local h = serif(text(banner, "GameFontNormalSmall"), 13)
    h:SetPoint("LEFT", 10, 0)
    h:SetText(PURPLE .. label .. R)

    local note = text(banner, "GameFontDisableSmall", "RIGHT")
    note:SetPoint("RIGHT", -8, 0)
    return h, note, banner
end

--------------------------------------------------------------------------
-- Tabs.  Each page is a frame of its own that the window sizes itself to,
-- so moving between them makes the window shorter or taller rather than
-- leaving three pages' worth of empty panel on screen.
--------------------------------------------------------------------------
local pages, tabs = {}, {}
-- Every page, in creation order, so they can all be re-hung when a row of
-- the band above them is hidden. pageTop is where they hang from.
local pageList = {}
local pageTop = PAGE_TOP
local SETTINGS_TAB = 5
local activeTab = 1
local selectTab

local function newPage(height)
    local p = CreateFrame("Frame", nil, f)
    p:SetPoint("TOPLEFT", 0, pageTop)
    p:SetPoint("TOPRIGHT", 0, pageTop)
    p:SetHeight(height)
    p.height = height
    p:Hide()
    pageList[#pageList + 1] = p
    return p
end

local function applyHeight()
    local page = pages[activeTab]
    local h = -pageTop + ((page and page.height) or 280) + FOOT
    -- The top left corner is pinned first, so the window grows downwards
    -- instead of about its centre.
    local left, top = f:GetLeft(), f:GetTop()
    if left and top then
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    end
    setSize(f, W, h)
end

local function makeTab(index, label, x, width)
    local b = CreateFrame("Button", nil, f)
    setSize(b, width, 22)
    b:SetPoint("TOPLEFT", x, -160)
    local back = bg(b, CARD)
    border(b, tint(EDGE, 0.4))

    local underline = b:CreateTexture(nil, "OVERLAY")
    solid(underline, tint(ACCENT, 1))
    underline:SetPoint("BOTTOMLEFT", 1, 1)
    underline:SetPoint("BOTTOMRIGHT", -1, 1)
    underline:SetHeight(2)
    underline:Hide()

    local fs = serif(text(b, "GameFontNormalSmall", "CENTER"), 12)
    fs:SetAllPoints(b)
    fs:SetText(GREY .. label .. R)

    b.setActive = function(on)
        solid(back, on and TITLE or CARD)
        if on then underline:Show() else underline:Hide() end
        fs:SetText((on and GOLD or GREY) .. label .. R)
    end
    -- The set tab names the set, which depends on the class and on what
    -- the player picked, so its label cannot be settled at build time.
    b.setLabel = function(t)
        label = t
        fs:SetText(((activeTab == index) and GOLD or GREY) .. label .. R)
    end

    b:SetScript("OnClick", function() selectTab(index) end)
    b:SetScript("OnEnter", function()
        if activeTab ~= index then solid(back, CARD_UP) end
    end)
    b:SetScript("OnLeave", function()
        if activeTab ~= index then solid(back, CARD) end
    end)
    return b
end

-- Four across the full width, with a hair of air between them. The set
-- leads because it is what the panel is for; the rest support it.
local TAB_W = math.floor((W - 20 - 12) / 4)
tabs[1] = makeTab(1, "Set",        10, TAB_W)
tabs[2] = makeTab(2, "Tracker",    10 + (TAB_W + 4), TAB_W)
tabs[3] = makeTab(3, "Reputation", 10 + (TAB_W + 4) * 2, TAB_W)
tabs[4] = makeTab(4, "Instances",  10 + (TAB_W + 4) * 3, TAB_W)

--------------------------------------------------------------------------
-- Page one: what the last match gave, and the running totals
--------------------------------------------------------------------------
local trackerPage = newPage(290)
pages[2] = trackerPage

sectionHeader(trackerPage, "PREVIOUS INSTANCE", -4)

local lastZone = serif(text(trackerPage, "GameFontNormalLarge"), 19)
lastZone:SetPoint("TOPLEFT", 14, -24)

local lastWhen = text(trackerPage, "GameFontDisableSmall", "RIGHT")
lastWhen:SetPoint("TOPRIGHT", -14, -26)

local lastGains = text(trackerPage, "GameFontHighlight")
lastGains:SetPoint("TOPLEFT", 14, -50)

--------------------------------------------------------------------------
-- Per-instance totals.  Three right-aligned numeric columns at fixed
-- offsets: padding numbers with spaces can never line up in a proportional
-- font, which is why the old table drifted.
--------------------------------------------------------------------------
sectionHeader(trackerPage, "BY INSTANCE", -78)

local function colHeader(label, xOff)
    local fs = text(trackerPage, "GameFontDisableSmall", "RIGHT")
    fs:SetPoint("TOPRIGHT", xOff, -98)
    fs:SetText(label)
    return fs
end

local instHead = text(trackerPage, "GameFontDisableSmall")
instHead:SetPoint("TOPLEFT", 14, -98)
instHead:SetText("Instance")
colHeader("Runs", COL_RUNS)
colHeader("Rank Pts", COL_RANK)
colHeader("Honor", COL_HONOR)

local rows = {}
for i, bgDef in ipairs(NS.BGS) do
    local y = -114 - (i - 1) * 20

    -- Each row is its own card. Separate surfaces read as a list of things
    -- rather than as a block of text that happens to have gaps in it.
    local card = CreateFrame("Frame", nil, trackerPage)
    card:SetPoint("TOPLEFT", 10, y + 3)
    card:SetPoint("TOPRIGHT", -10, y + 3)
    setSize(card, 1, 19)
    local cardBg = bg(card, CARD)
    border(card, tint(EDGE, 0.3))
    card:EnableMouse(true)

    local holder, iconTex = framedIcon(card, 15)
    holder:SetPoint("LEFT", 3, 0)

    local nameFS = text(card, "GameFontHighlightSmall")
    nameFS:SetPoint("LEFT", holder, "RIGHT", 5, 0)

    local function cell(xOff)
        local fs = text(card, "GameFontHighlightSmall", "RIGHT")
        fs:SetPoint("RIGHT", xOff + 10, 0)
        return fs
    end

    local row = {
        card = card, bgTex = cardBg, icon = iconTex, name = nameFS,
        runs = cell(COL_RUNS), rank = cell(COL_RANK), honor = cell(COL_HONOR),
        def = bgDef,
    }

    card:SetScript("OnEnter", function(self)
        solid(cardBg, CARD_UP)
        local db = NS.ensureDB()
        local t = db.totals[bgDef.key]
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(bgDef.zone)
        if t then
            GameTooltip:AddDoubleLine("Runs", t.runs or 0, 0.88, 0.80, 0.60, 1, 1, 1)
            if not bgDef.noRank then
                GameTooltip:AddDoubleLine("Rank Points", comma(t.rank or 0),
                    0.88, 0.80, 0.60, 1, 1, 1)
            end
            GameTooltip:AddDoubleLine("Honor", comma(t.honor or 0), 0.88, 0.80, 0.60, 1, 1, 1)
            -- Runs banked before this place was known to award none are
            -- still marked unmeasured in the saved totals. There is nothing
            -- to measure here, so the warning would only mislead.
            if (t.missed or 0) > 0 and not bgDef.noRank then
                GameTooltip:AddLine((t.missed == 1 and "1 run" or t.missed .. " runs")
                    .. " could not be measured", 0.92, 0.75, 0.42, true)
            end
        else
            GameTooltip:AddLine("No runs recorded yet", 0.6, 0.58, 0.52)
        end
        if bgDef.noRank then
            GameTooltip:AddLine("Awards Honor only - no Rank Points here",
                0.92, 0.75, 0.42, true)
        end
        GameTooltip:Show()
    end)
    card:SetScript("OnLeave", function()
        solid(cardBg, CARD)
        GameTooltip:Hide()
    end)

    rows[bgDef.key] = row
end

--------------------------------------------------------------------------
-- Marks, as a two by two grid of icon and count
--------------------------------------------------------------------------
sectionHeader(trackerPage, "MARKS HELD", -202)

local markCells = {}
for i, bgDef in ipairs(NS.BGS) do
    local col = (i - 1) % 2
    local rowN = math.floor((i - 1) / 2)
    local cell = CreateFrame("Frame", nil, trackerPage)
    setSize(cell, CELL_W, 26)
    cell:SetPoint("TOPLEFT", COL_X[col + 1], -224 - rowN * 30)

    -- One icon standing beside both lines, so the token heads the place
    -- and its tally together rather than only the abbreviation.
    local holder, tex = framedIcon(cell, 20)
    holder:SetPoint("LEFT", 0, 0)

    -- The battleground is named in full here. The grid has the room for
    -- it, and nowhere else in the panel spells these out.
    local name = text(cell, "GameFontHighlightSmall")
    name:SetPoint("TOPLEFT", 26, -1)
    name:SetText(PURPLE .. bgDef.zone .. R)

    local count = text(cell, "GameFontHighlightSmall")
    count:SetPoint("TOPLEFT", 26, -14)

    markCells[bgDef.key] = { icon = tex, name = name, count = count, def = bgDef }
end

--------------------------------------------------------------------------
-- Page two: the blue set, and the epic seals that upgrade it
--------------------------------------------------------------------------
local setPage = newPage(302)
pages[1] = setPage

local setProgress = progressBar(setPage, -6, 16, ACCENT)

local setLine = text(setPage, "GameFontHighlightSmall")
setLine:SetPoint("TOPLEFT", 14, -28)

local setHeader, _setNote, setBanner = sectionHeader(setPage, "PREMIER SATIN", -52)

-- Forever offers most classes more than one set at the same price, and a
-- druid or shaman picks between three. The chooser sits in the banner and
-- only appears when there is in fact a choice, so a warlock sees nothing.
local setChoice = {}
for i = 1, 3 do
    local b = CreateFrame("Button", nil, setBanner)
    b:SetFrameLevel(setBanner:GetFrameLevel() + 2)
    setSize(b, 62, 14)
    b:SetPoint("RIGHT", -6, 0)
    local back = bg(b, CARD)
    border(b, tint(EDGE, 0.4))
    local fs = text(b, "GameFontHighlightSmall", "CENTER")
    fs:SetAllPoints(b)
    b.back, b.label = back, fs
    b:Hide()
    b:SetScript("OnClick", function(self)
        local def = NS.SetsForPlayer()[self.setIndex or 0]
        if def and NS.ApplySet and NS.ApplySet(def) then
            local db = NS.ensureDB()
            if db then db.setName = def.name end
            if NS.Refresh then NS.Refresh() end
        end
    end)
    setChoice[i] = b
end

-- The saved choice can only be restored once the per-character store has
-- loaded, which is after this file runs.
local setRestored = false

local function refreshSetChrome()
    local list = (NS.SetsForPlayer and NS.SetsForPlayer()) or {}

    if not setRestored then
        local db = NS.ensureDB()
        if db and db.setName then
            for _, def in ipairs(list) do
                if def.name == db.setName then NS.ApplySet(def) end
            end
        end
        setRestored = true
    end

    -- The faction is not known while the files load, so the set picked then
    -- can belong to the other side. Put that right once it is known.
    local cur = NS.CURRENT_SET
    local mine = false
    for _, def in ipairs(list) do
        if def == cur then mine = true end
    end
    if (not mine) and list[1] then
        NS.ApplySet(list[1])
        cur = NS.CURRENT_SET
    end

    setHeader:SetText(PURPLE .. "PREMIER " .. string.upper(cur and cur.name or "SET") .. R)
    if tabs[1] and tabs[1].setLabel then
        -- "Mortarplate Set" does not fit the narrower four-tab strip.
        local n = (cur and cur.name) or "Armour"
        tabs[1].setLabel(#n <= 7 and (n .. " Set") or n)
    end

    local n = #list
    for i, b in ipairs(setChoice) do
        local def = list[i]
        if def and n > 1 then
            b.setIndex = i
            b:ClearAllPoints()
            b:SetPoint("RIGHT", setBanner, "RIGHT", -6 - (n - i) * 65, 0)
            local on = (def == cur)
            b.label:SetText((on and GOLD or GREY) .. def.name .. R)
            solid(b.back, on and TITLE or CARD)
            b:Show()
        else
            b:Hide()
        end
    end
end

-- One cell shared by both grids: an icon, a slot name and a cost.
local function gridCell(parent, index, yTop)
    local col = (index - 1) % 2
    local rowN = math.floor((index - 1) / 2)
    local b = CreateFrame("Button", nil, parent)
    setSize(b, CELL_W, 20)
    b:SetPoint("TOPLEFT", COL_X[col + 1], yTop - rowN * 22)
    b:RegisterForClicks("LeftButtonUp")

    local holder, tex = framedIcon(b, 18)
    holder:SetPoint("LEFT", 0, 0)
    local label = text(b, "GameFontHighlightSmall")
    label:SetPoint("LEFT", holder, "RIGHT", 6, 0)
    return b, tex, label
end

-- Fills a tooltip from a link, and says whether anything came of it. A call
-- that raises no error can still draw nothing - an item the client has not
-- cached yet is the usual reason - and the caller needs to know, because the
-- panel has something of its own to fall back on.
local function tooltipLink(tip, link)
    if not link then return false end
    local before = tip:NumLines() or 0
    if tip.SetHyperlink and pcall(tip.SetHyperlink, tip, link) then
        return (tip:NumLines() or 0) > before
    end
    return false
end

-- The same from an item id. Which call does the work depends on how much of
-- the modern item API this client carries, so a missing one is tried past
-- rather than allowed to take the panel down.
local function tooltipItem(tip, id)
    if not id then return false end
    if tip.SetItemByID then
        local before = tip:NumLines() or 0
        local ok = pcall(tip.SetItemByID, tip, id)
        if ok and (tip:NumLines() or 0) > before then return true end
    end
    return tooltipLink(tip, "item:" .. id)
end

-- A link for a set piece, which the dressing room and the chat box both
-- want. The client builds a proper one once the item is cached; until then
-- the bare id reads as a link to both of them.
local function pieceLink(p)
    if not p.id then return nil end
    local ok, link = pcall(function()
        if _G.C_Item and C_Item.GetItemInfo then
            return (select(2, C_Item.GetItemInfo(p.id)))
        end
        if _G.GetItemInfo then return (select(2, GetItemInfo(p.id))) end
        return nil
    end)
    if ok and link then return link end
    return "item:" .. p.id
end

local pieceCells = {}
for i, p in ipairs(NS.SET) do
    local b, tex, label = gridCell(setPage, i, -74)

    -- The cost reads as two priced pairs: a figure with its own coin tight
    -- beside it, then air, then the next. Every piece is at a fixed offset
    -- from the right edge rather than chained off its neighbour, so the
    -- columns line up down the page whatever width a number turns out to be.
    local markHolder, markTex = framedIcon(b, 13)
    markHolder:SetPoint("RIGHT", 0, 0)

    -- Each number box is only as wide as its longest value. A box wider
    -- than its text is empty space on the text's left, and right aligned
    -- that empty space lands between the pair and its neighbour, which is
    -- where most of the gap was coming from rather than from the spacing.
    local countFS = text(b, "GameFontHighlightSmall", "RIGHT")
    countFS:SetPoint("RIGHT", -15, 0)
    countFS:SetWidth(16)

    local honorHolder, honorTex = framedIcon(b, 13)
    honorHolder:SetPoint("RIGHT", -34, 0)

    local honorFS = text(b, "GameFontHighlightSmall", "RIGHT")
    honorFS:SetPoint("RIGHT", -49, 0)
    honorFS:SetWidth(36)

    label:SetPoint("RIGHT", b, "RIGHT", -89, 0)
    label:SetJustifyH("LEFT")

    b.piece = p
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")

        -- The piece the player is already wearing carries their own enchants
        -- and is the truer tooltip, so it is preferred where there is one.
        -- Otherwise the item speaks for itself, out of the client's own
        -- database, which needs neither a vendor nor a copy in the bags.
        local worn = self.owned and GetInventoryItemLink("player", p.slotId) or nil
        local shown = tooltipLink(GameTooltip, worn)
        if not shown then shown = tooltipItem(GameTooltip, p.id) end
        if not shown then
            -- The client has not cached the item yet. Name it and move on;
            -- hovering again a moment later will have the real thing.
            GameTooltip:AddLine(p.name or p.label or p.slot)
            GameTooltip:AddDoubleLine("Slot", p.slot, 0.88, 0.80, 0.60, 1, 1, 1)
        end

        -- The price goes underneath either way. It is the reason this panel
        -- exists, and the item's own tooltip never mentions it.
        local short = NS.BG_BY_KEY[p.mk] and NS.BG_BY_KEY[p.mk].short or p.mk
        GameTooltip:AddLine(" ")
        GameTooltip:AddDoubleLine("Honor", comma(p.honor), 0.88, 0.80, 0.60, 1, 1, 1)
        GameTooltip:AddDoubleLine("Marks", p.marks .. "  " .. short, 0.88, 0.80, 0.60, 1, 1, 1)
        if self.owned then
            GameTooltip:AddLine("Owned, but not worn right now", 0.56, 0.83, 0.49)
        end
        if self.upgraded then
            GameTooltip:AddLine("Wearing the epic upgrade of this piece",
                0.64, 0.21, 0.93)
        end
        if p.id then
            GameTooltip:AddLine("Ctrl-click to try it on", 0.6, 0.58, 0.52)
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self)
        local link = (self.owned and GetInventoryItemLink("player", p.slotId))
                     or pieceLink(p)
        if not link then return end
        -- The interface's own modifiers, read through the player's bindings
        -- rather than the keys named here: control for the dressing room,
        -- shift for a link in chat.
        local ok, handled = pcall(function()
            return _G.HandleModifiedItemClick and HandleModifiedItemClick(link)
        end)
        if ok and handled then return end
        if _G.IsControlKeyDown and IsControlKeyDown() and _G.DressUpItemLink then
            if pcall(DressUpItemLink, link) then return end
        end
        if _G.ChatEdit_InsertLink then pcall(ChatEdit_InsertLink, link) end
    end)
    pieceCells[p.key] = { button = b, icon = tex, label = label, piece = p,
                          count = countFS, markIcon = markTex, markHolder = markHolder,
                          honor = honorFS, honorIcon = honorTex,
                          honorHolder = honorHolder }
end

local sealHead, sealNote = sectionHeader(setPage, "EMBOLDENED SEALS", -168, PURPLEB)
sealHead:SetText(EPIC .. "EMBOLDENED SEALS" .. R)

local sealCells = {}
for i, s in ipairs(NS.SEALS) do
    local b, tex, label = gridCell(setPage, i, -192)
    -- One value, not two: whichever of the rank and the price is the thing
    -- standing between you and the seal. It takes the column the pieces
    -- above put their marks in, and its coin theirs, so the two grids still
    -- read as one table even though a seal has half as much to say.
    local costHolder, costTex = framedIcon(b, 13)
    costHolder:SetPoint("RIGHT", 0, 0)

    local costFS = text(b, "GameFontHighlightSmall", "RIGHT")
    costFS:SetPoint("RIGHT", -15, 0)
    costFS:SetWidth(48)

    label:SetPoint("RIGHT", b, "RIGHT", -69, 0)
    label:SetJustifyH("LEFT")
    b.seal = s
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(s.name, 0.64, 0.21, 0.93)
        GameTooltip:AddDoubleLine("Upgrades", s.slot, 0.88, 0.80, 0.60, 1, 1, 1)
        GameTooltip:AddDoubleLine("Honor", comma(s.honor), 0.88, 0.80, 0.60, 1, 1, 1)
        -- Shown as the vendor words it, both factions' titles and all, so it
        -- can be matched against the tooltip in the shop without translating.
        GameTooltip:AddDoubleLine("Requires", "Rank " .. s.rank,
            0.88, 0.80, 0.60, 1, 1, 1)
        GameTooltip:AddLine(s.rankFull, 0.6, 0.58, 0.52)
        if self.purchased then
            GameTooltip:AddLine("Bought already, and spent on your "
                .. string.lower(s.slot), 0.56, 0.83, 0.49)
        elseif self.held and self.held > 0 then
            GameTooltip:AddLine("You are carrying "
                .. (self.held == 1 and "one" or self.held), 0.56, 0.83, 0.49)
        elseif self.locked then
            GameTooltip:AddLine("Your rank is not high enough yet", 0.88, 0.54, 0.48)
        elseif self.afford == false then
            GameTooltip:AddLine("Not enough Honor yet", 0.92, 0.75, 0.42)
        else
            GameTooltip:AddLine("You can buy this now", 0.56, 0.83, 0.49)
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    sealCells[s.key] = { button = b, icon = tex, label = label, seal = s,
                         cost = costFS, costIcon = costTex, costHolder = costHolder }
end

--------------------------------------------------------------------------
-- Page three: standing with the battleground factions
--------------------------------------------------------------------------
local repPage = newPage(120)
pages[3] = repPage

local repHead, repNote = sectionHeader(repPage, "BATTLEGROUND FACTIONS", -4)

local repEmpty = text(repPage, "GameFontDisableSmall")
repEmpty:SetPoint("TOPLEFT", 14, -30)
repEmpty:SetPoint("TOPRIGHT", -14, -30)

-- Six is more than the four battlegrounds need, and spare rows simply stay
-- hidden, so an extra faction appearing one day costs nothing.
local REP_SLOTS = 6
local repRows = {}
for i = 1, REP_SLOTS do
    local card = CreateFrame("Frame", nil, repPage)
    card:SetPoint("TOPLEFT", 10, -26 - (i - 1) * 36)
    card:SetPoint("TOPRIGHT", -10, -26 - (i - 1) * 36)
    setSize(card, 1, 32)
    local cardBg = bg(card, CARD)
    border(card, tint(EDGE, 0.3))
    card:EnableMouse(true)

    local nameFS = text(card, "GameFontNormalSmall")
    nameFS:SetPoint("TOPLEFT", 8, -3)

    local standFS = text(card, "GameFontHighlightSmall", "RIGHT")
    standFS:SetPoint("TOPRIGHT", -8, -3)

    local trough = CreateFrame("Frame", nil, card)
    trough:SetPoint("BOTTOMLEFT", 8, 5)
    trough:SetPoint("BOTTOMRIGHT", -8, 5)
    setSize(trough, 1, 8)
    bg(trough, TROUGH)
    border(trough, tint(EDGE, 0.5))

    local fill = CreateFrame("StatusBar", nil, trough)
    fill:SetPoint("TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMRIGHT", -1, 1)
    local ftex = fill:CreateTexture(nil, "ARTWORK")
    solid(ftex, tint(ACCENT, 0.9))
    fill:SetStatusBarTexture(ftex)
    fill:SetMinMaxValues(0, 1)
    fill:SetValue(0)

    card:SetScript("OnEnter", function(self)
        if not self.fac then return end
        solid(cardBg, CARD_UP)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(self.fac.name)
        GameTooltip:AddDoubleLine("Standing", self.standingText or "?",
            0.88, 0.80, 0.60, 1, 1, 1)
        if self.into and self.span and self.span > 0 then
            GameTooltip:AddDoubleLine("Progress",
                comma(self.into) .. " / " .. comma(self.span), 0.88, 0.80, 0.60, 1, 1, 1)
            GameTooltip:AddDoubleLine("Still to go",
                comma(self.span - self.into), 0.88, 0.80, 0.60, 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    card:SetScript("OnLeave", function()
        solid(cardBg, CARD)
        GameTooltip:Hide()
    end)

    card:Hide()
    repRows[i] = { card = card, bgTex = cardBg, name = nameFS,
                   standing = standFS, fill = fill, tex = ftex }
end

local footer = text(f, "GameFontDisableSmall")
footer:SetPoint("BOTTOMLEFT", 14, 9)

-- The themes offered as the colours they are rather than a list of words.
-- Each swatch is painted out of its own theme's tables, never the live
-- palette, so the row goes on showing what each choice looks like whichever
-- one is currently on.
local swatches = {}
do
    local size, gap, prev = 14, 4, nil
    local order = NS.THEME_ORDER or {}
    -- Laid out from the right, so the list reads left to right on screen.
    for i = #order, 1, -1 do
        local key = order[i]
        local th = NS.THEMES and NS.THEMES[key]
        if th then
            local b = CreateFrame("Button", nil, f)
            setSize(b, size, size)
            if prev then b:SetPoint("RIGHT", prev, "LEFT", -gap, 0)
            else b:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 7) end
            prev = b

            local sf = th.surface
            bg(b,     { sf.card[1], sf.card[2], sf.card[3], 1 })
            border(b, { sf.edge[1], sf.edge[2], sf.edge[3], 1 })
            local pip = b:CreateTexture(nil, "ARTWORK")
            solid(pip, { th.accent[1], th.accent[2], th.accent[3], 1 })
            pip:SetPoint("TOPLEFT", 3, -3)
            pip:SetPoint("BOTTOMRIGHT", -3, 3)

            b.themeKey = key
            b:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
                GameTooltip:AddLine(th.label or key, 1, 1, 1)
                if th.note then
                    GameTooltip:AddLine(th.note, 0.6, 0.58, 0.52, true)
                end
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function() GameTooltip:Hide() end)
            b:SetScript("OnClick", function()
                if NS.ApplyTheme then NS.ApplyTheme(key) end
            end)
            swatches[#swatches + 1] = b
        end
    end
end

-- The one in use stands forward and the rest sit back, which is enough to
-- read at this size without a second border to mark it.
local function refreshSwatches()
    local cur = (NS.ActiveTheme and NS.ActiveTheme()) or NS.THEME_DEFAULT
    for _, b in ipairs(swatches) do
        b:SetAlpha(b.themeKey == cur and 1 or 0.4)
    end
end

--------------------------------------------------------------------------
-- Page refreshes.  Only the page on show is filled in: the other two are
-- hidden, and drawing into a hidden frame is work for nobody.
--------------------------------------------------------------------------
local function refreshTracker(db, markArt, marks, need)
    local vend = (NS.GetVendorArt and NS.GetVendorArt()) or {}
    vend.mark = vend.mark or {}
    local last = db.last
    if last then
        lastZone:SetText(WHITE .. (last.zone or "?") .. R)
        lastWhen:SetText(GREY .. ago(last.when) .. R)
        -- rank is nil when no source could measure the match.  Saying so
        -- beats showing a zero that looks like a match worth nothing.
        local gain
        if last.noRank then
            gain = GREY .. "No Rank Points here" .. R
        elseif last.rank then
            gain = string.format("%s+%s%s %sRank Points%s", GREEN, comma(last.rank), R, GREY, R)
        else
            gain = GOLD .. "Rank Points not read" .. R
        end
        lastGains:SetText(string.format("%s      %s+%s%s %sHonor%s",
            gain, GOLD, comma(last.honor or 0), R, GREY, R))
    elseif db.pending then
        lastZone:SetText(WHITE .. (db.pending.zone or "?") .. R)
        lastWhen:SetText(GOLD .. "in progress" .. R)
        lastGains:SetText(GREY .. "Counting from the moment you zoned in." .. R)
    else
        lastZone:SetText(GREY .. "Nothing yet" .. R)
        lastWhen:SetText("")
        lastGains:SetText(GREY .. "Play a battleground and it lands here." .. R)
    end

    for key, row in pairs(rows) do
        local t = db.totals[key]
        row.name:SetText(WHITE .. row.def.zone .. R)
        -- The battleground's own token: what is in the bags, failing that
        -- what the vendor's cost list showed, failing that the icon this one
        -- is known to use. Nothing else names these places by picture.
        local art = tokenArt(row.def, markArt[key], vend)
        paint(row.icon, art, art ~= nil)
        if t then
            row.runs:SetText(WHITE .. (t.runs or 0) .. R)
            row.honor:SetText(GOLD .. comma(t.honor or 0) .. R)
        else
            row.runs:SetText(GREY .. "0" .. R)
            row.honor:SetText(GREY .. "0" .. R)
        end
        if row.def.noRank then
            -- A dash, not a zero: nothing was missed here, there is simply
            -- nothing to count.
            row.rank:SetText(GREY .. "-" .. R)
        elseif t then
            -- A trailing ? marks a total that is an undercount, because some
            -- of those matches could not be measured.
            local missed = (t.missed or 0) > 0
            row.rank:SetText(string.format("%s%s%s%s",
                missed and GOLD or GREEN, comma(t.rank or 0), missed and "?" or "", R))
        else
            row.rank:SetText(GREY .. "0" .. R)
        end
    end

    for key, cell in pairs(markCells) do
        local have, want = marks[key] or 0, need[key] or 0
        local art = tokenArt(cell.def, markArt[key], vend)
        paint(cell.icon, art, have > 0)
        if want == 0 then
            -- Every piece using this mark is already bought, so no target.
            cell.count:SetText(string.format("%s%d%s %sdone%s", GREEN, have, R, GREY, R))
        else
            local colour = have >= want and GREEN or GOLD
            cell.count:SetText(string.format("%s%d%s%s / %d%s",
                colour, have, R, GREY, want, R))
        end
    end
end

local function refreshSet(owned, ownedCount, honorLeft, honor, rankLevel,
                          marks, markArt, pieceArt, upgraded)
    marks, markArt, pieceArt = marks or {}, markArt or {}, pieceArt or {}
    upgraded = upgraded or {}

    -- Which set is on show, and what the client calls each of its pieces.
    refreshSetChrome()
    if NS.ResolveNames then NS.ResolveNames() end

    local vend = (NS.GetVendorArt and NS.GetVendorArt()) or {}
    vend.piece, vend.seal, vend.mark = vend.piece or {}, vend.seal or {}, vend.mark or {}
    local honorArt = NS.HonorIcon and NS.HonorIcon() or nil

    -- A seal showing only a rank has no coin after it, so at the pieces'
    -- own column it would stop short of the grid's right edge and read as
    -- inset against the rows above. Without a coin it runs to the edge.
    local function valueEdge(cell, withCoin)
        cell.cost:ClearAllPoints()
        cell.cost:SetPoint("RIGHT", cell.button, "RIGHT", withCoin and -15 or -2, 0)
    end

    -- A price with no coin to show simply goes without: a question mark
    -- beside a number would read as a cost nobody can identify.
    local function coin(holder, tex)
        if honorArt then
            tex:SetTexture(honorArt)
            tex:SetAlpha(1)
            pcall(tex.SetDesaturated, tex, false)
            holder:Show()
        else
            holder:Hide()
        end
    end
    -- A finished set leaves the bar with nothing left to measure, so it
    -- takes up what is being saved for next: the eight seals that carry the
    -- set from rank 8 to rank 13. The shape of the line does not change,
    -- only what it counts.
    if ownedCount >= 8 then
        local bought, sealSpent = 0, 0
        for _, s in ipairs(NS.SEALS) do
            if upgraded[s.slotId] then
                bought = bought + 1
                sealSpent = sealSpent + s.honor
            end
        end
        setBar(setProgress, sealSpent, NS.SEAL_HONOR,
            GREY .. bought .. " of 8 seals" .. R,
            WHITE .. math.floor((sealSpent / NS.SEAL_HONOR) * 100 + 0.5) .. "%" .. R)
        setLine:SetText(string.format("%s%s%s honor spent      %s%s%s still to go",
            GREEN, comma(sealSpent), R,
            GOLD, comma(NS.SEAL_HONOR - sealSpent), R))
    else
        local spent = NS.SET_HONOR - honorLeft
        setBar(setProgress, spent, NS.SET_HONOR,
            GREY .. ownedCount .. " of 8 pieces" .. R,
            WHITE .. math.floor((spent / NS.SET_HONOR) * 100 + 0.5) .. "%" .. R)
        setLine:SetText(string.format("%s%s%s honor spent      %s%s%s still to go",
            GREEN, comma(spent), R, GOLD, comma(honorLeft), R))
    end

    for _, p in ipairs(NS.SET) do
        local cell = pieceCells[p.key]
        local isOwned = owned[p.key] and true or false
        cell.button.owned = isOwned
        cell.button.upgraded = upgraded[p.slotId] and true or false
        cell.label:SetText((isOwned and GREEN or GREY) .. p.label .. R)

        -- The piece as it really looks: worn first, then a copy in a bag,
        -- then whatever the vendor's list showed. Grey while unearned.
        local art = (isOwned and GetInventoryItemTexture("player", p.slotId))
            or pieceArt[p.key]
            or (NS.ItemIcon and NS.ItemIcon(p.id))
            or vend.piece[p.key]
        paint(cell.icon, art, isOwned)

        if isOwned then
            -- Bought and paid for, so the price has nothing left to say.
            cell.honor:SetText("")
            cell.count:SetText("")
            cell.markHolder:Hide()
            cell.honorHolder:Hide()
        else
            cell.honor:SetText(GREY .. comma(p.honor) .. R)
            coin(cell.honorHolder, cell.honorIcon)

            local held = marks[p.mk] or 0
            local enough = held >= p.marks
            local token = tokenArt(NS.BG_BY_KEY[p.mk], markArt[p.mk], vend)
            paint(cell.markIcon, token, enough)
            cell.count:SetText((enough and GREEN or GOLD) .. p.marks .. R)
            cell.markHolder:Show()
        end
    end

    local held, sealArt = nil, nil
    if NS.GetSeals then held, sealArt = NS.GetSeals() end
    held, sealArt = held or {}, sealArt or {}

    local reachable, reachCost = 0, 0
    for _, s in ipairs(NS.SEALS) do
        local cell = sealCells[s.key]
        local have = held[s.key]
        local locked = (not rankLevel) or rankLevel < s.rank
        local afford = honor and honor >= s.honor

        local bought = upgraded[s.slotId] and true or false
        cell.button.held = have
        cell.button.locked = locked
        cell.button.afford = afford
        cell.button.purchased = bought
        if not locked and not bought then
            reachable = reachable + 1
            reachCost = reachCost + s.honor
        end

        local art = sealArt[s.key]
            or (NS.ItemIcon and NS.ItemIcon(s.id))
            or vend.seal[s.key]
        -- A seal already spent is as earned as one still in the bag, so
        -- its picture gets the same colour as one you are carrying.
        paint(cell.icon, art, (have ~= nil) or bought)
        -- Room for a price, which is all the column usually holds.
        cell.cost:SetWidth(48)

        if bought then
            -- The seal was bought and spent: the slot is already wearing
            -- what it paid for, so there is nothing here left to sell.
            cell.label:SetText(EPIC .. s.slot .. R)
            -- A word rather than a figure, and a longer one than the
            -- column was cut for. The slot names beside it are short and
            -- sit left, so there is quiet space to borrow.
            cell.cost:SetWidth(72)
            cell.cost:SetText(GREEN .. "Purchased" .. R)
            cell.costHolder:Hide()
            valueEdge(cell, false)
        elseif have then
            cell.label:SetText(EPIC .. s.slot .. R)
            cell.cost:SetText(GREEN .. "held" .. R)
            cell.costHolder:Hide()
            valueEdge(cell, false)
        elseif locked then
            -- The rank is the only thing in the way, so it is the only thing
            -- the cell says. A price you cannot act on yet is noise; it is
            -- still on the tooltip for anyone saving towards it.
            cell.label:SetText(GREY .. s.slot .. R)
            cell.cost:SetText(RED .. "Rank " .. s.rank .. R)
            cell.costHolder:Hide()
            valueEdge(cell, false)
        else
            -- The rank is behind you, so the price takes its place.
            cell.label:SetText(EPIC .. s.slot .. R)
            cell.cost:SetText((afford and GREEN or GOLD) .. comma(s.honor) .. R)
            coin(cell.costHolder, cell.costIcon)
            valueEdge(cell, true)
        end
    end

    if reachable == 0 then
        sealNote:SetText(GREY .. "none at your rank yet" .. R)
    else
        sealNote:SetText(string.format("%s%d of 8%s %sat your rank  -  %s honor%s",
            WHITE, reachable, R, GREY, comma(reachCost), R))
    end
end

-- Made once rather than per refresh: a tint is remembered so a theme
-- change can refill it, and one made inside a refresh would be remembered
-- again on every pass through.
local ACCENT_SOFT = tint(ACCENT, 0.9)

local function refreshRep()
    local list, header = nil, nil
    if NS.GetForces then list, header = NS.GetForces() end
    list = list or {}

    repHead:SetText(PURPLE .. string.upper(header or "BATTLEGROUND FACTIONS") .. R)

    local shown = 0
    for i = 1, REP_SLOTS do
        local row = repRows[i]
        local fac = list[i]
        if fac then
            shown = shown + 1
            row.card.fac = fac

            local into = (fac.value or 0) - (fac.min or 0)
            local span = (fac.max or 0) - (fac.min or 0)
            row.card.into, row.card.span = into, span

            local label = _G["FACTION_STANDING_LABEL" .. tostring(fac.standing or 4)]
            row.card.standingText = label or "?"

            local c = _G.FACTION_BAR_COLORS and _G.FACTION_BAR_COLORS[fac.standing]
            if c then
                solid(row.tex, { c.r, c.g, c.b, 0.9 })
            else
                solid(row.tex, ACCENT_SOFT)
            end

            row.name:SetText(WHITE .. (fac.name or "?") .. R)
            if span > 0 then
                row.standing:SetText(string.format("%s%s%s  %s%s / %s%s",
                    PURPLE, label or "?", R, GREY, comma(into), comma(span), R))
                row.fill:SetValue(math.min(1, math.max(0, into / span)))
            else
                -- Exalted, where there is no next step to fill towards.
                row.standing:SetText(PURPLE .. (label or "?") .. R)
                row.fill:SetValue(1)
            end
            row.card:Show()
        else
            row.card.fac = nil
            row.card:Hide()
        end
    end

    if shown == 0 then
        repEmpty:SetText(GREY .. "No battleground factions found. They appear once "
            .. "you have earned standing with one of them." .. R)
        repEmpty:Show()
        repNote:SetText("")
    else
        repEmpty:Hide()
        repNote:SetText(GREY .. shown .. (shown == 1 and " faction" or " factions") .. R)
    end

    -- The page is only as tall as the factions actually on it.
    local h = 26 + math.max(1, shown) * 36 + 8
    if repPage.height ~= h then
        repPage.height = h
        repPage:SetHeight(h)
        if activeTab == 3 then applyHeight() end
    end
end

--------------------------------------------------------------------------
-- Refresh
--------------------------------------------------------------------------
--------------------------------------------------------------------------
-- Page four: the battlegrounds already behind you, newest first
--------------------------------------------------------------------------
local HIST_ROWS = 15
local HONOUR_C  = "|cffea7183"   -- the colour honor is announced in

local histPage = newPage(44 + HIST_ROWS * 17 + 8)
pages[4] = histPage

--------------------------------------------------------------------------
-- Page five: settings.  Reached by the cog rather than by a tab, so the
-- four that matter keep the full width of the row.
--------------------------------------------------------------------------

-- A box that is either ticked or not, with its label beside it. The getter
-- and setter are passed in so the control holds no state of its own and
-- can simply be asked to read itself again.
local function checkbox(parent, x, y, label, get, set)
    local b = CreateFrame("Button", nil, parent)
    setSize(b, 16, 16)
    b:SetPoint("TOPLEFT", x, y)
    bg(b, CARD)
    border(b, tint(EDGE, 0.6))

    local tick = b:CreateTexture(nil, "ARTWORK")
    solid(tick, tint(ACCENT, 1))
    tick:SetPoint("TOPLEFT", 3, -3)
    tick:SetPoint("BOTTOMRIGHT", -3, 3)

    local fs = text(b, "GameFontHighlightSmall")
    fs:SetPoint("LEFT", b, "RIGHT", 8, 0)

    b.update = function()
        if get() then tick:Show() else tick:Hide() end
        fs:SetText(WHITE .. label .. R)
    end
    b:SetScript("OnClick", function()
        set(not get())
        b.update()
    end)
    b:SetScript("OnEnter", function() fs:SetText(GOLD .. label .. R) end)
    b:SetScript("OnLeave", function() fs:SetText(WHITE .. label .. R) end)
    b.update()
    return b
end

-- A track you press anywhere along and then drag. No thumb: the filled
-- part is the reading, which is the same way every other bar in this panel
-- says what it is worth.
local function slider(parent, x, y, width, label, lo, hi, step, get, set, fmt)
    local holder = CreateFrame("Frame", nil, parent)
    setSize(holder, width, 30)
    holder:SetPoint("TOPLEFT", x, y)

    local name = text(holder, "GameFontHighlightSmall")
    name:SetPoint("TOPLEFT", 0, 0)
    local val = text(holder, "GameFontHighlightSmall", "RIGHT")
    val:SetPoint("TOPRIGHT", 0, 0)

    local track = CreateFrame("Frame", nil, holder)
    track:SetPoint("BOTTOMLEFT", 0, 2)
    setSize(track, width, 9)
    bg(track, TROUGH)
    border(track, tint(EDGE, 0.6))
    track:EnableMouse(true)

    local fillTex = track:CreateTexture(nil, "ARTWORK")
    solid(fillTex, tint(ACCENT, 0.9))
    fillTex:SetPoint("TOPLEFT", 1, -1)
    fillTex:SetPoint("BOTTOMLEFT", 1, 1)
    fillTex:SetWidth(1)

    local function update()
        local v = get() or lo
        local fr = (hi > lo) and ((v - lo) / (hi - lo)) or 0
        if fr < 0 then fr = 0 elseif fr > 1 then fr = 1 end
        fillTex:SetWidth(math.max(1, (width - 2) * fr))
        name:SetText(WHITE .. label .. R)
        val:SetText(GOLD .. string.format(fmt or "%d", v) .. R)
    end
    holder.update = update

    -- Where along the track the cursor is, in the track's own coordinates.
    local function fromCursor()
        local scale = track:GetEffectiveScale()
        local left, w = track:GetLeft(), track:GetWidth()
        if not scale or scale == 0 or not left or not w or w <= 0 then return end
        local fr = ((GetCursorPosition() / scale) - left) / w
        if fr < 0 then fr = 0 elseif fr > 1 then fr = 1 end
        local v = lo + fr * (hi - lo)
        if step and step > 0 then
            v = lo + math.floor(((v - lo) / step) + 0.5) * step
        end
        set(v)
        update()
    end

    track:SetScript("OnMouseDown", function(self)
        fromCursor()
        -- Watched rather than waited on, because the button can be let go
        -- anywhere on screen and the mouse-up would never reach this frame.
        self:SetScript("OnUpdate", function(sf)
            if not (IsMouseButtonDown and IsMouseButtonDown("LeftButton")) then
                sf:SetScript("OnUpdate", nil)
                return
            end
            fromCursor()
        end)
    end)
    track:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)

    update()
    return holder
end

local settingsPage = newPage(316)
pages[SETTINGS_TAB] = settingsPage

local settingsControls = {}
local function remember(c) settingsControls[#settingsControls + 1] = c return c end

sectionHeader(settingsPage, "APPEARANCE", -4)

-- The themes, each as a sample of itself with its name beside it.
local themeButtons = {}
do
    local order = NS.THEME_ORDER or {}
    local count = #order
    local gap = 3
    local bw = math.floor((W - 28 - gap * math.max(0, count - 1)) / math.max(1, count))
    for i = 1, count do
        local key = order[i]
        local th = NS.THEMES and NS.THEMES[key]
        if th then
            local b = CreateFrame("Button", nil, settingsPage)
            setSize(b, bw, 22)
            b:SetPoint("TOPLEFT", 14 + (i - 1) * (bw + gap), -32)
            local cardTex = bg(b, CARD)
            border(b, tint(EDGE, 0.5))

            local sw = b:CreateTexture(nil, "ARTWORK")
            local sf = th.surface
            solid(sw, { sf.panel[1], sf.panel[2], sf.panel[3], 1 })
            sw:SetPoint("LEFT", 4, 0)
            setSize(sw, 12, 12)

            local pip = b:CreateTexture(nil, "OVERLAY")
            solid(pip, { th.accent[1], th.accent[2], th.accent[3], 1 })
            pip:SetPoint("TOPLEFT", sw, "TOPLEFT", 3, -3)
            pip:SetPoint("BOTTOMRIGHT", sw, "BOTTOMRIGHT", -3, 3)

            local fs = text(b, "GameFontHighlightSmall")
            fs:SetPoint("LEFT", sw, "RIGHT", 5, 0)

            b.themeKey, b.label, b.card = key, fs, cardTex
            b:SetScript("OnClick", function()
                if NS.ApplyTheme then NS.ApplyTheme(key) end
            end)
            b:SetScript("OnEnter", function(self)
                solid(self.card, CARD_UP)
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:AddLine(th.label or key, 1, 1, 1)
                if th.note then
                    GameTooltip:AddLine(th.note, 0.6, 0.58, 0.52, true)
                end
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function(self)
                solid(self.card, CARD)
                GameTooltip:Hide()
            end)
            themeButtons[#themeButtons + 1] = b
        end
    end
end

local function refreshThemeButtons()
    local cur = (NS.ActiveTheme and NS.ActiveTheme()) or NS.THEME_DEFAULT
    for _, b in ipairs(themeButtons) do
        local on = (b.themeKey == cur)
        b.label:SetText((on and GOLD or GREY) .. (NS.THEMES[b.themeKey].label
            or b.themeKey) .. R)
        b:SetAlpha(on and 1 or 0.65)
    end
end

--------------------------------------------------------------------------
sectionHeader(settingsPage, "TOP BAR", -70)

remember(checkbox(settingsPage, 16, -98, "Show the strip at the top of the screen",
    function()
        local db = NS.ensureDB()
        return not db.ui.barHide
    end,
    function(on) if NS.SetBarShown then NS.SetBarShown(on and true or false) end end))

remember(slider(settingsPage, 16, -126, 200, "Scale", 0.5, 2.5, 0.05,
    function()
        local sc = NS.BarSize and NS.BarSize() or 1
        return sc
    end,
    function(v) if NS.SetBarScale then NS.SetBarScale(v) end end, "%.2f"))

remember(slider(settingsPage, 244, -126, 200, "Width", 160, 1200, 10,
    function()
        if not NS.BarSize then return 440 end
        local _, w = NS.BarSize()
        return w or 440
    end,
    function(v) if NS.SetBarWidth then NS.SetBarWidth(v) end end, "%d"))

--------------------------------------------------------------------------
sectionHeader(settingsPage, "PANEL", -176)

remember(checkbox(settingsPage, 16, -204, "Show the minimap button",
    function()
        local db = NS.ensureDB()
        return not db.ui.minimapHide
    end,
    function(on)
        if NS.SetMinimapShown then NS.SetMinimapShown(on and true or false) end
    end))

-- Hiding the lower band is not only a matter of not drawing it: the pages
-- beneath hang from a point that has to come up with it.
local rankRowsState = nil
local function applyRankRows(force)
    local db = NS.ensureDB()
    local hide = db.ui.hideTotal and true or false
    if (not force) and hide == rankRowsState then return end
    rankRowsState = hide

    local function vis(w, show)
        if not w then return end
        if show then w:Show() else w:Hide() end
    end
    vis(totalTitle, not hide)
    vis(spanStart, not hide)
    vis(spanEnd, not hide)
    vis(totalBar and totalBar.back, not hide)

    pageTop = PAGE_TOP + (hide and 48 or 0)
    for _, p in ipairs(pageList) do
        p:ClearAllPoints()
        p:SetPoint("TOPLEFT", 0, pageTop)
        p:SetPoint("TOPRIGHT", 0, pageTop)
    end
    applyHeight()
end
NS.ApplyRankRows = applyRankRows

remember(checkbox(settingsPage, 16, -228, "Show the total rank progress bar",
    function()
        local db = NS.ensureDB()
        return not db.ui.hideTotal
    end,
    function(on)
        NS.ensureDB().ui.hideTotal = (not on) or nil
        applyRankRows()
    end))

--------------------------------------------------------------------------
local settingsNote = text(settingsPage, "GameFontDisableSmall")
settingsNote:SetPoint("TOPLEFT", 16, -264)

local function refreshSettings()
    for _, c in ipairs(settingsControls) do
        if c.update then c.update() end
    end
    refreshThemeButtons()
    settingsNote:SetText(GREY
        .. "Every one of these is kept for this character alone." .. R)
end

-- The cog, beside the close button. Built here rather than up with the
-- title bar because it needs the page machinery that is defined below it.
local cog = CreateFrame("Button", nil, title)
setSize(cog, 18, 18)
cog:SetPoint("RIGHT", close, "LEFT", -3, 0)
bg(cog, CARD)
border(cog, tint(EDGE, 0.6))
local cogTex = cog:CreateTexture(nil, "ARTWORK")
cogTex:SetPoint("TOPLEFT", 2, -2)
cogTex:SetPoint("BOTTOMRIGHT", -2, 2)
cogTex:SetTexture("Interface\\Icons\\Trade_Engineering")
-- Icons carry a border of their own that looks like grime at this size.
pcall(cogTex.SetTexCoord, cogTex, 0.08, 0.92, 0.08, 0.92)

cog:SetScript("OnClick", function()
    if activeTab == SETTINGS_TAB then
        selectTab(NS.ensureDB().ui.tab or 1)
    else
        selectTab(SETTINGS_TAB)
    end
end)
cog:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
    GameTooltip:AddLine("Settings", 1, 1, 1)
    GameTooltip:Show()
end)
cog:SetScript("OnLeave", function() GameTooltip:Hide() end)


sectionHeader(histPage, "PREVIOUS INSTANCES", -6)

-- Captions, so neither figure has to be guessed at.
local histCaps = CreateFrame("Frame", nil, histPage)
histCaps:SetPoint("TOPLEFT", 14, -26)
histCaps:SetPoint("TOPRIGHT", -14, -26)
setSize(histCaps, 1, 12)
do
    local where = text(histCaps, "GameFontDisableSmall")
    where:SetPoint("LEFT", 20, 0)
    where:SetText("Battleground")
    local when = text(histCaps, "GameFontDisableSmall")
    when:SetPoint("LEFT", 176, 0)
    when:SetText("When")
    local rank = text(histCaps, "GameFontDisableSmall", "RIGHT")
    rank:SetPoint("RIGHT", -116, 0)
    rank:SetText("Rank Points")
    local honor = text(histCaps, "GameFontDisableSmall", "RIGHT")
    honor:SetPoint("RIGHT", -15, 0)
    honor:SetText("Honor")
end

local histRows = {}
for i = 1, HIST_ROWS do
    local y = -42 - (i - 1) * 17
    local row = CreateFrame("Frame", nil, histPage)
    row:SetPoint("TOPLEFT", 14, y)
    row:SetPoint("TOPRIGHT", -14, y)
    setSize(row, 1, 16)

    -- Every other row tinted, so the eye holds its line across the width.
    if i % 2 == 0 then bg(row, CARD) end

    local holder, tex = framedIcon(row, 13)
    holder:SetPoint("LEFT", 0, 0)

    local zone = text(row, "GameFontHighlightSmall")
    zone:SetPoint("LEFT", 20, 0)
    zone:SetWidth(152)

    local when = text(row, "GameFontDisableSmall")
    when:SetPoint("LEFT", 176, 0)
    when:SetWidth(58)

    local rank = text(row, "GameFontHighlightSmall", "RIGHT")
    rank:SetPoint("RIGHT", -116, 0)
    rank:SetWidth(72)

    -- The honor figure keeps its coin, as it does everywhere else.
    local coinHolder, coinTex = framedIcon(row, 13)
    coinHolder:SetPoint("RIGHT", 0, 0)

    local honor = text(row, "GameFontHighlightSmall", "RIGHT")
    honor:SetPoint("RIGHT", -15, 0)
    honor:SetWidth(72)

    row:Hide()
    histRows[i] = { row = row, icon = tex, zone = zone, when = when,
                    rank = rank, honor = honor, coin = coinHolder,
                    coinIcon = coinTex }
end

local histEmpty = text(histPage, "GameFontDisableSmall", "CENTER")
histEmpty:SetPoint("TOP", 0, -70)
histEmpty:SetWidth(W - 40)
histEmpty:SetText("No battlegrounds recorded yet")
histEmpty:Hide()

-- "4h ago" rather than a date: which run was which is the only question
-- this column has to answer.
local function ago(when)
    if not when then return "" end
    local secs = time() - when
    if secs < 60 then return "just now" end
    if secs < 3600 then return math.floor(secs / 60) .. "m ago" end
    if secs < 86400 then return math.floor(secs / 3600) .. "h ago" end
    return math.floor(secs / 86400) .. "d ago"
end

local function refreshHistory()
    local db = NS.ensureDB()
    local hist = db.history or {}
    local vend = (NS.GetVendorArt and NS.GetVendorArt()) or {}
    vend.mark = vend.mark or {}
    local _, _, markArt = NS.GetMarks()
    markArt = markArt or {}
    local honorArt = NS.HonorIcon and NS.HonorIcon() or nil

    if #hist == 0 then histEmpty:Show() else histEmpty:Hide() end

    for i, cell in ipairs(histRows) do
        local e = hist[i]
        if not e then
            cell.row:Hide()
        else
            cell.row:Show()
            paint(cell.icon, tokenArt(NS.BG_BY_KEY[e.key or ""], markArt[e.key], vend), true)
            cell.zone:SetText(WHITE .. (e.zone or "Unknown") .. R)
            cell.when:SetText(GREY .. ago(e.when) .. R)

            if e.noRank then
                -- Alterac Valley awards none, so nothing was missed here.
                cell.rank:SetText(GREY .. "none" .. R)
            elseif e.rank then
                cell.rank:SetText(GREEN .. "+" .. comma(e.rank) .. R)
            else
                cell.rank:SetText(GOLD .. "not read" .. R)
            end

            cell.honor:SetText(HONOUR_C .. "+" .. comma(e.honor or 0) .. R)
            if honorArt then
                cell.coinIcon:SetTexture(honorArt)
                cell.coin:Show()
            else
                cell.coin:Hide()
            end
        end
    end
end

local function refreshAll()
    -- The saved choice cannot be read while this file is loading, so the
    -- default goes in then and the character's own theme takes over here.
    local sdb = NS.ensureDB and NS.ensureDB() or nil
    local want = (sdb and sdb.ui and sdb.ui.theme) or NS.THEME_DEFAULT
    if want ~= activeTheme then
        applyTheme(want)
        if NS.ThemeBar then NS.ThemeBar() end
    end
    refreshSwatches()
    -- Cheap: it does nothing at all unless the choice has changed.
    applyRankRows()

    -- Events fire whether or not the window is up, and in a battleground they
    -- fire constantly. None of the work below is worth doing for a panel
    -- nobody is looking at; Toggle refreshes on the way open.
    if not f:IsShown() then
        if NS.RefreshBar then NS.RefreshBar() end
        return
    end

    local db = NS.ensureDB()

    -- The fourth return is set only when the figure came from memory rather
    -- than from the PvP window, which has to be open to be read.
    local rank, rankMax, rankLevel, remembered = NS.readRankFull()
    local total, totalMax = NS.readRankTotal()
    local honor = NS.readHonor()

    if remembered then
        footer:SetText(GREY .. "* last read " .. ago(remembered)
            .. " - open the PvP window to update" .. R)
    else
        footer:SetText(GREY .. "/satin help  for commands" .. R)
    end

    honorLabel:SetText(string.format("%sHonor%s  %s%s%s", GREY, R,
        GOLD, honor and comma(honor) or "not read", R))

    -- Where you stand.
    if rankLevel == 0 then
        -- Civilian is not rank nought: it is the state of having no rank.
        nowRank:SetText(GOLD .. "Unranked" .. R
            .. (remembered and (GREY .. " *" .. R) or ""))
        nowName:SetText(WHITE .. (NS.RankName(0) or "") .. R)
        nowBadge:Hide()
    elseif rankLevel then
        nowRank:SetText(GOLD .. "Rank " .. rankLevel .. R
            .. (remembered and (GREY .. " *" .. R) or ""))
        nowName:SetText(WHITE .. (NS.RankName(rankLevel) or "") .. R)
        local art = NS.RankBadge(rankLevel)
        if art then nowBadge:SetTexture(art) nowBadge:Show() else nowBadge:Hide() end
    else
        nowRank:SetText(GREY .. "Rank -" .. R)
        nowName:SetText(GREY .. "not read yet" .. R)
        nowBadge:Hide()
    end

    -- Where you are headed, and what waits there.
    local nextLevel = (rankLevel and rankLevel < 14) and (rankLevel + 1) or nil
    if nextLevel then
        nextRank:SetText(PURPLE .. "Rank " .. nextLevel .. R)
        nextName:SetText(WHITE .. (NS.RankName(nextLevel) or "") .. R)
        local art = NS.RankBadge(nextLevel)
        if art then nextBadge:SetTexture(art) nextBadge:Show() else nextBadge:Hide() end

        local rewards = NS.RankRewards(nextLevel)
        if #rewards > 0 then
            rewardLine:SetText(GREY .. "opens  " .. R
                .. GOLD .. table.concat(rewards, ",  ") .. R)
        else
            rewardLine:SetText(GREY .. "nothing new at that rank" .. R)
        end
    elseif rankLevel then
        -- Nothing above High Warlord to climb towards.
        nextRank:SetText(GOLD .. "Highest" .. R)
        nextName:SetText(GREY .. "nothing above this" .. R)
        nextBadge:Hide()
        rewardLine:SetText("")
    else
        nextRank:SetText("")
        nextName:SetText("")
        nextBadge:Hide()
        rewardLine:SetText("")
    end

    -- The climb to the next rank.
    if rank and rankMax and rankMax > 0 then
        setBar(rankBar, rank, rankMax,
            GREY .. "to Rank " .. ((rankLevel or 0) + 1) .. R,
            WHITE .. comma(rank) .. R .. GREY .. " / " .. comma(rankMax) .. R)
    elseif rank then
        setBar(rankBar, 0, 0, GREY .. "Rank Points" .. R, WHITE .. comma(rank) .. R)
    else
        setBar(rankBar, 0, 0, GOLD .. "Rank Points not read yet" .. R, "")
    end

    -- The season as a whole.  Falls back to the remembered figures, which is
    -- what the star beside the rank is warning about.
    local cached = db.rank
    local sTotal, sMax = total, totalMax
    if not (sTotal and sMax) and cached then sTotal, sMax = cached.total, cached.totalMax end
    if sTotal and sMax and sMax > 0 then
        setBar(totalBar, sTotal, sMax, "",
            GREY .. comma(sTotal) .. " / " .. comma(sMax) .. R)
    else
        setBar(totalBar, 0, 0, "", GREY .. "-" .. R)
    end

    -- The bar's maximum is the season's current rank cap rather than the end
    -- of the track, so the right hand label names whichever rank that cap
    -- reaches, and says so plainly while it is still short of the last one.
    local capRank = (sMax and NS.RankAtTotal) and NS.RankAtTotal(sMax) or nil
    if capRank and capRank < 14 then
        spanEnd:SetText(GREY .. "Rank " .. capRank .. " this week" .. R)
    else
        spanEnd:SetText(GREY .. "Rank 14" .. R)
    end

    if activeTab == SETTINGS_TAB then
        refreshSettings()
        if NS.RefreshBar then NS.RefreshBar() end
        return
    end

    if activeTab == 3 then
        refreshRep()
        if NS.RefreshBar then NS.RefreshBar() end
        return
    end

    if activeTab == 4 then
        refreshHistory()
        if NS.RefreshBar then NS.RefreshBar() end
        return
    end

    -- Both remaining pages want to know what is owned and what is held.
    local owned, ownedCount, pieceArt, upgraded = NS.GetOwned()
    local marks, markNames, markArt = NS.GetMarks()
    markArt = markArt or {}
    local need = {}
    for _, bgDef in ipairs(NS.BGS) do need[bgDef.key] = 0 end
    local honorLeft = 0
    for _, p in ipairs(NS.SET) do
        if not owned[p.key] then
            need[p.mk] = (need[p.mk] or 0) + p.marks
            honorLeft = honorLeft + p.honor
        end
    end

    if activeTab == 2 then
        refreshTracker(db, markArt, marks, need)
    else
        refreshSet(owned, ownedCount, honorLeft, honor, rankLevel,
            marks, markArt, pieceArt, upgraded)
    end
end

-- The strip used to be drawn by the last line of the pass above, which put
-- it behind everything else that pass does. Anything that went wrong part
-- way through therefore left the strip showing the previous match's figures
-- while the panel over it had already been redrawn with the new ones --
-- which is exactly how it looked from outside. The pass is now guarded: the
-- strip is drawn either way, and the fault is said once instead of on every
-- event that arrives behind it.
local lastRefreshError = nil

function NS.Refresh()
    local ok, err = pcall(refreshAll)
    if NS.RefreshBar then pcall(NS.RefreshBar) end
    if ok then
        lastRefreshError = nil
        return
    end
    if err and err ~= lastRefreshError then
        lastRefreshError = err
        if NS.say then
            NS.say("|cffea7183Panel refresh failed:|r " .. tostring(err))
            NS.say("  The strip is still being kept up to date. "
                .. "Please pass that line on.")
        end
    end
end

selectTab = function(index)
    activeTab = index
    for n, page in ipairs(pages) do
        if n == index then page:Show() else page:Hide() end
        -- The settings page is reached by the cog rather than by a tab, so
        -- while it is up the tab row simply shows none of its four as
        -- current and there is no fifth button to set.
        if tabs[n] then tabs[n].setActive(n == index) end
    end
    -- Somewhere you visit, not somewhere to come back to next login.
    if index ~= SETTINGS_TAB then NS.ensureDB().ui.tab = index end
    applyHeight()
    NS.Refresh()
end
NS.SelectTab = selectTab

function NS.Toggle()
    if f:IsShown() then
        f:Hide()
    else
        local db = NS.ensureDB()
        local p = db.ui.pos
        f:ClearAllPoints()
        if p and p.point == "TOPLEFT" then
            f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p.x or 0, p.y or 0)
        elseif p then
            f:SetPoint(p.point or "CENTER", UIParent, p.rel or "CENTER", p.x or 0, p.y or 0)
        else
            f:SetPoint("CENTER")
        end
        -- Opening the panel by hand is rare and deliberate, so it is a fair
        -- moment to go looking for the rank strings if they are still unknown.
        if NS.ensureRankStrings then NS.ensureRankStrings(true) end
        -- Shown before the refresh, not after: Refresh now does nothing for a
        -- hidden panel, so filling it in first would fill in nothing.
        f:Show()
        selectTab(db.ui.tab or activeTab)
    end
end

-- The default page, set up without the window ever being shown.
for n, page in ipairs(pages) do
    if n == 1 then page:Show() else page:Hide() end
    tabs[n].setActive(n == 1)
end

NS.frame = f
