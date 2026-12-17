local ADDON, NS = ...

-- A slim strip at the top of the screen:
--     Rank 5  |  605 / 1,500  |  +25 last game
-- The fill behind it is the climb to the next rank. try

local comma = NS.comma

-- Filled in by themeBar below, out of the same theme the panel uses.
local PURPLE, GREEN, GOLD, GREY, WHITE
local R      = "|r"

-- The three surfaces the strip is drawn from. Written into rather than
-- replaced, so a texture painted from one can be painted again.
local BACK = { 0, 0, 0, 0.92 }
local EDGE = { 0, 0, 0, 1 }
local FILL = { 0, 0, 0, 0.38 }

local WIDTH, HEIGHT = 440, 24

local function setSize(frame, w, h)
    if frame.SetSize then frame:SetSize(w, h) else frame:SetWidth(w) frame:SetHeight(h) end
end

local painted = {}

local function solid(tex, c)
    painted[tex] = c
    local a = c[4] or 1
    if tex.SetColorTexture then tex:SetColorTexture(c[1], c[2], c[3], a)
    else tex:SetTexture(c[1], c[2], c[3], a) end
end

-- Take a theme and paint the strip with it. Called once as this file loads
-- and again whenever the choice changes.
local function themeBar()
    local key = NS.ActiveTheme and NS.ActiveTheme() or nil
    local t = NS.ThemeByKey and NS.ThemeByKey(key) or nil
    if type(t) ~= "table" then return end
    PURPLE = "|cff" .. t.text.heading
    GREEN  = "|cff" .. t.text.green
    GOLD   = "|cff" .. t.text.gold
    GREY   = "|cff" .. t.text.grey
    WHITE  = "|cff" .. t.text.white
    local p, e, a = t.surface.panel, t.surface.edge, t.accent
    BACK[1], BACK[2], BACK[3] = p[1], p[2], p[3]
    EDGE[1], EDGE[2], EDGE[3] = e[1], e[2], e[3]
    FILL[1], FILL[2], FILL[3] = a[1], a[2], a[3]
    for tex, c in pairs(painted) do
        local al = c[4] or 1
        if tex.SetColorTexture then tex:SetColorTexture(c[1], c[2], c[3], al)
        else tex:SetTexture(c[1], c[2], c[3], al) end
    end
end
themeBar()
NS.ThemeBar = themeBar

local function edge(parent, c)
    for i = 1, 4 do
        local t = parent:CreateTexture(nil, "BORDER")
        solid(t, c)
        if i == 1 then
            t:SetPoint("TOPLEFT") t:SetPoint("TOPRIGHT") t:SetHeight(1)
        elseif i == 2 then
            t:SetPoint("BOTTOMLEFT") t:SetPoint("BOTTOMRIGHT") t:SetHeight(1)
        elseif i == 3 then
            t:SetPoint("TOPLEFT") t:SetPoint("BOTTOMLEFT") t:SetWidth(1)
        else
            t:SetPoint("TOPRIGHT") t:SetPoint("BOTTOMRIGHT") t:SetWidth(1)
        end
    end
end

--------------------------------------------------------------------------
-- The strip
--------------------------------------------------------------------------
local bar = CreateFrame("Frame", "SatinTrackerTopBar", UIParent)
setSize(bar, WIDTH, HEIGHT)
bar:SetPoint("TOP", UIParent, "TOP", 0, -6)
bar:SetFrameStrata("MEDIUM")
bar:SetMovable(true)
bar:EnableMouse(true)
bar:RegisterForDrag("LeftButton")
bar:SetClampedToScreen(true)
bar:Hide()

local back = bar:CreateTexture(nil, "BACKGROUND")
back:SetAllPoints(bar)
solid(back, BACK)
edge(bar, EDGE)

