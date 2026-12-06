local ADDON, NS = ...

-- Blessing of Wisdom. If this client files the icon elsewhere, /satin icon
-- <name> sets another without touching this file.
local DEFAULT_ICON = "Interface\\Icons\\Spell_Holy_SealOfWisdom"
local OBJECT = "SatinTracker"

local comma = NS.comma

if not _G.Minimap then return end

--------------------------------------------------------------------------
-- What a click and a hover do, shared by both kinds of button
--------------------------------------------------------------------------
local function onClick(_, pressed)
    if pressed == "RightButton" then
        -- A forced re-read, for when the PvP window has just been open.
        if NS.ReadRankNow then NS.ReadRankNow() end
        if NS.Refresh then NS.Refresh() end
        if NS.say then NS.say("Refreshed.") end
    elseif NS.Toggle then
        NS.Toggle()
    end
end

local function fillTooltip(tooltip)
    tooltip:AddLine("Satin Tracker")

    local rank, rankMax, rankLevel, remembered = NS.readRankFull()
    if rank then
        tooltip:AddDoubleLine("Rank Points",
            string.format("%s%s%s", comma(rank),
                rankMax and (" / " .. comma(rankMax)) or "",
                remembered and " *" or ""),
            0.78, 0.74, 0.85, 1, 1, 1)
        if rankLevel then
            tooltip:AddDoubleLine("Rank", tostring(rankLevel), 0.78, 0.74, 0.85, 1, 1, 1)
        end
    else
        tooltip:AddDoubleLine("Rank Points", "not read yet",
            0.78, 0.74, 0.85, 0.85, 0.71, 0.38)
    end

    local honor = NS.readHonor()
    tooltip:AddDoubleLine("Honor", honor and comma(honor) or "?",
        0.78, 0.74, 0.85, 1, 1, 1)

    local _, ownedCount = NS.GetOwned()
    tooltip:AddDoubleLine("Premier Satin", ownedCount .. " / 8 pieces",
        0.78, 0.74, 0.85, 1, 1, 1)

    local last = NS.ensureDB().last
    if last then
        tooltip:AddDoubleLine(last.zone or "Last instance",
            last.rank and ("+" .. comma(last.rank) .. " RP") or "RP not read",
            0.78, 0.74, 0.85, 1, 1, 1)
    end

    tooltip:AddLine(" ")
    tooltip:AddLine("Left click to open, right click to refresh", 0.6, 0.58, 0.67)
end

--------------------------------------------------------------------------
-- Preferred: LibDBIcon, which five of the installed addons already load.
-- Going through it means minimap button managers such as Leatrix Plus can
-- place and style this button like any other, instead of hooking it as an
-- unknown custom frame and swallowing its clicks.
--------------------------------------------------------------------------
local function libs()
    if not _G.LibStub then return nil, nil end
    local ok, ldb = pcall(LibStub.GetLibrary, LibStub, "LibDataBroker-1.1", true)
    local ok2, icon = pcall(LibStub.GetLibrary, LibStub, "LibDBIcon-1.0", true)
    return ok and ldb or nil, ok2 and icon or nil
end

local dataObject, LDBIcon = nil, nil

local function startLDB()
    local LDB, Icon = libs()
    if not (LDB and Icon) then return false end

    local db = NS.ensureDB()
    db.ui.ldb = db.ui.ldb or {}      -- LibDBIcon keeps hide and position here

    if not dataObject then
        dataObject = LDB:GetDataObjectByName(OBJECT)
            or LDB:NewDataObject(OBJECT, {
                type = "launcher",
                text = "Satin Tracker",
                icon = db.ui.icon or DEFAULT_ICON,
                OnClick = onClick,
                OnTooltipShow = fillTooltip,
            })
    end

    if not Icon:IsRegistered(OBJECT) then
        Icon:Register(OBJECT, dataObject, db.ui.ldb)
    end
    LDBIcon = Icon
    return true
end

--------------------------------------------------------------------------
-- Fallback: a plain button, for a setup with no LibDBIcon anywhere
--------------------------------------------------------------------------
local RADIUS = 80
local button = nil

local function setSize(frame, w, h)
    if frame.SetSize then frame:SetSize(w, h) else frame:SetWidth(w) frame:SetHeight(h) end
end

local function updatePosition()
    if not button then return end
    local db = NS.ensureDB()
    local angle = math.rad(db.ui.minimapAngle or 212)
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER",
        math.cos(angle) * RADIUS, math.sin(angle) * RADIUS)
end

