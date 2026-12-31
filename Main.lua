local ADDON_NAME, ns = ...
local U = ns.Util
local C = ns.Config
local E = ns.Engine
local Term = ns.Terminal
local T = ns.Theme

-- Binding labels for Blizzard Keybindings UI
BINDING_HEADER_NPAYED = "NPayed"
BINDING_NAME_NPAYED_ACTION = "Buy Order (Get Price / Confirm)"
BINDING_NAME_NPAYED_RELEASE = "Release Lock / Cancel Order"
BINDING_NAME_NPAYED_TOGGLE = "Toggle NPayed Terminal"
BINDING_NAME_NPAYED_MAIL = "Mailbox Helper (Track & Soft-Interact)"

function NPayed_ActionClick() E.ActionClick() end
function NPayed_ReleaseClick() E.Release() end
function NPayed_ToggleTerminal() Term.Toggle() end
function NPayed_MailClick() E.MailHelperClick() end

-- Compact IBKR crimson brand button attached to AuctionHouseFrame
local ahToggleBtn
local function EnsureAHToggleButton()
    if ahToggleBtn or not AuctionHouseFrame then return end
    local btn = T.CreateButton(AuctionHouseFrame, "NPAYED", 72, 22, "brand")
    -- Position cleanly left of Sweep's button if Sweep is also loaded!
    if SweepEventFrame then
        btn:SetPoint("TOPRIGHT", AuctionHouseFrame, "TOPRIGHT", -112, -4)
    else
        btn:SetPoint("TOPRIGHT", AuctionHouseFrame, "TOPRIGHT", -34, -4)
    end
    btn:SetFrameLevel((AuctionHouseFrame:GetFrameLevel() or 1) + 10)
    btn:SetScript("OnClick", function() Term.Toggle() end)
    ahToggleBtn = btn
end

local eventFrame = CreateFrame("Frame", "NPayedEventFrame")
local EVENTS = {
    "ADDON_LOADED",
    "AUCTION_HOUSE_SHOW",
    "AUCTION_HOUSE_CLOSED",
    "AUCTION_HOUSE_THROTTLED_SYSTEM_READY",
    "AUCTION_HOUSE_THROTTLED_MESSAGE_SENT",
    "AUCTION_HOUSE_THROTTLED_MESSAGE_QUEUED",
    "AUCTION_HOUSE_THROTTLED_MESSAGE_RESPONSE_RECEIVED",
    "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED",
    "COMMODITY_SEARCH_RESULTS_UPDATED",
    "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED",
    "AUCTION_HOUSE_BROWSE_RESULTS_ADDED",
    "COMMODITY_PRICE_UPDATED",
    "COMMODITY_PRICE_UNAVAILABLE",
    "COMMODITY_PURCHASE_SUCCEEDED",
    "COMMODITY_PURCHASE_FAILED",
    "AUCTION_HOUSE_AUCTION_CREATED",
    "AUCTION_HOUSE_SHOW_ERROR",
    "UI_ERROR_MESSAGE",
    "OWNED_AUCTIONS_UPDATED",
    "BAG_UPDATE_DELAYED",
    "PLAYER_SOFT_INTERACT_CHANGED",
    "PLAYER_ENTERING_WORLD",
    "PLAYER_MONEY",
    "PLAYER_LOGOUT",
    "GET_ITEM_INFO_RECEIVED",
}

for _, ev in ipairs(EVENTS) do
    pcall(eventFrame.RegisterEvent, eventFrame, ev)
end

