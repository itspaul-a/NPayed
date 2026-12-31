local ADDON_NAME, ns = ...
ns.Popups = ns.Popups or {}
local P = ns.Popups
local U = ns.Util
local C = ns.Config
local T = ns.Theme
local CH = ns.Charts
local E = ns.Engine

local function CreateField(parent, x, y, labelText, placeholder)
    local lbl = T.CreateText(parent, 10, { 0.62, 0.68, 0.78, 1 }, "LEFT", "MIDDLE")
    lbl:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    lbl:SetWidth(98)
    lbl:SetText(labelText)

    local box = T.CreateInput(parent, 108, 22, placeholder)
    box:SetPoint("LEFT", lbl, "RIGHT", 4, 0)
    return box
end

-- ============================================================================
-- Per-Item Settings Modal (IBKR Dark Flat Style + Suggest Strip)
-- ============================================================================

local settingsFrame
function P.ShowItemSettings(itemID, anchor)
    local entry = C.GetItemEntry(itemID)
    if not entry then return end

    if not settingsFrame then
        local f = CreateFrame("Frame", "NPayedItemSettingsFrame", UIParent, "BackdropTemplate")
        f:SetSize(468, 294)
        f:SetFrameStrata("DIALOG")
        f:SetMovable(true)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        f:SetClampedToScreen(true)
        T.ApplyOuterFrame(f)

        f.title = T.CreateText(f, 13, { 0.91, 0.93, 0.96, 1 }, "LEFT", "MIDDLE")
        f.title:SetPoint("TOPLEFT", 16, -15)
        f.title:SetWidth(380)

        local closeBtn = T.CreateButton(f, "X", 22, 20, "default")
        closeBtn:SetPoint("TOPRIGHT", -12, -12)
        closeBtn:SetScript("OnClick", function() f:Hide() end)

        local div = T.CreateDivider(f, false, 1)
        div:SetPoint("TOPLEFT", 14, -38)
        div:SetPoint("TOPRIGHT", -14, -38)

        local hint = T.CreateText(f, 9, { 0.50, 0.56, 0.66, 1 }, "LEFT", "MIDDLE")
        hint:SetPoint("TOPLEFT", 16, -45)
        hint:SetWidth(432)
        hint:SetText("Money format: 4s96c, 1g25s, or 0 for auto floor")

        f.floorBox    = CreateField(f, 16,  -66,  "Floor override:", "auto")
        f.maxPctBox   = CreateField(f, 16,  -95,  "Max % of floor:", "75")
        f.maxFixedBox = CreateField(f, 16,  -124, "Fixed Max price:", "0 (use %)")
        f.targetBox   = CreateField(f, 16,  -153, "Target qty (X/N):", "10")

        f.minQtyBox   = CreateField(f, 240, -66,  "Min trigger qty:", "1")
        f.maxBuyBox   = CreateField(f, 240, -95,  "Max buy qty:", "200")
        f.tagBox      = CreateField(f, 240, -124, "Tag (e.g. bank):", "")
        f.postPctBox  = CreateField(f, 240, -153, "Post floor %:", "100")
        f.groupBox    = CreateField(f, 16,  -182, "Group (profile):", "e.g. Herbs")

        local sugBox = CreateFrame("Frame", nil, f, "BackdropTemplate")
        sugBox:SetPoint("TOPLEFT", 16, -212)
        sugBox:SetSize(436, 30)
        T.ApplyBox(sugBox, U.Colors.panelAlt, U.Colors.borderSoft, T.ROW_BACKDROP)

        f.sugTxt = T.CreateText(sugBox, 9, { 0.84, 0.88, 0.94, 1 }, "LEFT", "MIDDLE")
        f.sugTxt:SetPoint("LEFT", 8, 0)
        f.sugTxt:SetWidth(350)

        local sugApply = T.CreateButton(sugBox, "Apply", 64, 20, "blue")
        sugApply:SetPoint("RIGHT", -6, 0)
        sugApply:SetScript("OnClick", function()
            if f._suggestedPct then
                f.maxPctBox:SetText(tostring(f._suggestedPct))
                f.maxFixedBox:SetText("")
                U.Print(string.format("Applied suggested %d%% (click Save to confirm).", f._suggestedPct))
            end
        end)
        f.sugApply = sugApply

        local bDiv = T.CreateDivider(f, false, 1)
        bDiv:SetPoint("BOTTOMLEFT", 14, 46)
        bDiv:SetPoint("BOTTOMRIGHT", -14, 46)

        local saveBtn = T.CreateButton(f, "Save", 136, 24, "green")
        saveBtn:SetPoint("BOTTOMLEFT", 16, 14)

        local removeBtn = T.CreateButton(f, "Remove", 136, 24, "red")
        removeBtn:SetPoint("BOTTOMRIGHT", -16, 14)

        saveBtn:SetScript("OnClick", function()
            local e = C.GetItemEntry(f.itemID)
            if not e then f:Hide(); return end
            local floorVal = U.ParseMoneyInput(f.floorBox:GetText())
            e.manualFloor = (floorVal and floorVal > 0) and floorVal or 0
            local maxPct = tonumber(f.maxPctBox:GetText())
            if maxPct and maxPct > 0 and maxPct <= 500 then e.maxPct = maxPct end
            local fixedVal = U.ParseMoneyInput(f.maxFixedBox:GetText())
            e.maxPriceOverride = (fixedVal and fixedVal > 0) and fixedVal or 0
            local tq = tonumber(f.targetBox:GetText())
            if tq and tq >= 1 then e.targetQty = math.floor(tq) end
            local mq = tonumber(f.minQtyBox:GetText())
            if mq and mq >= 1 then e.minQty = math.floor(mq) end
            local mb = tonumber(f.maxBuyBox:GetText())
            if mb and mb >= 1 then e.maxBuyQty = math.floor(mb) end
            e.tag = U.Trim(f.tagBox:GetText() or "")
            e.group = U.Trim(f.groupBox:GetText() or "")
            local pp = tonumber(f.postPctBox:GetText())
            if pp and pp > 0 and pp <= 500 then e.postFloorPct = pp end
            E.Notify()
            f:Hide()
        end)

        removeBtn:SetScript("OnClick", function()
            if f.itemID then C.RemoveItem(f.itemID); E.Notify() end
            f:Hide()
        end)

        f:Hide()
        settingsFrame = f
    end

    settingsFrame.itemID = itemID
    settingsFrame.title:SetText((entry.name or ("Item #" .. itemID)):upper())
    settingsFrame.floorBox:SetText((entry.manualFloor and entry.manualFloor > 0) and U.FormatMoneyShort(entry.manualFloor) or "")
    settingsFrame.maxPctBox:SetText(tostring(entry.maxPct or C.db.defaults.maxPct))
    settingsFrame.maxFixedBox:SetText((entry.maxPriceOverride and entry.maxPriceOverride > 0) and U.FormatMoneyShort(entry.maxPriceOverride) or "")
    settingsFrame.targetBox:SetText(tostring(entry.targetQty or C.db.defaults.targetQty))
    settingsFrame.minQtyBox:SetText(tostring(entry.minQty or C.db.defaults.minQty))
    settingsFrame.maxBuyBox:SetText(tostring(entry.maxBuyQty or C.db.defaults.maxBuyQty))
    settingsFrame.tagBox:SetText(entry.tag or "")
    settingsFrame.groupBox:SetText(entry.group or "")
    settingsFrame.postPctBox:SetText(tostring(entry.postFloorPct or 100))

    local sug = C.ComputeSuggestedMaxPct(entry, E.GetItemState(itemID))
    if sug then
        settingsFrame._suggestedPct = sug.suggestedPct
        local dCol = sug.deltaPct == 0 and U.Colors.hit or (sug.deltaPct > 0 and U.Colors.buy or U.Colors.near)
        local dStr = sug.deltaPct == 0 and "match" or ((sug.deltaPct > 0 and "+" or "") .. sug.deltaPct .. "%")
        settingsFrame.sugTxt:SetText(string.format(
            "%sSuggest %d%%%s (%s) · %s · %s ROI · %s",
            U.Colors.blue, sug.suggestedPct, U.Colors.endc,
            U.FormatMoneyShort(sug.suggestedMax),
            dCol .. dStr .. U.Colors.endc,
            U.Colors.hit .. U.FormatPct(sug.estROI, true) .. U.Colors.endc,
            sug.reason))
        settingsFrame.sugApply:Enable()
    else
        settingsFrame._suggestedPct = nil
        settingsFrame.sugTxt:SetText(U.Colors.textMute .. "Suggest: set a Floor or scan to gather 4H candle data." .. U.Colors.endc)
        settingsFrame.sugApply:Disable()
    end

    settingsFrame:ClearAllPoints()
    if anchor then settingsFrame:SetPoint("CENTER", anchor, "CENTER", 0, 0)
    else settingsFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0) end
    settingsFrame:Show()
    settingsFrame:Raise()
