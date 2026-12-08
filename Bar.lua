local ADDON, NS = ...

-- A slim strip at the top of the screen:
--     Rank 5  |  605 / 1,500  |  +25 last game
-- The fill behind it is the climb to the next rank. try

local comma = NS.comma

local PURPLE = "|cffe8c87a"
local GREEN  = "|cff8fd47e"
local GOLD   = "|cffecc06a"
local GREY   = "|cff9b8f7a"
local WHITE  = "|cfff2e6cc"
local R      = "|r"

local WIDTH, HEIGHT = 440, 24

local function setSize(frame, w, h)
    if frame.SetSize then frame:SetSize(w, h) else frame:SetWidth(w) frame:SetHeight(h) end
end

local function solid(tex, r, g, b, a)
    if tex.SetColorTexture then tex:SetColorTexture(r, g, b, a) else tex:SetTexture(r, g, b, a) end
end

local function edge(parent, r, g, b, a)
    for i = 1, 4 do
        local t = parent:CreateTexture(nil, "BORDER")
        solid(t, r, g, b, a)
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
solid(back, 0.065, 0.054, 0.042, 0.92)
edge(bar, 0.42, 0.33, 0.18, 1)

local fill = CreateFrame("StatusBar", nil, bar)
fill:SetPoint("TOPLEFT", 1, -1)
fill:SetPoint("BOTTOMRIGHT", -1, 1)
-- Flat and dimmed: this sits behind the text as a gauge, not in front of
-- it as a loading bar.
local fillTex = fill:CreateTexture(nil, "ARTWORK")
solid(fillTex, 0.86, 0.67, 0.30, 0.38)
fill:SetStatusBarTexture(fillTex)
fill:SetMinMaxValues(0, 1)
fill:SetValue(0)

-- A layer of its own above the fill. A status bar is a child frame, so
-- anything drawn straight onto the strip would sit behind the moving colour
-- rather than on top of it.
local top = CreateFrame("Frame", nil, bar)
top:SetAllPoints(bar)
top:SetFrameLevel(fill:GetFrameLevel() + 2)

local function badge(point, xOff)
    local tex = top:CreateTexture(nil, "ARTWORK")
    setSize(tex, 20, 20)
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

    local line = string.format("%s %s|%s %s %s|%s %s",
        rankPart, GREY, R, pointsPart, GREY, R, lastPart)
    if nextPart ~= "" then
        line = line .. string.format(" %s|%s %s", GREY, R, nextPart)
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
function NS.InitBar()
    local db = NS.ensureDB()
    if db.ui.barHide == nil then db.ui.barHide = true end
    NS.SetBarShown(not db.ui.barHide)
end

NS.topBar = bar