eventFrame:SetScript("OnEvent", function(_, event, arg1, arg2)
    if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
        C.Init()
        E.Init()
        Term.Build():Hide()
        U.Print("loaded. Type " .. U.Colors.blue .. "/np" .. U.Colors.endc .. " or " .. U.Colors.blue .. "/npayed" .. U.Colors.endc .. " to open the terminal.")

    elseif event == "AUCTION_HOUSE_SHOW" then
        EnsureAHToggleButton()
        E.OnAuctionHouseShow()
        if C.db and C.db.ui.autoShowWithAH then Term.Show() end

    elseif event == "AUCTION_HOUSE_CLOSED" then
        E.OnAuctionHouseClosed()
        if C.db and C.db.ui.autoShowWithAH then Term.Hide() end

    elseif event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY"
        or event == "AUCTION_HOUSE_THROTTLED_MESSAGE_SENT"
        or event == "AUCTION_HOUSE_THROTTLED_MESSAGE_QUEUED"
        or event == "AUCTION_HOUSE_THROTTLED_MESSAGE_RESPONSE_RECEIVED"
        or event == "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED" then
        E.OnThrottleUpdate()

    elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
        E.OnCommoditySearchResultsUpdated(arg1)

    elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" then
        E.OnBrowseResultsUpdated()

    elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
        E.OnBrowseResultsAdded(arg1)

    elseif event == "COMMODITY_PRICE_UPDATED" then
        E.OnCommodityPriceUpdated(arg1, arg2)

    elseif event == "COMMODITY_PRICE_UNAVAILABLE" then
        E.OnCommodityPriceUnavailable()

    elseif event == "COMMODITY_PURCHASE_SUCCEEDED" then
        E.OnCommodityPurchaseSucceeded()

    elseif event == "COMMODITY_PURCHASE_FAILED" then
        E.OnCommodityPurchaseFailed(arg1)

    elseif event == "AUCTION_HOUSE_AUCTION_CREATED" then
        E.OnAuctionCreated()

    elseif event == "AUCTION_HOUSE_SHOW_ERROR" then
        E.OnAuctionHouseError()

    elseif event == "UI_ERROR_MESSAGE" then
        E.OnUIErrorMessage(arg1, arg2)

    elseif event == "OWNED_AUCTIONS_UPDATED" then
        E.OnOwnedAuctionsUpdated()

    elseif event == "BAG_UPDATE_DELAYED" then
        E.MarkBagsDirty()

    elseif event == "PLAYER_SOFT_INTERACT_CHANGED" then
        E.OnSoftInteractChanged(arg1, arg2)

    elseif event == "PLAYER_MONEY" or event == "PLAYER_ENTERING_WORLD" then
        if C.db and C.RecordGoldSample() then E.Notify() end
        if event == "PLAYER_ENTERING_WORLD" and C.db and ns.Popups and ns.Popups.RestorePopouts then
            ns.Popups.RestorePopouts()
        end

    elseif event == "PLAYER_LOGOUT" then
        if E.audioMuted then E.SetMuteOtherAudio(false) end

    elseif event == "GET_ITEM_INFO_RECEIVED" then
        if arg1 and arg2 and C.db then
            local entry = C.GetItemEntry(arg1)
            local info = U.GetItemInfoSafe(arg1)
            if info then
                C.LearnKnownItem(arg1, info.name, info.texture)
                if entry then
                    entry.name = info.name
                    entry.icon = info.texture
                    E.Notify()
                end
            end
        end
    end
end)