local fill = CreateFrame("StatusBar", nil, bar)
fill:SetPoint("TOPLEFT", 1, -1)
fill:SetPoint("BOTTOMRIGHT", -1, 1)
-- Flat and dimmed: this sits behind the text as a gauge, not in front of
-- it as a loading bar.
local fillTex = fill:CreateTexture(nil, "ARTWORK")
solid(fillTex, FILL)
fill:SetStatusBarTexture(fillTex)
fill:SetMinMaxValues(0, 1)
fill:SetValue(0)

-- A layer of its own above the fill. A status bar is a child frame, so
-- anything drawn straight onto the strip would sit behind the moving colour
-- rather than on top of it.
local top = CreateFrame("Frame", nil, bar)
top:SetAllPoints(bar)
top:SetFrameLevel(fill:GetFrameLevel() + 2)

-- Taken from the strip's height rather than set by hand, so the insignia
-- keep the same air above and below them whatever the strip is doing. At
-- the usual height this is a little smaller than it used to be, which is
-- what stops them reading as though they are pressing on the borders.
local BADGE = math.max(10, HEIGHT - 8)

local function badge(point, xOff)
    local tex = top:CreateTexture(nil, "ARTWORK")
    setSize(tex, BADGE, BADGE)
    -- No vertical offset: the anchor already centres it on the strip.
    tex:SetPoint(point, xOff, 0)
    tex:Hide()
    return tex
end

local nowBadge  = badge("LEFT", 3)
local nextBadge = badge("RIGHT", -3)

-- Between the two insignia, so it never runs under either of them.
local label = top:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
label:SetPoint("LEFT", nowBadge, "RIGHT", 5, 0)
label:SetPoint("RIGHT", nextBadge, "LEFT", -5, 0)
label:SetJustifyH("CENTER")
if label.SetShadowColor then
    label:SetShadowColor(0, 0, 0, 0.9)
    label:SetShadowOffset(1, -1)
end

bar:SetScript("OnDragStart", function(self) self:StartMoving() end)
bar:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local db = NS.ensureDB()
    local point, _, rel, x, y = self:GetPoint()
    db.ui.barPos = { point = point, rel = rel, x = x, y = y }
end)

bar:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Satin Tracker")
    local cached = NS.ensureDB().rank
    if cached and cached.total then
        GameTooltip:AddDoubleLine("Season total",
            comma(cached.total) .. " / " .. comma(cached.totalMax or 0), 0.78, 0.74, 0.85, 1, 1, 1)
    end
    GameTooltip:AddLine("Drag to move  -  /satin bar to hide", 0.6, 0.58, 0.67)
    GameTooltip:Show()
end)
bar:SetScript("OnLeave", function() GameTooltip:Hide() end)

--------------------------------------------------------------------------
-- Contents
--------------------------------------------------------------------------
function NS.RefreshBar()
    if not bar:IsShown() then return end
    local db = NS.ensureDB()
    local rank, rankMax, rankLevel = NS.readRankFull()

    local frac = 0
    if rank and rankMax and rankMax > 0 then
        frac = math.min(1, math.max(0, rank / rankMax))
    end
    fill:SetValue(frac)

    -- Current rank on the left insignia, the one being climbed to on the
    -- right, matching the band in the window itself.
    local nowArt = NS.RankBadge and NS.RankBadge(rankLevel)
    if nowArt then nowBadge:SetTexture(nowArt) nowBadge:Show() else nowBadge:Hide() end

    local nextLevel = (rankLevel and rankLevel < 14) and (rankLevel + 1) or nil
    local nextArt = nextLevel and NS.RankBadge and NS.RankBadge(nextLevel)
    if nextArt then nextBadge:SetTexture(nextArt) nextBadge:Show() else nextBadge:Hide() end

    local rankPart = PURPLE .. (rankLevel and ("Rank " .. rankLevel) or "Rank -") .. R
    local nowTitle = rankLevel and NS.RankName and NS.RankName(rankLevel)
    if nowTitle then rankPart = rankPart .. WHITE .. " " .. nowTitle .. R end

    local nextPart = ""
    if nextLevel then
        nextPart = GREY .. (NS.RankName and NS.RankName(nextLevel) or ("Rank " .. nextLevel)) .. R
    end

    local pointsPart
    if rank and rankMax and rankMax > 0 then
        pointsPart = WHITE .. comma(rank) .. R .. GREY .. " / " .. comma(rankMax) .. R
    elseif rank then
        pointsPart = comma(rank)
    else
        pointsPart = GOLD .. "not read" .. R
    end

    -- The last battleground, which is the number most worth glancing at.
    local lastPart
    local last = db.last
    if last and last.rank then
        lastPart = GREEN .. "+" .. comma(last.rank) .. R .. GREY .. " last game" .. R
    elseif last then
        lastPart = GOLD .. "last game not read" .. R
    else
        lastPart = GREY .. "no games yet" .. R
    end

    -- The divider is a pipe, which is also what opens an escape sequence,
    -- so it has to be doubled to reach the screen as itself.
    local line = string.format("%s %s||%s %s %s||%s %s",
        rankPart, GREY, R, pointsPart, GREY, R, lastPart)
    if nextPart ~= "" then
        line = line .. string.format(" %s||%s %s", GREY, R, nextPart)
    end
    label:SetText(line)
