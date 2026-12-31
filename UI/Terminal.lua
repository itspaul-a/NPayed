local ADDON_NAME, ns = ...
ns.Terminal = ns.Terminal or {}
local Term = ns.Terminal
local U = ns.Util
local C = ns.Config
local T = ns.Theme
local CH = ns.Charts
local E = ns.Engine
local P = ns.Popups

local FRAME_W = 1040
local FRAME_H = 580
local WL_ROWS = 10
local FEED_ROWS = 6
local POST_ROWS = 10
local HIST_ROWS = 20
local LB_ROWS = 18
local MAX_DAILY_BARS = 30

local mainFrame
local activeTab = "charts"

local function FeedKindColor(kind)
    if kind == "HIT"  then return U.Colors.hit  end
    if kind == "LOST" then return U.Colors.lost end
    if kind == "GONE" then return U.Colors.gone end
    if kind == "BUY"  then return U.Colors.buy  end
    if kind == "SOLD" then return U.Colors.hit  end
    if kind == "POST" then return U.Colors.post end
    if kind == "NEAR" then return U.Colors.near end
    if kind == "TUNE" then return U.Colors.gold end
    return U.Colors.textDim
end

local function SetBarColor(tex, rgb, a)
    tex:SetVertexColor(rgb[1], rgb[2], rgb[3], a or 1)
end

-- ============================================================================
-- Sub-Panel Builders (Center 568 x 494 workspace)
-- ============================================================================

local function BuildChartsView(parent)
    local p = CreateFrame("Frame", nil, parent)
    p:SetPoint("TOPLEFT", 4, -30)
    p:SetSize(560, 488)

    local pw, ph = 276, 238
    local gap = 8
    local gridPos = {
        { 0, 0 },
        { pw + gap, 0 },
        { 0, -(ph + gap) },
        { pw + gap, -(ph + gap) },
    }

    p.panes = {}
    p.slots = {}
    p.focusedIdx = 1
    p.maxIdx = nil
    p.pageOffset = 0

    local function MakePaneContainer(idx)
        local wrap = CreateFrame("Frame", nil, p)
        wrap:SetSize(pw, ph)
        wrap:SetPoint("TOPLEFT", gridPos[idx][1], gridPos[idx][2])

        local line = CH.CreateLineChart(wrap, pw, ph, {
            maxPoints = 30,
            lineRGB = U.RGB.blue,
            showHeader = true,
            axisW = 54,
            emptyText = "Waiting for scans...",
            tooltipFn = function(d)
                GameTooltip:AddLine(d.label or "", 0.92, 0.95, 1.00)
                GameTooltip:AddLine("Close: " .. U.FormatMoney(d.value or 0), 0.28, 0.64, 1.00)
                if d.floor and d.floor > 0 then
                    GameTooltip:AddLine("Floor: " .. U.FormatMoneyShort(d.floor), 0.96, 0.72, 0.20)
                end
                if d.maxP and d.maxP > 0 then
                    GameTooltip:AddLine("Max:   " .. U.FormatMoneyShort(d.maxP), 0.00, 0.78, 0.46)
                end
            end,
        })
        line:SetAllPoints()

        local candle = CH.CreateCandleChart(wrap, pw, ph, { maxCandles = 22, showVolume = true, axisW = 54 })
        candle:SetAllPoints()

        -- Compact HIT badge on pane header when item is below Max
        local hitBadge = T.CreateText(wrap, 7, { 0.00, 0.90, 0.52, 1 }, "RIGHT", "MIDDLE")
        hitBadge:SetPoint("TOPRIGHT", -60, -4)
        hitBadge:SetText("HIT")
        hitBadge:Hide()

        -- Tiny mode badge (L / C) to toggle Line <-> Candles
        local modeTag = CreateFrame("Button", nil, wrap)
        modeTag:SetSize(16, 12)
        modeTag:SetPoint("TOPRIGHT", -40, -2)
        modeTag:SetFrameLevel(wrap:GetFrameLevel() + 10)
        modeTag.txt = T.CreateText(modeTag, 7, { 0.52, 0.60, 0.72, 1 }, "CENTER", "MIDDLE")
        modeTag.txt:SetAllPoints()
        modeTag:SetScript("OnClick", function()
            p:TogglePaneKind(idx)
        end)

        wrap.line = line
        wrap.candle = candle
        wrap.hitBadge = hitBadge
        wrap.modeTag = modeTag
        wrap._lastClick = 0

        function wrap:SetFocused(on)
            self.line:SetFocused(on)
            self.candle:SetFocused(on)
        end
        function wrap:SetHitState(on)
            self.line:SetHitState(on)
            self.candle:SetHitState(on)
            self.hitBadge:SetShown(on and true or false)
        end
        function wrap:SetKind(kind)
            self._kind = kind
            self.line:SetShown(kind == "line")
            self.candle:SetShown(kind ~= "line")
            self.modeTag.txt:SetText(kind == "line" and "L" or "C")
        end
        function wrap:ResizePane(w, h)
            self:SetSize(w, h)
            self.line:Resize(w, h)
            self.candle:Resize(w, h)
        end

        local function OnPaneDown(_, btn)
            if btn == "RightButton" then
                p:FocusPane(idx)
                if wrap._itemID then E.SelectItem(wrap._itemID) end
                P.ShowChartPaneMenu({
                    itemID = wrap._itemID,
                    tf = (C.db and C.db.ui and C.db.ui.chartTF) or "15M",
                    kind = wrap._kind or "candle",
                    isMaximized = (p.maxIdx == idx),
                    onToggleKind = function() p:TogglePaneKind(idx) end,
                    onToggleMax = function() p:ToggleMaximize(idx) end,
                }, mainFrame)
                return
            end
            p:FocusPane(idx)
            if wrap._itemID then E.SelectItem(wrap._itemID) end
            local now = U.Now()
            if (now - (wrap._lastClick or 0)) < 0.35 then
                p:ToggleMaximize(idx)
                wrap._lastClick = 0
            else
                wrap._lastClick = now
            end
        end
        wrap:EnableMouse(true)
        wrap:SetScript("OnMouseDown", OnPaneDown)
        line:HookScript("OnMouseDown", OnPaneDown)
        candle:HookScript("OnMouseDown", OnPaneDown)
        return wrap
    end

    for i = 1, 4 do
        p.panes[i] = MakePaneContainer(i)
    end
    p.tl, p.tr, p.bl, p.br = p.panes[1], p.panes[2], p.panes[3], p.panes[4]

    function p:SaveSlots()
        if not C.db or not C.db.ui then return end
        C.db.ui.chartSlots = { self.slots[1], self.slots[2], self.slots[3], self.slots[4] }
    end

    function p:FocusPane(idx)
        self.focusedIdx = idx
        for i, pane in ipairs(self.panes) do
            pane:SetFocused(i == idx)
        end
    end

    function p:TogglePaneKind(idx)
        if not C.db or not C.db.ui then return end
        if type(C.db.ui.chartKinds) ~= "table" then
            C.db.ui.chartKinds = { "line", "candle", "candle", "candle" }
        end
        local cur = C.db.ui.chartKinds[idx] or (idx == 1 and "line" or "candle")
        C.db.ui.chartKinds[idx] = (cur == "line") and "candle" or "line"
        Term.Refresh(true)
    end

    function p:ToggleMaximize(idx)
        if self.maxIdx == idx then
            self.maxIdx = nil
            for i, pane in ipairs(self.panes) do
                pane:ClearAllPoints()
                pane:SetPoint("TOPLEFT", gridPos[i][1], gridPos[i][2])
                pane:ResizePane(pw, ph)
                pane:Show()
            end
        else
            self.maxIdx = idx
            for i, pane in ipairs(self.panes) do
                if i == idx then
                    pane:ClearAllPoints()
                    pane:SetPoint("TOPLEFT", 0, 0)
                    pane:ResizePane(560, 488)
                    pane:Show()
                else
                    pane:Hide()
                end
            end
        end
        Term.Refresh(true)
    end

    function p:Page(dir, vis)
        if not vis or #vis == 0 then return end
        local n = #vis
        self.pageOffset = ((self.pageOffset or 0) + dir * 4) % n
        local used = {}
        self.slots = {}
        for i = 1, math.min(4, n) do
            local entry = vis[((self.pageOffset + i - 1) % n) + 1]
            if entry and not used[entry.itemID] then
                self.slots[i] = entry.itemID
                used[entry.itemID] = true
            end
        end
        self:SaveSlots()
        if self.slots[self.focusedIdx] then
            E.SelectItem(self.slots[self.focusedIdx])
        end
        Term.Refresh(true)
    end

    p:FocusPane(1)
    return p
end

local function BuildPostView(parent)
    local p = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    p:SetPoint("TOPLEFT", 4, -30)
    p:SetSize(560, 488)
    T.ApplyPanel(p, U.Colors.panelAlt, U.Colors.borderSoft)
    p:Hide()

    p.title = T.CreateText(p, 11, { 0.91, 0.93, 0.96, 1 }, "LEFT", "MIDDLE")
    p.title:SetPoint("TOPLEFT", 10, -10)
    p.title:SetText("ORDER EXECUTION  ·  BAG SELLER")

    p.sub = T.CreateText(p, 8, { 0.56, 0.62, 0.72, 1 }, "LEFT", "MIDDLE")
    p.sub:SetPoint("TOPLEFT", 10, -24)
    p.sub:SetWidth(320)

    local durLabels = { [1] = "12h", [2] = "24h", [3] = "48h" }
    local refreshBtn = T.CreateButton(p, "Refresh", 54, 20, "default")
    refreshBtn:SetPoint("TOPRIGHT", -8, -8)
    refreshBtn:SetScript("OnClick", function() Term.RefreshPost(true) end)

    local durBtn = T.CreateButton(p, "24h", 36, 20, "default")
    durBtn:SetPoint("RIGHT", refreshBtn, "LEFT", -4, 0)
    durBtn:SetScript("OnClick", function()
        if not C.db then return end
        local d = ((tonumber(C.db.defaults.postDuration) or 2) % 3) + 1
        C.db.defaults.postDuration = d
        durBtn.label:SetText(durLabels[d] or "24h")
    end)
    p.durBtn = durBtn

    local ucBox = T.CreateInput(p, 44, 20, "0c")
    ucBox:SetPoint("RIGHT", durBtn, "LEFT", -4, 0)
    local function SaveUC()
        if not C.db then return end
        local v = U.ParseMoneyInput(ucBox:GetText())
        C.db.defaults.postUndercut = (v and v >= 0) and v or 0
        ucBox:SetText(C.db.defaults.postUndercut > 0 and U.FormatMoneyShort(C.db.defaults.postUndercut) or "")
        E.bagsDirty = true
        Term.RefreshPost(true)
    end
    ucBox:SetScript("OnEnterPressed", function(self) SaveUC(); self:ClearFocus() end)
    ucBox:SetScript("OnEditFocusLost", SaveUC)
    p.ucBox = ucBox

    local ucLbl = T.CreateText(p, 8, { 0.58, 0.64, 0.74, 1 }, "RIGHT", "MIDDLE")
    ucLbl:SetPoint("RIGHT", ucBox, "LEFT", -3, 0)
    ucLbl:SetText("Cut:")

    local ucScanBtn = T.CreateButton(p, "Undercuts", 64, 20, "default")
    ucScanBtn:SetPoint("RIGHT", ucLbl, "LEFT", -5, 0)
    ucScanBtn:SetScript("OnClick", function() E.QueryOwnedAuctions() end)

    local postNextBtn = T.CreateButton(p, "Post Next", 64, 20, "green")
    postNextBtn:SetPoint("TOPRIGHT", -8, -32)
    postNextBtn:SetScript("OnClick", function() E.PostNextCandidate() end)
    p.postNextBtn = postNextBtn

    p.offset = 0
    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel", function(_, delta)
        local cands = E.GetBagPostCandidates()
        local maxOff = math.max(0, #cands - POST_ROWS)
        p.offset = math.max(0, math.min(maxOff, p.offset - delta))
        Term.RefreshPost()
    end)

    local div = T.CreateDivider(p, false, 1)
    div:SetPoint("TOPLEFT", 8, -56); div:SetPoint("TOPRIGHT", -8, -56)

    p.rows = {}
    for i = 1, POST_ROWS do
        local row = CreateFrame("Frame", nil, p, "BackdropTemplate")
        row:SetPoint("TOPLEFT", 8, -62 - (i - 1) * 42)
        row:SetSize(544, 39)
        T.ApplyBox(row, U.Colors.panel, U.Colors.borderSoft, T.ROW_BACKDROP)

        local slot, icon = T.CreateIconSlot(row, 28)
        slot:SetPoint("LEFT", 6, 0)
        row.icon = icon

        row.name = T.CreateText(row, 10, { 0.91, 0.93, 0.96, 1 }, "LEFT", "MIDDLE")
        row.name:SetPoint("TOPLEFT", slot, "TOPRIGHT", 8, -1)
        row.name:SetWidth(330)

        row.info = T.CreateText(row, 8, { 0.58, 0.64, 0.74, 1 }, "LEFT", "MIDDLE")
        row.info:SetPoint("BOTTOMLEFT", slot, "BOTTOMRIGHT", 8, 2)
        row.info:SetWidth(330)

        row.postBtn = T.CreateButton(row, "Post", 54, 22, "green")
        row.postBtn:SetPoint("RIGHT", -6, 0)
        row.postBtn:SetScript("OnClick", function() if row.candidate then E.PostCommodity(row.candidate) end end)

        row.scanBtn = T.CreateButton(row, "Scan", 44, 22, "default")
        row.scanBtn:SetPoint("RIGHT", row.postBtn, "LEFT", -4, 0)
        row.scanBtn:SetScript("OnClick", function() if row.candidate then E.SendNextScan(row.candidate.itemID) end end)

        row.cxlBtn = T.CreateButton(row, "Cxl", 34, 22, "red")
        row.cxlBtn:SetPoint("RIGHT", row.scanBtn, "LEFT", -4, 0)
        row.cxlBtn:SetScript("OnClick", function() if row.undercutID then E.CancelOwnedAuction(row.undercutID) end end)
        row.cxlBtn:Hide()

        row:Hide()
        p.rows[i] = row
    end

    p.empty = T.CreateText(p, 10, { 0.48, 0.54, 0.64, 1 }, "CENTER", "MIDDLE")
    p.empty:SetPoint("CENTER", 0, -20)
    p.empty:SetText("No unlocked, non-bound watched commodities in your bags.")

    return p
end

