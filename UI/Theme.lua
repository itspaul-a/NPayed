local ADDON_NAME, ns = ...
ns.Theme = ns.Theme or {}
local T = ns.Theme
local U = ns.Util

-- Flat modern Interactive Brokers Desktop-inspired 1px hairline styling
T.OUTER_BACKDROP = {
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    edgeSize = 1,
    insets = { left = 1, right = 1, top = 1, bottom = 1 },
}

T.PANEL_BACKDROP = {
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    edgeSize = 1,
    insets = { left = 1, right = 1, top = 1, bottom = 1 },
}

T.ROW_BACKDROP = {
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    edgeSize = 1,
    insets = { left = 0, right = 0, top = 0, bottom = 0 },
}

T.BACKDROP = T.ROW_BACKDROP
T.FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

function T.ApplyOuterFrame(frame)
    if not frame.SetBackdrop then return end
    frame:SetBackdrop(T.OUTER_BACKDROP)
    frame:SetBackdropColor(U.Colors.bg[1], U.Colors.bg[2], U.Colors.bg[3], U.Colors.bg[4])
    frame:SetBackdropBorderColor(U.Colors.border[1], U.Colors.border[2], U.Colors.border[3], 1)
end

function T.ApplyBox(frame, bgColor, borderColor, backdrop)
    if not frame.SetBackdrop then return end
    local bdTable = backdrop or T.ROW_BACKDROP
    if frame._npBackdrop ~= bdTable then
        frame:SetBackdrop(bdTable)
        frame._npBackdrop = bdTable
    end
    local bg = bgColor or U.Colors.panel
    local bd = borderColor or U.Colors.borderSoft
    frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
    frame:SetBackdropBorderColor(bd[1], bd[2], bd[3], bd[4] or 1)
end

function T.ApplyPanel(frame, bgColor, borderColor)
    T.ApplyBox(frame, bgColor or U.Colors.panel, borderColor or U.Colors.border, T.PANEL_BACKDROP)
end

function T.CreateDivider(parent, isVertical, thickness, color)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetTexture("Interface\\Buttons\\WHITE8X8")
    local c = color or U.Colors.borderSoft
    line:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
    if isVertical then
        line:SetWidth(thickness or 1)
    else
        line:SetHeight(thickness or 1)
    end
    return line
end

function T.CreateText(parent, size, color, justifyH, justifyV, flags)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(T.FONT, size or 11, flags or "")
    if color then
        fs:SetTextColor(color[1], color[2], color[3], color[4] or 1)
    else
        fs:SetTextColor(0.91, 0.925, 0.957, 1)
    end
    fs:SetJustifyH(justifyH or "LEFT")
    fs:SetJustifyV(justifyV or "MIDDLE")
    return fs
end

function T.CreateIconSlot(parent, size)
    local slot = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    slot:SetSize(size, size)
    T.ApplyBox(slot, { 0.04, 0.05, 0.07, 1 }, U.Colors.border, T.ROW_BACKDROP)

    local tex = slot:CreateTexture(nil, "ARTWORK")
    tex:SetPoint("TOPLEFT", 1, -1)
    tex:SetPoint("BOTTOMRIGHT", -1, 1)
    tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    slot.icon = tex
    return slot, tex
end