end

-- ============================================================================
-- Reusable Multi-Line Copy/Paste Modal (CSV Export & Watchlist Import/Export)
-- ============================================================================

local textModal
function P.ShowTextModal(titleText, bodyText, anchor, applyLabel, onApply)
    if not textModal then
        local f = CreateFrame("Frame", "NPayedTextModalFrame", UIParent, "BackdropTemplate")
        f:SetSize(480, 296)
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:SetMovable(true)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        f:SetClampedToScreen(true)
        T.ApplyOuterFrame(f)

        f.title = T.CreateText(f, 13, { 0.91, 0.93, 0.96, 1 }, "LEFT", "MIDDLE")
        f.title:SetPoint("TOPLEFT", 16, -14)
        f.title:SetWidth(410)

        local closeBtn = T.CreateButton(f, "X", 22, 20, "default")
        closeBtn:SetPoint("TOPRIGHT", -12, -12)
        closeBtn:SetScript("OnClick", function() f:Hide() end)

        f.hint = T.CreateText(f, 9, { 0.56, 0.62, 0.72, 1 }, "LEFT", "MIDDLE")
        f.hint:SetPoint("TOPLEFT", 16, -38)
        f.hint:SetWidth(448)

        local boxFrame = CreateFrame("Frame", nil, f, "BackdropTemplate")
        boxFrame:SetPoint("TOPLEFT", 14, -56)
        boxFrame:SetSize(452, 194)
        T.ApplyBox(boxFrame, U.Colors.canvas, U.Colors.border, T.ROW_BACKDROP)

        local scroll = CreateFrame("ScrollFrame", "NPayedTextModalScroll", boxFrame, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 6, -6)
        scroll:SetPoint("BOTTOMRIGHT", -24, 6)

        local edit = CreateFrame("EditBox", nil, scroll)
        edit:SetMultiLine(true)
        edit:SetAutoFocus(false)
        edit:SetFont(T.FONT, 9, "")
        edit:SetTextColor(0.88, 0.91, 0.96, 1)
        edit:SetWidth(416)
        edit:SetScript("OnEscapePressed", function() f:Hide() end)
        scroll:SetScrollChild(edit)
        f.edit = edit

        local selectBtn = T.CreateButton(f, "Select All", 90, 22, "blue")
        selectBtn:SetPoint("BOTTOMLEFT", 14, 12)
        selectBtn:SetScript("OnClick", function()
            f.edit:SetFocus()
            f.edit:HighlightText()
        end)

        local applyBtn = T.CreateButton(f, "Import", 96, 22, "green")
        applyBtn:SetPoint("BOTTOMRIGHT", -14, 12)
        applyBtn:SetScript("OnClick", function()
            if f._onApply then f._onApply(f.edit:GetText() or "") end
            f:Hide()
        end)
        f.applyBtn = applyBtn

        f:Hide()
        textModal = f
    end

    textModal.title:SetText(titleText or "NPayed")
    textModal.edit:SetText(bodyText or "")
    textModal._onApply = onApply
    if applyLabel and onApply then
        textModal.hint:SetText("Paste NPAYED1, SWEEP1, or Auctionator data below and click " .. applyLabel .. ".")
        textModal.applyBtn.label:SetText(applyLabel)
        textModal.applyBtn:Show()
    else
        textModal.hint:SetText("Press Ctrl+C / Cmd+C to copy.")
        textModal.applyBtn:Hide()
    end

    textModal:ClearAllPoints()
    if anchor then textModal:SetPoint("CENTER", anchor, "CENTER", 0, 0)
    else textModal:SetPoint("CENTER", UIParent, "CENTER", 0, 0) end
    textModal:Show()
    textModal:Raise()
    textModal.edit:SetFocus()
    textModal.edit:HighlightText()
end

-- ============================================================================
-- Tools & Safety Settings Modal
-- ============================================================================