local function BuildHistoryView(parent, root)
    local p = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    p:SetPoint("TOPLEFT", 4, -30)
    p:SetSize(560, 488)
    T.ApplyPanel(p, U.Colors.panelAlt, U.Colors.borderSoft)
    p:Hide()

    p.summary = T.CreateText(p, 9, { 0.84, 0.88, 0.94, 1 }, "LEFT", "MIDDLE")
    p.summary:SetPoint("TOPLEFT", 10, -8); p.summary:SetWidth(540)

    local hdr = CreateFrame("Frame", nil, p, "BackdropTemplate")
    hdr:SetPoint("TOPLEFT", 8, -26); hdr:SetSize(544, 20)
    T.ApplyBox(hdr, U.Colors.rail, U.Colors.border, T.ROW_BACKDROP)
    local h1 = T.CreateText(hdr, 8, { 0.58, 0.64, 0.74, 1 }, "LEFT");  h1:SetPoint("LEFT", 8, 0);   h1:SetWidth(44);  h1:SetText("SIDE")
    local h2 = T.CreateText(hdr, 8, { 0.58, 0.64, 0.74, 1 }, "LEFT");  h2:SetPoint("LEFT", 54, 0);  h2:SetWidth(220); h2:SetText("INSTRUMENT")
    local h3 = T.CreateText(hdr, 8, { 0.58, 0.64, 0.74, 1 }, "RIGHT"); h3:SetPoint("LEFT", 278, 0); h3:SetWidth(46);  h3:SetText("QTY")
    local h4 = T.CreateText(hdr, 8, { 0.58, 0.64, 0.74, 1 }, "RIGHT"); h4:SetPoint("LEFT", 328, 0); h4:SetWidth(104); h4:SetText("NOTIONAL")
    local h5 = T.CreateText(hdr, 8, { 0.58, 0.64, 0.74, 1 }, "RIGHT"); h5:SetPoint("LEFT", 436, 0); h5:SetWidth(98);  h5:SetText("NET P&L")

    p.offset = 0
    p.rows = {}
    for i = 1, HIST_ROWS do
        local row = CreateFrame("Frame", nil, p)
        row:SetPoint("TOPLEFT", 8, -48 - (i - 1) * 20)
        row:SetSize(544, 19)
        local sep = row:CreateTexture(nil, "BACKGROUND")
        sep:SetTexture("Interface\\Buttons\\WHITE8X8")
        sep:SetVertexColor(0.14, 0.16, 0.22, 0.8)
        sep:SetPoint("BOTTOMLEFT", 0, 0); sep:SetPoint("BOTTOMRIGHT", 0, 0); sep:SetHeight(1)

        row.kind  = T.CreateText(row, 9, nil, "LEFT");  row.kind:SetPoint("LEFT", 8, 0);    row.kind:SetWidth(44)
        row.item  = T.CreateText(row, 9, nil, "LEFT");  row.item:SetPoint("LEFT", 54, 0);   row.item:SetWidth(220)
        row.qty   = T.CreateText(row, 9, nil, "RIGHT"); row.qty:SetPoint("LEFT", 278, 0);   row.qty:SetWidth(46)
        row.total = T.CreateText(row, 9, nil, "RIGHT"); row.total:SetPoint("LEFT", 328, 0); row.total:SetWidth(104)
        row.prof  = T.CreateText(row, 9, nil, "RIGHT"); row.prof:SetPoint("LEFT", 436, 0);  row.prof:SetWidth(98)
        p.rows[i] = row
    end

    p.empty = T.CreateText(p, 10, { 0.48, 0.54, 0.64, 1 }, "CENTER", "MIDDLE")
    p.empty:SetPoint("CENTER", 0, 0)
    p.empty:SetText("No executions recorded yet.")

    local clearBtn = T.CreateButton(p, "Clear Log", 76, 20, "red")
    clearBtn:SetPoint("BOTTOMLEFT", 8, 8)
    clearBtn:SetScript("OnClick", function(self)
        P.ArmOrRunClear(self, function() C.ClearLedger(); Term.Refresh() end)
    end)

    local exportBtn = T.CreateButton(p, "Export CSV", 78, 20, "default")
    exportBtn:SetPoint("BOTTOMRIGHT", -8, 8)
    exportBtn:SetScript("OnClick", function() P.ShowTextModal("Export Ledger CSV", C.ExportLedgerCSV(), root) end)

    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel", function(_, delta)
        local maxOff = math.max(0, ((C.db and #C.db.ledger) or 0) - HIST_ROWS)
        p.offset = math.max(0, math.min(maxOff, p.offset - delta * 2))
        Term.RefreshHistory()
    end)
    return p
end

local function BuildProgressView(parent, root)
    local p = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    p:SetPoint("TOPLEFT", 4, -30)
    p:SetSize(560, 488)
    T.ApplyPanel(p, U.Colors.panelAlt, U.Colors.borderSoft)
    p:Hide()

    p.showLB = false
    p.lbSort = "profit"
    p.lbOff = 0

    -- Overview container
    local ov = CreateFrame("Frame", nil, p)
    ov:SetAllPoints()
    p.ov = ov

    p.sumTop = T.CreateText(ov, 9, { 0.90, 0.92, 0.96, 1 }, "LEFT", "MIDDLE")
    p.sumTop:SetPoint("TOPLEFT", 10, -8); p.sumTop:SetWidth(540)
    p.sumBot = T.CreateText(ov, 8, { 0.62, 0.68, 0.78, 1 }, "LEFT", "MIDDLE")
    p.sumBot:SetPoint("TOPLEFT", 10, -22); p.sumBot:SetWidth(540)

    local cumChart = CH.CreateLineChart(ov, 544, 188, {
        maxPoints = MAX_DAILY_BARS,
        lineRGB = U.RGB.hit,
        showHeader = true,
        axisW = 58,
        emptyText = "Execute trades to build cumulative P&L curve.",
        tooltipFn = function(d)
            GameTooltip:AddLine(d.dateKey or "", 0.92, 0.95, 1.00)
            GameTooltip:AddLine("Cumulative: " .. (d.value >= 0 and U.Colors.hit or U.Colors.lost) .. (d.value >= 0 and "+" or "") .. U.FormatMoneyShort(d.value) .. U.Colors.endc)
            GameTooltip:AddLine("Day Net: " .. (d.profit >= 0 and U.Colors.hit or U.Colors.lost) .. (d.profit >= 0 and "+" or "") .. U.FormatMoneyShort(d.profit) .. U.Colors.endc)
        end,
    })
    cumChart:SetPoint("TOPLEFT", 8, -40)
    ov.cumChart = cumChart

    local dailyCard = CreateFrame("Frame", nil, ov, "BackdropTemplate")
    dailyCard:SetPoint("TOPLEFT", 8, -236); dailyCard:SetSize(544, 134)
    T.ApplyBox(dailyCard, U.Colors.canvas, U.Colors.borderSoft, T.ROW_BACKDROP)
    local dTitle = T.CreateText(dailyCard, 8, { 0.78, 0.84, 0.92, 1 }, "LEFT", "MIDDLE")
    dTitle:SetPoint("TOPLEFT", 8, -6); dTitle:SetText("DAILY EST. P&L (NET AFTER 5% AH CUT)")
    ov.dZero = dailyCard:CreateTexture(nil, "BACKGROUND")
    ov.dZero:SetTexture("Interface\\Buttons\\WHITE8X8")
    ov.dZero:SetVertexColor(0.24, 0.28, 0.36, 0.7); ov.dZero:SetHeight(1)
    ov.dBars = {}
    for i = 1, MAX_DAILY_BARS do
        local hit = CreateFrame("Frame", nil, dailyCard)
        hit:EnableMouse(true)
        local b = hit:CreateTexture(nil, "ARTWORK")
        b:SetTexture("Interface\\Buttons\\WHITE8X8")
        hit.tex = b
        hit:SetScript("OnEnter", function(self)
            local d = self._data
            if not d then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(d.dateKey or "", 0.92, 0.95, 1.00)
            local c = d.profit >= 0 and U.Colors.hit or U.Colors.lost
            GameTooltip:AddLine("Net P&L: " .. c .. (d.profit >= 0 and "+" or "") .. U.FormatMoneyShort(d.profit) .. U.Colors.endc)
            GameTooltip:AddLine(string.format("Buys: %d (x%d)  ·  Spent: %s", d.buys or 0, d.qty or 0, U.FormatMoneyShort(d.spent or 0)), 0.70, 0.76, 0.86)
            GameTooltip:Show()
        end)
        hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
        hit:Hide()
        ov.dBars[i] = hit
    end
    ov.dStart = T.CreateText(dailyCard, 7, { 0.48, 0.54, 0.64, 1 }, "LEFT"); ov.dStart:SetPoint("BOTTOMLEFT", 8, 4)
    ov.dEnd = T.CreateText(dailyCard, 7, { 0.48, 0.54, 0.64, 1 }, "RIGHT"); ov.dEnd:SetPoint("BOTTOMRIGHT", -8, 4)
    ov.dailyCard = dailyCard

    local rdHdr = CreateFrame("Frame", nil, ov, "BackdropTemplate")
    rdHdr:SetPoint("TOPLEFT", 8, -378); rdHdr:SetSize(544, 18)
    T.ApplyBox(rdHdr, U.Colors.rail, U.Colors.border, T.ROW_BACKDROP)
    local c1 = T.CreateText(rdHdr, 8, { 0.58, 0.64, 0.74, 1 }, "LEFT");  c1:SetPoint("LEFT", 8, 0);   c1:SetText("RECENT DAY")
    local c2 = T.CreateText(rdHdr, 8, { 0.58, 0.64, 0.74, 1 }, "RIGHT"); c2:SetPoint("LEFT", 180, 0); c2:SetWidth(80); c2:SetText("BUYS")
    local c3 = T.CreateText(rdHdr, 8, { 0.58, 0.64, 0.74, 1 }, "RIGHT"); c3:SetPoint("LEFT", 270, 0); c3:SetWidth(90); c3:SetText("SPENT")
    local c4 = T.CreateText(rdHdr, 8, { 0.58, 0.64, 0.74, 1 }, "RIGHT"); c4:SetPoint("LEFT", 370, 0); c4:SetWidth(96); c4:SetText("NET P&L")
    local c5 = T.CreateText(rdHdr, 8, { 0.58, 0.64, 0.74, 1 }, "RIGHT"); c5:SetPoint("LEFT", 472, 0); c5:SetWidth(62); c5:SetText("ROI")
    ov.recentRows = {}
    for i = 1, 3 do
        local r = CreateFrame("Frame", nil, ov)
        r:SetPoint("TOPLEFT", 8, -398 - (i - 1) * 18); r:SetSize(544, 17)
        r.date = T.CreateText(r, 9, nil, "LEFT");  r.date:SetPoint("LEFT", 8, 0)
        r.buys = T.CreateText(r, 9, nil, "RIGHT"); r.buys:SetPoint("LEFT", 180, 0); r.buys:SetWidth(80)
        r.sp   = T.CreateText(r, 9, nil, "RIGHT"); r.sp:SetPoint("LEFT", 270, 0);   r.sp:SetWidth(90)
        r.pr   = T.CreateText(r, 9, nil, "RIGHT"); r.pr:SetPoint("LEFT", 370, 0);   r.pr:SetWidth(96)
        r.roi  = T.CreateText(r, 9, nil, "RIGHT"); r.roi:SetPoint("LEFT", 472, 0);  r.roi:SetWidth(62)
        ov.recentRows[i] = r
    end

    -- Leaderboard container
    local lb = CreateFrame("Frame", nil, p)
    lb:SetAllPoints(); lb:Hide()
    lb:EnableMouseWheel(true)
    lb:SetScript("OnMouseWheel", function(_, delta)
        local list = C.GetItemLeaderboard(p.lbSort)
        local maxOff = math.max(0, #list - LB_ROWS)
        p.lbOff = math.max(0, math.min(maxOff, p.lbOff - delta * 2))
        Term.RefreshProgress()
    end)
    p.lb = lb
    local lbTitle = T.CreateText(lb, 10, { 0.91, 0.93, 0.96, 1 }, "LEFT", "MIDDLE")
    lbTitle:SetPoint("TOPLEFT", 10, -10); lbTitle:SetText("PER-ITEM P&L LEADERBOARD")
    lb.sortBtns = {}
    local prev = nil
    for _, s in ipairs({ { "spread", "Spread", 50 }, { "qty", "Qty", 36 }, { "roi", "ROI", 36 }, { "profit", "Profit", 46 } }) do
        local b = T.CreateToggleButton(lb, s[2], s[3], 18)
        if not prev then b:SetPoint("TOPRIGHT", -8, -8) else b:SetPoint("RIGHT", prev, "LEFT", -3, 0) end
        b:SetScript("OnClick", function() p.lbSort = s[1]; p.lbOff = 0; Term.RefreshProgress() end)
        lb.sortBtns[s[1]] = b; prev = b
    end
    local lh = CreateFrame("Frame", nil, lb, "BackdropTemplate")
    lh:SetPoint("TOPLEFT", 8, -32); lh:SetSize(544, 20)
    T.ApplyBox(lh, U.Colors.rail, U.Colors.border, T.ROW_BACKDROP)
    local l1 = T.CreateText(lh, 8, { 0.58, 0.64, 0.74, 1 }, "LEFT");  l1:SetPoint("LEFT", 8, 0);   l1:SetWidth(174); l1:SetText("INSTRUMENT")
    local l2 = T.CreateText(lh, 8, { 0.58, 0.64, 0.74, 1 }, "RIGHT"); l2:SetPoint("LEFT", 184, 0); l2:SetWidth(54);  l2:SetText("BOUGHT")
    local l3 = T.CreateText(lh, 8, { 0.58, 0.64, 0.74, 1 }, "RIGHT"); l3:SetPoint("LEFT", 240, 0); l3:SetWidth(68);  l3:SetText("AVG BUY")
    local l4 = T.CreateText(lh, 8, { 0.58, 0.64, 0.74, 1 }, "RIGHT"); l4:SetPoint("LEFT", 310, 0); l4:SetWidth(68);  l4:SetText("AVG SELL")
    local l5 = T.CreateText(lh, 8, { 0.58, 0.64, 0.74, 1 }, "RIGHT"); l5:SetPoint("LEFT", 380, 0); l5:SetWidth(52);  l5:SetText("ROI")
    local l6 = T.CreateText(lh, 8, { 0.58, 0.64, 0.74, 1 }, "RIGHT"); l6:SetPoint("LEFT", 434, 0); l6:SetWidth(100); l6:SetText("NET P&L")
    lb.rows = {}
    for i = 1, LB_ROWS do
        local r = CreateFrame("Frame", nil, lb)
        r:SetPoint("TOPLEFT", 8, -54 - (i - 1) * 21); r:SetSize(544, 20)
        local sep = r:CreateTexture(nil, "BACKGROUND")
        sep:SetTexture("Interface\\Buttons\\WHITE8X8"); sep:SetVertexColor(0.14, 0.16, 0.22, 0.7)
        sep:SetPoint("BOTTOMLEFT", 0, 0); sep:SetPoint("BOTTOMRIGHT", 0, 0); sep:SetHeight(1)
        r.item = T.CreateText(r, 9, nil, "LEFT");  r.item:SetPoint("LEFT", 8, 0);    r.item:SetWidth(174)
        r.qty  = T.CreateText(r, 9, nil, "RIGHT"); r.qty:SetPoint("LEFT", 184, 0);   r.qty:SetWidth(54)
        r.buy  = T.CreateText(r, 9, nil, "RIGHT"); r.buy:SetPoint("LEFT", 240, 0);   r.buy:SetWidth(68)
        r.sell = T.CreateText(r, 9, nil, "RIGHT"); r.sell:SetPoint("LEFT", 310, 0);  r.sell:SetWidth(68)
        r.roi  = T.CreateText(r, 9, nil, "RIGHT"); r.roi:SetPoint("LEFT", 380, 0);   r.roi:SetWidth(52)
        r.pr   = T.CreateText(r, 9, nil, "RIGHT"); r.pr:SetPoint("LEFT", 434, 0);    r.pr:SetWidth(100)
        lb.rows[i] = r
    end

    local lbBtn = T.CreateToggleButton(p, "Items", 56, 20)
    lbBtn:SetPoint("BOTTOMLEFT", 8, 8)
    lbBtn:SetScript("OnClick", function() p.showLB = not p.showLB; Term.RefreshProgress() end)
    p.lbBtn = lbBtn

    local expBtn = T.CreateButton(p, "Export CSV", 78, 20, "default")
    expBtn:SetPoint("BOTTOMRIGHT", -8, 8)
    expBtn:SetScript("OnClick", function()
        if p.showLB then P.ShowTextModal("Export Leaderboard CSV", C.ExportLeaderboardCSV(), root)
        else P.ShowTextModal("Export Ledger CSV", C.ExportLedgerCSV(), root) end
    end)

    return p
end

local function BuildBestTimesView(parent)
    local p = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    p:SetPoint("TOPLEFT", 4, -30)
    p:SetSize(560, 488)
    T.ApplyPanel(p, U.Colors.panelAlt, U.Colors.borderSoft)
    p:Hide()

    p.cards = {}
    for i, def in ipairs({ { 8, "BEST HOUR" }, { 192, "BEST 2H WINDOW" }, { 376, "CURRENT HOUR" } }) do
        local c = CreateFrame("Frame", nil, p, "BackdropTemplate")
        c:SetPoint("TOPLEFT", def[1], -8); c:SetSize(176, 56)
        T.ApplyBox(c, U.Colors.canvas, U.Colors.borderSoft, T.ROW_BACKDROP)
        local t = T.CreateText(c, 8, { 0.56, 0.62, 0.72, 1 }, "LEFT"); t:SetPoint("TOPLEFT", 10, -8); t:SetText(def[2])
        c.val = T.CreateText(c, 15, { 0.92, 0.95, 1.00, 1 }, "LEFT"); c.val:SetPoint("TOPLEFT", 10, -21); c.val:SetWidth(156)
        c.sub = T.CreateText(c, 8, { 0.56, 0.62, 0.72, 1 }, "LEFT"); c.sub:SetPoint("TOPLEFT", 10, -40); c.sub:SetWidth(156)
        p.cards[i] = c
    end

    local chart = CreateFrame("Frame", nil, p, "BackdropTemplate")
    chart:SetPoint("TOPLEFT", 8, -72); chart:SetSize(544, 240)
    T.ApplyBox(chart, U.Colors.canvas, U.Colors.borderSoft, T.ROW_BACKDROP)
    p.cTitle = T.CreateText(chart, 9, { 0.88, 0.91, 0.96, 1 }, "LEFT"); p.cTitle:SetPoint("TOPLEFT", 10, -8)
    p.cov = T.CreateText(chart, 8, { 0.52, 0.58, 0.68, 1 }, "RIGHT"); p.cov:SetPoint("TOPRIGHT", -10, -8)
    p.avgLine = chart:CreateTexture(nil, "BACKGROUND")
    p.avgLine:SetTexture("Interface\\Buttons\\WHITE8X8")
    p.avgLine:SetVertexColor(0.18, 0.56, 1.00, 0.50); p.avgLine:SetHeight(1); p.avgLine:Hide()

    p.bars = {}
    local bw, gap = 18, 3
    local startX = math.floor((544 - (24 * bw + 23 * gap)) / 2)
    for h = 0, 23 do
        local x = startX + h * (bw + gap)
        local hit = CreateFrame("Frame", nil, chart)
        hit:EnableMouse(true)
        hit:SetPoint("BOTTOMLEFT", x, 20); hit:SetSize(bw, 190)
        local tex = hit:CreateTexture(nil, "ARTWORK")
        tex:SetTexture("Interface\\Buttons\\WHITE8X8")
        tex:SetPoint("BOTTOMLEFT", chart, "BOTTOMLEFT", x, 24); tex:SetSize(bw, 4)
        local tick = chart:CreateTexture(nil, "OVERLAY")
        tick:SetTexture("Interface\\Buttons\\WHITE8X8")
        tick:SetVertexColor(0.18, 0.56, 1.00, 1)
        tick:SetPoint("BOTTOMLEFT", x, 20); tick:SetSize(bw, 2); tick:Hide()
        local lbl = T.CreateText(chart, 7, { 0.48, 0.54, 0.64, 1 }, "CENTER")
        lbl:SetPoint("BOTTOM", chart, "BOTTOMLEFT", x + bw * 0.5, 6)
        hit:SetScript("OnEnter", function(self)
            local d = self._data
            if not d then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(d.range or "", 0.92, 0.95, 1.00)
            GameTooltip:AddLine(string.format("Hit rate: %.1f%% (%d/%d checks)", (d.hitRate or 0) * 100, d.hits or 0, d.checks or 0), 0.30, 0.78, 0.56)
            GameTooltip:AddLine(string.format("Buys: %d  ·  Est P&L: %s%s", d.buys or 0, (d.estProfit or 0) >= 0 and "+" or "", U.FormatMoneyShort(d.estProfit or 0)), 0.70, 0.76, 0.86)
            GameTooltip:Show()
        end)
        hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
        p.bars[h] = { hit = hit, tex = tex, tick = tick, lbl = lbl }
    end

    local hdr = CreateFrame("Frame", nil, p, "BackdropTemplate")
    hdr:SetPoint("TOPLEFT", 8, -322); hdr:SetSize(544, 20)
    T.ApplyBox(hdr, U.Colors.rail, U.Colors.border, T.ROW_BACKDROP)
    p.topHdr = T.CreateText(hdr, 8, { 0.58, 0.64, 0.74, 1 }, "LEFT"); p.topHdr:SetPoint("LEFT", 8, 0); p.topHdr:SetText("TOP HOURS TO SCAN (SMOOTHED HIT RATE)")
    p.bestDayTxt = T.CreateText(hdr, 8, { 0.30, 0.62, 1.00, 1 }, "RIGHT"); p.bestDayTxt:SetPoint("RIGHT", -8, 0)
    p.topRows = {}
    for i = 1, 3 do
        local r = CreateFrame("Frame", nil, p)
        r:SetPoint("TOPLEFT", 8, -346 - (i - 1) * 26); r:SetSize(544, 24)
        local sep = r:CreateTexture(nil, "BACKGROUND")
        sep:SetTexture("Interface\\Buttons\\WHITE8X8"); sep:SetVertexColor(0.14, 0.16, 0.22, 0.8)
        sep:SetPoint("BOTTOMLEFT", 0, 0); sep:SetPoint("BOTTOMRIGHT", 0, 0); sep:SetHeight(1)
        r.rk = T.CreateText(r, 10, { 0.30, 0.62, 1.00, 1 }, "LEFT"); r.rk:SetPoint("LEFT", 8, 0); r.rk:SetWidth(28)
        r.hr = T.CreateText(r, 10, nil, "LEFT");  r.hr:SetPoint("LEFT", 40, 0);  r.hr:SetWidth(90)
        r.rt = T.CreateText(r, 10, nil, "RIGHT"); r.rt:SetPoint("LEFT", 132, 0); r.rt:SetWidth(130)
        r.by = T.CreateText(r, 10, nil, "RIGHT"); r.by:SetPoint("LEFT", 266, 0); r.by:SetWidth(74)
        r.pr = T.CreateText(r, 10, nil, "RIGHT"); r.pr:SetPoint("LEFT", 344, 0); r.pr:SetWidth(104)
        r.cf = T.CreateText(r, 8, nil, "RIGHT");  r.cf:SetPoint("LEFT", 452, 0); r.cf:SetWidth(82)
        p.topRows[i] = r
    end

    local resetBtn = T.CreateButton(p, "Reset Stats", 78, 20, "red")
    resetBtn:SetPoint("BOTTOMLEFT", 8, 8)
    resetBtn:SetScript("OnClick", function(self)
        P.ArmOrRunClear(self, function() C.ClearTimeStats(); Term.RefreshBest() end)
    end)

    p.dayFilter = "all"
    p.dayBtns = {}
    local dayDefs = {
        { 7, "Sat", 28 }, { 6, "Fri", 26 }, { 5, "Thu", 28 }, { 4, "Wed", 30 },
        { 3, "Tue", 28 }, { 2, "Mon", 30 }, { 1, "Sun", 28 },
        { "weekend", "End", 28 }, { "weekday", "Wk", 26 }, { "all", "All", 28 },
    }
    local prevD = nil
    for _, dd in ipairs(dayDefs) do
        local db = T.CreateToggleButton(p, dd[2], dd[3], 20)
        if not prevD then db:SetPoint("BOTTOMRIGHT", -8, 8)
        else db:SetPoint("RIGHT", prevD, "LEFT", -2, 0) end
        db:SetScript("OnClick", function()
            p.dayFilter = dd[1]
            Term.RefreshBest()
        end)
        db:SetScript("OnEnter", function(self)
            local ds = self._dayData
            if not ds then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(ds.name or dd[2], 0.92, 0.95, 1.00)
            GameTooltip:AddLine(string.format("Hit rate: %.1f%% (%d/%d checks)", (ds.hitRate or 0) * 100, ds.hits or 0, ds.checks or 0), 0.30, 0.78, 0.56)
            GameTooltip:AddLine(string.format("Buys: %d  ·  Est P&L: %s%s", ds.buys or 0, (ds.estProfit or 0) >= 0 and "+" or "", U.FormatMoneyShort(ds.estProfit or 0)), 0.70, 0.76, 0.86)
            GameTooltip:Show()
        end)
        db:SetScript("OnLeave", function() GameTooltip:Hide() end)
        p.dayBtns[dd[1]] = db
        prevD = db
    end

    return p
end

local function BuildGoldView(parent, root)
    local p = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    p:SetPoint("TOPLEFT", 4, -30)
    p:SetSize(560, 488)
    T.ApplyPanel(p, U.Colors.panelAlt, U.Colors.borderSoft)
    p:Hide()

    p.cards = {}
    for i, def in ipairs({ { 8, "NET LIQUIDATION (GOLD)" }, { 192, "GOLD EARNED" }, { 376, "AVG EARNED / DAY" } }) do
        local c = CreateFrame("Frame", nil, p, "BackdropTemplate")
        c:SetPoint("TOPLEFT", def[1], -8); c:SetSize(176, 56)
        T.ApplyBox(c, U.Colors.canvas, U.Colors.borderSoft, T.ROW_BACKDROP)
        local t = T.CreateText(c, 8, { 0.56, 0.62, 0.72, 1 }, "LEFT"); t:SetPoint("TOPLEFT", 10, -8); t:SetText(def[2])
        c.val = T.CreateText(c, 15, { 0.92, 0.95, 1.00, 1 }, "LEFT"); c.val:SetPoint("TOPLEFT", 10, -21); c.val:SetWidth(156)
        c.sub = T.CreateText(c, 8, { 0.56, 0.62, 0.72, 1 }, "LEFT"); c.sub:SetPoint("TOPLEFT", 10, -40); c.sub:SetWidth(156)
        p.cards[i] = c
    end

    p.balChart = CH.CreateLineChart(p, 544, 224, {
        maxPoints = MAX_DAILY_BARS,
        lineRGB = U.RGB.blue,
        showHeader = true,
        axisW = 58,
        emptyText = "Earn or spend gold to build your balance curve.",
        tooltipFn = function(d)
            GameTooltip:AddLine(d.dateKey or "", 0.92, 0.95, 1.00)
            GameTooltip:AddLine("Balance: " .. U.FormatMoneyShort(d.value or 0), 0.30, 0.64, 1.00)
            GameTooltip:AddLine("Earned: " .. U.Colors.hit .. "+" .. U.FormatMoneyShort(d.earned or 0) .. U.Colors.endc)
            GameTooltip:AddLine("Spent: " .. U.Colors.lost .. "-" .. U.FormatMoneyShort(d.spent or 0) .. U.Colors.endc)
        end,
    })
    p.balChart:SetPoint("TOPLEFT", 8, -72)

    local earnCard = CreateFrame("Frame", nil, p, "BackdropTemplate")
    earnCard:SetPoint("TOPLEFT", 8, -304); earnCard:SetSize(544, 144)
    T.ApplyBox(earnCard, U.Colors.canvas, U.Colors.borderSoft, T.ROW_BACKDROP)
    local et = T.CreateText(earnCard, 8, { 0.78, 0.84, 0.92, 1 }, "LEFT"); et:SetPoint("TOPLEFT", 8, -6); et:SetText("DAILY GOLD EARNED")
    p.earnPeak = T.CreateText(earnCard, 8, { 0.00, 0.78, 0.46, 1 }, "RIGHT"); p.earnPeak:SetPoint("TOPRIGHT", -8, -6)
    p.earnBars = {}
    for i = 1, MAX_DAILY_BARS do
        local hit = CreateFrame("Frame", nil, earnCard)
        hit:EnableMouse(true)
        local b = hit:CreateTexture(nil, "ARTWORK")
        b:SetTexture("Interface\\Buttons\\WHITE8X8")
        b:SetAllPoints()
        hit.tex = b
        hit:SetScript("OnEnter", function(self)
            local d = self._data
            if not d then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(d.dateKey or "", 0.92, 0.95, 1.00)
            GameTooltip:AddLine("Earned: " .. U.Colors.hit .. "+" .. U.FormatMoneyShort(d.earned or 0) .. U.Colors.endc)
            GameTooltip:AddLine("Spent:  " .. U.Colors.lost .. "-" .. U.FormatMoneyShort(d.spent or 0) .. U.Colors.endc)
            GameTooltip:AddLine("Close:  " .. U.FormatMoneyShort(d.close or 0), 0.70, 0.78, 0.90)
            GameTooltip:Show()
        end)
        hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
        hit:Hide()
        p.earnBars[i] = hit
    end
    p.eStart = T.CreateText(earnCard, 7, { 0.48, 0.54, 0.64, 1 }, "LEFT"); p.eStart:SetPoint("BOTTOMLEFT", 8, 4)
    p.eEnd = T.CreateText(earnCard, 7, { 0.48, 0.54, 0.64, 1 }, "RIGHT"); p.eEnd:SetPoint("BOTTOMRIGHT", -8, 4)
    p.earnCard = earnCard

    local resetBtn = T.CreateButton(p, "Reset Gold", 76, 20, "red")
    resetBtn:SetPoint("BOTTOMLEFT", 8, 8)
    resetBtn:SetScript("OnClick", function(self)
        P.ArmOrRunClear(self, function() C.ClearGoldHistory(); Term.RefreshGold() end)
    end)

    local expBtn = T.CreateButton(p, "Export CSV", 78, 20, "default")
    expBtn:SetPoint("BOTTOMRIGHT", -8, 8)
    expBtn:SetScript("OnClick", function() P.ShowTextModal("Export Gold CSV", C.ExportGoldCSV(), root) end)

    return p
end

-- ============================================================================
-- Main Terminal Builder (IBKR Desktop 1040 x 580)
-- ============================================================================

function Term.SetTab(tabKey)
    activeTab = tabKey or "charts"
    local f = mainFrame
    if not f then return end

    for k, btn in pairs(f.tabs) do btn:SetActive(k == activeTab) end
    for k, bar in pairs(f.railInd) do bar:SetShown(k == activeTab) end

    f.chartsView:SetShown(activeTab == "charts")
    f.postView:SetShown(activeTab == "post")
    f.historyView:SetShown(activeTab == "history")
    f.progressView:SetShown(activeTab == "progress")
    f.bestView:SetShown(activeTab == "best")
    f.goldView:SetShown(activeTab == "gold")

    for _, b in pairs(f.chartTools) do b:SetShown(activeTab == "charts") end
    for _, b in pairs(f.rangeBtns) do b:SetShown(activeTab == "progress" or activeTab == "gold") end
    for _, b in pairs(f.metricBtns) do b:SetShown(activeTab == "best") end

    Term.Refresh(true)
end

function Term.Build()
    if mainFrame then return mainFrame end

    local f = CreateFrame("Frame", "NPayedTerminalFrame", UIParent, "BackdropTemplate")
    f:SetSize(FRAME_W, FRAME_H)
    f:SetFrameStrata("HIGH")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if C.db and C.db.ui then
            local pt, _, relPt, x, y = self:GetPoint(1)
            C.db.ui.point, C.db.ui.relPoint, C.db.ui.x, C.db.ui.y = pt, relPt, x, y
        end
    end)
    T.ApplyOuterFrame(f)

    if C.db and C.db.ui then
        f:ClearAllPoints()
        f:SetPoint(C.db.ui.point or "CENTER", UIParent, C.db.ui.relPoint or "CENTER", C.db.ui.x or 0, C.db.ui.y or 20)
        if C.db.ui.scale then f:SetScale(C.db.ui.scale) end
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    end

    -- ========================================================================
    -- TOP GLOBAL HEADER BAR (36px)
    -- ========================================================================
    local topBar = CreateFrame("Frame", nil, f, "BackdropTemplate")
    topBar:SetPoint("TOPLEFT", 1, -1); topBar:SetPoint("TOPRIGHT", -1, -1); topBar:SetHeight(35)
    T.ApplyBox(topBar, U.Colors.rail, U.Colors.borderSoft, T.ROW_BACKDROP)

    -- 3 subtle macOS-inspired dots
    for i, col in ipairs({ { 0.85, 0.25, 0.25 }, { 0.90, 0.70, 0.20 }, { 0.20, 0.78, 0.42 } }) do
        local d = topBar:CreateTexture(nil, "OVERLAY")
        d:SetTexture("Interface\\Buttons\\WHITE8X8")
        d:SetSize(7, 7); d:SetPoint("LEFT", 10 + (i - 1) * 11, 0)
        d:SetVertexColor(col[1], col[2], col[3], 0.85)
    end

    -- Global Search / Add-item input with downward autocomplete dropdown
    local searchBox = T.CreateInput(topBar, 270, 22, "Search item name, itemID, or Shift-click")
    searchBox:SetPoint("LEFT", 48, 0)
    f.searchBox = searchBox

    -- Brand mark in center
    local brandSlash = topBar:CreateTexture(nil, "OVERLAY")
    brandSlash:SetTexture("Interface\\Buttons\\WHITE8X8")
    brandSlash:SetSize(3, 16); brandSlash:SetPoint("CENTER", -30, 0)
    brandSlash:SetVertexColor(0.878, 0.137, 0.169, 1)

    local brandText = T.CreateText(topBar, 14, nil, "LEFT", "MIDDLE")
    brandText:SetPoint("LEFT", brandSlash, "RIGHT", 6, 0)
    brandText:SetText(U.Colors.brand .. "NP" .. U.Colors.text .. "ayed" .. U.Colors.endc)

    -- Top-right KPI readouts & utility buttons
    local closeBtn = T.CreateButton(topBar, "X", 24, 22, "default")
    closeBtn:SetPoint("RIGHT", -8, 0)
    closeBtn:SetScript("OnClick", function() f:Hide() end)

    local mailBtn = T.CreateButton(topBar, "MAIL", 56, 22, "default")
    mailBtn:SetPoint("RIGHT", closeBtn, "LEFT", -6, 0)
    mailBtn:SetScript("OnClick", function() E.MailHelperClick() end)
    f.mailBtn = mailBtn

    local toolsBtn = T.CreateButton(topBar, "TOOLS", 52, 22, "default")
    toolsBtn:SetPoint("RIGHT", mailBtn, "LEFT", -5, 0)
    toolsBtn:SetScript("OnClick", function() P.ToggleTools(f) end)

    local dailyPLLbl = T.CreateText(topBar, 7, { 0.50, 0.56, 0.66, 1 }, "RIGHT")
    dailyPLLbl:SetPoint("TOPRIGHT", toolsBtn, "TOPLEFT", -16, -2); dailyPLLbl:SetText("DAILY P&L")
    f.hdrDailyPL = T.CreateText(topBar, 10, { 0.00, 0.784, 0.459, 1 }, "RIGHT")
    f.hdrDailyPL:SetPoint("BOTTOMRIGHT", toolsBtn, "BOTTOMLEFT", -16, 1)

    local netLiqLbl = T.CreateText(topBar, 7, { 0.50, 0.56, 0.66, 1 }, "RIGHT")
    netLiqLbl:SetPoint("TOPRIGHT", dailyPLLbl, "TOPLEFT", -22, 0); netLiqLbl:SetText("NET LIQ")
    f.hdrNetLiq = T.CreateText(topBar, 10, { 0.91, 0.93, 0.96, 1 }, "RIGHT")
    f.hdrNetLiq:SetPoint("BOTTOMRIGHT", f.hdrDailyPL, "BOTTOMLEFT", -22, 0)

    -- ========================================================================
    -- FAR-LEFT VERTICAL ICON RAIL (38px)
    -- ========================================================================
    local rail = CreateFrame("Frame", nil, f, "BackdropTemplate")
    rail:SetPoint("TOPLEFT", 1, -36); rail:SetPoint("BOTTOMLEFT", 1, 22); rail:SetWidth(37)
    T.ApplyBox(rail, U.Colors.rail, U.Colors.borderSoft, T.ROW_BACKDROP)

    f.railInd = {}
    local railItems = {
        { key = "charts",   lbl = "CH", tip = "Multi-Chart Grid" },
        { key = "post",     lbl = "PO", tip = "Order Seller / Post" },
        { key = "history",  lbl = "LG", tip = "Execution History" },
        { key = "progress", lbl = "PR", tip = "Progress & Leaderboard" },
        { key = "best",     lbl = "BT", tip = "Best Times to Scan" },
        { key = "gold",     lbl = "GL", tip = "Gold Net Liq Curve" },
    }
    for i, it in ipairs(railItems) do
        local rb = CreateFrame("Button", nil, rail)
        rb:SetSize(35, 32)
        rb:SetPoint("TOPLEFT", 1, -8 - (i - 1) * 34)
        local ind = rb:CreateTexture(nil, "OVERLAY")
        ind:SetTexture("Interface\\Buttons\\WHITE8X8")
        ind:SetPoint("TOPLEFT", 0, -4); ind:SetPoint("BOTTOMLEFT", 0, 4); ind:SetWidth(2)
        ind:SetVertexColor(U.Colors.borderFocus[1], U.Colors.borderFocus[2], U.Colors.borderFocus[3], 1)
        ind:Hide()
        f.railInd[it.key] = ind
        local txt = T.CreateText(rb, 9, { 0.72, 0.78, 0.88, 1 }, "CENTER", "MIDDLE")
        txt:SetAllPoints(); txt:SetText(it.lbl)
        rb:SetScript("OnClick", function() Term.SetTab(it.key) end)
        rb:SetScript("OnEnter", function(self)
            txt:SetTextColor(1, 1, 1, 1)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(it.tip); GameTooltip:Show()
        end)
        rb:SetScript("OnLeave", function() txt:SetTextColor(0.72, 0.78, 0.88, 1); GameTooltip:Hide() end)
    end

    local rlTools = CreateFrame("Button", nil, rail)
    rlTools:SetSize(35, 28); rlTools:SetPoint("BOTTOMLEFT", 1, 8)
    local rtTxt = T.CreateText(rlTools, 8, { 0.56, 0.62, 0.72, 1 }, "CENTER", "MIDDLE"); rtTxt:SetAllPoints(); rtTxt:SetText("CFG")
    rlTools:SetScript("OnClick", function() P.ToggleTools(f) end)

    -- ========================================================================
    -- WATCHLIST / FAVORITES COLUMN (198px)
    -- ========================================================================
    local wlCol = CreateFrame("Frame", nil, f, "BackdropTemplate")
    wlCol:SetPoint("TOPLEFT", 38, -36); wlCol:SetPoint("BOTTOMLEFT", 38, 22); wlCol:SetWidth(198)
    T.ApplyBox(wlCol, U.Colors.panel, U.Colors.borderSoft, T.ROW_BACKDROP)

    local wlHdr = T.CreateText(wlCol, 10, { 0.90, 0.92, 0.96, 1 }, "LEFT", "MIDDLE")
    wlHdr:SetPoint("TOPLEFT", 8, -8); wlHdr:SetText("Favorites")
    f.wlCount = T.CreateText(wlCol, 8, { 0.50, 0.56, 0.66, 1 }, "LEFT", "MIDDLE")
    f.wlCount:SetPoint("LEFT", wlHdr, "RIGHT", 6, 0)

    local sortBtn = CreateFrame("Button", nil, wlCol)
    sortBtn:SetSize(56, 14); sortBtn:SetPoint("TOPRIGHT", -6, -7)
    f.sortTxt = T.CreateText(sortBtn, 8, { 0.30, 0.62, 1.00, 1 }, "RIGHT", "MIDDLE"); f.sortTxt:SetAllPoints()
    local SORTS = { "manual", "discount", "hit", "name" }
    sortBtn:SetScript("OnClick", function()
        if not C.db then return end
        local cur, idx = C.db.ui.watchlistSort or "manual", 1
        for i, m in ipairs(SORTS) do if m == cur then idx = i; break end end
        C.db.ui.watchlistSort = SORTS[(idx % #SORTS) + 1]
        Term.Refresh()
    end)

    local colFilter = CreateFrame("Frame", nil, wlCol)
    colFilter:SetPoint("TOPLEFT", 4, -24); colFilter:SetPoint("TOPRIGHT", -4, -24); colFilter:SetHeight(18)
    f.wlFilterBtns = {}
    local fdefs = { { "all", "All", 28 }, { "on", "ON", 26 }, { "group", "Grp", 32 } }
    local fx = 2
    for _, fd in ipairs(fdefs) do
        local fb = T.CreateToggleButton(colFilter, fd[2], fd[3], 16)
        fb:SetPoint("LEFT", fx, 0)
        fb:SetScript("OnClick", function()
            if not C.db or not C.db.ui then return end
            if fd[1] == "group" then
                local groups = C.GetGroups()
                if #groups == 0 then
                    U.Print("No groups yet. Right-click a ticker > Settings to assign a Group.")
                    return
                end
                local cur = C.db.ui.watchlistGroup or ""
                if C.db.ui.watchlistFilter ~= "group" then
                    C.db.ui.watchlistFilter = "group"
                    C.db.ui.watchlistGroup = groups[1].name
                else
                    local idx = 0
                    for gi, g in ipairs(groups) do if g.name == cur then idx = gi; break end end
                    C.db.ui.watchlistGroup = groups[(idx % #groups) + 1].name
                end
            else
                C.db.ui.watchlistFilter = fd[1]
            end
            f.wlOffset = 0
            Term.Refresh()
        end)
        f.wlFilterBtns[fd[1]] = fb
        fx = fx + fd[3] + 3
    end
    f.wlBatchBtn = T.CreateToggleButton(colFilter, "BATCH", 42, 16)
    f.wlBatchBtn:SetPoint("LEFT", fx + 2, 0)
    f.wlBatchBtn:SetScript("OnClick", function()
        local on = E.ToggleBatchScan()
        U.Print("Batch scan (SearchForItemKeys): " .. (on and (U.Colors.hit .. "ON") or (U.Colors.lost .. "OFF")) .. U.Colors.endc)
        Term.Refresh()
    end)
    f.wlBatchBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Batch Scan Radar (opt-in)")
        GameTooltip:AddLine("ON: queries all enabled items via SearchForItemKeys,\nthen drills dips with SendSearchQuery.", 0.78, 0.84, 0.92)
        GameTooltip:AddLine("OFF: direct round-robin SendSearchQuery (fastest per hit).", 0.62, 0.68, 0.78)
        GameTooltip:Show()
    end)
    f.wlBatchBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.wlGrpTxt = T.CreateText(colFilter, 7, { 0.30, 0.62, 1.00, 1 }, "RIGHT", "MIDDLE")
    f.wlGrpTxt:SetPoint("RIGHT", -2, 0); f.wlGrpTxt:SetWidth(52)

    local colSub = CreateFrame("Frame", nil, wlCol)
    colSub:SetPoint("TOPLEFT", 1, -43); colSub:SetPoint("TOPRIGHT", -1, -43); colSub:SetHeight(17)
    local csL = T.CreateText(colSub, 7, { 0.46, 0.52, 0.62, 1 }, "LEFT"); csL:SetPoint("LEFT", 8, 0); csL:SetText("Instrument")
    local csR = T.CreateText(colSub, 7, { 0.46, 0.52, 0.62, 1 }, "RIGHT"); csR:SetPoint("RIGHT", -8, 0); csR:SetText("Last / Chg")
    local csDiv = T.CreateDivider(colSub, false, 1); csDiv:SetPoint("BOTTOMLEFT", 0, 0); csDiv:SetPoint("BOTTOMRIGHT", 0, 0)

    f.wlOffset = 0
    f.wlRows = {}
    for i = 1, WL_ROWS do
        local row = CreateFrame("Button", nil, wlCol)
        row:SetPoint("TOPLEFT", 1, -61 - (i - 1) * 44)
        row:SetSize(196, 43)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        local bg = row:CreateTexture(nil, "BACKGROUND")
        bg:SetTexture("Interface\\Buttons\\WHITE8X8"); bg:SetAllPoints()
        bg:SetVertexColor(0.082, 0.094, 0.125, 1)
        row.bg = bg

        local scanTick = row:CreateTexture(nil, "OVERLAY")
        scanTick:SetTexture("Interface\\Buttons\\WHITE8X8")
        scanTick:SetVertexColor(0.96, 0.72, 0.20, 1)
        scanTick:SetPoint("TOPLEFT", 0, 0); scanTick:SetPoint("BOTTOMLEFT", 0, 1); scanTick:SetWidth(2)
        scanTick:Hide()
        row.scanTick = scanTick

        local sep = row:CreateTexture(nil, "ARTWORK")
        sep:SetTexture("Interface\\Buttons\\WHITE8X8"); sep:SetVertexColor(0.14, 0.16, 0.22, 0.8)
        sep:SetPoint("BOTTOMLEFT", 6, 0); sep:SetPoint("BOTTOMRIGHT", -6, 0); sep:SetHeight(1)

        local cb = T.CreateCheckbox(row, 11)
        cb:SetPoint("LEFT", 6, 6)
        cb:SetScript("OnClick", function(self)
            if row.entry then
                row.entry.enabled = self:GetChecked() and true or false
                if not row.entry.enabled and E.lockItemID == row.entry.itemID then
                    E.lockItemID = nil; E.lockAttempts = 0
                end
                E.Notify()
            end
        end)
        row.cb = cb

        row.sym = T.CreateText(row, 9, { 0.91, 0.93, 0.96, 1 }, "LEFT", "MIDDLE")
        row.sym:SetPoint("TOPLEFT", 22, -6); row.sym:SetWidth(106)

        row.sub = T.CreateText(row, 7, { 0.50, 0.56, 0.66, 1 }, "LEFT", "MIDDLE")
        row.sub:SetPoint("BOTTOMLEFT", 22, 13); row.sub:SetWidth(108)

        row.mini = CH.CreateMiniBars(row, 16, 86, 8)
        row.mini:SetPoint("BOTTOMLEFT", 22, 3)

        row.last = T.CreateText(row, 9, { 0.91, 0.93, 0.96, 1 }, "RIGHT", "MIDDLE")
        row.last:SetPoint("TOPRIGHT", -8, -6); row.last:SetWidth(64)

        row.chg = T.CreateText(row, 8, { 0.52, 0.58, 0.68, 1 }, "RIGHT", "MIDDLE")
        row.chg:SetPoint("BOTTOMRIGHT", -8, 13); row.chg:SetWidth(64)

        row.badge = T.CreateText(row, 7, { 0.46, 0.52, 0.62, 1 }, "RIGHT", "MIDDLE")
        row.badge:SetPoint("BOTTOMRIGHT", -8, 3); row.badge:SetWidth(64)

        row:SetScript("OnClick", function(self, btn)
            if not self.entry then return end
            if btn == "RightButton" then P.ShowWatchlistMenu(self.entry, f)
            else E.SelectItem(self.entry.itemID) end
        end)
        f.wlRows[i] = row
    end

    wlCol:EnableMouseWheel(true)
    wlCol:SetScript("OnMouseWheel", function(_, delta)
        local maxOff = math.max(0, #Term.GetVisibleWatchlist() - WL_ROWS)
        f.wlOffset = math.max(0, math.min(maxOff, f.wlOffset - delta))
        Term.Refresh()
    end)

    -- ========================================================================
    -- CENTER WORKSPACE (568px wide)
    -- ========================================================================
    local center = CreateFrame("Frame", nil, f, "BackdropTemplate")
    center:SetPoint("TOPLEFT", 236, -36); center:SetPoint("BOTTOMLEFT", 236, 22); center:SetWidth(568)
    T.ApplyBox(center, U.Colors.bg, U.Colors.borderSoft, T.ROW_BACKDROP)

    local tabBar = CreateFrame("Frame", nil, center, "BackdropTemplate")
    tabBar:SetPoint("TOPLEFT", 0, 0); tabBar:SetPoint("TOPRIGHT", 0, 0); tabBar:SetHeight(26)
    T.ApplyBox(tabBar, U.Colors.rail, U.Colors.borderSoft, T.ROW_BACKDROP)

    f.tabs = {}
    local tabDefs = {
        { "charts", "Charts", 50 },
        { "post", "Post", 38 },
        { "history", "History", 50 },
        { "progress", "Progress", 58 },
        { "best", "Best Times", 68 },
        { "gold", "Gold", 40 },
    }
    local tx = 4
    for _, td in ipairs(tabDefs) do
        local tb = T.CreateTabButton(tabBar, td[2], td[3], 24)
        tb:SetPoint("TOPLEFT", tx, -1)
        tb:SetScript("OnClick", function() Term.SetTab(td[1]) end)
        f.tabs[td[1]] = tb
        tx = tx + td[3] + 2
    end

    -- Contextual right controls on sub-tab bar
    f.chartTools = {}
    local CHARTS_TFS = { "15M", "1H", "4H", "1D" }
    local popBtn = T.CreateButton(tabBar, "Pop Out", 50, 18, "blue")
    popBtn:SetPoint("RIGHT", -6, 0)
    popBtn:SetScript("OnClick", function() P.PopOutChart(E.GetDisplayItemID(), (C.db and C.db.ui and C.db.ui.chartTF) or "15M", f) end)
    local keepBtn = T.CreateToggleButton(tabBar, "Keep", 32, 18)
    keepBtn:SetPoint("RIGHT", popBtn, "LEFT", -2, 0)
    keepBtn:SetScript("OnClick", function() C.db.ui.restorePopouts = not C.db.ui.restorePopouts; Term.Refresh(true) end)
    local mkrBtn = T.CreateToggleButton(tabBar, "Mkrs", 32, 18)
    mkrBtn:SetPoint("RIGHT", keepBtn, "LEFT", -2, 0)
    mkrBtn:SetScript("OnClick", function() C.db.ui.showExecMarkers = not C.db.ui.showExecMarkers; Term.Refresh(true) end)
    local smaBtn = T.CreateToggleButton(tabBar, "SMA", 30, 18)
    smaBtn:SetPoint("RIGHT", mkrBtn, "LEFT", -2, 0)
    smaBtn:SetScript("OnClick", function() C.db.ui.showSMA = not C.db.ui.showSMA; Term.Refresh(true) end)
    local tfBtn = T.CreateButton(tabBar, "15M", 30, 18, "default")
    tfBtn:SetPoint("RIGHT", smaBtn, "LEFT", -2, 0)
    tfBtn:SetScript("OnClick", function()
        if not C.db or not C.db.ui then return end
        local cur = C.db.ui.chartTF or "15M"
        local idx = 1
        for i, tf in ipairs(CHARTS_TFS) do if tf == cur then idx = i; break end end
        C.db.ui.chartTF = CHARTS_TFS[(idx % #CHARTS_TFS) + 1]
        Term.Refresh(true)
    end)
    local nextPg = T.CreateButton(tabBar, ">", 18, 18, "default")
    nextPg:SetPoint("RIGHT", tfBtn, "LEFT", -3, 0)
    nextPg:SetScript("OnClick", function() f.chartsView:Page(1, Term.GetVisibleWatchlist()) end)
    local prevPg = T.CreateButton(tabBar, "<", 18, 18, "default")
    prevPg:SetPoint("RIGHT", nextPg, "LEFT", -2, 0)
    prevPg:SetScript("OnClick", function() f.chartsView:Page(-1, Term.GetVisibleWatchlist()) end)
    f.smaBtn, f.mkrBtn, f.keepBtn, f.tfBtn = smaBtn, mkrBtn, keepBtn, tfBtn
    f.chartTools = { popBtn, keepBtn, mkrBtn, smaBtn, tfBtn, nextPg, prevPg }

    f.range = 14
    f.rangeBtns = {}
    local prevR = nil
    for _, rv in ipairs({ { 0, "ALL" }, { 30, "30D" }, { 14, "14D" }, { 7, "7D" } }) do
        local rb = T.CreateToggleButton(tabBar, rv[2], 32, 18)
        if not prevR then rb:SetPoint("RIGHT", -6, 0) else rb:SetPoint("RIGHT", prevR, "LEFT", -3, 0) end
        rb:SetScript("OnClick", function() f.range = rv[1]; Term.Refresh() end)
        f.rangeBtns[rv[1]] = rb; prevR = rb
    end

    f.bestMetric = "hitRate"
    f.metricBtns = {}
    local mpBtn = T.CreateToggleButton(tabBar, "Profit", 46, 18); mpBtn:SetPoint("RIGHT", -6, 0)
    mpBtn:SetScript("OnClick", function() f.bestMetric = "profit"; Term.RefreshBest() end)
    local mrBtn = T.CreateToggleButton(tabBar, "Hit Rate", 56, 18); mrBtn:SetPoint("RIGHT", mpBtn, "LEFT", -3, 0)
    mrBtn:SetScript("OnClick", function() f.bestMetric = "hitRate"; Term.RefreshBest() end)
    f.metricBtns.profit, f.metricBtns.hitRate = mpBtn, mrBtn

    f.chartsView   = BuildChartsView(center)
    f.postView     = BuildPostView(center)
    f.historyView  = BuildHistoryView(center, f)
    f.progressView = BuildProgressView(center, f)
    f.bestView     = BuildBestTimesView(center)
    f.goldView     = BuildGoldView(center, f)

    -- ========================================================================
    -- RIGHT ORDER ENTRY / QUOTE / LIVE TAPE PANEL (236px)
    -- ========================================================================
    local right = CreateFrame("Frame", nil, f, "BackdropTemplate")
    right:SetPoint("TOPLEFT", 804, -36); right:SetPoint("BOTTOMRIGHT", -1, 22)
    T.ApplyBox(right, U.Colors.panel, U.Colors.borderSoft, T.ROW_BACKDROP)

    -- Quote header
    local qSlot, qIcon = T.CreateIconSlot(right, 26)
    qSlot:SetPoint("TOPLEFT", 10, -10)
    f.qIcon = qIcon
    f.qName = T.CreateText(right, 11, { 0.93, 0.95, 0.98, 1 }, "LEFT", "MIDDLE")
    f.qName:SetPoint("LEFT", qSlot, "RIGHT", 7, 4); f.qName:SetWidth(178)
    f.qTag = T.CreateText(right, 7, { 0.48, 0.56, 0.68, 1 }, "LEFT", "MIDDLE")
    f.qTag:SetPoint("LEFT", qSlot, "RIGHT", 7, -7); f.qTag:SetWidth(178)

    f.qPrice = T.CreateText(right, 18, { 0.00, 0.784, 0.459, 1 }, "LEFT", "MIDDLE")
    f.qPrice:SetPoint("TOPLEFT", 10, -42); f.qPrice:SetWidth(122)
    f.qDelta = T.CreateText(right, 9, { 0.56, 0.62, 0.72, 1 }, "RIGHT", "MIDDLE")
    f.qDelta:SetPoint("TOPRIGHT", -10, -46); f.qDelta:SetWidth(94)

    f.qDepth = T.CreateText(right, 8, { 0.56, 0.62, 0.72, 1 }, "LEFT", "MIDDLE")
    f.qDepth:SetPoint("TOPLEFT", 10, -66); f.qDepth:SetWidth(214)

    -- Big IBKR Buy Order & Release buttons
    f.actionBtn = T.CreateButton(right, "Buy Order", 142, 30, "blue")
    f.actionBtn:SetPoint("TOPLEFT", 10, -84)
    f.actionBtn.label:SetFont(T.FONT, 11, "")
    f.actionBtn:SetScript("OnClick", function() E.ActionClick() end)

    f.releaseBtn = T.CreateButton(right, "Release", 66, 30, "red")
    f.releaseBtn:SetPoint("LEFT", f.actionBtn, "RIGHT", 6, 0)
    f.releaseBtn:SetScript("OnClick", function() E.Release() end)

    -- 2x3 compact mode toggles
    local mw = 69
    f.btnAutoScan = T.CreateToggleButton(right, "AUTO", mw, 20)
    f.btnAutoScan:SetPoint("TOPLEFT", 10, -121)
    f.btnAutoScan:SetScript("OnClick", function() E.ToggleMode("autoScan") end)

    f.btnSuggest = T.CreateToggleButton(right, "SUGGEST", mw, 20)
    f.btnSuggest:SetPoint("LEFT", f.btnAutoScan, "RIGHT", 4, 0)
    f.btnSuggest:SetScript("OnClick", function() E.ToggleMode("suggest") end)

    f.btnLockOn = T.CreateToggleButton(right, "LOCK ON", mw, 20)
    f.btnLockOn:SetPoint("LEFT", f.btnSuggest, "RIGHT", 4, 0)
    f.btnLockOn:SetScript("OnClick", function() E.ToggleMode("lockOn") end)

    f.btnSkipScan = T.CreateToggleButton(right, "SKIP SCN", mw, 20)
    f.btnSkipScan:SetPoint("TOPLEFT", 10, -145)
    f.btnSkipScan:SetScript("OnClick", function() E.ToggleMode("skipScan") end)

    f.btnPost = T.CreateToggleButton(right, "POST", mw, 20)
    f.btnPost:SetPoint("LEFT", f.btnSkipScan, "RIGHT", 4, 0)
    f.btnPost:SetScript("OnClick", function()
        local nxt = not C.db.modes.post
        E.SetMode("post", nxt)
        Term.SetTab(nxt and "post" or "charts")
    end)

    f.btnScanOne = T.CreateButton(right, "SCAN", mw, 20, "default")
    f.btnScanOne:SetPoint("LEFT", f.btnPost, "RIGHT", 4, 0)
    f.btnScanOne:SetScript("OnClick", function() E.SendNextScan(E.GetDisplayItemID()) end)

    local mDiv = T.CreateDivider(right, false, 1)
    mDiv:SetPoint("TOPLEFT", 10, -172); mDiv:SetPoint("TOPRIGHT", -10, -172)

    -- Key/Value Metrics Table (IBKR style)
    f.metrics = {}
    local mLabels = {
        { "floor",   "Floor" },
        { "maxp",    "Max Buy" },
        { "avgb",    "Avg Buy" },
        { "avgs",    "Avg Sell" },
        { "spread",  "Net Spread" },
        { "checks",  "Checks / min" },
        { "lat",     "Latency (ms)" },
        { "hits",    "Hits / Near / Lost" },
        { "bought",  "Bought / Spent" },
        { "pnl",     "Session P&L" },
    }
    for i, ml in ipairs(mLabels) do
        local y = -180 - (i - 1) * 16
        local lk = T.CreateText(right, 8, { 0.50, 0.56, 0.66, 1 }, "LEFT")
        lk:SetPoint("TOPLEFT", 10, y); lk:SetWidth(94); lk:SetText(ml[2])
        local lv = T.CreateText(right, 8, { 0.90, 0.92, 0.96, 1 }, "RIGHT")
        lv:SetPoint("TOPRIGHT", -10, y); lv:SetWidth(120)
        f.metrics[ml[1]] = lv
        if ml[1] == "floor" or ml[1] == "maxp" then
            local hb = CreateFrame("Button", nil, right)
            hb:SetPoint("TOPLEFT", 10, y); hb:SetSize(216, 14)
            hb:SetScript("OnClick", function()
                local id = E.GetDisplayItemID()
                if id then P.ShowItemSettings(id, f) end
            end)
            hb:SetScript("OnEnter", function(self)
                lk:SetTextColor(0.30, 0.64, 1.00, 1)
                GameTooltip:SetOwner(self, "ANCHOR_LEFT")
                GameTooltip:SetText("Click to edit " .. ml[2] .. " & Item Settings")
                GameTooltip:Show()
            end)
            hb:SetScript("OnLeave", function()
                lk:SetTextColor(0.50, 0.56, 0.66, 1)
                GameTooltip:Hide()
            end)
        end
    end

    local tDiv = T.CreateDivider(right, false, 1)
    tDiv:SetPoint("TOPLEFT", 10, -346); tDiv:SetPoint("TOPRIGHT", -10, -346)

    local tapeHdr = T.CreateText(right, 9, { 0.90, 0.92, 0.96, 1 }, "LEFT")
    tapeHdr:SetPoint("TOPLEFT", 10, -354); tapeHdr:SetText("NPayed Tape")
    local clrTape = CreateFrame("Button", nil, right)
    clrTape:SetSize(32, 14); clrTape:SetPoint("TOPRIGHT", -10, -353)
    local ctTxt = T.CreateText(clrTape, 8, { 0.48, 0.54, 0.64, 1 }, "RIGHT"); ctTxt:SetAllPoints(); ctTxt:SetText("clear")
    clrTape:SetScript("OnClick", function() f.feedOffset = 0; E.ClearFeed() end)

    local tapeArea = CreateFrame("Frame", nil, right)
    tapeArea:SetPoint("TOPLEFT", 8, -370); tapeArea:SetPoint("BOTTOMRIGHT", -8, 4)
    tapeArea:EnableMouseWheel(true)
    tapeArea:SetScript("OnMouseWheel", function(_, delta)
        local maxOff = math.max(0, #E.feed - FEED_ROWS)
        f.feedOffset = math.max(0, math.min(maxOff, f.feedOffset - delta))
        Term.Refresh()
    end)

    f.feedOffset = 0
    f.feedRows = {}
    for i = 1, FEED_ROWS do
        local fs = T.CreateText(tapeArea, 8, nil, "LEFT", "TOP")
        fs:SetPoint("TOPLEFT", 2, -2 - (i - 1) * 23)
        fs:SetWidth(216); fs:SetHeight(22)
        f.feedRows[i] = fs
    end

    -- ========================================================================
    -- BOTTOM STATUS BAR (22px) + PROPORTIONAL SCALE GRIP
    -- ========================================================================
    local statusBar = CreateFrame("Frame", nil, f, "BackdropTemplate")
    statusBar:SetPoint("BOTTOMLEFT", 1, 1); statusBar:SetPoint("BOTTOMRIGHT", -1, 1); statusBar:SetHeight(21)
    T.ApplyBox(statusBar, U.Colors.rail, U.Colors.borderSoft, T.ROW_BACKDROP)

    local dot = statusBar:CreateTexture(nil, "OVERLAY")
    dot:SetTexture("Interface\\Buttons\\WHITE8X8")
    dot:SetSize(6, 6); dot:SetPoint("LEFT", 10, 0)
    f.statusDot = dot

    f.statusLine = T.CreateText(statusBar, 8, { 0.56, 0.62, 0.72, 1 }, "LEFT", "MIDDLE")
    f.statusLine:SetPoint("LEFT", dot, "RIGHT", 7, 0); f.statusLine:SetWidth(680)

    f.clockTxt = T.CreateText(statusBar, 8, { 0.56, 0.62, 0.72, 1 }, "RIGHT", "MIDDLE")
    f.clockTxt:SetPoint("RIGHT", -20, 0)

    local scaleGrip = CreateFrame("Button", nil, statusBar)
    scaleGrip:SetSize(14, 14); scaleGrip:SetPoint("BOTTOMRIGHT", -2, 2)
    local sgTex = scaleGrip:CreateTexture(nil, "OVERLAY")
    sgTex:SetTexture("Interface\\Buttons\\WHITE8X8")
    sgTex:SetVertexColor(0.30, 0.42, 0.62, 0.75)
    sgTex:SetSize(6, 6); sgTex:SetPoint("BOTTOMRIGHT", -2, 2)
    scaleGrip:SetScript("OnMouseDown", function(self)
        local sx = GetCursorPosition()
        local baseScale = f:GetScale() or 1
        self:SetScript("OnUpdate", function()
            local cx = GetCursorPosition()
            local newScale = math.max(0.70, math.min(1.40, baseScale + (cx - sx) / 600))
            f:SetScale(newScale)
            if C.db and C.db.ui then C.db.ui.scale = math.floor(newScale * 100 + 0.5) / 100 end
        end)
    end)
    scaleGrip:SetScript("OnMouseUp", function(self)
        self:SetScript("OnUpdate", nil)
    end)

    -- ========================================================================
    -- SEARCHBAR AUTOCOMPLETE DROPDOWN (opens downward from top searchBar)
    -- ========================================================================
    local DROP_ROWS = 8
    local dropFrame = CreateFrame("Frame", nil, f, "BackdropTemplate")
    dropFrame:SetPoint("TOPLEFT", searchBox, "BOTTOMLEFT", 0, -2)
    dropFrame:SetSize(300, DROP_ROWS * 22 + 6)
    dropFrame:SetFrameLevel(f:GetFrameLevel() + 30)
    T.ApplyPanel(dropFrame, U.Colors.panel, U.Colors.borderFocus)
    dropFrame:Hide()

    local dropMatches, dropIndex, dropRows = {}, 0, {}
    local browseTimer, lastQueuedQuery = nil, nil
    local function HideDrop() dropFrame:Hide(); dropIndex = 0; dropMatches = {} end
    local function UpdateDropSel()
        for i = 1, DROP_ROWS do
            local r = dropRows[i]
            if r:IsShown() then
                T.ApplyBox(r, (i == dropIndex) and U.Colors.panelHit or U.Colors.panelAlt, U.Colors.borderSoft, T.ROW_BACKDROP)
            end
        end
    end
    local function AddItem(raw)
        if raw == nil then return end
        local entry, status = C.AddItem(raw)
        if entry then
            searchBox:SetText(""); HideDrop(); searchBox:ClearFocus(); lastQueuedQuery = nil
            E.SelectItem(entry.itemID)
            if status == "added" and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, entry.itemID) end
        end
    end
    for i = 1, DROP_ROWS do
        local r = CreateFrame("Button", nil, dropFrame, "BackdropTemplate")
        r:SetPoint("TOPLEFT", 3, -3 - (i - 1) * 22); r:SetSize(294, 21)
        r:SetFrameLevel(dropFrame:GetFrameLevel() + 2)
        local ic = r:CreateTexture(nil, "ARTWORK"); ic:SetSize(15, 15); ic:SetPoint("LEFT", 5, 0); ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.icon = ic
        r.nm = T.CreateText(r, 9, nil, "LEFT"); r.nm:SetPoint("LEFT", ic, "RIGHT", 6, 0); r.nm:SetWidth(204)
        r.tg = T.CreateText(r, 7, nil, "RIGHT"); r.tg:SetPoint("RIGHT", -6, 0); r.tg:SetWidth(60)
        r:SetScript("OnEnter", function() dropIndex = i; UpdateDropSel() end)
        r:SetScript("OnMouseDown", function() if r.match then AddItem(r.match.itemID) end end)
        r:Hide(); dropRows[i] = r
    end
    local function RefreshDrop()
        if not searchBox:HasFocus() then HideDrop(); return end
        local raw = U.Trim(searchBox:GetText() or "")
        if raw == "" or raw:find("item:%d+") then HideDrop(); return end
        dropMatches = C.SearchKnownItems(raw, DROP_ROWS)
        if #dropMatches == 0 then HideDrop(); return end
        if dropIndex > #dropMatches then dropIndex = #dropMatches elseif dropIndex < 1 then dropIndex = 1 end
        for i = 1, DROP_ROWS do
            local r, m = dropRows[i], dropMatches[i]
            if m then
                r.match = m
                r.icon:SetTexture(m.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
                r.nm:SetText(m.name)
                r.tg:SetText(m.inWatchlist and (U.Colors.blue .. "watching" .. U.Colors.endc) or (m.inBag and (U.Colors.hit .. "bags" .. U.Colors.endc) or (U.Colors.textMute .. "#" .. m.itemID .. U.Colors.endc)))
                r:Show()
            else r.match = nil; r:Hide() end
        end
        dropFrame:SetHeight(#dropMatches * 22 + 6); dropFrame:Show(); UpdateDropSel()
    end
    hooksecurefunc("ChatEdit_InsertLink", function(text)
        if searchBox:HasFocus() and text then searchBox:SetText(text); HideDrop() end
    end)
    searchBox:HookScript("OnTextChanged", function(self, userInput)
        dropIndex = 0; RefreshDrop()
        if userInput then
            local raw = U.Trim(self:GetText() or "")
            if browseTimer and browseTimer.Cancel then browseTimer:Cancel() end
            if E.ahOpen and #raw >= 2 and not raw:match("^%d+$") and raw ~= lastQueuedQuery and C_Timer and C_Timer.NewTimer then
                browseTimer = C_Timer.NewTimer(0.35, function()
                    if searchBox:HasFocus() and U.Trim(searchBox:GetText() or "") == raw then
                        lastQueuedQuery = raw; E.QueueBrowseSearch(raw)
                    end
                end)
            end
        end
    end)
    searchBox:SetScript("OnEnterPressed", function()
        if dropFrame:IsShown() and dropMatches[dropIndex] then AddItem(dropMatches[dropIndex].itemID)
        else AddItem(searchBox:GetText()) end
    end)
    searchBox:SetScript("OnEscapePressed", function(self) if dropFrame:IsShown() then HideDrop() else self:ClearFocus() end end)
    searchBox:SetScript("OnKeyDown", function(_, key)
        if not dropFrame:IsShown() or #dropMatches == 0 then return end
        if key == "DOWN" then dropIndex = (dropIndex % #dropMatches) + 1; UpdateDropSel()
        elseif key == "UP" then dropIndex = ((dropIndex - 2) % #dropMatches) + 1; UpdateDropSel() end
    end)
    searchBox:SetScript("OnEditFocusLost", function()
        if C_Timer and C_Timer.After then
            C_Timer.After(0.12, function() if not dropFrame:IsMouseOver() and not searchBox:HasFocus() then HideDrop() end end)
        else HideDrop() end
    end)
    E.SubscribeBrowse(function() if searchBox:HasFocus() then RefreshDrop() end end)

    local elapsed = 0
    f:SetScript("OnUpdate", function(_, dt)
        E.Tick()
        elapsed = elapsed + dt
        if elapsed >= 0.25 or E.dirty then
            elapsed = 0; E.dirty = false
            Term.Refresh()
        end
    end)

    mainFrame = f
    E.Subscribe(function()
        E.dirty = true
        P.RefreshAll()
    end)

    Term.CreateMinimapButton()
    Term.SetTab("charts")
    return f
end

-- ============================================================================
-- Minimap Button
-- ============================================================================

local minimapBtn
local function UpdateMM()
    if not minimapBtn or not Minimap then return end
    local ang = math.rad((C.db and C.db.ui and C.db.ui.minimapAngle) or 250)
    minimapBtn:ClearAllPoints()
    minimapBtn:SetPoint("CENTER", Minimap, "CENTER", math.cos(ang) * 80, math.sin(ang) * 80)
end

function Term.CreateMinimapButton()
    if minimapBtn or not Minimap then return minimapBtn end
    local b = CreateFrame("Button", "NPayedMinimapButton", Minimap)
    b:SetSize(31, 31); b:SetFrameStrata("MEDIUM"); b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    local bg = b:CreateTexture(nil, "BACKGROUND"); bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background"); bg:SetSize(20, 20); bg:SetPoint("CENTER")
    local ic = b:CreateTexture(nil, "ARTWORK"); ic:SetTexture("Interface\\Icons\\INV_Misc_Coin_02"); ic:SetSize(18, 18); ic:SetPoint("CENTER"); ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local bd = b:CreateTexture(nil, "OVERLAY"); bd:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder"); bd:SetSize(52, 52); bd:SetPoint("TOPLEFT")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    b:SetScript("OnClick", function(_, btn)
        if btn == "RightButton" then Term.Show(); P.ToggleTools(mainFrame) else Term.Toggle() end
    end)
    b:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter(); local cx, cy = GetCursorPosition(); local s = Minimap:GetEffectiveScale() or 1
            if C.db and C.db.ui then C.db.ui.minimapAngle = math.deg(math.atan2(cy / s - my, cx / s - mx)) end
            UpdateMM()
        end)
    end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("NPayed Trading Terminal", 0.92, 0.95, 1.00)
        GameTooltip:AddLine("Left-click: Toggle Terminal", 0.62, 0.68, 0.78)
        GameTooltip:AddLine("Right-click: Tools & Settings", 0.62, 0.68, 0.78)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    minimapBtn = b; UpdateMM()
    return b
end

-- ============================================================================
-- Refresh Functions
-- ============================================================================

function Term.GetVisibleWatchlist()
    local out = {}
    if not C.db then return out end
    local filt = (C.db.ui and C.db.ui.watchlistFilter) or (C.db.ui and C.db.ui.hideOff and "on" or "all")
    local grp = (C.db.ui and C.db.ui.watchlistGroup) or ""
    for _, e in ipairs(C.db.watchlist) do
        local keep = true
        if filt == "on" then
            keep = e.enabled and true or false
        elseif filt == "group" and grp ~= "" then
            keep = ((e.group or ""):lower() == grp:lower())
        end
        if keep then out[#out + 1] = e end
    end
    return C.GetSortedWatchlistCopy(out, C.db.ui.watchlistSort or "manual", E.itemStates, function(e, st) return (C.ComputeMaxPrice(e, st)) end)
end

function Term.RefreshPost(forceBags)
    local f = mainFrame
    if not f or not f.postView:IsShown() or not C.db then return end
    local p = f.postView
    local now = U.Now()
    local dLabels = { [1] = "12h", [2] = "24h", [3] = "48h" }
    p.durBtn.label:SetText(dLabels[tonumber(C.db.defaults.postDuration) or 2] or "24h")
    if not p.ucBox:HasFocus() then
        local uc = tonumber(C.db.defaults.postUndercut) or 0
        p.ucBox:SetText(uc > 0 and U.FormatMoneyShort(uc) or "")
    end

    local cands = E.GetBagPostCandidates(forceBags)
    p.empty:SetShown(#cands == 0)
    if E.ownedScannedAt then
        local ac, tv, uc = E.GetOwnedSummary()
        p.sub:SetText(string.format("Active: %d (%s)  ·  %s%d undercut%s  ·  %d in bags", ac, U.FormatMoneyShort(tv), uc > 0 and U.Colors.lost or U.Colors.hit, uc, U.Colors.endc, #cands))
    else
        p.sub:SetText(string.format("%d item%s ready in bags  ·  scroll for more", #cands, #cands == 1 and "" or "s"))
    end

    local maxOff = math.max(0, #cands - POST_ROWS)
    p.offset = math.max(0, math.min(maxOff, p.offset))
    local busy = E.pendingPost ~= nil
    p.postNextBtn:SetEnabled(E.ahOpen and not busy and #cands > 0)

    for i = 1, POST_ROWS do
        local row, cand = p.rows[i], cands[i + p.offset]
        if cand then
            row.candidate = cand
            local owned = E.ownedByItem and E.ownedByItem[cand.itemID]
            local showCxl = owned and owned.canCancel and owned.undercutID ~= nil
            row.undercutID = showCxl and owned.undercutID or nil
            row.cxlBtn:SetShown(showCxl and true or false)
            row.name:SetWidth(showCxl and 292 or 330); row.info:SetWidth(showCxl and 292 or 330)
            row.icon:SetTexture(cand.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            local nm = cand.name or ("#" .. cand.itemID)
            if owned and owned.isUndercut then nm = nm .. " " .. U.Colors.lost .. "[UC]" .. U.Colors.endc end
            row.name:SetText(nm .. U.Colors.textDim .. "  x" .. cand.qty .. U.Colors.endc)
            if cand.postPrice and cand.postPrice > 0 then
                local age = cand.lastCheckAt and (now - cand.lastCheckAt) or nil
                local src = (cand.priceSource == "low" and age) and ("low " .. U.FormatAge(age)) or (cand.clampedToFloor and "floor cap" or (cand.priceSource or "floor"))
                row.info:SetText(string.format("@%s  (%s)  total %s", U.FormatMoneyShort(cand.postPrice), src, U.FormatMoneyShort(cand.postPrice * cand.qty)))
                if busy then row.postBtn:Disable() else row.postBtn:Enable() end
            else
                row.info:SetText(U.Colors.lost .. "Scan or set Floor first" .. U.Colors.endc)
                row.postBtn:Disable()
            end
            row.scanBtn:SetEnabled(E.ahOpen and E.state == E.STATE_IDLE)
            row:Show()
        else row.candidate = nil; row:Hide() end
    end
end

function Term.RefreshHistory()
    local f = mainFrame; if not f or not C.db then return end
    local p, ledger = f.historyView, C.db.ledger or {}
    local bq, sp, pr, pq = 0, 0, 0, 0
    for _, r in ipairs(ledger) do
        if r.kind == "BUY" then bq = bq + (r.qty or 0); sp = sp + (r.totalPrice or 0); pr = pr + (r.estProfit or 0)
        elseif r.kind == "POST" then pq = pq + (r.qty or 0) end
    end
    local roi = sp > 0 and (pr / sp) or 0
    local rz = C.GetRealizedSummary()
    local rzStr = rz.qty > 0 and string.format("   %sRealized%s %s%s%s", U.Colors.textDim, U.Colors.endc, rz.profit >= 0 and U.Colors.hit or U.Colors.lost, rz.profit >= 0 and "+" or "", U.FormatMoneyShort(rz.profit)) or ""
    p.summary:SetText(string.format("%d fills   %sBought%s %d (%s)   %sEst P&L%s %s%s%s (%s)%s   %sPosted%s %d",
        #ledger, U.Colors.buy, U.Colors.endc, bq, U.FormatMoneyShort(sp),
        U.Colors.textDim, U.Colors.endc, pr >= 0 and U.Colors.hit or U.Colors.lost, pr >= 0 and "+" or "", U.FormatMoneyShort(pr), U.FormatPct(roi, true), rzStr,
        U.Colors.post, U.Colors.endc, pq))
    p.empty:SetShown(#ledger == 0)
    for i = 1, HIST_ROWS do
        local row, rec = p.rows[i], ledger[i + p.offset]
        if rec then
            local kCol = rec.kind == "BUY" and U.Colors.buy or (rec.kind == "SOLD" and U.Colors.hit or U.Colors.post)
            row.kind:SetText(kCol .. (rec.kind or "?") .. U.Colors.endc)
            row.item:SetText((rec.name or ("#" .. tostring(rec.itemID))) .. ((rec.tag and rec.tag ~= "") and (" " .. U.Colors.tag .. rec.tag .. U.Colors.endc) or ""))
            row.qty:SetText(tostring(rec.qty or 0))
            row.total:SetText(U.FormatMoney(rec.totalPrice or 0))
            if rec.kind == "BUY" or (rec.kind == "SOLD" and rec.realized) then
                local v = rec.estProfit or 0
                row.prof:SetText((v >= 0 and U.Colors.hit or U.Colors.lost) .. (v >= 0 and "+" or "") .. U.FormatMoneyShort(v) .. U.Colors.endc)
            else row.prof:SetText(U.Colors.textMute .. U.FormatMoneyShort(rec.unitPrice or 0) .. " ea" .. U.Colors.endc) end
            row:Show()
        else row:Hide() end
    end
end

function Term.RefreshProgress()
    local f = mainFrame; if not f or not C.db then return end
    local p = f.progressView
    p.ov:SetShown(not p.showLB); p.lb:SetShown(p.showLB); p.lbBtn:SetActive(p.showLB)
    for k, b in pairs(f.rangeBtns) do b:SetActive(f.range == k); b:SetShown(activeTab == "progress" and not p.showLB) end

    if p.showLB then
        for k, b in pairs(p.lb.sortBtns) do b:SetActive(p.lbSort == k) end
        local list = C.GetItemLeaderboard(p.lbSort)
        for i = 1, LB_ROWS do
            local r, d = p.lb.rows[i], list[i + p.lbOff]
            if d then
                r.item:SetText(U.Colors.text .. d.name .. U.Colors.endc)
                r.qty:SetText(tostring(d.boughtQty))
                r.buy:SetText(d.avgBuy > 0 and (U.Colors.buy .. U.FormatMoneyShort(d.avgBuy) .. U.Colors.endc) or "-")
                r.sell:SetText(d.avgSell > 0 and (U.Colors.post .. U.FormatMoneyShort(d.avgSell) .. U.Colors.endc) or "-")
                local pc = d.estProfit >= 0 and U.Colors.hit or U.Colors.lost
                r.roi:SetText(d.spent > 0 and (pc .. U.FormatPct(d.roi, true) .. U.Colors.endc) or "-")
                r.pr:SetText(pc .. (d.estProfit >= 0 and "+" or "") .. U.FormatMoneyShort(d.estProfit) .. U.Colors.endc)
                r:Show()
            else r:Hide() end
        end
        return
    end

    local data = C.GetDailyProgress(f.range)
    local pc = data.totalProfit >= 0 and U.Colors.hit or U.Colors.lost
    p.ov.cumChart:SetData((function()
        local pts = {}
        for _, d in ipairs(data.days) do
            pts[#pts + 1] = { value = d.cumProfit, profit = d.profit, dateKey = d.dateKey, axisLabel = d.label, label = d.dateKey }
        end
        return pts
    end)(), { title = "CUMULATIVE EST. P&L", sub = (data.totalProfit >= 0 and "+" or "") .. U.FormatMoneyShort(data.totalProfit), axisFormat = U.FormatGoldAxis })

    local rz = C.GetRealizedSummary()
    local rzTxt = rz.qty > 0 and string.format("   Realized %s%s%s%s", rz.profit >= 0 and U.Colors.hit or U.Colors.lost, rz.profit >= 0 and "+" or "", U.FormatMoneyShort(rz.profit), U.Colors.endc) or ""
    p.sumTop:SetText(string.format("Est P&L %s%s%s%s%s   Avg/Day %s%s   Spent %s   ROI %s",
        pc, data.totalProfit >= 0 and "+" or "", U.FormatMoneyShort(data.totalProfit), U.Colors.endc, rzTxt,
        data.avgPerDay >= 0 and "+" or "", U.FormatMoneyShort(data.avgPerDay), U.FormatMoneyShort(data.totalSpent), U.FormatPct(data.roi, true)))
    p.sumBot:SetText(string.format("Buys: %d (x%d)   Scans: %d   Hits: %d   Active Days: %d", data.totalBuys, data.totalQty, data.totalChecks, data.totalHits, data.activeDays))

    local slice = {}
    for i = math.max(1, #data.days - MAX_DAILY_BARS + 1), #data.days do slice[#slice + 1] = data.days[i] end
    local n = #slice
    local maxP, maxN = 0, 0
    for _, d in ipairs(slice) do if d.profit > maxP then maxP = d.profit end; if d.profit < maxN then maxN = d.profit end end
    local span = math.max(1, maxP - maxN)
    local h = 92; local base = 20
    local zy = (maxN < 0 and maxP > 0) and (base + math.floor(((-maxN) / span) * h)) or (maxN < 0 and (base + h) or base)
    p.ov.dZero:ClearAllPoints(); p.ov.dZero:SetPoint("BOTTOMLEFT", 10, zy); p.ov.dZero:SetWidth(524)
    local bw = n > 0 and math.max(4, math.floor((524 - (n - 1) * 2) / n)) or 4
    for i = 1, MAX_DAILY_BARS do
        local hit, d = p.ov.dBars[i], slice[i]
        if d then
            hit._data = d
            local x = 10 + (i - 1) * (bw + 2)
            hit:ClearAllPoints()
            hit:SetPoint("BOTTOMLEFT", x, base)
            hit:SetSize(bw, h)
            local b = hit.tex
            b:ClearAllPoints()
            if d.profit >= 0 then
                b:SetPoint("BOTTOMLEFT", p.ov.dailyCard, "BOTTOMLEFT", x, zy)
                b:SetSize(bw, d.profit > 0 and math.max(2, math.floor((d.profit / span) * h)) or 1)
                SetBarColor(b, d.profit > 0 and U.RGB.hit or U.RGB.grayOff, d.profit > 0 and 0.9 or 0.4)
            else
                b:SetPoint("TOPLEFT", p.ov.dailyCard, "BOTTOMLEFT", x, zy)
                b:SetSize(bw, math.max(2, math.floor(((-d.profit) / span) * h)))
                SetBarColor(b, U.RGB.lost, 0.9)
            end
            hit:Show()
        else hit._data = nil; hit:Hide() end
    end
    p.ov.dStart:SetText(n > 0 and slice[1].label or ""); p.ov.dEnd:SetText(n > 0 and slice[n].label or "")

    local active = {}
    for i = #data.days, 1, -1 do if data.days[i].buys > 0 or data.days[i].checks > 0 then active[#active + 1] = data.days[i]; if #active >= 3 then break end end end
    for i = 1, 3 do
        local r, d = p.ov.recentRows[i], active[i]
        if d then
            r.date:SetText(d.dateKey)
            r.buys:SetText(d.buys > 0 and (d.buys .. " (x" .. d.qty .. ")") or "-")
            r.sp:SetText(d.spent > 0 and U.FormatMoneyShort(d.spent) or "-")
            local c = d.profit >= 0 and U.Colors.hit or U.Colors.lost
            r.pr:SetText(d.buys > 0 and (c .. (d.profit >= 0 and "+" or "") .. U.FormatMoneyShort(d.profit) .. U.Colors.endc) or "-")
            r.roi:SetText(d.buys > 0 and (c .. U.FormatPct(d.roi, true) .. U.Colors.endc) or "-")
            r:Show()
        else r:Hide() end
    end
end

function Term.RefreshBest()
    local f = mainFrame; if not f or not C.db then return end
    local p = f.bestView
    for k, b in pairs(f.metricBtns) do b:SetActive(f.bestMetric == k) end
    local info = C.GetBestScanTimes(f.bestMetric, p.dayFilter)
    local isP = (info.metric == "profit")

    for k, db in pairs(p.dayBtns or {}) do
        db:SetActive(info.dayFilter == k)
        if type(k) == "number" and info.weekdaySummary and info.weekdaySummary[k] then
            db._dayData = info.weekdaySummary[k]
            if k == info.currentWeekday and info.dayFilter ~= k then
                db.label:SetTextColor(0.30, 0.64, 1.00, 1)
            end
        else
            db._dayData = nil
        end
    end

    p.cards[1].val:SetText(info.bestHour and info.bestHour.range or "--")
    p.cards[1].sub:SetText(info.bestHour and (isP and ("+" .. U.FormatMoneyShort(info.bestHour.estProfit)) or string.format("%.1f%% hit · %d/%d", info.bestHour.hitRate * 100, info.bestHour.hits, info.bestHour.checks)) or "Gathering data")
    p.cards[2].val:SetText(info.bestWindow and (U.Colors.hit .. info.bestWindow.label .. U.Colors.endc) or "--")
    p.cards[2].sub:SetText(info.bestWindow and string.format("%.1f%% hit · %d checks", info.bestWindow.hitRate * 100, info.bestWindow.checks) or "Need 10+ checks")
    local cur = info.hours[info.currentHour]
    p.cards[3].val:SetText(cur.range)
    p.cards[3].sub:SetText(cur.checks >= 10 and ((cur.smoothedRate >= info.priorHitRate and (U.Colors.hit .. "Above avg") or (U.Colors.textDim .. "Below avg")) .. U.Colors.endc .. string.format(" · %.1f%%", cur.hitRate * 100)) or string.format("Warming up (%d/10)", cur.checks))

    p.cTitle:SetText((isP and "24-HOUR EST. PROFIT · " or "24-HOUR HIT RATE · ") .. (info.dayShort or "ALL") .. " (LOCAL)")
    p.cov:SetText(string.format("%d checks · %d hits · %d/24 hrs", info.totalChecks, info.totalHits, info.activeHours))
    if p.topHdr then
        p.topHdr:SetText("TOP HOURS · " .. (info.dayShort or "ALL") .. (isP and " (EST. PROFIT)" or " (SMOOTHED HIT RATE)"))
    end
    if p.bestDayTxt then
        if info.bestDay then
            p.bestDayTxt:SetText(isP
                and string.format("Best Day: %s (+%s)", info.bestDay.short, U.FormatMoneyShort(info.bestDay.estProfit))
                or string.format("Best Day: %s (%.1f%%)", info.bestDay.short, info.bestDay.hitRate * 100))
        else
            p.bestDayTxt:SetText("Best Day: warming up")
        end
    end

    local maxV = 0
    for h = 0, 23 do
        local d = info.hours[h]
        local v = isP and d.estProfit or d.smoothedRate
        if v > maxV then maxV = v end
    end
    if maxV <= 0 then maxV = 1 end
    local bestH = info.bestHour and info.bestHour.hour or nil
    if not isP and info.totalChecks >= 10 then
        local ay = 24 + math.max(2, math.min(180, math.floor((info.priorHitRate / maxV) * 180)))
        p.avgLine:ClearAllPoints(); p.avgLine:SetPoint("BOTTOMLEFT", 21, ay); p.avgLine:SetWidth(501); p.avgLine:Show()
    else p.avgLine:Hide() end

    for h = 0, 23 do
        local b, d = p.bars[h], info.hours[h]
        b.hit._data = d
        local isNow = (h == info.currentHour)
        b.tick:SetShown(isNow)
        b.lbl:SetText((isNow or h % 3 == 0) and U.FormatHourShort(h) or "")
        b.lbl:SetTextColor(isNow and 0.30 or 0.48, isNow and 0.64 or 0.54, isNow and 1.00 or 0.64, 1)
        local v = isP and math.max(0, d.estProfit) or (d.checks > 0 and d.smoothedRate or 0)
        if v > 0 then
            b.tex:SetHeight(math.max(4, math.floor((v / maxV) * 180)))
            if bestH == h then SetBarColor(b.tex, U.RGB.blue, 0.96)
            elseif not isP and d.hasEnough and d.smoothedRate >= info.priorHitRate then SetBarColor(b.tex, U.RGB.hit, 0.90)
            elseif isP and d.estProfit > 0 then SetBarColor(b.tex, U.RGB.hit, 0.85)
            else SetBarColor(b.tex, U.RGB.gray, 0.65) end
        else b.tex:SetHeight(2); SetBarColor(b.tex, U.RGB.grayOff, 0.35) end
    end

    for i = 1, 3 do
        local r, d = p.topRows[i], info.topHours[i]
        if d then
            r.rk:SetText("#" .. i); r.hr:SetText(d.range)
            r.rt:SetText(d.checks > 0 and string.format("%s%.1f%%%s (%d/%d)", U.Colors.hit, d.hitRate * 100, U.Colors.endc, d.hits, d.checks) or "-")
            r.by:SetText(d.buys > 0 and (U.Colors.buy .. d.buys .. " buys" .. U.Colors.endc) or "-")
            r.pr:SetText(d.estProfit ~= 0 and ((d.estProfit >= 0 and U.Colors.hit or U.Colors.lost) .. "+" .. U.FormatMoneyShort(d.estProfit) .. U.Colors.endc) or "-")
            r.cf:SetText(d.checks >= 100 and (U.Colors.hit .. "high conf" .. U.Colors.endc) or (d.checks >= 25 and (U.Colors.textDim .. "good data" .. U.Colors.endc) or (U.Colors.near .. "low data" .. U.Colors.endc)))
            r:Show()
        else r:Hide() end
    end
end

function Term.RefreshGold()
    local f = mainFrame; if not f or not C.db then return end
    local p = f.goldView
    for k, b in pairs(f.rangeBtns) do b:SetActive(f.range == k) end
    local data = C.GetGoldProgress(f.range)
    p.cards[1].val:SetText(U.FormatMoneyShort(data.currentTotal))
    p.cards[1].sub:SetText(data.charCount > 1 and (data.charCount .. " chars tracked") or ("Net " .. (data.allTimeNet >= 0 and "+" or "") .. U.FormatMoneyShort(data.allTimeNet)))
    p.cards[2].val:SetText(U.Colors.hit .. "+" .. U.FormatMoneyShort(data.periodEarned) .. U.Colors.endc)
    p.cards[2].sub:SetText(string.format("Spent %s · Net %s%s", U.FormatMoneyShort(data.periodSpent), data.periodNet >= 0 and "+" or "", U.FormatMoneyShort(data.periodNet)))
    p.cards[3].val:SetText(U.FormatMoneyShort(data.avgEarnedPerDay))
    p.cards[3].sub:SetText(data.bestDay and ("Best " .. data.bestDay.label .. " +" .. U.FormatMoneyShort(data.bestDay.earned)) or "No gains yet")

    local pts = {}
    for _, d in ipairs(data.days) do
        pts[#pts + 1] = { value = d.close, earned = d.earned, spent = d.spent, dateKey = d.dateKey, axisLabel = d.label, label = d.dateKey }
    end
    p.balChart:SetData(pts, { title = "TOTAL GOLD BALANCE", sub = (data.periodNet >= 0 and "+" or "") .. U.FormatMoneyShort(data.periodNet) .. " vs start", axisFormat = U.FormatGoldAxis })

    local slice = {}
    for i = math.max(1, #data.days - MAX_DAILY_BARS + 1), #data.days do slice[#slice + 1] = data.days[i] end
    local n, maxE = #slice, 0
    for _, d in ipairs(slice) do if d.earned > maxE then maxE = d.earned end end
    p.earnPeak:SetText(maxE > 0 and ("Peak +" .. U.FormatMoneyShort(maxE)) or "")
    local bw = n > 0 and math.max(4, math.floor((524 - (n - 1) * 2) / n)) or 4
    for i = 1, MAX_DAILY_BARS do
        local hit, d = p.earnBars[i], slice[i]
        if d then
            hit._data = d
            hit:ClearAllPoints(); hit:SetPoint("BOTTOMLEFT", 10 + (i - 1) * (bw + 2), 18)
            hit:SetSize(bw, d.earned > 0 and math.max(3, math.floor((d.earned / math.max(1, maxE)) * 102)) or 1)
            SetBarColor(hit.tex, d.earned > 0 and U.RGB.hit or U.RGB.grayOff, d.earned > 0 and 0.90 or 0.35)
            hit:Show()
        else hit._data = nil; hit:Hide() end
    end
    p.eStart:SetText(n > 0 and slice[1].label or ""); p.eEnd:SetText(n > 0 and slice[n].label or "")
end

function Term.Refresh(forceCharts)
    local f = mainFrame
    if not f or not f:IsShown() or not C.db then return end
    local now = U.Now()

    -- Top global KPIs
    local gp = C.GetGoldProgress(1)
    f.hdrNetLiq:SetText(U.FormatMoneyShort(gp.currentTotal))
    local dp = gp.periodNet or 0
    f.hdrDailyPL:SetText((dp >= 0 and U.Colors.hit or U.Colors.lost) .. (dp >= 0 and "+" or "") .. U.FormatMoneyShort(dp) .. U.Colors.endc)

    -- Mail button state
    if E.mailboxInRange then
        local ik = U.GetKeybindLabel("INTERACTTARGET")
        f.mailBtn.label:SetText(ik and ("MAIL " .. ik) or "MAIL!")
        f.mailBtn:SetStyle({ 0.00, 0.52, 0.31, 1 }, U.Colors.borderGreen, { 0.00, 0.64, 0.38, 1 }, { 0.95, 1, 0.97, 1 })
    else
        f.mailBtn.label:SetText("MAIL")
        f.mailBtn:SetStyle({ 0.098, 0.114, 0.153, 1 }, { 0.176, 0.204, 0.267, 1 }, { 0.145, 0.169, 0.224, 1 }, { 0.84, 0.87, 0.92, 1 })
    end

    -- Status bar
    SetBarColor(f.statusDot, (E.ahOpen and (C.db.modes.autoScan or C.db.modes.suggest)) and U.RGB.hit or U.RGB.gray, 1)
    local tag = E.audioMuted and "  ·  MUTED" or ""
    f.statusLine:SetText((E.ahOpen and (E.statusText or "NORMAL OPERATIONS") or "OPEN AUCTION HOUSE TO TRADE") .. tag)
    f.clockTxt:SetText(U.FormatClock())

    -- Watchlist filter pills & ticker rows
    local onCount, totalCount = C.CountEnabled()
    f.wlCount:SetText(string.format("%d/%d", onCount, totalCount))
    f.sortTxt:SetText(C.db.ui.watchlistSort or "manual")
    local wlFilt = C.db.ui.watchlistFilter or "all"
    for k, fb in pairs(f.wlFilterBtns) do fb:SetActive(wlFilt == k) end
    if f.wlBatchBtn then f.wlBatchBtn:SetActive(C.db.defaults.batchScan == true) end
    f.wlGrpTxt:SetText(wlFilt == "group" and (C.db.ui.watchlistGroup or "") or "")

    local vis = Term.GetVisibleWatchlist()
    local selID = E.GetDisplayItemID()
    local slotByID = {}
    for si = 1, 4 do
        local sid = f.chartsView and f.chartsView.slots and f.chartsView.slots[si]
        if sid then slotByID[sid] = si end
    end
    for i = 1, WL_ROWS do
        local row, entry = f.wlRows[i], vis[i + f.wlOffset]
        if entry then
            row.entry = entry
            local st = E.GetItemState(entry.itemID)
            local maxP = C.ComputeMaxPrice(entry, st)
            row.cb:SetChecked(entry.enabled and true or false)
            local sym = (entry.name or ("#" .. entry.itemID)):upper()
            local _, drifting = E.GetFloorDrift(entry)
            if drifting and entry.enabled then sym = sym .. " " .. U.Colors.close .. "!" .. U.Colors.endc end
            local pinIdx = slotByID[entry.itemID]
            local pinStr = pinIdx and (U.Colors.blue .. "[" .. pinIdx .. "]" .. U.Colors.endc .. " ") or ""
            row.sym:SetText(pinStr .. (entry.enabled and U.Colors.text or U.Colors.textMute) .. sym .. U.Colors.endc)
            row.sub:SetText(string.format("max %s · %d%%", maxP > 0 and U.FormatMoneyShort(maxP) or "-", entry.maxPct or 75))
            row.mini:SetHistory(st.history, not entry.enabled)
            row.scanTick:SetShown(E.state == E.STATE_SCANNING and (E.searchItemID == entry.itemID or (E.batchScanning and E.batchItemSet and E.batchItemSet[entry.itemID])))

            if st.lastLow and st.lastLow > 0 then
                row.last:SetText(U.FormatMoneyShort(st.lastLow))
                if maxP > 0 then
                    local diff = (st.lastLow - maxP) / maxP
                    local c = st.lastLow <= maxP and U.Colors.hit or U.Colors.lost
                    row.chg:SetText(c .. U.FormatPct(diff, true) .. U.Colors.endc)
                else row.chg:SetText("-") end
            else
                row.last:SetText(U.Colors.textMute .. "-" .. U.Colors.endc)
                row.chg:SetText(U.Colors.textMute .. "-" .. U.Colors.endc)
            end

            local bTxt = (not entry.enabled) and "OFF" or (st.lastStatus or (st.lastCheckAt and ("ok " .. U.FormatAge(now - st.lastCheckAt)) or "WAIT"))
            row.badge:SetText(bTxt)
            local isSel = (entry.itemID == selID)
            SetBarColor(row.bg, isSel and { 0.102, 0.145, 0.220 } or { 0.082, 0.094, 0.125 }, 1)
            row:Show()
        else row.entry = nil; row:Hide() end
    end

    -- Right Order Entry & Quote Panel
    local dispEntry = selID and C.GetItemEntry(selID) or nil
    if dispEntry then
        local st = E.GetItemState(dispEntry.itemID)
        local maxP, floor, floorSrc = C.ComputeMaxPrice(dispEntry, st)
        local avgB = C.GetAvgBuyPrice(dispEntry.itemID)
        local avgS = C.GetAvgSellPrice(dispEntry.itemID)
        f.qIcon:SetTexture(dispEntry.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        f.qName:SetText((dispEntry.name or ("#" .. dispEntry.itemID)):upper())
        f.qTag:SetText(string.format("COMMODITY · %s%s", floorSrc:upper(), (dispEntry.group and dispEntry.group ~= "") and (" · " .. dispEntry.group:upper()) or ""))
        if st.lastLow and st.lastLow > 0 then
            local col = (maxP > 0 and st.lastLow <= maxP) and { 0.00, 0.784, 0.459, 1 } or { 0.91, 0.93, 0.96, 1 }
            f.qPrice:SetTextColor(col[1], col[2], col[3], 1)
            f.qPrice:SetText(U.FormatMoneyShort(st.lastLow))
            if maxP > 0 then
                local diff = (st.lastLow - maxP) / maxP
                f.qDelta:SetText((diff <= 0 and U.Colors.hit or U.Colors.lost) .. U.FormatPct(diff, true) .. " vs max" .. U.Colors.endc)
            else f.qDelta:SetText("") end
        else
            f.qPrice:SetTextColor(0.50, 0.56, 0.66, 1); f.qPrice:SetText("--"); f.qDelta:SetText("")
        end
        f.qDepth:SetText(string.format("Ask≤Max: %s%d%s  5%%: %d  10%%: %d", st.underMaxQty > 0 and U.Colors.hit or U.Colors.text, st.underMaxQty or 0, U.Colors.endc, st.within5Qty or 0, st.within10Qty or 0))

        f.metrics.floor:SetText(floor > 0 and (U.Colors.gold .. U.FormatMoneyShort(floor) .. U.Colors.endc) or "-")
        f.metrics.maxp:SetText(maxP > 0 and (U.Colors.hit .. U.FormatMoneyShort(maxP) .. U.Colors.endc) or "-")
        f.metrics.avgb:SetText(avgB > 0 and (U.Colors.buy .. U.FormatMoneyShort(avgB) .. U.Colors.endc) or "-")
        f.metrics.avgs:SetText(avgS > 0 and (U.Colors.post .. U.FormatMoneyShort(avgS) .. U.Colors.endc) or "-")
        if avgB > 0 and avgS > 0 then
            local sp = math.floor(avgS * 0.95 + 0.5) - avgB
            f.metrics.spread:SetText((sp >= 0 and U.Colors.hit or U.Colors.lost) .. (sp >= 0 and "+" or "") .. U.FormatMoneyShort(sp) .. U.Colors.endc)
        else f.metrics.spread:SetText("-") end
    else
        f.qIcon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
        f.qName:SetText("NO SYMBOL")
        f.qTag:SetText("Search above to add")
        f.qPrice:SetTextColor(0.50, 0.56, 0.66, 1); f.qPrice:SetText("--"); f.qDelta:SetText("")
        f.qDepth:SetText("Ask≤Max: -  5%: -  10%: -")
        f.metrics.floor:SetText("-")
        f.metrics.maxp:SetText("-")
        f.metrics.avgb:SetText("-")
        f.metrics.avgs:SetText("-")
        f.metrics.spread:SetText("-")
    end

    -- Session metrics
    local _, perMin, roi = E.GetSessionStats()
    local s = E.session
    f.metrics.checks:SetText(string.format("%d  (%d/m)", s.checks, perMin))
    f.metrics.lat:SetText(string.format("%d / %d / %d", math.floor(s.searchMs + 0.5), math.floor(s.priceMs + 0.5), math.floor(s.buyMs + 0.5)))
    f.metrics.hits:SetText(string.format("%s%d%s / %s%d%s / %s%d%s", U.Colors.hit, s.hits, U.Colors.endc, U.Colors.near, s.nears, U.Colors.endc, U.Colors.lost, s.losts, U.Colors.endc))
    f.metrics.bought:SetText(string.format("%d  (%s)", s.boughtQty, U.FormatMoneyShort(s.spent)))
    f.metrics.pnl:SetText((s.estProfit >= 0 and U.Colors.hit or U.Colors.lost) .. (s.estProfit >= 0 and "+" or "") .. U.FormatMoneyShort(s.estProfit) .. " (" .. U.FormatPct(roi, true) .. ")" .. U.Colors.endc)

    -- Action button state
    local btnLbl, btnEn, btnKind = E.GetButtonInfo()
    local bindKey = U.GetKeybindLabel("NPAYED_ACTION")
    local warn = (btnKind == "confirm" and E.pending and E.pending.priceIncreased) and " [!]" or ""
    local hitLabel = (btnKind == "hit" and E.pending and E.pending.isPartialRetry)
        and string.format("RETRY %d%s", E.pending.qty or 0, bindKey and (" [" .. bindKey .. "]") or "")
        or ("GET PRICE" .. (bindKey and (" [" .. bindKey .. "]") or ""))
    f.actionBtn.label:SetText((btnKind == "hit" or btnKind == "confirm") and (btnKind == "confirm" and ("BUY ORDER" .. warn .. (bindKey and (" [" .. bindKey .. "]") or "")) or hitLabel) or btnLbl)
    f.actionBtn:SetEnabled(btnEn)
    if btnKind == "confirm" then f.actionBtn:SetStyle({ 0.00, 0.52, 0.31, 1 }, U.Colors.borderGreen, { 0.00, 0.64, 0.38, 1 }, { 0.95, 1, 0.97, 1 })
    elseif btnKind == "hit" then f.actionBtn:SetStyle({ 0.44, 0.31, 0.07, 1 }, U.Colors.borderGold, { 0.56, 0.40, 0.095, 1 }, { 1, 0.94, 0.72, 1 })
    elseif btnKind == "busy" then f.actionBtn:SetStyle({ 0.095, 0.11, 0.145, 1 }, U.Colors.border, { 0.095, 0.11, 0.145, 1 }, { 0.42, 0.47, 0.56, 1 })
    else f.actionBtn:SetStyle({ 0.102, 0.451, 0.910, 1 }, { 0.22, 0.56, 1, 1 }, { 0.149, 0.51, 0.96, 1 }, { 0.96, 0.98, 1, 1 }) end

    f.btnAutoScan:SetActive(C.db.modes.autoScan)
    f.btnSuggest:SetActive(C.db.modes.suggest)
    f.btnLockOn:SetActive(C.db.modes.lockOn)
    f.btnSkipScan:SetActive(C.db.modes.skipScan)
    f.btnPost:SetActive(C.db.modes.post)

    -- Live Tape
    for i = 1, FEED_ROWS do
        local item = E.feed[i + f.feedOffset]
        if item then
            f.feedRows[i]:SetText(string.format("%s%s%s %s%s%s %s", U.Colors.textMute, U.FormatAge(now - item.ts), U.Colors.endc, FeedKindColor(item.kind), item.kind, U.Colors.endc, item.text))
        else f.feedRows[i]:SetText("") end
    end

    -- Refresh active center view
    if activeTab == "charts" then
        local tf = (C.db.ui and C.db.ui.chartTF) or "15M"
        f.tfBtn.label:SetText(tf)
        f.smaBtn:SetActive(C.db.ui.showSMA ~= false)
        f.mkrBtn:SetActive(C.db.ui.showExecMarkers ~= false)
        f.keepBtn:SetActive(C.db.ui.restorePopouts == true)

        -- Restore saved pinned slots on first refresh, keeping 4 distinct items
        local cv = f.chartsView
        if not cv._slotsLoaded then
            cv._slotsLoaded = true
            local saved = C.db.ui and C.db.ui.chartSlots
            if type(saved) == "table" then
                for i = 1, 4 do cv.slots[i] = saved[i] end
            end
            forceCharts = true
        end

        -- Pause heavy 4-chart redraws during active 2-tap snipe states for instant clicks/keybinds
        if E.IsSnipeActive() and not forceCharts then
            return
        end

        -- Also skip redundant background chart redraws within 0.75s when nothing relevant changed
        if not forceCharts
            and type(cv._lastRenderAt) == "number" and (now - cv._lastRenderAt) < 0.75
            and cv._lastRenderTF == tf
            and cv._lastRenderSel == selID
            and cv._lastVisCount == #vis
        then
            return
        end

        local inVis = {}
        for _, e in ipairs(vis) do inVis[e.itemID] = e end

        local changed = false
        local used = {}
        for i = 1, 4 do
            local id = cv.slots[i]
            if not id or not inVis[id] or used[id] then
                if cv.slots[i] ~= nil then changed = true end
                cv.slots[i] = nil
            else
                used[id] = true
            end
        end

        if selID and inVis[selID] then
            local foundIdx = nil
            for i = 1, 4 do
                if cv.slots[i] == selID then foundIdx = i; break end
            end
            if foundIdx then
                cv:FocusPane(foundIdx)
            else
                local oldID = cv.slots[cv.focusedIdx]
                if oldID then used[oldID] = nil end
                cv.slots[cv.focusedIdx] = selID
                used[selID] = true
                changed = true
            end
        end

        for i = 1, 4 do
            if not cv.slots[i] then
                for _, e in ipairs(vis) do
                    if not used[e.itemID] then
                        cv.slots[i] = e.itemID
                        used[e.itemID] = true
                        changed = true
                        break
                    end
                end
            end
        end
        if changed then cv:SaveSlots() end

        cv._lastRenderAt = now
        cv._lastRenderTF = tf
        cv._lastRenderSel = selID
        cv._lastVisCount = #vis

        local kinds = (C.db.ui and type(C.db.ui.chartKinds) == "table") and C.db.ui.chartKinds or { "line", "candle", "candle", "candle" }
        for i = 1, 4 do
            local pane = cv.panes[i]
            local kind = kinds[i] or (i == 1 and "line" or "candle")
            local entry = cv.slots[i] and inVis[cv.slots[i]] or nil
            local st = entry and E.GetItemState(entry.itemID) or nil
            local maxP, floor = 0, 0
            if entry then maxP, floor = C.ComputeMaxPrice(entry, st) end
            local isHit = (entry and st and maxP > 0 and st.lastLow and st.lastLow > 0 and st.lastLow <= maxP and (st.underMaxQty or 0) > 0) and true or false

            pane._itemID = entry and entry.itemID or nil
            pane:SetKind(kind)
            pane:SetHitState(isHit)

            if kind == "line" then
                local pts = {}
                if entry then
                    local ser = C.GetPriceCandles(entry.itemID, tf, 30)
                    for _, c in ipairs(ser.candles) do
                        pts[#pts + 1] = { value = c.c, floor = floor, maxP = maxP, axisLabel = U.FormatCandleTime(c.t, tf), label = U.FormatCandleTimestamp(c.t, tf) }
                    end
                end
                local lastVal = pts[#pts] and pts[#pts].value or 0
                pane.line:SetData(pts, {
                    title = entry and ((entry.name or "#" .. entry.itemID):upper() .. "  ·  " .. tf .. " LINE") or "NO SYMBOL",
                    sub = lastVal > 0 and ("Last " .. U.FormatMoneyShort(lastVal)) or "",
                    refValue = floor,
                    refColor = U.RGB.floor,
                    showRefTag = true,
                    refPrefix = "F",
                    maxValue = maxP,
                })
            else
                pane.candle:Render(entry, st, tf)
            end
        end
    elseif activeTab == "post" then Term.RefreshPost()
    elseif activeTab == "history" then Term.RefreshHistory()
    elseif activeTab == "progress" then Term.RefreshProgress()
    elseif activeTab == "best" then Term.RefreshBest()
    elseif activeTab == "gold" then Term.RefreshGold() end
end

function Term.Show()
    local f = Term.Build()
    f:Show(); Term.Refresh()
end

function Term.Hide()
    if mainFrame then mainFrame:Hide() end
end

function Term.Toggle()
    local f = Term.Build()
    if f:IsShown() then f:Hide() else f:Show(); Term.Refresh() end
end