function T.CreateButton(parent, label, width, height, style)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width or 80, height or 22)
    style = style or "default"

    local bg, bd, hoverBg, textCol
    if style == "blue" then
        -- IBKR primary Buy Order blue
        bg      = { 0.102, 0.451, 0.910, 1.00 }
        bd      = { 0.220, 0.560, 1.000, 1.00 }
        hoverBg = { 0.149, 0.510, 0.960, 1.00 }
        textCol = { 0.96, 0.98, 1.00, 1.00 }
    elseif style == "green" then
        -- Trading terminal emerald buy/confirm
        bg      = { 0.000, 0.520, 0.310, 1.00 }
        bd      = { 0.000, 0.784, 0.459, 1.00 }
        hoverBg = { 0.000, 0.640, 0.380, 1.00 }
        textCol = { 0.95, 1.00, 0.97, 1.00 }
    elseif style == "red" then
        -- Trading terminal crimson sell/cancel
        bg      = { 0.560, 0.115, 0.145, 1.00 }
        bd      = { 0.949, 0.212, 0.271, 1.00 }
        hoverBg = { 0.700, 0.145, 0.180, 1.00 }
        textCol = { 1.00, 0.94, 0.94, 1.00 }
    elseif style == "amber" or style == "gold" then
        -- Alert / HIT amber
        bg      = { 0.440, 0.310, 0.070, 1.00 }
        bd      = { 0.960, 0.720, 0.200, 1.00 }
        hoverBg = { 0.560, 0.400, 0.095, 1.00 }
        textCol = { 1.00, 0.94, 0.72, 1.00 }
    elseif style == "brand" then
        -- IBKR crimson logo pill (for AH toggle button)
        bg      = { 0.800, 0.120, 0.150, 1.00 }
        bd      = { 0.950, 0.280, 0.300, 1.00 }
        hoverBg = { 0.900, 0.160, 0.190, 1.00 }
        textCol = { 1.00, 1.00, 1.00, 1.00 }
    elseif style == "busy" then
        bg      = { 0.095, 0.110, 0.145, 1.00 }
        bd      = { 0.157, 0.180, 0.235, 1.00 }
        hoverBg = bg
        textCol = { 0.42, 0.47, 0.56, 1.00 }
    else
        -- Flat slate terminal button
        bg      = { 0.098, 0.114, 0.153, 1.00 }
        bd      = { 0.176, 0.204, 0.267, 1.00 }
        hoverBg = { 0.145, 0.169, 0.224, 1.00 }
        textCol = { 0.84, 0.87, 0.92, 1.00 }
    end

    btn._baseBg = bg
    btn._hoverBg = hoverBg
    btn._baseBd = bd
    btn._textCol = textCol
    T.ApplyBox(btn, bg, bd, T.ROW_BACKDROP)

    local fs = T.CreateText(btn, 10, textCol, "CENTER", "MIDDLE")
    fs:SetPoint("CENTER", 0, 0)
    fs:SetText(label or "")
    btn.label = fs

    btn:SetScript("OnEnter", function(self)
        if self:IsEnabled() then
            self:SetBackdropColor(self._hoverBg[1], self._hoverBg[2], self._hoverBg[3], self._hoverBg[4] or 1)
        end
    end)
    btn:SetScript("OnLeave", function(self)
        self:SetBackdropColor(self._baseBg[1], self._baseBg[2], self._baseBg[3], self._baseBg[4] or 1)
    end)

    function btn:SetStyle(bgC, bdC, hoverC, txtC)
        self._baseBg = bgC
        self._baseBd = bdC
        self._hoverBg = hoverC or bgC
        self._textCol = txtC
        self:SetBackdropColor(bgC[1], bgC[2], bgC[3], bgC[4] or 1)
        self:SetBackdropBorderColor(bdC[1], bdC[2], bdC[3], bdC[4] or 1)
        self.label:SetTextColor(txtC[1], txtC[2], txtC[3], txtC[4] or 1)
    end

    return btn
end

