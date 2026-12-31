local ADDON_NAME, ns = ...
ns.Util = ns.Util or {}
local U = ns.Util

-- Modern IBKR Desktop-inspired obsidian/charcoal trading terminal palette
U.Colors = {
    bg          = { 0.055, 0.063, 0.082, 0.98 },  -- #0e1015 outer shell
    rail        = { 0.043, 0.051, 0.067, 0.99 },  -- #0b0d11 left icon rail / header
    panel       = { 0.082, 0.094, 0.125, 0.98 },  -- #151820 elevated pane
    panelAlt    = { 0.067, 0.078, 0.102, 0.98 },  -- #11141a recessed card
    panelHit    = { 0.102, 0.145, 0.220, 0.98 },  -- #1a2538 active ticker row
    canvas      = { 0.043, 0.051, 0.067, 0.99 },  -- #0b0d11 chart canvas
    border      = { 0.157, 0.180, 0.235, 1.00 },  -- #282e3c crisp 1px hairline
    borderSoft  = { 0.118, 0.137, 0.180, 0.95 },  -- #1e232e subtle divider
    borderFocus = { 0.129, 0.463, 1.000, 1.00 },  -- #2176ff focused pane blue
    borderGold  = { 0.960, 0.720, 0.200, 1.00 },  -- amber alert / floor reference
    borderRed   = { 0.949, 0.212, 0.271, 1.00 },  -- #f23645 trading red
    borderGreen = { 0.000, 0.784, 0.459, 1.00 },  -- #00c875 trading green
    borderBlue  = { 0.102, 0.451, 0.910, 1.00 },  -- #1a73e8 IBKR primary blue
    borderBrand = { 0.878, 0.137, 0.169, 1.00 },  -- #e0232b IBKR crimson brand

    -- Inline WoW color escapes
    text        = "|cffe8ecf4",   -- crisp cool white
    textDim     = "|cff8a94a8",   -- muted slate
    textMute    = "|cff566074",   -- dim metadata
    title       = "|cffe8ecf4",
    brand       = "|cffe0232b",   -- NP crimson
    blue        = "|cff4d94ff",   -- interactive blue
    gold        = "|cfff5b832",   -- floor / highlight amber
    tag         = "|cff64b5f6",   -- ticker tag
    hit         = "|cff00c875",   -- trading emerald
    near        = "|cfff5b832",   -- amber
    close       = "|cffff9800",   -- orange
    lost        = "|cfff23645",   -- trading crimson
    gone        = "|cffd94b58",
    buy         = "|cff38bdf8",   -- sky-blue order fill
    post        = "|cffa78bfa",   -- violet ask/sell
    endc        = "|r",
}

-- RGB triplets for charts & vector lines
U.RGB = {
    gray    = { 0.34, 0.39, 0.48 },
    grayOff = { 0.18, 0.21, 0.27 },
    hit     = { 0.00, 0.784, 0.459 },  -- #00c875 bull / positive
    near    = { 0.96, 0.72, 0.20 },    -- amber
    close   = { 1.00, 0.56, 0.12 },    -- orange
    lost    = { 0.949, 0.212, 0.271 }, -- #f23645 bear / negative
    blue    = { 0.18, 0.56, 1.00 },    -- #2e8fff intraday line
    buy     = { 0.22, 0.74, 0.97 },    -- #38bdf8 avg buy
    sell    = { 0.65, 0.55, 0.98 },    -- #a78bfa avg sell
    floor   = { 0.96, 0.72, 0.20 },    -- #f5b832 floor line
    max     = { 0.00, 0.784, 0.459 },  -- max buy line
    cap     = { 0.96, 0.72, 0.20 },
    sma     = { 0.88, 0.92, 0.98 },
}