local toolsFrame
function P.ToggleTools(anchor)
    if toolsFrame and toolsFrame:IsShown() then toolsFrame:Hide(); return end
    if not toolsFrame then
        local f = CreateFrame("Frame", "NPayedToolsFrame", UIParent, "BackdropTemplate")
        f:SetSize(446, 396)
        f:SetFrameStrata("DIALOG")
        f:SetMovable(true)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        f:SetClampedToScreen(true)
        T.ApplyOuterFrame(f)

        local title = T.CreateText(f, 13, { 0.91, 0.93, 0.96, 1 }, "LEFT", "MIDDLE")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetText("NPAYED SETTINGS & SAFETY")

        local closeBtn = T.CreateButton(f, "X", 22, 20, "default")
        closeBtn:SetPoint("TOPRIGHT", -12, -12)
        closeBtn:SetScript("OnClick", function() f:Hide() end)

        local div = T.CreateDivider(f, false, 1)
        div:SetPoint("TOPLEFT", 14, -38)
        div:SetPoint("TOPRIGHT", -14, -38)

        f.reserveBox = CreateField(f, 16, -50,  "Gold Reserve:", "0g")
        f.capBox     = CreateField(f, 16, -78,  "Session Cap:", "0g")
        f.driftBox   = CreateField(f, 16, -106, "Floor Drift %:", "25")
        f.scaleBox   = CreateField(f, 16, -134, "UI Scale:", "1.0")
        f.roiBox     = CreateField(f, 16, -162, "Target ROI %:", "20")

        local adaptCB = T.CreateCheckbox(f, 14)
        adaptCB:SetPoint("TOPLEFT", 248, -53)
        local adaptLbl = T.CreateText(f, 10, { 0.80, 0.84, 0.90, 1 }, "LEFT", "MIDDLE")
        adaptLbl:SetPoint("LEFT", adaptCB, "RIGHT", 6, 0)
        adaptLbl:SetText("Adaptive Priority Scan")
        f.adaptCB = adaptCB

        local buyPopCB = T.CreateCheckbox(f, 14)
        buyPopCB:SetPoint("TOPLEFT", 248, -73)
        local buyPopLbl = T.CreateText(f, 10, { 0.80, 0.84, 0.90, 1 }, "LEFT", "MIDDLE")
        buyPopLbl:SetPoint("LEFT", buyPopCB, "RIGHT", 6, 0)
        buyPopLbl:SetText("Buy Alert Popup")
        f.buyPopCB = buyPopCB

        local muteCB = T.CreateCheckbox(f, 14)
        muteCB:SetPoint("TOPLEFT", 248, -93)
        local muteLbl = T.CreateText(f, 10, { 0.80, 0.84, 0.90, 1 }, "LEFT", "MIDDLE")
        muteLbl:SetPoint("LEFT", muteCB, "RIGHT", 6, 0)
        muteLbl:SetText("Mute Other Audio at AH")
        f.muteCB = muteCB

        local batchCB = T.CreateCheckbox(f, 14)
        batchCB:SetPoint("TOPLEFT", 248, -113)
        local batchLbl = T.CreateText(f, 10, { 0.80, 0.84, 0.90, 1 }, "LEFT", "MIDDLE")
        batchLbl:SetPoint("LEFT", batchCB, "RIGHT", 6, 0)
        batchLbl:SetText("Batch Scan Radar")
        f.batchCB = batchCB

        local leave1CB = T.CreateCheckbox(f, 14)
        leave1CB:SetPoint("TOPLEFT", 248, -133)
        local leave1Lbl = T.CreateText(f, 10, { 0.80, 0.84, 0.90, 1 }, "LEFT", "MIDDLE")
        leave1Lbl:SetPoint("LEFT", leave1CB, "RIGHT", 6, 0)
        leave1Lbl:SetText("Leave 1 Bait Unit")
        f.leave1CB = leave1CB

        local saveBtn = T.CreateButton(f, "Apply Settings", 172, 22, "blue")
        saveBtn:SetPoint("TOPLEFT", 248, -158)
        saveBtn:SetScript("OnClick", function()
            local r = U.ParseMoneyInput(f.reserveBox:GetText())
            C.db.defaults.goldReserve = (r and r >= 0) and r or 0
            local cap = U.ParseMoneyInput(f.capBox:GetText())
            C.db.defaults.sessionSpendCap = (cap and cap >= 0) and cap or 0
            local dr = tonumber(f.driftBox:GetText())
            if dr and dr >= 5 and dr <= 200 then C.db.defaults.floorDriftPct = dr end
            local roi = tonumber(f.roiBox:GetText())
            if roi and roi >= 1 and roi <= 200 then C.db.defaults.targetMinROI = math.floor(roi + 0.5) end
            local sc = tonumber(f.scaleBox:GetText())
            if sc and sc >= 0.7 and sc <= 1.4 then
                C.db.ui.scale = sc
                if NPayedTerminalFrame then NPayedTerminalFrame:SetScale(sc) end
            end
            C.db.defaults.adaptiveScan = adaptCB:GetChecked() and true or false
            C.db.ui.showBuyPopup = buyPopCB:GetChecked() and true or false
            C.db.defaults.leaveOneBait = leave1CB:GetChecked() and true or false
            local wantBatch = batchCB:GetChecked() and true or false
            if (C.db.defaults.batchScan == true) ~= wantBatch then
                E.SetBatchScan(wantBatch)
            end
            local wantMute = muteCB:GetChecked() and true or false
            C.db.defaults.muteOtherAudio = wantMute
            if E.ahOpen then E.SetMuteOtherAudio(wantMute)
            elseif not wantMute and E.audioMuted then E.SetMuteOtherAudio(false) end
            P.UpdateBuyPopup()
            U.Print("Settings applied.")
            E.Notify()
        end)

        local exportWL = T.CreateButton(f, "Export Watchlist", 172, 22, "default")
        exportWL:SetPoint("TOPLEFT", 248, -182)
        exportWL:SetScript("OnClick", function()
            P.ShowTextModal("Export Watchlist", C.ExportWatchlist(), f)
        end)

        local importWL = T.CreateButton(f, "Import List (or SWEEP1)", 172, 22, "default")
        importWL:SetPoint("TOPLEFT", 248, -206)
        importWL:SetScript("OnClick", function()
            P.ShowTextModal("Import Watchlist / SWEEP1 / Auctionator", "", f, "Import", function(txt)
                local a, sk = C.ImportWatchlist(txt)
                U.Print(string.format("Imported %d item%s (%d skipped).", a, a == 1 and "" or "s", sk))
                E.Notify()
            end)
        end)

        local syncDriftBtn = T.CreateButton(f, "Sync Drifting Floors", 172, 22, "default")
        syncDriftBtn:SetPoint("TOPLEFT", 248, -230)
        syncDriftBtn:SetScript("OnClick", function()
            local n = E.SyncDriftingFloors()
            if n == 0 then U.Print("No drifting manual floors right now.") end
            P.RefreshTools()
        end)
        f.syncDriftBtn = syncDriftBtn

        local syncSweepBtn = T.CreateButton(f, "Sync from Sweep", 172, 22, "default")
        syncSweepBtn:SetPoint("TOPLEFT", 16, -230)
        syncSweepBtn:SetScript("OnClick", function()
            if C.ImportFromSweepDB() then
                if NPayedTerminalFrame and NPayedTerminalFrame.chartsView then
                    NPayedTerminalFrame.chartsView.slots = {}
                    NPayedTerminalFrame.chartsView._slotsLoaded = false
                end
                E.Notify()
                P.RefreshTools()
            end
        end)
        f.syncSweepBtn = syncSweepBtn

        local gDiv = T.CreateDivider(f, false, 1)
        gDiv:SetPoint("TOPLEFT", 14, -258)
        gDiv:SetPoint("TOPRIGHT", -14, -258)

        local gHdr = T.CreateText(f, 9, { 0.30, 0.62, 1.00, 1 }, "LEFT", "MIDDLE")
        gHdr:SetPoint("TOPLEFT", 16, -266)
        gHdr:SetText("WATCHLIST GROUPS")

        f.groupBtns = {}
        for i = 1, 8 do
            local col = (i - 1) % 2
            local row = math.floor((i - 1) / 2)
            local gb = T.CreateToggleButton(f, "", 202, 22)
            gb:SetPoint("TOPLEFT", 16 + col * 210, -284 - row * 25)
            gb:SetScript("OnClick", function()
                if gb._group then
                    C.SetGroupEnabled(gb._group, not gb._turnOff)
                    E.Notify()
                    P.RefreshTools()
                end
            end)
            gb:Hide()
            f.groupBtns[i] = gb
        end

        f.groupEmpty = T.CreateText(f, 9, { 0.48, 0.54, 0.64, 1 }, "LEFT", "MIDDLE")
        f.groupEmpty:SetPoint("TOPLEFT", 16, -258)
        f.groupEmpty:SetText("No groups yet. Right-click a ticker > Settings to set a Group.")

        toolsFrame = f
    end

    toolsFrame:ClearAllPoints()
    if anchor then toolsFrame:SetPoint("CENTER", anchor, "CENTER", 0, 0)
    else toolsFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0) end
    toolsFrame:Show()
    toolsFrame:Raise()
    P.RefreshTools()
