-- Highest Threat Line
-- A movable, resizable box listing threat units on your target, highest first.
--    * Drag the title bar (top border) to move it.
--    * Drag the grip in the bottom-right corner to resize it.
--      Default size shows 5 rows; making it taller reveals more, up to 15.

HighestThreatLineDB = HighestThreatLineDB or {}

local MIN_ROWS   = 5
local MAX_ROWS   = 15
local ROW_HEIGHT = 20
local TITLE_H    = 20
local PAD_BOTTOM = 4

local DEFAULT_W  = 220
local DEFAULT_H  = TITLE_H + MIN_ROWS * ROW_HEIGHT + PAD_BOTTOM
local MAX_W      = 420
local MAX_H      = TITLE_H + MAX_ROWS * ROW_HEIGHT + PAD_BOTTOM

local ICON_SIZE  = ROW_HEIGHT - 2
local ICON_GAP   = 3
local BAR_OFFSET = ICON_SIZE + ICON_GAP   -- bars start to the right of the icon

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function GetGroupUnits()
    local units = { "player", "pet" }
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do
            local u, p = "raid" .. i, "raidpet" .. i
            if not UnitIsUnit(u, "player") then units[#units + 1] = u end
            if not UnitIsUnit(p, "pet")    then units[#units + 1] = p end
        end
    elseif IsInGroup() then
        for i = 1, GetNumSubgroupMembers() do
            units[#units + 1] = "party" .. i
            units[#units + 1] = "partypet" .. i
        end
    end
    return units
end

local function ClassColor(unit)
    local _, class = UnitClass(unit)
    local c = class and RAID_CLASS_COLORS[class]
    if c then return c.r, c.g, c.b, class end
    return 0.5, 0.5, 0.5, nil
end

---------------------------------------------------------------------------
-- Movable / resizable threat box
---------------------------------------------------------------------------
local box = CreateFrame("Frame", "HighestThreatListFrame", UIParent, "BackdropTemplate")
box:SetSize(DEFAULT_W, DEFAULT_H)
box:SetPoint("CENTER", UIParent, "CENTER", 300, 0)
box:SetMovable(true)
box:SetResizable(true)
box:SetClampedToScreen(true)
if box.SetResizeBounds then
    box:SetResizeBounds(DEFAULT_W, DEFAULT_H, MAX_W, MAX_H)
else
    box:SetMinResize(DEFAULT_W, DEFAULT_H)
    box:SetMaxResize(MAX_W, MAX_H)
end
box:SetBackdrop({
    bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 12,
    insets   = { left = 3, right = 3, top = 3, bottom = 3 },
})
box:SetBackdropColor(0, 0, 0, 0.6)
box:SetBackdropBorderColor(0.8, 0.8, 0.8, 1)

local function SavePosition()
    local point, _, relPoint, x, y = box:GetPoint()
    HighestThreatLineDB.pos = { point, relPoint, x, y }
end

local function SaveSize()
    HighestThreatLineDB.size = { box:GetWidth(), box:GetHeight() }
end

-- Re-anchor to the top-left so resizing grows down/right instead of from the center
local function AnchorTopLeft()
    local l, t = box:GetLeft(), box:GetTop()
    if l and t then
        box:ClearAllPoints()
        box:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t)
    end
end

-- Title bar = the draggable top border
local title = CreateFrame("Frame", nil, box)
title:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
title:SetPoint("TOPRIGHT", box, "TOPRIGHT", 0, 0)
title:SetHeight(TITLE_H)
title:EnableMouse(true)
title:RegisterForDrag("LeftButton")

local titleBG = title:CreateTexture(nil, "BACKGROUND")
titleBG:SetAllPoints()
titleBG:SetColorTexture(0.15, 0.15, 0.15, 0.95)

local titleText = title:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
titleText:SetPoint("LEFT", title, "LEFT", 8, 0)
titleText:SetPoint("RIGHT", title, "RIGHT", -8, 0)
titleText:SetJustifyH("LEFT")
titleText:SetText("Threat")

title:SetScript("OnDragStart", function() box:StartMoving() end)
title:SetScript("OnDragStop", function()
    box:StopMovingOrSizing()
    SavePosition()
end)

-- Resize grip, bottom-right corner
local grip = CreateFrame("Button", nil, box)
grip:SetSize(10, 10)
grip:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -1, 1)
grip:SetFrameLevel(box:GetFrameLevel() + 10)
grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
grip:SetScript("OnMouseDown", function(_, button)
    if button == "LeftButton" then
        AnchorTopLeft()
        box:StartSizing("BOTTOMRIGHT")
    end
end)
grip:SetScript("OnMouseUp", function()
    box:StopMovingOrSizing()
    SavePosition()
    SaveSize()
end)

-- Rows (all 15 are created; only as many as fit are shown)
local rows = {}
for i = 1, MAX_ROWS do
    local row = CreateFrame("Frame", nil, box)
    row:SetHeight(ROW_HEIGHT)
    row:SetPoint("TOPLEFT", box, "TOPLEFT", 4, -(TITLE_H + (i - 1) * ROW_HEIGHT))
    row:SetPoint("TOPRIGHT", box, "TOPRIGHT", -4, -(TITLE_H + (i - 1) * ROW_HEIGHT))

    -- class icon on the far left
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ICON_SIZE, ICON_SIZE)
    row.icon:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.icon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")

    -- dark track behind the bar so you can see the 100% length
    row.track = row:CreateTexture(nil, "BACKGROUND", nil, 0)
    row.track:SetPoint("TOPLEFT", row, "TOPLEFT", BAR_OFFSET, -1)
    row.track:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 1)
    row.track:SetColorTexture(0.1, 0.1, 0.1, 0.6)

    -- class-colored bar, width = % of the top threat holder
    row.bg = row:CreateTexture(nil, "BACKGROUND", nil, 1)
    row.bg:SetPoint("TOPLEFT", row, "TOPLEFT", BAR_OFFSET, -1)
    row.bg:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", BAR_OFFSET, 1)
    row.bg:SetWidth(DEFAULT_W - 8 - BAR_OFFSET)

    row.value = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight") -- white
    row.value:SetPoint("RIGHT", row, "RIGHT", -4, 0)
    row.value:SetJustifyH("RIGHT")
    row.value:SetTextColor(1, 1, 1)

    row.pct = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall") -- white
    row.pct:SetPoint("RIGHT", row.value, "LEFT", -5, 0)
    row.pct:SetJustifyH("RIGHT")
    row.pct:SetTextColor(1, 1, 1)

    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight") -- white
    row.name:SetPoint("LEFT", row, "LEFT", BAR_OFFSET + 4, 0)
    row.name:SetPoint("RIGHT", row.pct, "LEFT", -4, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row.name:SetTextColor(1, 1, 1)

    row:Hide()
    rows[i] = row
end

---------------------------------------------------------------------------
-- Update
---------------------------------------------------------------------------
local function VisibleRowCount()
    local n = math.floor((box:GetHeight() - TITLE_H - PAD_BOTTOM) / ROW_HEIGHT + 0.01)
    return math.max(MIN_ROWS, math.min(MAX_ROWS, n))
end

local function Update()
    if HighestThreatLineDB.hidden then
        box:Hide()
        return
    end
    box:Show()

    local hasTarget = UnitExists("target") and not UnitIsDead("target") and UnitCanAttack("player", "target")
    if not hasTarget then
        titleText:SetText("Threat")
        for i = 1, MAX_ROWS do rows[i]:Hide() end
        return
    end

    titleText:SetText("Threat: " .. (UnitName("target") or "Target"))

    local list = {}
    for _, unit in ipairs(GetGroupUnits()) do
        if UnitExists(unit) then
            -- pcall guards against API restrictions / unexpected return values
            local ok, _, _, _, _, threatValue = pcall(UnitDetailedThreatSituation, unit, "target")
            if ok and threatValue then
                local r, g, b, class = ClassColor(unit)
                list[#list + 1] = {
                    unit = unit,
                    name = UnitName(unit) or "Unknown",
                    threat = threatValue,
                    r = r, g = g, b = b, class = class,
                }
            end
        end
    end

    pcall(table.sort, list, function(a, b) return a.threat > b.threat end)

    local visible = VisibleRowCount()
    local barMax = box:GetWidth() - 8 - BAR_OFFSET

    for i = 1, MAX_ROWS do
        local entry, row = list[i], rows[i]
        if entry and i <= visible then
            -- percentage of the top threat holder (top row = 100%)
            local pct = 1
            if i > 1 then
                local okPct, v = pcall(function()
                    local top = list[1].threat
                    if top > 0 then return entry.threat / top end
                    return 0
                end)
                pct = okPct and v or 1
            end
            pct = math.max(0, math.min(1, pct))

            row.bg:SetColorTexture(entry.r, entry.g, entry.b, 0.85)
            row.bg:SetWidth(math.max(1, barMax * math.max(0.02, pct)))

            local coords = entry.class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[entry.class]
            if coords then
                row.icon:SetTexCoord(unpack(coords))
                row.icon:Show()
            else
                row.icon:Hide()
            end

            row.name:SetText(entry.name)
            row.pct:SetText(string.format("(%d%%)", math.floor(pct * 100 + 0.5)))

            local ok, str = pcall(function() return BreakUpLargeNumbers(entry.threat) end)
            row.value:SetText(ok and str or tostring(entry.threat))
            row:Show()
        else
            row:Hide()
        end
    end
end

local elapsed = 0
box:SetScript("OnUpdate", function(_, e)
    elapsed = elapsed + e
    if elapsed >= 0.1 then
        elapsed = 0
        Update()
    end
end)

---------------------------------------------------------------------------
-- Saved position / size
---------------------------------------------------------------------------
local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function()
    local s = HighestThreatLineDB.size
    if s then
        box:SetSize(
            math.max(DEFAULT_W, math.min(MAX_W, s[1])),
            math.max(DEFAULT_H, math.min(MAX_H, s[2]))
        )
    end
    local p = HighestThreatLineDB.pos
    if p then
        box:ClearAllPoints()
        box:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    end
end)

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
SLASH_HIGHESTTHREATLINE1 = "/htl"
SlashCmdList["HIGHESTTHREATLINE"] = function(msg)
    msg = (msg or ""):lower()
    if msg == "reset" then
        HighestThreatLineDB.pos = nil
        HighestThreatLineDB.size = nil
        box:SetSize(DEFAULT_W, DEFAULT_H)
        box:ClearAllPoints()
        box:SetPoint("CENTER", UIParent, "CENTER", 300, 0)
        print("Highest Threat Line: position and size reset")
    else
        HighestThreatLineDB.hidden = not HighestThreatLineDB.hidden
        if not HighestThreatLineDB.hidden then box:Show() end
        print("Highest Threat Line: " .. (HighestThreatLineDB.hidden and "hidden" or "shown"))
    end
end
