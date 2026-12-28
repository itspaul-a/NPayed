local ADDON_NAME, ns = ...
ns.Charts = ns.Charts or {}
local CH = ns.Charts
local U = ns.Util
local C = ns.Config
local T = ns.Theme

local function AttachHover(frame, tooltipFn)
    frame:EnableMouse(true)
    frame:SetScript("OnEnter", function(self)
        if self._hl then self._hl:Show() end
        if self._data and tooltipFn then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            tooltipFn(self._data)
            GameTooltip:Show()
        end
    end)
    frame:SetScript("OnLeave", function(self)
        if self._hl then self._hl:Hide() end
        GameTooltip:Hide()
    end)
end

-- ============================================================================
-- IBKR-style Blue Line + Shaded Area Chart (top-left quadrant & gold curve)
-- ============================================================================

function CH.CreateLineChart(parent, width, height, opts)
    opts = opts or {}
    local maxPts = opts.maxPoints or 32
    local lineRGB = opts.lineRGB or U.RGB.blue
    local showHeader = opts.showHeader ~= false
    local axisW = opts.axisW or 54
    local topPad = showHeader and 22 or 8
    local botPad = 18
    local leftPad = 6
    local plotW = math.max(40, width - leftPad - axisW - 6)
    local plotH = math.max(30, height - topPad - botPad)

    local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    f:SetSize(width, height)
    T.ApplyBox(f, U.Colors.canvas, U.Colors.borderSoft, T.ROW_BACKDROP)
    f.focused = false
    f.isHit = false
    f._w, f._h = width, height
    f._opts = opts

    local function UpdateBorder()
        local bc = f.focused and U.Colors.borderFocus or (f.isHit and U.Colors.borderGreen or U.Colors.borderSoft)
        f:SetBackdropBorderColor(bc[1], bc[2], bc[3], 1)
    end
    function f:SetFocused(on)
        self.focused = on and true or false
        UpdateBorder()
    end
    function f:SetHitState(on)
        self.isHit = on and true or false
        UpdateBorder()
    end

    if showHeader then
        f.title = T.CreateText(f, 9, { 0.90, 0.92, 0.96, 1 }, "LEFT", "MIDDLE")
        f.title:SetPoint("TOPLEFT", leftPad, -5)
        f.title:SetWidth(width - axisW - 14)

        f.sub = T.CreateText(f, 8, { 0.30, 0.62, 1.00, 1 }, "LEFT", "MIDDLE")
        f.sub:SetPoint("TOPLEFT", leftPad, -15)
        f.sub:SetWidth(width - axisW - 14)
    end

    f.gridLines = {}
    f.yLabels = {}
    local numGrid = 4
    for i = 1, numGrid do
        local frac = (i - 1) / (numGrid - 1)
        local gy = botPad + math.floor(frac * plotH)
        local line = f:CreateTexture(nil, "BACKGROUND", nil, 1)
        line:SetTexture("Interface\\Buttons\\WHITE8X8")
        line:SetVertexColor(0.20, 0.24, 0.32, i == 1 and 0.45 or 0.18)
        line:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", leftPad, gy)
        line:SetSize(plotW, 1)
        f.gridLines[i] = line

        local lbl = T.CreateText(f, 7, { 0.50, 0.56, 0.66, 1 }, "LEFT", "MIDDLE")
        lbl:SetPoint("LEFT", line, "RIGHT", 4, 0)
        lbl:SetWidth(axisW - 2)
        f.yLabels[i] = lbl
    end

    -- Buy-zone tint under Max
    f.buyZone = f:CreateTexture(nil, "BACKGROUND", nil, 0)
    f.buyZone:SetTexture("Interface\\Buttons\\WHITE8X8")
    f.buyZone:SetVertexColor(0.00, 0.78, 0.46, 0.05)
    f.buyZone:Hide()

    -- Reference lines (Floor + Max) & pills
    f.refLine = f:CreateTexture(nil, "OVERLAY", nil, 0)
    f.refLine:SetTexture("Interface\\Buttons\\WHITE8X8")
    f.refLine:SetHeight(1)
    f.refLine:Hide()

    f.refTag = CreateFrame("Frame", nil, f, "BackdropTemplate")
    f.refTag:SetSize(axisW - 2, 12)
    f.refTag:SetFrameLevel(f:GetFrameLevel() + 4)
    T.ApplyBox(f.refTag, { 0.24, 0.18, 0.05, 1 }, { U.RGB.floor[1], U.RGB.floor[2], U.RGB.floor[3], 0.95 }, T.ROW_BACKDROP)
    f.refTag.txt = T.CreateText(f.refTag, 7, { 1.00, 0.86, 0.42, 1 }, "CENTER", "MIDDLE")
    f.refTag.txt:SetAllPoints()
    f.refTag:Hide()

    f.maxLine = f:CreateTexture(nil, "OVERLAY", nil, 0)
    f.maxLine:SetTexture("Interface\\Buttons\\WHITE8X8")
    f.maxLine:SetVertexColor(U.RGB.max[1], U.RGB.max[2], U.RGB.max[3], 0.85)
    f.maxLine:SetHeight(1)
    f.maxLine:Hide()

    f.maxTag = CreateFrame("Frame", nil, f, "BackdropTemplate")
    f.maxTag:SetSize(axisW - 2, 12)
    f.maxTag:SetFrameLevel(f:GetFrameLevel() + 4)
    T.ApplyBox(f.maxTag, { 0.02, 0.22, 0.14, 1 }, { U.RGB.max[1], U.RGB.max[2], U.RGB.max[3], 0.95 }, T.ROW_BACKDROP)
    f.maxTag.txt = T.CreateText(f.maxTag, 7, { 0.45, 0.96, 0.72, 1 }, "CENTER", "MIDDLE")
    f.maxTag.txt:SetAllPoints()
    f.maxTag:Hide()

    -- Current-value pill tag on right axis
    f.lastTag = CreateFrame("Frame", nil, f, "BackdropTemplate")
    f.lastTag:SetSize(axisW - 2, 13)
    f.lastTag:SetFrameLevel(f:GetFrameLevel() + 4)
    T.ApplyBox(f.lastTag, { lineRGB[1] * 0.8, lineRGB[2] * 0.8, lineRGB[3] * 0.9, 1 }, { lineRGB[1], lineRGB[2], lineRGB[3], 1 }, T.ROW_BACKDROP)
    f.lastTag.txt = T.CreateText(f.lastTag, 7, { 0.98, 0.99, 1.00, 1 }, "CENTER", "MIDDLE")
    f.lastTag.txt:SetAllPoints()
    f.lastTag:Hide()

    f.cols = {}
    f.lines = {}
    f.dots = {}
    for i = 1, maxPts do
        local hit = CreateFrame("Frame", nil, f)
        hit:SetFrameLevel(f:GetFrameLevel() + 2)
        local area = hit:CreateTexture(nil, "ARTWORK", nil, 0)
        area:SetTexture("Interface\\Buttons\\WHITE8X8")
        if area.SetGradient then
            area:SetGradient("VERTICAL",
                CreateColor(lineRGB[1], lineRGB[2], lineRGB[3], 0.02),
                CreateColor(lineRGB[1], lineRGB[2], lineRGB[3], 0.28))
        else
            area:SetVertexColor(lineRGB[1], lineRGB[2], lineRGB[3], 0.14)
        end
        hit.area = area

        local hl = hit:CreateTexture(nil, "OVERLAY", nil, 0)
        hl:SetTexture("Interface\\Buttons\\WHITE8X8")
        hl:SetVertexColor(0.55, 0.72, 1.00, 0.14)
        hl:SetAllPoints()
        hl:Hide()
        hit._hl = hl

        if i < maxPts and f.CreateLine then
            local ln = f:CreateLine(nil, "OVERLAY", nil, 2)
            ln:SetThickness(1.6)
            ln:SetColorTexture(lineRGB[1], lineRGB[2], lineRGB[3], 0.98)
            ln:Hide()
            f.lines[i] = ln
        end

        local dot = f:CreateTexture(nil, "OVERLAY", nil, 3)
        dot:SetTexture("Interface\\Buttons\\WHITE8X8")
        dot:SetSize(4, 4)
        dot:SetVertexColor(lineRGB[1], lineRGB[2], lineRGB[3], 1)
        dot:Hide()
        f.dots[i] = dot

        AttachHover(hit, opts.tooltipFn or function(d)
            GameTooltip:AddLine(d.label or "", 0.92, 0.94, 0.98)
            GameTooltip:AddLine(U.FormatMoney(d.value or 0), 0.30, 0.68, 1.00)
        end)
        hit:Hide()
        f.cols[i] = hit
    end

    f.xStart = T.CreateText(f, 7, { 0.48, 0.54, 0.64, 1 }, "LEFT", "MIDDLE")
    f.xStart:SetPoint("BOTTOMLEFT", leftPad, 4)
    f.xMid = T.CreateText(f, 7, { 0.48, 0.54, 0.64, 1 }, "CENTER", "MIDDLE")
    f.xMid:SetPoint("BOTTOM", f, "BOTTOMLEFT", leftPad + plotW * 0.5, 4)
    f.xEnd = T.CreateText(f, 7, { 0.48, 0.54, 0.64, 1 }, "RIGHT", "MIDDLE")
    f.xEnd:SetPoint("BOTTOMRIGHT", -(axisW + 6), 4)

    f.empty = T.CreateText(f, 8, { 0.46, 0.52, 0.62, 1 }, "CENTER", "MIDDLE")
    f.empty:SetPoint("CENTER", -(axisW * 0.4), -4)
    f.empty:SetText(opts.emptyText or "Waiting for data...")

    function f:Resize(newW, newH)
        width, height = math.max(180, newW), math.max(120, newH)
        self._w, self._h = width, height
        plotW = math.max(40, width - leftPad - axisW - 6)
        plotH = math.max(30, height - topPad - botPad)
        self:SetSize(width, height)
        if self.title then self.title:SetWidth(width - axisW - 14) end
        if self.sub then self.sub:SetWidth(width - axisW - 14) end
        for i = 1, numGrid do
            local frac = (i - 1) / (numGrid - 1)
            local gy = botPad + math.floor(frac * plotH)
            self.gridLines[i]:ClearAllPoints()
            self.gridLines[i]:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", leftPad, gy)
            self.gridLines[i]:SetSize(plotW, 1)
        end
        self.xMid:ClearAllPoints()
        self.xMid:SetPoint("BOTTOM", self, "BOTTOMLEFT", leftPad + plotW * 0.5, 4)
        self.xEnd:ClearAllPoints()
        self.xEnd:SetPoint("BOTTOMRIGHT", -(axisW + 6), 4)
        if type(self._lastPoints) == "table" then
            self:SetData(self._lastPoints, type(self._lastMeta) == "table" and self._lastMeta or nil)
        end
    end

    function f:SetData(points, meta)
        meta = meta or {}
        self._lastPoints = points
        self._lastMeta = meta
        for i = 1, maxPts do
            self.cols[i]:Hide()
            self.dots[i]:Hide()
            if self.lines[i] then self.lines[i]:Hide() end
        end
        self.lastTag:Hide()
        self.refLine:Hide()
        self.refTag:Hide()
        self.maxLine:Hide()
        self.maxTag:Hide()
        self.buyZone:Hide()

        if self.title and meta.title then self.title:SetText(meta.title) end
        if self.sub and meta.sub ~= nil then self.sub:SetText(meta.sub) end

        local n = math.min(maxPts, #(points or {}))
        self.empty:SetShown(n == 0)
        if n == 0 then
            for i = 1, numGrid do self.yLabels[i]:SetText("") end
            self.xStart:SetText("")
            self.xMid:SetText("")
            self.xEnd:SetText("")
            return
        end

        local startIdx = #points - n + 1
        local slice = {}
        local minV, maxV = nil, nil
        for i = 1, n do
            local pt = points[startIdx + i - 1]
            slice[i] = pt
            local v = pt.value or 0
            if minV == nil or v < minV then minV = v end
            if maxV == nil or v > maxV then maxV = v end
        end
        if meta.refValue and meta.refValue > 0 then
            if meta.refValue < minV then minV = meta.refValue end
            if meta.refValue > maxV then maxV = meta.refValue end
        end
        if meta.maxValue and meta.maxValue > 0 then
            if meta.maxValue < minV then minV = meta.maxValue end
            if meta.maxValue > maxV then maxV = meta.maxValue end
        end
        if maxV <= minV then
            local pad = math.max(10, math.floor(math.max(1, maxV) * 0.12))
            minV = math.max(0, minV - pad)
            maxV = maxV + pad
        else
            local pad = math.max(2, math.floor((maxV - minV) * 0.10))
            minV = math.max(0, minV - pad)
            maxV = maxV + pad
        end
        local span = math.max(1, maxV - minV)
        local fmt = meta.axisFormat or U.FormatMoneyShort

        for i = 1, numGrid do
            local frac = (i - 1) / (numGrid - 1)
            self.yLabels[i]:SetText(fmt(minV + span * frac))
        end

        local tags = {}
        if meta.maxValue and meta.maxValue > 0 then
            local my = botPad + math.floor(((meta.maxValue - minV) / span) * plotH + 0.5)
            self.maxLine:ClearAllPoints()
            self.maxLine:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", leftPad, my)
            self.maxLine:SetWidth(plotW)
            self.maxLine:Show()
            if my > botPad then
                self.buyZone:ClearAllPoints()
                self.buyZone:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", leftPad, botPad)
                self.buyZone:SetSize(plotW, math.min(plotH, my - botPad))
                self.buyZone:Show()
            end
            self.maxTag.txt:SetText("M " .. fmt(meta.maxValue))
            tags[#tags + 1] = { frame = self.maxTag, y = my }
        end

        if meta.refValue and meta.refValue > 0 then
            local ry = botPad + math.floor(((meta.refValue - minV) / span) * plotH + 0.5)
            local rc = meta.refColor or U.RGB.floor
            self.refLine:ClearAllPoints()
            self.refLine:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", leftPad, ry)
            self.refLine:SetWidth(plotW)
            self.refLine:SetVertexColor(rc[1], rc[2], rc[3], 0.72)
            self.refLine:Show()
            if meta.showRefTag then
                self.refTag.txt:SetText((meta.refPrefix or "F") .. " " .. fmt(meta.refValue))
                tags[#tags + 1] = { frame = self.refTag, y = ry }
            end
        end

        local stepW = (n > 1) and (plotW / (n - 1)) or plotW
        local colW = math.max(4, math.floor(plotW / n))
        local coords = {}
        for i = 1, n do
            local pt = slice[i]
            local norm = math.max(0, math.min(1, ((pt.value or 0) - minV) / span))
            local cx = (n > 1) and (leftPad + (i - 1) * stepW) or (leftPad + plotW * 0.5)
            local cy = botPad + math.max(2, math.floor(norm * plotH + 0.5))
            coords[i] = { x = cx, y = cy }

            local col = self.cols[i]
            col._data = pt
            local rx = math.max(leftPad, math.min(leftPad + plotW - colW, cx - colW * 0.5))
            col:ClearAllPoints()
            col:SetPoint("BOTTOMLEFT", rx, botPad)
            col:SetSize(colW, plotH)
            col.area:ClearAllPoints()
            col.area:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", rx, botPad)
            col.area:SetSize(colW, math.max(2, cy - botPad))
            col:Show()

            if i == n then
                self.dots[i]:ClearAllPoints()
                self.dots[i]:SetPoint("CENTER", self, "BOTTOMLEFT", cx, cy)
                self.dots[i]:Show()

                self.lastTag.txt:SetText(fmt(pt.value or 0))
                tags[#tags + 1] = { frame = self.lastTag, y = cy }
            end
        end

        if #tags > 0 then
            table.sort(tags, function(a, b) return a.y < b.y end)
            local minGap = 13
            local loY, hiY = botPad, botPad + plotH
            for i = 2, #tags do
                if tags[i].y < tags[i - 1].y + minGap then
                    tags[i].y = tags[i - 1].y + minGap
                end
            end
            if tags[#tags].y > hiY then
                tags[#tags].y = hiY
                for i = #tags - 1, 1, -1 do
                    if tags[i].y > tags[i + 1].y - minGap then
                        tags[i].y = math.max(loY, tags[i + 1].y - minGap)
                    end
                end
            end
            for _, t in ipairs(tags) do
                t.frame:ClearAllPoints()
                t.frame:SetPoint("LEFT", self, "BOTTOMLEFT", leftPad + plotW + 2, t.y)
                t.frame:Show()
            end
        end

        for i = 1, n - 1 do
            if self.lines[i] then
                self.lines[i]:SetStartPoint("BOTTOMLEFT", self, coords[i].x, coords[i].y)
                self.lines[i]:SetEndPoint("BOTTOMLEFT", self, coords[i + 1].x, coords[i + 1].y)
                self.lines[i]:Show()
            end
        end

        self.xStart:SetText(slice[1].axisLabel or slice[1].label or "")
        self.xMid:SetText(n >= 3 and (slice[math.ceil(n / 2)].axisLabel or slice[math.ceil(n / 2)].label or "") or "")
        self.xEnd:SetText(slice[n].axisLabel or slice[n].label or "")
    end

    return f
end

-- ============================================================================
-- IBKR-style OHLC Candlestick + SMA + Execution Markers + Volume Chart
-- ============================================================================

function CH.CreateCandleChart(parent, width, height, opts)
    opts = opts or {}
    local maxCandles = opts.maxCandles or 28
    local showVol = opts.showVolume ~= false
    local axisW = opts.axisW or 54
    local leftPad = 6
    local topPad = 24
    local botPad = 16
    local volH = showVol and math.max(22, math.floor(height * 0.22)) or 0
    local gapVol = showVol and 6 or 0
    local plotBaseY = botPad + volH + gapVol
    local plotW = math.max(60, width - leftPad - axisW - 6)
    local plotH = math.max(40, height - topPad - plotBaseY)

    local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    f:SetSize(width, height)
    T.ApplyBox(f, U.Colors.canvas, U.Colors.borderSoft, T.ROW_BACKDROP)
    f.focused = false
    f.isHit = false
    f._w, f._h = width, height

    local function UpdateBorder()
        local bc = f.focused and U.Colors.borderFocus or (f.isHit and U.Colors.borderGreen or U.Colors.borderSoft)
        f:SetBackdropBorderColor(bc[1], bc[2], bc[3], 1)
    end
    function f:SetFocused(on)
        self.focused = on and true or false
        UpdateBorder()
    end
    function f:SetHitState(on)
        self.isHit = on and true or false
        UpdateBorder()
    end

    -- Top-left IBKR ticker header & OHLC readout
    f.title = T.CreateText(f, 9, { 0.91, 0.93, 0.96, 1 }, "LEFT", "MIDDLE")
    f.title:SetPoint("TOPLEFT", leftPad, -4)
    f.title:SetWidth(width - axisW - 14)

    f.ohlc = T.CreateText(f, 7, { 0.62, 0.68, 0.78, 1 }, "LEFT", "MIDDLE")
    f.ohlc:SetPoint("TOPLEFT", leftPad, -14)
    f.ohlc:SetWidth(width - axisW - 14)

    -- Buy-zone subtle tint
    f.buyZone = f:CreateTexture(nil, "BACKGROUND", nil, 0)
    f.buyZone:SetTexture("Interface\\Buttons\\WHITE8X8")
    f.buyZone:SetVertexColor(0.00, 0.78, 0.46, 0.05)
    f.buyZone:Hide()

    -- Price gridlines & right Y-axis labels
    f.gridLines = {}
    f.yLabels = {}
    local numGrid = 4
    for i = 1, numGrid do
        local frac = (i - 1) / (numGrid - 1)
        local gy = plotBaseY + math.floor(frac * plotH)
        local line = f:CreateTexture(nil, "BACKGROUND", nil, 1)
        line:SetTexture("Interface\\Buttons\\WHITE8X8")
        line:SetVertexColor(0.20, 0.24, 0.32, i == 1 and 0.42 or 0.16)
        line:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", leftPad, gy)
        line:SetSize(plotW, 1)
        f.gridLines[i] = line

        local lbl = T.CreateText(f, 7, { 0.50, 0.56, 0.66, 1 }, "LEFT", "MIDDLE")
        lbl:SetPoint("LEFT", line, "RIGHT", 4, 0)
        lbl:SetWidth(axisW - 2)
        f.yLabels[i] = lbl
    end

    if showVol then
        local vDiv = f:CreateTexture(nil, "BACKGROUND", nil, 1)
        vDiv:SetTexture("Interface\\Buttons\\WHITE8X8")
        vDiv:SetVertexColor(0.18, 0.22, 0.29, 0.65)
        vDiv:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", leftPad, botPad + volH + 2)
        vDiv:SetSize(plotW, 1)
        f.vDiv = vDiv

        f.volLbl = T.CreateText(f, 7, { 0.46, 0.52, 0.62, 1 }, "LEFT", "TOP")
        f.volLbl:SetPoint("TOPLEFT", vDiv, "BOTTOMLEFT", 2, -2)
        f.volLbl:SetText("VOL")
    end

    local function MakeRefLine(rgb, bg, txtCol)
        local ln = f:CreateTexture(nil, "OVERLAY", nil, 1)
        ln:SetTexture("Interface\\Buttons\\WHITE8X8")
        ln:SetVertexColor(rgb[1], rgb[2], rgb[3], 0.85)
        ln:SetHeight(1)
        ln:Hide()

        local tag = CreateFrame("Frame", nil, f, "BackdropTemplate")
        tag:SetSize(axisW - 2, 12)
        tag:SetFrameLevel(f:GetFrameLevel() + 5)
        T.ApplyBox(tag, bg, { rgb[1], rgb[2], rgb[3], 0.95 }, T.ROW_BACKDROP)
        tag.txt = T.CreateText(tag, 7, txtCol, "CENTER", "MIDDLE")
        tag.txt:SetAllPoints()
        tag:Hide()
        return ln, tag
    end

    f.floorLine, f.floorTag = MakeRefLine(U.RGB.floor, { 0.24, 0.18, 0.05, 1 }, { 1.00, 0.86, 0.42, 1 })
    f.maxLine,   f.maxTag   = MakeRefLine(U.RGB.max,   { 0.02, 0.22, 0.14, 1 }, { 0.45, 0.96, 0.72, 1 })
    f.sellLine,  f.sellTag  = MakeRefLine(U.RGB.sell,  { 0.18, 0.12, 0.30, 1 }, { 0.84, 0.76, 1.00, 1 })
    f.buyLine,   f.buyTag   = MakeRefLine(U.RGB.buy,   { 0.05, 0.17, 0.28, 1 }, { 0.62, 0.88, 1.00, 1 })

    f.smaLines = {}
    if f.CreateLine then
        for i = 1, maxCandles - 1 do
            local ln = f:CreateLine(nil, "OVERLAY", nil, 2)
            ln:SetThickness(1.2)
            ln:SetColorTexture(U.RGB.sma[1], U.RGB.sma[2], U.RGB.sma[3], 0.62)
            ln:Hide()
            f.smaLines[i] = ln
        end
    end

    f.candles = {}
    f.volBars = {}
    f.volCaps = {}
    for i = 1, maxCandles do
        local hit = CreateFrame("Frame", nil, f)
        hit:SetFrameLevel(f:GetFrameLevel() + 2)

        local wick = hit:CreateTexture(nil, "ARTWORK", nil, 1)
        wick:SetTexture("Interface\\Buttons\\WHITE8X8")
        hit.wick = wick

        local body = hit:CreateTexture(nil, "ARTWORK", nil, 2)
        body:SetTexture("Interface\\Buttons\\WHITE8X8")
        hit.body = body

        local dipDot = hit:CreateTexture(nil, "OVERLAY", nil, 3)
        dipDot:SetTexture("Interface\\Buttons\\WHITE8X8")
        dipDot:SetVertexColor(U.RGB.floor[1], U.RGB.floor[2], U.RGB.floor[3], 0.98)
        dipDot:Hide()
        hit.dipDot = dipDot

        local execBuy = T.CreateText(hit, 7, { 0.38, 0.78, 1.00, 1 }, "CENTER", "MIDDLE", "OUTLINE")
        execBuy:SetText("B")
        execBuy:Hide()
        hit.execBuy = execBuy

        local execSell = T.CreateText(hit, 7, { 0.78, 0.66, 1.00, 1 }, "CENTER", "MIDDLE", "OUTLINE")
        execSell:SetText("S")
        execSell:Hide()
        hit.execSell = execSell

        local hl = hit:CreateTexture(nil, "OVERLAY", nil, 0)
        hl:SetTexture("Interface\\Buttons\\WHITE8X8")
        hl:SetVertexColor(0.55, 0.72, 1.00, 0.12)
        hl:SetAllPoints()
        hl:Hide()
        hit._hl = hl

        AttachHover(hit, function(meta)
            local c = meta.candle
            GameTooltip:AddLine(meta.name .. "  ·  " .. U.FormatCandleTimestamp(c.t, meta.tf), 0.92, 0.95, 1.00)
            GameTooltip:AddLine("Open:  " .. U.FormatMoney(c.o), 0.84, 0.88, 0.94)
            GameTooltip:AddLine("High:  " .. U.FormatMoney(c.h), 0.84, 0.88, 0.94)
            GameTooltip:AddLine("Low:   " .. U.FormatMoney(c.l), 0.84, 0.88, 0.94)
            local cc = (c.c >= c.o) and U.Colors.hit or U.Colors.lost
            GameTooltip:AddLine("Close: " .. cc .. U.FormatMoney(c.c) .. U.Colors.endc)
            if meta.floor > 0 then
                local fp = (c.c - meta.floor) / meta.floor
                GameTooltip:AddLine("vs Floor: " .. (c.c <= meta.floor and U.Colors.hit or U.Colors.close) .. U.FormatPct(fp, true) .. U.Colors.endc .. " (" .. U.FormatMoneyShort(meta.floor) .. ")")
            end
            if meta.maxPrice > 0 then
                local mp = (c.l - meta.maxPrice) / meta.maxPrice
                GameTooltip:AddLine("Low vs Max: " .. (c.l <= meta.maxPrice and U.Colors.hit or U.Colors.textDim) .. U.FormatPct(mp, true) .. U.Colors.endc .. " (" .. U.FormatMoneyShort(meta.maxPrice) .. ")")
            end
            if meta.avgSell and meta.avgSell > 0 then
                GameTooltip:AddLine("Avg Sell: " .. U.Colors.post .. U.FormatMoneyShort(meta.avgSell) .. U.Colors.endc)
            end
            if meta.avgBuy and meta.avgBuy > 0 then
                GameTooltip:AddLine("Avg Buy:  " .. U.Colors.buy .. U.FormatMoneyShort(meta.avgBuy) .. U.Colors.endc)
            end
            GameTooltip:AddLine(string.format("Scans: %d   Supply: %d", c.v or 0, c.q or 0), 0.62, 0.68, 0.78)
            if (c.u or 0) > 0 then
                GameTooltip:AddLine(string.format("Buy-zone peak: %d under Max", c.u), 0.00, 0.78, 0.46)
            end
            if meta.exec and (meta.exec.buys > 0 or meta.exec.sells > 0) then
                GameTooltip:AddLine(string.format("Trades: %d buy, %d post", meta.exec.buys or 0, meta.exec.sells or 0), 0.48, 0.78, 1.00)
            end
        end)

        hit:Hide()
        f.candles[i] = hit

        if showVol then
            local vb = f:CreateTexture(nil, "ARTWORK", nil, 0)
            vb:SetTexture("Interface\\Buttons\\WHITE8X8")
            vb:Hide()
            f.volBars[i] = vb

            local vc = f:CreateTexture(nil, "OVERLAY", nil, 1)
            vc:SetTexture("Interface\\Buttons\\WHITE8X8")
            vc:SetVertexColor(U.RGB.floor[1], U.RGB.floor[2], U.RGB.floor[3], 0.95)
            vc:Hide()
            f.volCaps[i] = vc
        end
    end

    f.xStart = T.CreateText(f, 7, { 0.48, 0.54, 0.64, 1 }, "LEFT", "MIDDLE")
    f.xStart:SetPoint("BOTTOMLEFT", leftPad, 4)
    f.xMid = T.CreateText(f, 7, { 0.48, 0.54, 0.64, 1 }, "CENTER", "MIDDLE")
    f.xMid:SetPoint("BOTTOM", f, "BOTTOMLEFT", leftPad + plotW * 0.5, 4)
    f.xEnd = T.CreateText(f, 7, { 0.48, 0.54, 0.64, 1 }, "RIGHT", "MIDDLE")
    f.xEnd:SetPoint("BOTTOMRIGHT", -(axisW + 6), 4)

    f.empty = T.CreateText(f, 8, { 0.46, 0.52, 0.62, 1 }, "CENTER", "MIDDLE")
    f.empty:SetPoint("CENTER", -(axisW * 0.4), 0)
    f.empty:SetText("Waiting for scan data...")

    function f:Resize(newW, newH)
        width, height = math.max(180, newW), math.max(120, newH)
        self._w, self._h = width, height
        volH = showVol and math.max(22, math.floor(height * 0.22)) or 0
        gapVol = showVol and 6 or 0
        plotBaseY = botPad + volH + gapVol
        plotW = math.max(60, width - leftPad - axisW - 6)
        plotH = math.max(40, height - topPad - plotBaseY)
        self:SetSize(width, height)
        self.title:SetWidth(width - axisW - 14)
        self.ohlc:SetWidth(width - axisW - 14)
        for i = 1, numGrid do
            local frac = (i - 1) / (numGrid - 1)
            local gy = plotBaseY + math.floor(frac * plotH)
            self.gridLines[i]:ClearAllPoints()
            self.gridLines[i]:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", leftPad, gy)
            self.gridLines[i]:SetSize(plotW, 1)
        end
        if self.vDiv then
            self.vDiv:ClearAllPoints()
            self.vDiv:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", leftPad, botPad + volH + 2)
            self.vDiv:SetSize(plotW, 1)
        end
        self.xMid:ClearAllPoints()
        self.xMid:SetPoint("BOTTOM", self, "BOTTOMLEFT", leftPad + plotW * 0.5, 4)
        self.xEnd:ClearAllPoints()
        self.xEnd:SetPoint("BOTTOMRIGHT", -(axisW + 6), 4)
        if self._hasRendered == true then
            self:Render(self._lastEntry, self._lastSt, self._lastTF)
        end
    end

    function f:Render(entry, st, tf)
        tf = tf or "15M"
        self._hasRendered = true
        self._lastEntry, self._lastSt, self._lastTF = entry, st, tf
        for i = 1, maxCandles do
            self.candles[i]:Hide()
            if self.volBars[i] then self.volBars[i]:Hide() end
            if self.volCaps[i] then self.volCaps[i]:Hide() end
            if self.smaLines[i] then self.smaLines[i]:Hide() end
        end
        self.floorLine:Hide(); self.floorTag:Hide()
        self.maxLine:Hide();   self.maxTag:Hide()
        self.sellLine:Hide();  self.sellTag:Hide()
        self.buyLine:Hide();   self.buyTag:Hide()
        self.buyZone:Hide()

        if not entry then
            self.title:SetText("NO SYMBOL")
            self.ohlc:SetText("")
            self.xStart:SetText(""); self.xMid:SetText(""); self.xEnd:SetText("")
            for i = 1, numGrid do self.yLabels[i]:SetText("") end
            self.empty:Show()
            return
        end

        local sym = (entry.name or ("#" .. entry.itemID)):upper()
        local maxPrice, floor = C.ComputeMaxPrice(entry, st)
        local avgSell = C.GetAvgSellPrice(entry.itemID)
        local avgBuy = C.GetAvgBuyPrice(entry.itemID)
        local execMap = C.GetExecutionsForCandles(entry.itemID, tf)
        local showSMA = not (C.db and C.db.ui and C.db.ui.showSMA == false)
        local showMkrs = not (C.db and C.db.ui and C.db.ui.showExecMarkers == false)

        self.title:SetText(string.format("%s  ·  %s  ·  AH", sym, tf))

        local series = C.GetPriceCandles(entry.itemID, tf, maxCandles)
        local candles = series.candles
        local n = #candles
        self.empty:SetShown(n == 0)

        if n == 0 then
            self.ohlc:SetText(U.Colors.textMute .. "Floor " .. (floor > 0 and U.FormatMoneyShort(floor) or "unset") .. "  ·  scanning..." .. U.Colors.endc)
            self.xStart:SetText(""); self.xMid:SetText(""); self.xEnd:SetText("")
            for i = 1, numGrid do self.yLabels[i]:SetText("") end
            return
        end

        local lastC = series.last
        local cCol = (lastC.c >= lastC.o) and U.Colors.hit or U.Colors.lost
        self.ohlc:SetText(string.format("O%s  H%s  L%s  %sC%s%s",
            U.FormatMoneyShort(lastC.o),
            U.FormatMoneyShort(lastC.h),
            U.FormatMoneyShort(lastC.l),
            cCol, U.FormatMoneyShort(lastC.c), U.Colors.endc))

        local minP, maxP = series.minL, series.maxH
        if floor > 0 then minP = math.min(minP, floor); maxP = math.max(maxP, floor) end
        if maxPrice > 0 then minP = math.min(minP, maxPrice); maxP = math.max(maxP, maxPrice) end
        if avgSell > 0 then minP = math.min(minP, avgSell); maxP = math.max(maxP, avgSell) end
        if avgBuy > 0 then minP = math.min(minP, avgBuy); maxP = math.max(maxP, avgBuy) end
        if maxP <= minP then
            local pad = math.max(10, math.floor(math.max(1, maxP) * 0.12))
            minP = math.max(0, minP - pad)
            maxP = maxP + pad
        else
            local pad = math.max(4, math.floor((maxP - minP) * 0.10))
            minP = math.max(0, minP - pad)
            maxP = maxP + pad
        end
        local spanP = math.max(1, maxP - minP)
        local function PriceToY(price)
            return plotBaseY + math.floor(math.max(0, math.min(1, (price - minP) / spanP)) * plotH + 0.5)
        end

        for i = 1, numGrid do
            local frac = (i - 1) / (numGrid - 1)
            self.yLabels[i]:SetText(U.FormatMoneyShort(minP + spanP * frac))
        end

        local tags = {}
        local function AddRef(val, ln, tag, prefix)
            if val and val > 0 then
                local y = PriceToY(val)
                ln:ClearAllPoints()
                ln:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", leftPad, y)
                ln:SetWidth(plotW)
                ln:Show()
                tag.txt:SetText(prefix .. " " .. U.FormatMoneyShort(val))
                tags[#tags + 1] = { frame = tag, y = y }
                return y
            end
            return nil
        end

        local maxY = AddRef(maxPrice, self.maxLine, self.maxTag, "M")
        if maxY and maxY > plotBaseY then
            self.buyZone:ClearAllPoints()
            self.buyZone:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", leftPad, plotBaseY)
            self.buyZone:SetSize(plotW, maxY - plotBaseY)
            self.buyZone:Show()
        end
        AddRef(floor, self.floorLine, self.floorTag, "F")
        AddRef(avgSell, self.sellLine, self.sellTag, "S")
        AddRef(avgBuy, self.buyLine, self.buyTag, "B")

        if #tags > 0 then
            table.sort(tags, function(a, b) return a.y < b.y end)
            local minGap = 13
            local loY, hiY = plotBaseY, plotBaseY + plotH
            for i = 2, #tags do
                if tags[i].y < tags[i - 1].y + minGap then
                    tags[i].y = tags[i - 1].y + minGap
                end
            end
            if tags[#tags].y > hiY then
                tags[#tags].y = hiY
                for i = #tags - 1, 1, -1 do
                    if tags[i].y > tags[i + 1].y - minGap then
                        tags[i].y = math.max(loY, tags[i + 1].y - minGap)
                    end
                end
            end
            for _, t in ipairs(tags) do
                t.frame:ClearAllPoints()
                t.frame:SetPoint("LEFT", self, "BOTTOMLEFT", leftPad + plotW + 2, t.y)
                t.frame:Show()
            end
        end

        local maxVol = 1
        for _, c in ipairs(candles) do
            if (c.v or 0) > maxVol then maxVol = c.v end
        end

        local gap = n > 18 and 1 or 2
        local slotW = math.max(4, math.floor((plotW - gap * (n - 1)) / n))
        local bodyW = math.max(3, math.min(14, slotW))
        local usedW = slotW * n + gap * (n - 1)
        local startX = leftPad + math.floor((plotW - usedW) / 2)

        local smaPts = {}
        for i = 1, n do
            local c = candles[i]
            local exec = execMap[c.t]
            local x = startX + (i - 1) * (slotW + gap)
            local isBull = (c.c >= c.o)
            local col = isBull and U.RGB.hit or U.RGB.lost
            local yH, yL = PriceToY(c.h), PriceToY(c.l)
            local yO, yC = PriceToY(c.o), PriceToY(c.c)
            local bTop, bBot = math.max(yO, yC), math.min(yO, yC)
            local cx = x + math.floor(slotW * 0.5)

            if showSMA then
                local wS = math.max(1, i - 4)
                local sum, cnt = 0, 0
                for j = wS, i do sum = sum + candles[j].c; cnt = cnt + 1 end
                smaPts[i] = { x = cx, y = PriceToY(sum / cnt) }
            end

            local cf = self.candles[i]
            cf._data = { candle = c, tf = tf, floor = floor, maxPrice = maxPrice, avgSell = avgSell, avgBuy = avgBuy, exec = exec, name = entry.name or sym }
            cf:ClearAllPoints()
            cf:SetPoint("BOTTOMLEFT", x, plotBaseY)
            cf:SetSize(slotW, plotH)

            cf.wick:ClearAllPoints()
            cf.wick:SetPoint("BOTTOM", self, "BOTTOMLEFT", cx, yL)
            cf.wick:SetSize(1, math.max(2, yH - yL))
            cf.wick:SetVertexColor(col[1], col[2], col[3], 0.90)

            cf.body:ClearAllPoints()
            cf.body:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", cx - math.floor(bodyW * 0.5), bBot)
            cf.body:SetSize(bodyW, math.max(2, bTop - bBot))
            cf.body:SetVertexColor(col[1], col[2], col[3], 0.96)

            if (c.u or 0) > 0 then
                cf.dipDot:ClearAllPoints()
                cf.dipDot:SetPoint("TOP", self, "BOTTOMLEFT", cx, math.max(plotBaseY + 2, yL - 1))
                cf.dipDot:SetSize(math.min(bodyW, 5), 2)
                cf.dipDot:Show()
            else
                cf.dipDot:Hide()
            end

            if showMkrs and exec and exec.buys > 0 then
                cf.execBuy:ClearAllPoints()
                cf.execBuy:SetPoint("TOP", self, "BOTTOMLEFT", cx, math.max(plotBaseY + 9, yL - 2))
                cf.execBuy:Show()
            else
                cf.execBuy:Hide()
            end
            if showMkrs and exec and exec.sells > 0 then
                cf.execSell:ClearAllPoints()
                cf.execSell:SetPoint("BOTTOM", self, "BOTTOMLEFT", cx, math.min(plotBaseY + plotH - 8, yH + 2))
                cf.execSell:Show()
            else
                cf.execSell:Hide()
            end
            cf:Show()

            if showVol then
                local vh = math.max(2, math.floor(((c.v or 0) / maxVol) * (volH - 4)))
                local vb = self.volBars[i]
                vb:ClearAllPoints()
                vb:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", cx - math.floor(bodyW * 0.5), botPad)
                vb:SetSize(bodyW, vh)
                vb:SetVertexColor(col[1], col[2], col[3], 0.62)
                vb:Show()

                if (c.u or 0) > 0 then
                    local vc = self.volCaps[i]
                    vc:ClearAllPoints()
                    vc:SetPoint("BOTTOMLEFT", vb, "TOPLEFT", 0, 0)
                    vc:SetSize(bodyW, 2)
                    vc:Show()
                end
            end
        end

        if showSMA then
            for i = 1, n - 1 do
                local ln = self.smaLines[i]
                if ln and smaPts[i] and smaPts[i + 1] then
                    ln:SetStartPoint("BOTTOMLEFT", self, smaPts[i].x, smaPts[i].y)
                    ln:SetEndPoint("BOTTOMLEFT", self, smaPts[i + 1].x, smaPts[i + 1].y)
                    ln:Show()
                end
            end
        end

        self.xStart:SetText(U.FormatCandleTime(candles[1].t, tf))
        self.xMid:SetText(n >= 3 and U.FormatCandleTime(candles[math.ceil(n / 2)].t, tf) or "")
        self.xEnd:SetText(U.FormatCandleTime(candles[n].t, tf))
    end

    return f
end

-- Simple horizontal bar/sparkline for ticker rows
function CH.CreateMiniBars(parent, numBars, width, height)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(width, height)
    f.bars = {}
    local gap = 1
    local barW = math.max(2, math.floor((width - gap * (numBars - 1)) / numBars))
    local startX = math.floor((width - (barW * numBars + gap * (numBars - 1))) / 2)
    for i = 1, numBars do
        local tex = f:CreateTexture(nil, "ARTWORK")
        tex:SetTexture("Interface\\Buttons\\WHITE8X8")
        tex:SetPoint("BOTTOMLEFT", startX + (i - 1) * (barW + gap), 0)
        tex:SetSize(barW, 3)
        tex:SetVertexColor(0.20, 0.24, 0.30, 0.7)
        f.bars[i] = tex
    end
    function f:SetHistory(history, dim)
        history = history or {}
        local off = numBars - #history
        for i = 1, numBars do
            local pt = history[i - off]
            local b = self.bars[i]
            if pt then
                local rgb = U.RGB.gray
                if pt.kind == "hit" then rgb = U.RGB.hit
                elseif pt.kind == "near" then rgb = U.RGB.near
                elseif pt.kind == "close" then rgb = U.RGB.close
                elseif pt.kind == "lost" then rgb = U.RGB.lost end
                b:SetHeight(math.max(2, math.floor(height * (pt.height or 0.5))))
                b:SetVertexColor(rgb[1], rgb[2], rgb[3], dim and 0.45 or 0.9)
            else
                b:SetHeight(2)
                b:SetVertexColor(0.16, 0.19, 0.25, 0.45)
            end
        end
    end
    return f
end