local function dragUpdate()
    local mx, my = Minimap:GetCenter()
    if not mx then return end
    local scale = Minimap:GetEffectiveScale()
    local cx, cy = GetCursorPosition()
    local db = NS.ensureDB()
    db.ui.minimapAngle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
    updatePosition()
end

local function buildButton()
    if button then return button end
    button = CreateFrame("Button", "SatinTrackerMinimapButton", Minimap)
    setSize(button, 31, 31)
    button:SetFrameStrata("HIGH")
    button:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 10)
    button:EnableMouse(true)
    button:RegisterForClicks("AnyUp")
    button:RegisterForDrag("LeftButton")
    button:SetMovable(true)

    local icon = button:CreateTexture(nil, "BACKGROUND")
    setSize(icon, 17, 17)
    -- Placed dead centre here; CentreMinimapIcon applies the saved offset.
    icon:SetPoint("CENTER", button, "CENTER", 0, 0)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    button.icon = icon

    local ring = button:CreateTexture(nil, "OVERLAY")
    setSize(ring, 53, 53)
    ring:SetPoint("TOPLEFT")
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    button:SetScript("OnClick", onClick)
    button:SetScript("OnDragStart", function(self)
        self:LockHighlight()
        self:SetScript("OnUpdate", dragUpdate)
    end)
    button:SetScript("OnDragStop", function(self)
        self:UnlockHighlight()
        self:SetScript("OnUpdate", nil)
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        fillTooltip(GameTooltip)
        GameTooltip:AddLine("Drag to move it round the minimap", 0.6, 0.58, 0.67)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return button
end

--------------------------------------------------------------------------
-- Centring the icon in the ring
--------------------------------------------------------------------------

-- Whichever button is actually on the minimap: the library's, when it took
-- the job, otherwise the one built above.
local function iconFrame()
    if LDBIcon then
        local named = _G["LibDBIcon10_" .. OBJECT]
        if named then return named end
        if LDBIcon.GetMinimapButton then
            local ok, got = pcall(LDBIcon.GetMinimapButton, LDBIcon, OBJECT)
            if ok and got then return got end
        end
    end
    return button
end

-- The ring's hole is not quite at the middle of the button, and every client
-- and icon library disagrees about by how much. Rather than guess again, the
-- icon is centred exactly and an offset is kept beside it, so /satin nudge
-- can dial it in by eye and the answer sticks.
function NS.CentreMinimapIcon(dx, dy)
    local db = NS.ensureDB()
    if dx and dy then db.ui.iconOff = { x = dx, y = dy } end
    local off = db.ui.iconOff or { x = 0, y = 0 }

    local b = iconFrame()
    local tex = b and b.icon
    if not tex then return off.x or 0, off.y or 0 end

    tex:ClearAllPoints()
    tex:SetPoint("CENTER", b, "CENTER", off.x or 0, off.y or 0)
    return off.x or 0, off.y or 0
end

--------------------------------------------------------------------------
-- The controls the slash commands use, whichever kind is in play
--------------------------------------------------------------------------
function NS.SetMinimapIcon(path)
    local db = NS.ensureDB()
    if path and path ~= "" then db.ui.icon = path end
    local tex = db.ui.icon or DEFAULT_ICON
    if dataObject then
        dataObject.icon = tex
        if LDBIcon then pcall(LDBIcon.Refresh, LDBIcon, OBJECT, db.ui.ldb) end
    end
    if button and button.icon then button.icon:SetTexture(tex) end
    -- A refresh can put the library's own anchor back, so this goes last.
    if NS.CentreMinimapIcon then NS.CentreMinimapIcon() end
end

function NS.SetMinimapShown(show)
    local db = NS.ensureDB()
    db.ui.ldb = db.ui.ldb or {}
    db.ui.minimapHide = not show
    if LDBIcon then
        db.ui.ldb.hide = not show
        if show then pcall(LDBIcon.Show, LDBIcon, OBJECT)
        else pcall(LDBIcon.Hide, LDBIcon, OBJECT) end
    elseif button then
        if show then button:Show() else button:Hide() end
    end
end

function NS.ToggleMinimap()
    local db = NS.ensureDB()
    NS.SetMinimapShown(db.ui.minimapHide and true or false)
    return not db.ui.minimapHide
end

-- Run once saved settings are loaded, and once other addons have had their
-- chance to put LibDBIcon into LibStub.
function NS.InitMinimap()
    local db = NS.ensureDB()
    if not startLDB() then
        buildButton()
        updatePosition()
    end
    NS.SetMinimapIcon(nil)
    NS.SetMinimapShown(not db.ui.minimapHide)
    NS.CentreMinimapIcon()
end

function NS.MinimapKind()
    return LDBIcon and "LibDBIcon" or (button and "own button" or "none")
end