-- Slash commands: /npayed and /np
SLASH_NPAYED1 = "/npayed"
SLASH_NPAYED2 = "/np"
SlashCmdList["NPAYED"] = function(msg)
    msg = U.Trim(tostring(msg or ""))
    local cmd, rest = msg:match("^(%S+)%s*(.*)$")
    cmd = (cmd or ""):lower()

    if cmd == "" or cmd == "toggle" then Term.Toggle()
    elseif cmd == "show" then Term.Show()
    elseif cmd == "hide" then Term.Hide()
    elseif cmd == "add" and rest ~= "" then
        local entry = C.AddItem(rest)
        if entry then
            E.SelectItem(entry.itemID)
            if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, entry.itemID) end
        end
    elseif cmd == "release" then E.Release()
    elseif cmd == "charts" or cmd == "chart" then Term.Show(); Term.SetTab("charts")
    elseif cmd == "post" then Term.Show(); Term.SetTab("post")
    elseif cmd == "history" or cmd == "ledger" then Term.Show(); Term.SetTab("history")
    elseif cmd == "progress" then Term.Show(); Term.SetTab("progress")
    elseif cmd == "best" then Term.Show(); Term.SetTab("best")
    elseif cmd == "gold" then Term.Show(); Term.SetTab("gold")
    elseif cmd == "tools" then Term.Show(); ns.Popups.ToggleTools(NPayedTerminalFrame)
    elseif cmd == "export" then Term.Show(); ns.Popups.ShowTextModal("Export Watchlist", C.ExportWatchlist(), NPayedTerminalFrame)
    elseif cmd == "import" then
        Term.Show()
        ns.Popups.ShowTextModal("Import Watchlist / SWEEP1 / Auctionator", "", NPayedTerminalFrame, "Import", function(txt)
            local a, sk = C.ImportWatchlist(txt)
            U.Print(string.format("Imported %d item%s (%d skipped).", a, a == 1 and "" or "s", sk))
            E.Notify()
        end)
    elseif cmd == "scale" and rest ~= "" then
        local sc = tonumber(rest)
        if sc and sc >= 0.7 and sc <= 1.4 then
            C.db.ui.scale = sc
            if NPayedTerminalFrame then NPayedTerminalFrame:SetScale(sc) end
            U.Print("UI scale set to " .. string.format("%.2f", sc))
        else U.Print("Usage: /np scale <0.7-1.4>") end
    elseif cmd == "reserve" then
        local val = U.ParseMoneyInput(rest)
        if val and val >= 0 then C.db.defaults.goldReserve = val; U.Print("Gold reserve set to " .. U.FormatMoneyShort(val))
        else U.Print("Gold reserve: " .. U.FormatMoneyShort(C.db.defaults.goldReserve or 0)) end
    elseif cmd == "cap" then
        local val = U.ParseMoneyInput(rest)
        if val and val >= 0 then C.db.defaults.sessionSpendCap = val; U.Print("Session spend cap: " .. (val > 0 and U.FormatMoneyShort(val) or "unlimited"))
        else U.Print("Session spend cap: " .. ((C.db.defaults.sessionSpendCap or 0) > 0 and U.FormatMoneyShort(C.db.defaults.sessionSpendCap) or "unlimited")) end
    elseif cmd == "roi" then
        local v = tonumber(rest)
        if v and v >= 1 and v <= 200 then C.db.defaults.targetMinROI = math.floor(v + 0.5); U.Print("Target min ROI set to " .. C.db.defaults.targetMinROI .. "%")
        else U.Print("Target min ROI: " .. tostring(C.db.defaults.targetMinROI or 20) .. "%") end
    elseif cmd == "scan" then
        local v = tonumber(rest)
        if v and v >= 0.02 and v <= 2.0 then
            C.db.defaults.scanInterval = v
            U.Print(string.format("Scan floor set to %.2fs (paced by AH throttle).", v))
        else
            U.Print(string.format("Scan floor: %.2fs (usage: /np scan <0.02-2.0>)", tonumber(C.db.defaults.scanInterval) or 0.05))
        end
    elseif cmd == "retry" then
        local v = tonumber(rest)
        if v and v >= 0 and v <= 5 then
            C.db.defaults.partialRetryMax = math.floor(v + 0.5)
            U.Print("Partial-qty price-jump retries set to " .. C.db.defaults.partialRetryMax)
        else
            U.Print("Partial-qty retries: " .. tostring(C.db.defaults.partialRetryMax or 2) .. " (usage: /np retry <0-5>)")
        end
    elseif cmd == "batch" then
        local v = tonumber(rest)
        if v and v >= 2 and v <= 50 then
            C.db.defaults.batchMinItems = math.floor(v + 0.5)
            E.SetBatchScan(true)
            U.Print("Batch scan ON (min " .. C.db.defaults.batchMinItems .. " items).")
        else
            local on = E.ToggleBatchScan()
            U.Print("Batch scan (SearchForItemKeys): " .. (on and (U.Colors.hit .. "ON") or (U.Colors.lost .. "OFF")) .. U.Colors.endc
                .. string.format(" (min %d items)", tonumber(C.db.defaults.batchMinItems) or 4))
        end
    elseif cmd == "leave1" or cmd == "bait" then
        local on = not (C.db.defaults.leaveOneBait == true)
        C.db.defaults.leaveOneBait = on
        U.Print("Leave 1 bait unit: " .. (on and (U.Colors.hit .. "ON") or (U.Colors.lost .. "OFF")) .. U.Colors.endc)
        E.Notify()
    elseif cmd == "suggest" then
        local shown = 0
        for _, e in ipairs(C.db.watchlist or {}) do
            if e.enabled then
                local sug = C.ComputeSuggestedMaxPct(e, E.GetItemState(e.itemID))
                if sug then
                    shown = shown + 1
                    U.Print(string.format("%s: %d%% -> %ssug %d%%%s (%s) · %s ROI · %s",
                        e.name, e.maxPct or 75, U.Colors.blue, sug.suggestedPct, U.Colors.endc,
                        U.FormatMoneyShort(sug.suggestedMax), U.FormatPct(sug.estROI, true), sug.reason))
                end
            end
        end
        if shown == 0 then U.Print("No suggestions ready yet — set Floors or scan first.") end
    elseif cmd == "group" and rest ~= "" then
        local gn, tg = rest:match("^(%S+)%s*(.*)$")
        local on = (tg:lower() ~= "off" and tg ~= "0" and tg:lower() ~= "false")
        local n = C.SetGroupEnabled(gn, on); E.Notify()
        U.Print(string.format("Group '%s': %s (%d items)", gn or "", on and "ON" or "OFF", n))
    elseif cmd == "sound" then
        local on = not C.db.defaults.soundOnHit
        C.db.defaults.soundOnHit = on; C.db.defaults.soundOnBuy = on
        U.Print("Alert sounds: " .. (on and (U.Colors.hit .. "ON") or (U.Colors.lost .. "OFF")) .. U.Colors.endc)
    elseif cmd == "mute" then
        local on = not C.db.defaults.muteOtherAudio
        C.db.defaults.muteOtherAudio = on
        if E.ahOpen then E.SetMuteOtherAudio(on) elseif not on and E.audioMuted then E.SetMuteOtherAudio(false) end
        U.Print("Mute other audio at AH: " .. (on and (U.Colors.hit .. "ON") or (U.Colors.lost .. "OFF")) .. U.Colors.endc)
    elseif cmd == "syncsweep" then
        if C.ImportFromSweepDB() then
            if NPayedTerminalFrame and NPayedTerminalFrame.chartsView then
                NPayedTerminalFrame.chartsView.slots = {}
                NPayedTerminalFrame.chartsView._slotsLoaded = false
            end
            E.Notify()
        end
    elseif cmd == "reset" then
        E.ResetSession(); U.Print("Session stats reset.")
    elseif cmd == "autoshow" then
        C.db.ui.autoShowWithAH = not C.db.ui.autoShowWithAH
        U.Print("Auto-show with AH: " .. (C.db.ui.autoShowWithAH and (U.Colors.hit .. "ON") or (U.Colors.lost .. "OFF")) .. U.Colors.endc)
    else
        U.Print("Commands: /np [show|hide|add <item>|charts|post|history|progress|best|gold|tools|export|import|scale|reserve|cap|roi|scan|retry|batch|leave1|suggest|group|sound|mute|release|reset|autoshow]")
    end
end