end

function P.RefreshTools()
    if not toolsFrame or not toolsFrame:IsShown() or not C.db then return end
    local f = toolsFrame
    f.reserveBox:SetText((C.db.defaults.goldReserve or 0) > 0 and U.FormatMoneyShort(C.db.defaults.goldReserve) or "0")
    f.capBox:SetText((C.db.defaults.sessionSpendCap or 0) > 0 and U.FormatMoneyShort(C.db.defaults.sessionSpendCap) or "0")
    f.driftBox:SetText(tostring(C.db.defaults.floorDriftPct or 25))
    f.roiBox:SetText(tostring(C.db.defaults.targetMinROI or 20))
    f.scaleBox:SetText(string.format("%.2f", C.db.ui.scale or 1.0))
    f.adaptCB:SetChecked(C.db.defaults.adaptiveScan ~= false)
    f.buyPopCB:SetChecked(C.db.ui.showBuyPopup ~= false)
    f.muteCB:SetChecked(C.db.defaults.muteOtherAudio == true)
    if f.batchCB then f.batchCB:SetChecked(C.db.defaults.batchScan == true) end
    if f.leave1CB then f.leave1CB:SetChecked(C.db.defaults.leaveOneBait == true) end

    if f.syncDriftBtn then
        local driftCount = #E.GetDriftingFloors()
        if driftCount > 0 then
            f.syncDriftBtn.label:SetText(string.format("Sync Drifting (%d)", driftCount))
            f.syncDriftBtn:SetStyle({ 0.44, 0.31, 0.07, 1 }, U.Colors.borderGold, { 0.56, 0.40, 0.095, 1 }, { 1, 0.94, 0.72, 1 })
        else
            f.syncDriftBtn.label:SetText("Floors In Sync")
            f.syncDriftBtn:SetStyle({ 0.098, 0.114, 0.153, 1 }, { 0.176, 0.204, 0.267, 1 }, { 0.145, 0.169, 0.224, 1 }, { 0.62, 0.68, 0.78, 1 })
        end
    end
    if f.syncSweepBtn then
        if type(SweepDB) == "table" then
            f.syncSweepBtn:Enable()
            f.syncSweepBtn.label:SetText("Sync from Sweep")
        else
            f.syncSweepBtn:Disable()
            f.syncSweepBtn.label:SetText("Sweep Not Loaded")
        end
    end

    local groups = C.GetGroups()
    f.groupEmpty:SetShown(#groups == 0)
    for i = 1, 8 do
        local gb = f.groupBtns[i]
        local g = groups[i]
        if g then
            gb._group = g.name
            gb._turnOff = (g.on > 0)
            gb.label:SetText(string.format("%s (%d/%d)", g.name, g.on, g.total))
            gb:SetActive(g.on > 0)
            gb:Show()
        else
            gb._group = nil
            gb:Hide()
        end
    end
end

-- ============================================================================
-- Right-Click Quick Actions Menu on Watchlist Tickers
-- ============================================================================

local wlMenu
function P.ShowWatchlistMenu(entry, anchor)
    if not entry then return end
    if not wlMenu then
        local m = CreateFrame("Frame", "NPayedWatchlistMenu", UIParent, "BackdropTemplate")
        m:SetSize(136, 122)
        m:SetFrameStrata("FULLSCREEN_DIALOG")
        m:SetClampedToScreen(true)
        T.ApplyOuterFrame(m)
        m.buttons = {}

        local items = {
            { label = "Settings...",   fn = function() P.ShowItemSettings(m.itemID, m.anchor) end },
            { label = "Focus Chart",   fn = function() E.SelectItem(m.itemID); if ns.Terminal then ns.Terminal.SetTab("charts") end end },
            { label = "Pop Out Chart", fn = function() P.PopOutChart(m.itemID, "15M", m.anchor) end },
            { label = "Toggle On/Off", fn = function() local e = C.GetItemEntry(m.itemID); if e then e.enabled = not e.enabled; E.Notify() end end },
            { label = "Remove",        style = "red", fn = function() if m.itemID then C.RemoveItem(m.itemID); E.Notify() end end },
        }
        for i, it in ipairs(items) do
            local b = T.CreateButton(m, it.label, 116, 20, it.style or "default")
            b:SetPoint("TOPLEFT", 10, -10 - (i - 1) * 21)
            b:SetScript("OnClick", function() m:Hide(); it.fn() end)
            m.buttons[i] = b
        end

        m:SetScript("OnUpdate", function(self, dt)
            self._hideTimer = (self._hideTimer or 0) + dt
            if not self:IsMouseOver() and self._hideTimer > 2.5 then
                self:Hide()
            elseif self:IsMouseOver() then
                self._hideTimer = 0
            end
        end)
        m:Hide()
        wlMenu = m
    end

    wlMenu.itemID = entry.itemID
    wlMenu.anchor = anchor
    wlMenu._hideTimer = 0
    wlMenu.buttons[4].label:SetText(entry.enabled and "Pause Ticker" or "Enable Ticker")
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale() or 1
    wlMenu:ClearAllPoints()
    wlMenu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale + 2, y / scale + 2)
    wlMenu:Show()
    wlMenu:Raise()