function U.FormatMoney(copper, colored)
    copper = math.floor((tonumber(copper) or 0) + 0.5)
    local neg = copper < 0
    if neg then copper = -copper end

    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    local c = copper % 100

    local parts = {}
    if colored ~= false then
        if g > 0 then
            parts[#parts + 1] = "|cffe8ecf4" .. g .. "|r|cfff5b832g|r"
        end
        if s > 0 or g > 0 then
            parts[#parts + 1] = "|cffe8ecf4" .. s .. "|r|cff9aa4b6s|r"
        end
        if c > 0 or (g == 0 and s == 0) then
            parts[#parts + 1] = "|cffe8ecf4" .. c .. "|r|cffcd8d60c|r"
        end
    else
        if g > 0 then parts[#parts + 1] = g .. "g" end
        if s > 0 or g > 0 then parts[#parts + 1] = s .. "s" end
        if c > 0 or (g == 0 and s == 0) then parts[#parts + 1] = c .. "c" end
    end

    local str = table.concat(parts, "")
    return neg and ("-" .. str) or str
end

function U.FormatMoneyShort(copper)
    copper = math.floor((tonumber(copper) or 0) + 0.5)
    local neg = copper < 0
    if neg then copper = -copper end

    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    local c = copper % 100

    local out
    if g > 0 then
        out = string.format("%dg%02ds", g, s)
    elseif s > 0 then
        out = string.format("%ds%02dc", s, c)
    else
        out = string.format("%dc", c)
    end
    return neg and ("-" .. out) or out
end

function U.FormatGoldAxis(copper)
    copper = math.floor((tonumber(copper) or 0) + 0.5)
    local neg = copper < 0
    if neg then copper = -copper end
    local g = copper / 10000
    local out
    if g >= 1000 then
        out = string.format("%.1fkg", g / 1000)
    elseif g >= 10 then
        out = string.format("%dg", math.floor(g + 0.5))
    elseif g >= 1 then
        out = string.format("%.1fg", g)
    elseif copper >= 100 then
        out = string.format("%ds", math.floor(copper / 100 + 0.5))
    else
        out = copper .. "c"
    end
    return neg and ("-" .. out) or out
end

function U.FormatAge(seconds)
    if not seconds or seconds < 0 then return "-" end
    if seconds < 60 then
        return string.format("%ds", math.floor(seconds))
    elseif seconds < 3600 then
        return string.format("%dm", math.floor(seconds / 60))
    else
        return string.format("%dh", math.floor(seconds / 3600))
    end
end

function U.FormatUptime(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    if seconds < 60 then
        return seconds .. "s"
    elseif seconds < 3600 then
        return math.floor(seconds / 60) .. "m"
    else
        local h = math.floor(seconds / 3600)
        local m = math.floor((seconds % 3600) / 60)
        if m == 0 or h >= 3 then
            return h .. "h"
        end
        return h .. "h" .. m .. "m"
    end
end

function U.FormatPct(ratio, signed)
    if not ratio then return "" end
    local pct = math.floor(ratio * 100 + 0.5)
    if signed then
        if pct > 0 then return "+" .. pct .. "%" end
        return pct .. "%"
    end
    return pct .. "%"
end

function U.Now()
    if GetTime then return GetTime() end
    return os.time()
end

function U.Epoch()
    if time then return time() end
    return os.time()
end

function U.LocalHour(ts)
    ts = ts or U.Epoch()
    if date then
        local ok, t = pcall(date, "*t", ts)
        if ok and type(t) == "table" and type(t.hour) == "number" then
            return t.hour
        end
    end
    return math.floor((ts % 86400) / 3600)
end

-- Returns local weekday 1..7 (1=Sun, 2=Mon, ..., 7=Sat) matching Lua date("*t").wday
function U.LocalWeekday(ts)
    ts = ts or U.Epoch()
    if date then
        local ok, t = pcall(date, "*t", ts)
        if ok and type(t) == "table" and type(t.wday) == "number" then
            return t.wday
        end
    end
    local ok, t = pcall(os.date, "*t", ts)
    if ok and type(t) == "table" and type(t.wday) == "number" then
        return t.wday
    end
    return 1
end

local WEEKDAY_SHORT = { "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" }
local WEEKDAY_FULL = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }

function U.WeekdayShort(wday)
    local d = math.floor(tonumber(wday) or 1)
    return WEEKDAY_SHORT[d] or "Sun"
end

function U.WeekdayName(wday)
    local d = math.floor(tonumber(wday) or 1)
    return WEEKDAY_FULL[d] or "Sunday"
end

function U.DateKey(ts)
    ts = ts or U.Epoch()
    if date then
        local ok, s = pcall(date, "%Y-%m-%d", ts)
        if ok and type(s) == "string" and s ~= "" then
            return s
        end
    end
    return os.date("%Y-%m-%d", ts)
end

function U.FormatClock()
    if date then
        local ok, s = pcall(date, "%H:%M:%S")
        if ok and type(s) == "string" then return s end
    end
    return os.date("%H:%M:%S")
end

function U.FormatHourShort(h)
    h = math.floor(tonumber(h) or 0) % 24
    if h == 0 then return "12a" end
    if h < 12 then return h .. "a" end
    if h == 12 then return "12p" end
    return (h - 12) .. "p"
end

function U.FormatHourRange(h)
    h = math.floor(tonumber(h) or 0) % 24
    return U.FormatHourShort(h) .. "-" .. U.FormatHourShort((h + 1) % 24)
end

function U.FormatDateShort(dateKey)
    local _, m, d = tostring(dateKey or ""):match("^(%d+)%-(%d+)%-(%d+)$")
    if m and d then return tonumber(m) .. "/" .. tonumber(d) end
    return tostring(dateKey or "")
end

function U.FormatCandleTime(ts, tf)
    ts = math.floor(tonumber(ts) or U.Epoch())
    if date then
        local fmt = (tf == "1D") and "%m/%d" or "%H:%M"
        local ok, s = pcall(date, fmt, ts)
        if ok and type(s) == "string" and s ~= "" then return s end
    end
    if tf == "1D" then return U.FormatDateShort(U.DateKey(ts)) end
    local sec = ts % 86400
    return string.format("%02d:%02d", math.floor(sec / 3600), math.floor((sec % 3600) / 60))
end

function U.FormatCandleTimestamp(ts, tf)
    ts = math.floor(tonumber(ts) or U.Epoch())
    if date then
        local fmt = (tf == "1D") and "%Y-%m-%d" or "%m/%d %H:%M"
        local ok, s = pcall(date, fmt, ts)
        if ok and type(s) == "string" and s ~= "" then return s end
    end
    return U.DateKey(ts) .. ((tf == "1D") and "" or (" " .. U.FormatCandleTime(ts, tf)))
end

function U.GetCharacterKey()
    local name = (UnitName and UnitName("player")) or "Unknown"
    local realm = (GetRealmName and GetRealmName()) or "Realm"
    return tostring(realm) .. "-" .. tostring(name)
end

function U.Trim(s)
    if type(s) ~= "string" then return "" end
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

function U.ParseMoneyInput(str)
    str = U.Trim(tostring(str or "")):lower()
    if str == "" then return nil end
    local plain = tonumber(str)
    if plain and plain >= 0 then
        return math.floor(plain + 0.5)
    end
    local total, matched = 0, false
    local g = str:match("([%d%.]+)%s*g")
    local s = str:match("([%d%.]+)%s*s")
    local c = str:match("([%d%.]+)%s*c")
    if g then total = total + tonumber(g) * 10000; matched = true end
    if s then total = total + tonumber(s) * 100; matched = true end
    if c then total = total + tonumber(c); matched = true end
    if matched then
        return math.floor(total + 0.5)
    end
    return nil
end

function U.GetExternalMarketPrice(itemID)
    if Auctionator and Auctionator.API and Auctionator.API.v1 and Auctionator.API.v1.GetAuctionPriceByItemID then
        local ok, price = pcall(Auctionator.API.v1.GetAuctionPriceByItemID, "NPayed", itemID)
        if ok and type(price) == "number" and price > 0 then
            return price, "Auctionator"
        end
    end
    if TSM_API and TSM_API.GetCustomPriceValue and TSM_API.ToItemString then
        local ok, itemString = pcall(TSM_API.ToItemString, "item:" .. tostring(itemID))
        if ok and itemString then
            local ok2, price = pcall(TSM_API.GetCustomPriceValue, "DBMarket", itemString)
            if ok2 and type(price) == "number" and price > 0 then
                return price, "TSM"
            end
        end
    end
    return nil, nil
end

function U.GetItemInfoSafe(itemIDOrLinkOrName)
    if not itemIDOrLinkOrName then return nil end
    local name, link, quality, itemLevel, minLevel, itemType, itemSubType,
          stackCount, equipLoc, texture, sellPrice, classID
    if C_Item and C_Item.GetItemInfo then
        name, link, quality, itemLevel, minLevel, itemType, itemSubType,
        stackCount, equipLoc, texture, sellPrice, classID =
            C_Item.GetItemInfo(itemIDOrLinkOrName)
    elseif GetItemInfo then
        name, link, quality, itemLevel, minLevel, itemType, itemSubType,
        stackCount, equipLoc, texture, sellPrice, classID =
            GetItemInfo(itemIDOrLinkOrName)
    end
    if not name then return nil end
    local id = tonumber(link and link:match("item:(%d+)")) or tonumber(itemIDOrLinkOrName)
    return {
        itemID = id,
        name = name,
        link = link,
        quality = quality or 1,
        stackCount = stackCount or 1,
        texture = texture or "Interface\\Icons\\INV_Misc_QuestionMark",
        sellPrice = sellPrice or 0,
        classID = classID,
        isCommodity = (stackCount and stackCount > 1) or false,
    }
end

function U.ResolveItemID(input)
    if type(input) == "number" then return math.floor(input) end
    local s = U.Trim(tostring(input or ""))
    if s == "" then return nil end
    local fromLink = s:match("item:(%d+)")
    if fromLink then return tonumber(fromLink) end
    local asNum = tonumber(s)
    if asNum and asNum > 0 then return math.floor(asNum) end
    if C_Item and C_Item.GetItemInfoInstant then
        local id = C_Item.GetItemInfoInstant(s)
        if id and id > 0 then return id end
    elseif GetItemInfoInstant then
        local id = GetItemInfoInstant(s)
        if id and id > 0 then return id end
    end
    local info = U.GetItemInfoSafe(s)
    if info and info.itemID then return info.itemID end
    return nil
end

function U.GetKeybindLabel(bindingName)
    if not GetBindingKey then return nil end
    local k1 = GetBindingKey(bindingName)
    if k1 and k1 ~= "" then return k1 end
    return nil
end

function U.Print(msg)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage(U.Colors.brand .. "NP" .. U.Colors.text .. "ayed" .. U.Colors.endc .. " " .. tostring(msg))
    end
end