end

function NS.SetBarShown(show)
    local db = NS.ensureDB()
    db.ui.barHide = not show
    if show then
        if db.ui.barPos then
            bar:ClearAllPoints()
            bar:SetPoint(db.ui.barPos.point or "TOP", UIParent,
                db.ui.barPos.rel or "TOP", db.ui.barPos.x or 0, db.ui.barPos.y or -6)
        end
        bar:Show()
        NS.RefreshBar()
    else
        bar:Hide()
    end
end

function NS.ToggleBar()
    local db = NS.ensureDB()
    NS.SetBarShown(db.ui.barHide and true or false)
    return not db.ui.barHide
end

-- Hidden until asked for: a strip across the top of the screen is not
-- something to impose on someone who has not asked for it.
--------------------------------------------------------------------------
-- How big the strip is drawn
--------------------------------------------------------------------------
-- Two separate questions. Width is how much of the screen it spans, and
-- leaves the lettering alone. Scale is how large the whole thing is drawn,
-- lettering included. Both are kept per character.
local MIN_SCALE, MAX_SCALE = 0.5, 2.5
local MIN_WIDTH, MAX_WIDTH = 160, 1200

local function clamp(n, lo, hi)
    if n < lo then return lo end
    if n > hi then return hi end
    return n
end

function NS.BarSize()
    local db = NS.ensureDB()
    return db.ui.barScale or 1, db.ui.barWidth or WIDTH
end

-- Each returns what it settled on, which is not always what was asked for.
function NS.SetBarScale(n)
    if type(n) ~= "number" then return nil end
    n = clamp(n, MIN_SCALE, MAX_SCALE)
    NS.ensureDB().ui.barScale = n
    pcall(bar.SetScale, bar, n)
    return n
end

function NS.SetBarWidth(n)
    if type(n) ~= "number" then return nil end
    n = clamp(math.floor(n + 0.5), MIN_WIDTH, MAX_WIDTH)
    NS.ensureDB().ui.barWidth = n
    setSize(bar, n, HEIGHT)
    return n
end

function NS.ResetBarSize()
    local db = NS.ensureDB()
    db.ui.barScale, db.ui.barWidth = nil, nil
    pcall(bar.SetScale, bar, 1)
    setSize(bar, WIDTH, HEIGHT)
end

function NS.InitBar()
    local db = NS.ensureDB()
    if db.ui.barHide == nil then db.ui.barHide = true end
    -- Size before showing, so it never appears at one size and jumps.
    if db.ui.barScale then pcall(bar.SetScale, bar, db.ui.barScale) end
    if db.ui.barWidth then setSize(bar, db.ui.barWidth, HEIGHT) end
    NS.SetBarShown(not db.ui.barHide)
end

NS.topBar = bar