end

-- Per-pane right-click context menu for 2x2 multi-chart panes
local chartMenu
function P.ShowChartPaneMenu(opts, anchor)
    if not opts then return end
    if not chartMenu then
        local m = CreateFrame("Frame", "NPayedChartPaneMenu", UIParent, "BackdropTemplate")
        m:SetSize(148, 143)
        m:SetFrameStrata("FULLSCREEN_DIALOG")
        m:SetClampedToScreen(true)
        T.ApplyOuterFrame(m)
        m.buttons = {}
        local defs = {
            { "Item Settings...", function() if m.opts.itemID then P.ShowItemSettings(m.opts.itemID, m.anchor) end end },
            { "Scan Now",         function() if m.opts.itemID then E.SendNextScan(m.opts.itemID) end end },
            { "Pop Out Chart",    function() if m.opts.itemID then P.PopOutChart(m.opts.itemID, m.opts.tf or "15M", m.anchor) end end },
            { "Switch Line/OHLC", function() if m.opts.onToggleKind then m.opts.onToggleKind() end end },
            { "Maximize / Grid",  function() if m.opts.onToggleMax then m.opts.onToggleMax() end end },
            { "Pause / Enable",   function() local e = m.opts.itemID and C.GetItemEntry(m.opts.itemID); if e then e.enabled = not e.enabled; E.Notify() end end },
        }
        for i, d in ipairs(defs) do
            local b = T.CreateButton(m, d[1], 128, 20, "default")
            b:SetPoint("TOPLEFT", 10, -10 - (i - 1) * 21)
            b:SetScript("OnClick", function() m:Hide(); d[2]() end)
            m.buttons[i] = b
        end
        m:SetScript("OnUpdate", function(self, dt)
            self._hideTimer = (self._hideTimer or 0) + dt
            if not self:IsMouseOver() and self._hideTimer > 2.5 then self:Hide()
            elseif self:IsMouseOver() then self._hideTimer = 0 end
        end)
        m:Hide()
        chartMenu = m
    end
    chartMenu.opts = opts
    chartMenu.anchor = anchor
    chartMenu._hideTimer = 0
    chartMenu.buttons[4].label:SetText(opts.kind == "line" and "Switch to Candles" or "Switch to Line")
    chartMenu.buttons[5].label:SetText(opts.isMaximized and "Restore 2x2 Grid" or "Maximize Pane")
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale() or 1
    chartMenu:ClearAllPoints()
    chartMenu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale + 2, y / scale + 2)
    chartMenu:Show()
    chartMenu:Raise()
end

-- ============================================================================
-- Two-step confirmation helper for Clear / Reset buttons
-- ============================================================================

function P.ArmOrRunClear(btn, actionFn)
    if not btn._confirmArmed then
        btn._confirmArmed = true
        btn._baseLabel = btn.label:GetText()
        btn.label:SetText("Confirm?")
        if C_Timer and C_Timer.After then
            local stamp = U.Now()
            btn._confirmStamp = stamp
            C_Timer.After(3.0, function()
                if btn._confirmArmed and btn._confirmStamp == stamp then
                    btn._confirmArmed = false
                    if btn._baseLabel then btn.label:SetText(btn._baseLabel) end
                end
            end)
        end
        return
    end
    btn._confirmArmed = false
    if btn._baseLabel then btn.label:SetText(btn._baseLabel) end
    actionFn()
end

-- ============================================================================
-- Multi-Window Pop-Out Day-Trader Charts (pooled, cascading, saved layouts)
-- ============================================================================

local popoutWindows = {}
local popoutCounter = 0
local popoutsRestored = false

local function SaveCurrentPopouts()
    if not C.db or not C.db.ui then return end
    if not C.db.ui.restorePopouts then
        C.SavePopoutLayouts({})
        return
    end
    local layouts = {}
    for _, w in ipairs(popoutWindows) do
        if w and w:IsShown() and w.chartItemID then
            local pt, _, relPt, x, y = w:GetPoint(1)
            layouts[#layouts + 1] = {
                itemID = w.chartItemID,
                tf = w.chartTF or "15M",
                point = pt or "CENTER",
                relPoint = relPt or "CENTER",
                x = x or 0,
                y = y or 0,
                w = w._curW or 560,
                h = w._curH or 356,
            }
        end
    end
    C.SavePopoutLayouts(layouts)
end

local function NextTF(tf)
    if tf == "15M" then return "1H" end
    if tf == "1H" then return "4H" end
    if tf == "4H" then return "1D" end
    return "15M"
end

local function RefreshPopout(w)
    if not w or not w:IsShown() then return end
    for k, btn in pairs(w.tfBtns) do btn:SetActive(w.chartTF == k) end
    local entry = w.chartItemID and C.GetItemEntry(w.chartItemID) or nil
    w.title:SetText(entry and ((entry.name or ("#" .. entry.itemID)):upper() .. "  ·  " .. w.chartTF) or "NPAYED CHART")
    w.chart:Render(entry, entry and E.GetItemState(entry.itemID) or nil, w.chartTF)
end

function P.RefreshPopouts()
    for _, w in ipairs(popoutWindows) do
        if w and w:IsShown() then RefreshPopout(w) end
    end
end