function T.CreateInput(parent, width, height, placeholder)
    local box = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
    box:SetSize(width or 140, height or 22)
    box:SetAutoFocus(false)
    box:SetTextInsets(8, 8, 0, 0)
    box:SetFont(T.FONT, 10, "")
    box:SetTextColor(0.91, 0.925, 0.957, 1)
    T.ApplyBox(box, { 0.118, 0.133, 0.173, 1 }, { 0.180, 0.208, 0.275, 1 }, T.ROW_BACKDROP)

    if placeholder then
        local ph = T.CreateText(box, 10, { 0.44, 0.49, 0.59, 1 }, "LEFT", "MIDDLE")
        ph:SetPoint("LEFT", 8, 0)
        ph:SetText(placeholder)
        box.placeholder = ph
        box:SetScript("OnTextChanged", function(self)
            ph:SetShown((self:GetText() or "") == "")
        end)
    end

    box:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    box:HookScript("OnEditFocusGained", function(self)
        self:SetBackdropBorderColor(U.Colors.borderFocus[1], U.Colors.borderFocus[2], U.Colors.borderFocus[3], 1)
    end)
    box:HookScript("OnEditFocusLost", function(self)
        self:SetBackdropBorderColor(0.180, 0.208, 0.275, 1)
    end)

    return box
end

function T.CreateCheckbox(parent, size)
    size = size or 14
    local cb = CreateFrame("CheckButton", nil, parent, "BackdropTemplate")
    cb:SetSize(size, size)
    T.ApplyBox(cb, { 0.06, 0.075, 0.10, 1 }, { 0.24, 0.28, 0.36, 1 }, T.ROW_BACKDROP)

    local tick = cb:CreateTexture(nil, "OVERLAY")
    tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    tick:SetVertexColor(0.18, 0.56, 1.00, 1)
    tick:SetPoint("TOPLEFT", -2, 2)
    tick:SetPoint("BOTTOMRIGHT", 2, -2)
    cb:SetCheckedTexture(tick)
    return cb
end

function T.CreateToggleButton(parent, label, width, height)
    local btn = T.CreateButton(parent, label, width, height, "default")
    btn.active = false

    function btn:SetActive(on)
        self.active = on and true or false
        if self.active then
            self:SetStyle(
                { 0.086, 0.184, 0.333, 1.00 },
                U.Colors.borderFocus,
                { 0.114, 0.235, 0.420, 1.00 },
                { 0.91, 0.95, 1.00, 1.00 }
            )
        else
            self:SetStyle(
                { 0.078, 0.090, 0.118, 1.00 },
                { 0.145, 0.169, 0.220, 1.00 },
                { 0.122, 0.141, 0.188, 1.00 },
                { 0.58, 0.63, 0.72, 1.00 }
            )
        end
    end

    btn:SetActive(false)
    return btn
end

-- Clean tab button with IBKR-style bottom blue active indicator bar
function T.CreateTabButton(parent, label, width, height)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(width or 68, height or 24)
    local fs = T.CreateText(btn, 10, { 0.56, 0.61, 0.70, 1 }, "CENTER", "MIDDLE")
    fs:SetPoint("CENTER", 0, 1)
    fs:SetText(label or "")
    btn.label = fs

    local bar = btn:CreateTexture(nil, "OVERLAY")
    bar:SetTexture("Interface\\Buttons\\WHITE8X8")
    bar:SetPoint("BOTTOMLEFT", 4, 0)
    bar:SetPoint("BOTTOMRIGHT", -4, 0)
    bar:SetHeight(2)
    bar:SetVertexColor(U.Colors.borderFocus[1], U.Colors.borderFocus[2], U.Colors.borderFocus[3], 1)
    bar:Hide()
    btn.underline = bar

    btn:SetScript("OnEnter", function(self)
        if not self.active then
            self.label:SetTextColor(0.84, 0.88, 0.94, 1)
        end
    end)
    btn:SetScript("OnLeave", function(self)
        if not self.active then
            self.label:SetTextColor(0.56, 0.61, 0.70, 1)
        end
    end)

    function btn:SetActive(on)
        self.active = on and true or false
        self.underline:SetShown(self.active)
        if self.active then
            self.label:SetTextColor(0.96, 0.98, 1.00, 1)
        else
            self.label:SetTextColor(0.56, 0.61, 0.70, 1)
        end
    end

    btn:SetActive(false)
    return btn
end