local function AcquirePopout()
    for _, w in ipairs(popoutWindows) do
        if not w:IsShown() then return w end
    end
    if #popoutWindows >= 12 then return popoutWindows[1] end

    popoutCounter = popoutCounter + 1
    local w = CreateFrame("Frame", "NPayedChartPopout" .. popoutCounter, UIParent, "BackdropTemplate")
    w:SetSize(560, 356)
    w._curW, w._curH = 560, 356
    w:SetFrameStrata("DIALOG")
    w:SetMovable(true)
    if w.SetResizable then w:SetResizable(true) end
    if w.SetResizeBounds then w:SetResizeBounds(380, 250, 1200, 820)
    elseif w.SetMinResize then w:SetMinResize(380, 250); if w.SetMaxResize then w:SetMaxResize(1200, 820) end end
    w:EnableMouse(true)
    w:SetClampedToScreen(true)
    w:RegisterForDrag("LeftButton")
    w:SetScript("OnDragStart", function(self) self:Raise(); self:StartMoving() end)
    w:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SaveCurrentPopouts() end)
    w:SetScript("OnMouseDown", function(self) self:Raise() end)
    T.ApplyOuterFrame(w)
    w.chartTF = "15M"

    w.title = T.CreateText(w, 11, { 0.91, 0.93, 0.96, 1 }, "LEFT", "MIDDLE")
    w.title:SetPoint("TOPLEFT", 12, -12)
    w.title:SetWidth(270)

    local closeBtn = T.CreateButton(w, "X", 22, 18, "default")
    closeBtn:SetPoint("TOPRIGHT", -8, -8)
    closeBtn:SetScript("OnClick", function() w:Hide(); SaveCurrentPopouts() end)

    w.tfBtns = {}
    local tfs = { "15M", "1H", "4H", "1D" }
    local prev = nil
    for i = #tfs, 1, -1 do
        local tf = tfs[i]
        local b = T.CreateToggleButton(w, tf, 34, 18)
        if not prev then b:SetPoint("RIGHT", closeBtn, "LEFT", -8, 0)
        else b:SetPoint("RIGHT", prev, "LEFT", -3, 0) end
        b:SetScript("OnClick", function() w.chartTF = tf; RefreshPopout(w); SaveCurrentPopouts() end)
        w.tfBtns[tf] = b
        prev = b
    end

    local chart = CH.CreateCandleChart(w, 544, 286, { maxCandles = 34, showVolume = true, axisW = 58 })
    chart:SetPoint("TOPLEFT", 8, -32)
    chart:SetFocused(true)
    w.chart = chart

    local clearBtn = T.CreateButton(w, "Clear Chart", 74, 20, "red")
    clearBtn:SetPoint("BOTTOMLEFT", 8, 8)
    clearBtn:SetScript("OnClick", function(self)
        P.ArmOrRunClear(self, function()
            if w.chartItemID then C.ClearPriceCandles(w.chartItemID); RefreshPopout(w) end
        end)
    end)

    local cloneBtn = T.CreateButton(w, "Clone", 56, 20, "blue")
    cloneBtn:SetPoint("BOTTOMRIGHT", -20, 8)
    cloneBtn:SetScript("OnClick", function() P.PopOutChart(w.chartItemID, NextTF(w.chartTF), w) end)

    local grip = CreateFrame("Button", nil, w)
    grip:SetSize(14, 14)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    local gt = grip:CreateTexture(nil, "OVERLAY")
    gt:SetTexture("Interface\\Buttons\\WHITE8X8")
    gt:SetVertexColor(0.30, 0.42, 0.62, 0.75)
    gt:SetSize(6, 6); gt:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:SetScript("OnMouseDown", function() if w.StartSizing then w:Raise(); w:StartSizing("BOTTOMRIGHT") end end)
    grip:SetScript("OnMouseUp", function()
        w:StopMovingOrSizing()
        local nw, nh = math.floor((w:GetWidth() or 560) + 0.5), math.floor((w:GetHeight() or 356) + 0.5)
        w._curW, w._curH = nw, nh
        w.chart:Resize(nw - 16, nh - 70)
        SaveCurrentPopouts()
    end)
    w:SetScript("OnSizeChanged", function(self, nw, nh)
        if nw and nh and nw >= 300 and nh >= 200 then
            self._curW, self._curH = math.floor(nw + 0.5), math.floor(nh + 0.5)
            self.chart:Resize(self._curW - 16, self._curH - 70)
        end
    end)

    local scanBtn = T.CreateButton(w, "Scan", 50, 20, "default")
    scanBtn:SetPoint("RIGHT", cloneBtn, "LEFT", -4, 0)
    scanBtn:SetScript("OnClick", function() if w.chartItemID then E.SendNextScan(w.chartItemID) end end)

    local nextItem = T.CreateButton(w, ">", 22, 20, "default")
    nextItem:SetPoint("RIGHT", scanBtn, "LEFT", -6, 0)
    local prevItem = T.CreateButton(w, "<", 22, 20, "default")
    prevItem:SetPoint("RIGHT", nextItem, "LEFT", -2, 0)
    local function Cycle(dir)
        local wl = C.db and C.db.watchlist or {}
        if #wl == 0 then return end
        local idx = 1
        for i, e in ipairs(wl) do if e.itemID == w.chartItemID then idx = i; break end end
        idx = ((idx - 1 + dir) % #wl) + 1
        w.chartItemID = wl[idx].itemID
        RefreshPopout(w)
        SaveCurrentPopouts()
    end
    prevItem:SetScript("OnClick", function() Cycle(-1) end)
    nextItem:SetScript("OnClick", function() Cycle(1) end)

    popoutWindows[#popoutWindows + 1] = w
    return w
end

function P.PopOutChart(itemID, tf, anchor)
    local wl = C.db and C.db.watchlist or {}
    itemID = itemID or E.GetDisplayItemID() or (wl[1] and wl[1].itemID)
    tf = tf or "15M"
    local w = AcquirePopout()
    w.chartItemID = itemID
    w.chartTF = tf
    local openCount = 0
    for _, pw in ipairs(popoutWindows) do if pw ~= w and pw:IsShown() then openCount = openCount + 1 end end
    local step = openCount % 6
    w:ClearAllPoints()
    if anchor then w:SetPoint("CENTER", anchor, "CENTER", 24 + step * 24, -24 - step * 24)
    else w:SetPoint("CENTER", UIParent, "CENTER", -180 + step * 26, 80 - step * 26) end
    w:Show(); w:Raise()
    RefreshPopout(w)
    SaveCurrentPopouts()
    return w
end

function P.RestorePopouts()
    if popoutsRestored or not C.db or not C.db.ui or not C.db.ui.restorePopouts then return end
    popoutsRestored = true
    for _, lay in ipairs(C.GetPopoutLayouts()) do
        if lay and lay.itemID and C.GetItemEntry(lay.itemID) then
            local w = AcquirePopout()
            w.chartItemID = lay.itemID
            w.chartTF = lay.tf or "15M"
            if lay.w and lay.h and lay.w >= 380 and lay.h >= 250 then
                w:SetSize(lay.w, lay.h)
                w._curW, w._curH = lay.w, lay.h
                w.chart:Resize(lay.w - 16, lay.h - 70)
            end
            w:ClearAllPoints()
            w:SetPoint(lay.point or "CENTER", UIParent, lay.relPoint or "CENTER", lay.x or 0, lay.y or 0)
            w:Show()
            RefreshPopout(w)
        end
    end
end

-- ============================================================================
-- Floating IBKR Order Execution Alert Popup (2-Tap Snipe Prompt)
-- ============================================================================

local buyPopup
local function BuildBuyPopup()
    if buyPopup then return buyPopup end
    local f = CreateFrame("Frame", "NPayedBuyPopup", UIParent, "BackdropTemplate")
    f:SetSize(372, 124)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if C.db and C.db.ui then
            local pt, _, relPt, x, y = self:GetPoint(1)
            C.db.ui.buyPopupPoint = pt
            C.db.ui.buyPopupRelPoint = relPt
            C.db.ui.buyPopupX = x
            C.db.ui.buyPopupY = y
        end
    end)
    T.ApplyOuterFrame(f)
    if C.db and C.db.ui then
        f:ClearAllPoints()
        f:SetPoint(C.db.ui.buyPopupPoint or "CENTER", UIParent, C.db.ui.buyPopupRelPoint or "CENTER",
            C.db.ui.buyPopupX or 0, C.db.ui.buyPopupY or 160)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 160)
    end

    local pulseRim = CreateFrame("Frame", nil, f, "BackdropTemplate")
    pulseRim:SetPoint("TOPLEFT", -2, 2)
    pulseRim:SetPoint("BOTTOMRIGHT", 2, -2)
    pulseRim:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
    pulseRim:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
    pulseRim:SetBackdropBorderColor(0.13, 0.46, 1.00, 0.9)
    f.pulseRim = pulseRim

    local iconSlot, iconTex = T.CreateIconSlot(f, 38)
    iconSlot:SetPoint("TOPLEFT", 12, -12)
    f.icon = iconTex

    f.stepHdr = T.CreateText(f, 9, { 0.30, 0.62, 1.00, 1 }, "LEFT", "MIDDLE")
    f.stepHdr:SetPoint("TOPLEFT", iconSlot, "TOPRIGHT", 10, 0)
    f.stepHdr:SetWidth(232)

    local gem2 = CreateFrame("Frame", nil, f, "BackdropTemplate")
    gem2:SetSize(16, 16); gem2:SetPoint("TOPRIGHT", -12, -12)
    T.ApplyBox(gem2, U.Colors.panelAlt, U.Colors.border, T.ROW_BACKDROP)
    gem2.lbl = T.CreateText(gem2, 8, { 0.50, 0.56, 0.66, 1 }, "CENTER", "MIDDLE"); gem2.lbl:SetAllPoints(); gem2.lbl:SetText("2")
    f.gem2 = gem2

    local gem1 = CreateFrame("Frame", nil, f, "BackdropTemplate")
    gem1:SetSize(16, 16); gem1:SetPoint("RIGHT", gem2, "LEFT", -4, 0)
    T.ApplyBox(gem1, U.Colors.panelAlt, U.Colors.border, T.ROW_BACKDROP)
    gem1.lbl = T.CreateText(gem1, 8, { 0.50, 0.56, 0.66, 1 }, "CENTER", "MIDDLE"); gem1.lbl:SetAllPoints(); gem1.lbl:SetText("1")
    f.gem1 = gem1

    f.dealText = T.CreateText(f, 13, { 0.93, 0.95, 0.98, 1 }, "LEFT", "MIDDLE")
    f.dealText:SetPoint("TOPLEFT", f.stepHdr, "BOTTOMLEFT", 0, -2); f.dealText:SetWidth(298)

    f.subText = T.CreateText(f, 9, { 0.60, 0.66, 0.76, 1 }, "LEFT", "MIDDLE")
    f.subText:SetPoint("TOPLEFT", f.dealText, "BOTTOMLEFT", 0, -2); f.subText:SetWidth(298)

    f.actBtn = T.CreateButton(f, "GET PRICE", 252, 32, "blue")
    f.actBtn:SetPoint("BOTTOMLEFT", 12, 16)
    f.actBtn.label:SetFont(T.FONT, 12, "")
    f.actBtn:SetScript("OnClick", function() E.ActionClick() end)

    f.cxlBtn = T.CreateButton(f, "Cancel", 90, 32, "red")
    f.cxlBtn:SetPoint("LEFT", f.actBtn, "RIGHT", 6, 0)
    f.cxlBtn:SetScript("OnClick", function() E.Release() end)

    local barBg = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    barBg:SetTexture("Interface\\Buttons\\WHITE8X8")
    barBg:SetVertexColor(0.08, 0.10, 0.14, 1)
    barBg:SetPoint("BOTTOMLEFT", 12, 7); barBg:SetSize(348, 3)

    f.barFill = f:CreateTexture(nil, "ARTWORK")
    f.barFill:SetTexture("Interface\\Buttons\\WHITE8X8")
    f.barFill:SetVertexColor(0.13, 0.46, 1.00, 1)
    f.barFill:SetPoint("BOTTOMLEFT", barBg, "BOTTOMLEFT", 0, 0); f.barFill:SetSize(348, 3)

    f._pulseT = 0
    f:SetScript("OnUpdate", function(self, dt)
        self._pulseT = (self._pulseT or 0) + dt
        local speed = (E.state == E.STATE_CONFIRM_READY) and 6.5 or 3.6
        self.pulseRim:SetAlpha(0.35 + 0.65 * (0.5 + 0.5 * math.sin(self._pulseT * speed)))
        local dur = (E.state == E.STATE_HIT_READY and ((C.db.defaults.hitTimeout) or 20))
            or (E.state == E.STATE_CONFIRM_READY and ((C.db.defaults.confirmTimeout) or 20))
            or (E.state == E.STATE_GETTING_PRICE and 6)
            or (E.state == E.STATE_BUYING and 8) or 0
        if dur > 0 then
            local rem = math.max(0, 1 - ((U.Now() - (E.stateEnteredAt or U.Now())) / dur))
            self.barFill:SetWidth(math.max(1, math.floor(348 * rem)))
            self.barFill:Show()
        else
            self.barFill:Hide()
        end
    end)

    f:Hide()
    buyPopup = f
    return f
end

function P.UpdateBuyPopup()
    if not C.db or not C.db.ui or C.db.ui.showBuyPopup == false then
        if buyPopup then buyPopup:Hide() end
        return
    end
    local st, p = E.state, E.pending
    local show = (E.ahOpen and p and (
        st == E.STATE_HIT_READY or st == E.STATE_GETTING_PRICE
        or st == E.STATE_CONFIRM_READY or st == E.STATE_BUYING
    ))
    if not show then
        if buyPopup then buyPopup:Hide() end
        return
    end

    local f = BuildBuyPopup()
    local entry = C.GetItemEntry(p.itemID)
    f.icon:SetTexture((entry and entry.icon) or "Interface\\Icons\\INV_Misc_Coin_02")

    local key = U.GetKeybindLabel("NPAYED_ACTION")
    local keyTag = key and ("  [" .. key .. "]") or ""

    local estNet = 0
    if (p.floor or 0) > 0 and (p.qty or 0) > 0 then
        estNet = math.floor(p.floor * p.qty * 0.95 + 0.5) - (p.confirmedTotal or p.totalPrice or 0)
    end
    local profitStr = (p.floor or 0) > 0
        and string.format("  ·  Est %s%s%s%s", estNet >= 0 and U.Colors.hit or U.Colors.lost, estNet >= 0 and "+" or "", U.FormatMoneyShort(estNet), U.Colors.endc)
        or ""

    if st == E.STATE_HIT_READY then
        if p.isPartialRetry then
            f.pulseRim:SetBackdropBorderColor(1.00, 0.56, 0.12, 1)
            f.barFill:SetVertexColor(1.00, 0.56, 0.12, 1)
            f.stepHdr:SetText(U.Colors.close .. "PRICE ROSE · RETRY SMALLER  ·  TAP 1 / 2" .. U.Colors.endc)
            f.dealText:SetText(string.format("%d x %s", p.qty or 0, (p.name or "Item"):upper()))
            f.subText:SetText(string.format("Reduced qty  ·  Max %s%s", U.FormatMoneyShort(p.maxUnitPrice or 0), profitStr))
            f.actBtn.label:SetText(string.format("RETRY %d%s", p.qty or 0, keyTag)); f.actBtn:SetEnabled(true)
        else
            f.pulseRim:SetBackdropBorderColor(0.96, 0.72, 0.20, 1)
            f.barFill:SetVertexColor(0.96, 0.72, 0.20, 1)
            f.stepHdr:SetText(U.Colors.gold .. "ORDER OPPORTUNITY  ·  TAP 1 / 2" .. U.Colors.endc)
            f.dealText:SetText(string.format("%d x %s", p.qty or 0, (p.name or "Item"):upper()))
            f.subText:SetText(string.format("Ask %s ea  ·  Max %s%s", U.FormatMoneyShort(p.unitPrice or 0), U.FormatMoneyShort(p.maxUnitPrice or 0), profitStr))
            f.actBtn.label:SetText("GET PRICE" .. keyTag); f.actBtn:SetEnabled(true)
        end
        T.ApplyBox(f.gem1, { 0.30, 0.22, 0.05, 1 }, U.Colors.borderGold, T.ROW_BACKDROP); f.gem1.lbl:SetTextColor(1, 0.88, 0.42, 1)
        T.ApplyBox(f.gem2, U.Colors.panelAlt, U.Colors.border, T.ROW_BACKDROP); f.gem2.lbl:SetTextColor(0.50, 0.56, 0.66, 1)
        f.actBtn:SetStyle({ 0.44, 0.31, 0.07, 1 }, U.Colors.borderGold, { 0.56, 0.40, 0.095, 1 }, { 1, 0.94, 0.72, 1 })
        f.cxlBtn.label:SetText("Skip")
    elseif st == E.STATE_GETTING_PRICE then
        f.pulseRim:SetBackdropBorderColor(0.13, 0.46, 1.00, 0.75)
        f.barFill:SetVertexColor(0.13, 0.46, 1.00, 1)
        f.stepHdr:SetText(U.Colors.blue .. "FETCHING LIVE QUOTE..." .. U.Colors.endc)
        f.dealText:SetText(string.format("%d x %s", p.qty or 0, (p.name or "Item"):upper()))
        f.subText:SetText("Confirming copper total with Auction House...")
        f.actBtn.label:SetText("Fetching..."); f.actBtn:SetEnabled(false)
        f.actBtn:SetStyle({ 0.095, 0.11, 0.145, 1 }, U.Colors.border, { 0.095, 0.11, 0.145, 1 }, { 0.50, 0.56, 0.66, 1 })
        f.cxlBtn.label:SetText("Cancel")
    elseif st == E.STATE_CONFIRM_READY then
        if p.priceIncreased then
            f.pulseRim:SetBackdropBorderColor(1.00, 0.56, 0.12, 1)
            f.barFill:SetVertexColor(1.00, 0.56, 0.12, 1)
            f.stepHdr:SetText(U.Colors.close .. "PRICE ROSE [!]  ·  TAP 2 / 2" .. U.Colors.endc)
        else
            f.pulseRim:SetBackdropBorderColor(0.00, 0.784, 0.459, 1)
            f.barFill:SetVertexColor(0.00, 0.784, 0.459, 1)
            f.stepHdr:SetText(U.Colors.hit .. "QUOTE LOCKED  ·  TAP 2 / 2" .. U.Colors.endc)
        end
        local tot = p.confirmedTotal or p.totalPrice or 0
        local unit = p.confirmedUnit or p.unitPrice or 0
        f.dealText:SetText(string.format("%d x %s — %s", p.qty or 0, (p.name or "Item"):upper(), U.FormatMoneyShort(tot)))
        f.subText:SetText(string.format("%s ea  ·  Max %s%s", U.FormatMoneyShort(unit), U.FormatMoneyShort(p.maxUnitPrice or 0), profitStr))
        T.ApplyBox(f.gem1, { 0.00, 0.34, 0.20, 1 }, U.Colors.borderGreen, T.ROW_BACKDROP); f.gem1.lbl:SetTextColor(0.90, 1, 0.94, 1)
        T.ApplyBox(f.gem2, { 0.00, 0.34, 0.20, 1 }, U.Colors.borderGreen, T.ROW_BACKDROP); f.gem2.lbl:SetTextColor(0.90, 1, 0.94, 1)
        f.actBtn.label:SetText("BUY ORDER" .. keyTag); f.actBtn:SetEnabled(true)
        f.actBtn:SetStyle({ 0.00, 0.52, 0.31, 1 }, U.Colors.borderGreen, { 0.00, 0.64, 0.38, 1 }, { 0.95, 1, 0.97, 1 })
        f.cxlBtn.label:SetText("Cancel")
    elseif st == E.STATE_BUYING then
        f.pulseRim:SetBackdropBorderColor(0.22, 0.74, 0.97, 0.9)
        f.barFill:SetVertexColor(0.22, 0.74, 0.97, 1)
        f.stepHdr:SetText(U.Colors.buy .. "EXECUTING ORDER..." .. U.Colors.endc)
        f.dealText:SetText(string.format("%d x %s", p.qty or 0, (p.name or "Item"):upper()))
        f.subText:SetText("Awaiting Auction House fill...")
        f.actBtn.label:SetText("Executing..."); f.actBtn:SetEnabled(false)
        f.actBtn:SetStyle({ 0.06, 0.17, 0.26, 1 }, U.Colors.borderBlue, { 0.06, 0.17, 0.26, 1 }, { 0.72, 0.88, 1, 1 })
        f.cxlBtn.label:SetText("Cancel")
    end

    f:Show()
    f:Raise()
end

function P.RefreshAll()
    P.UpdateBuyPopup()
    if E.IsSnipeActive() then
        return
    end
    P.RefreshPopouts()
    P.RefreshTools()
end
