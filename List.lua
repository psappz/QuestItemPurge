local _, ns = ...
local L = ns.L
local window, minimapButton
local rows, entries, selected = {}, {}, {}
local pendingDeletion
local RefreshList, UpdateFooter

local function Location(bag, slot)
    return ItemLocation:CreateFromBagAndSlot(bag, slot)
end

local function Key(entry)
    return tostring(entry.bag) .. ":" .. tostring(entry.slot) .. ":" .. tostring(entry.guid or entry.itemID) .. ":" .. tostring(entry.count)
end

local function IsCompletedItem(itemID)
    return ns.classifier and ns.classifier:IsCompletedItem(itemID, C_QuestLog.IsQuestFlaggedCompleted)
end

local function Bags(bank)
    local result = {}
    if bank then
        local first = Enum.BagIndex.CharacterBankTab_1
        local last = Enum.BagIndex.CharacterBankTab_9
        if first and last then
            for bag = first, last do result[#result + 1] = bag end
        end
    else
        for bag = 0, (NUM_TOTAL_BAG_FRAMES or NUM_BAG_SLOTS or 4) do result[#result + 1] = bag end
        if Enum.BagIndex.Keyring and C_ActionBar and C_ActionBar.ShouldShowKeyring() then
            result[#result + 1] = Enum.BagIndex.Keyring
        end
    end
    return result
end

local function Scan(bank)
    local result = {}
    for _, bag in ipairs(Bags(bank)) do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID then
                local location = Location(bag, slot)
                local guid = C_Item.DoesItemExist(location) and C_Item.GetItemGUID(location) or nil
                local quest = C_Container.GetContainerItemQuestInfo(bag, slot)
                local nativeActive = quest and (quest.isActive == true or
                    (quest.questID and quest.questID > 0 and C_QuestLog.IsOnQuest(quest.questID)))
                result[#result + 1] = {
                    bag = bag, slot = slot, itemID = info.itemID, count = info.stackCount or 1,
                    link = info.hyperlink, icon = info.iconFileID, guid = guid, bank = bank, nativeActive = nativeActive,
                    nativeQuestID = quest and quest.questID,
                }
            end
        end
    end
    return result
end

local function Counts()
    local count = 0
    for _, entry in ipairs(entries) do if selected[Key(entry)] then count = count + 1 end end
    return count
end

local function NativeActive(entry)
    if entry.bank and not ns.bankOpen then
        -- A bank snapshot can outlive the quest. Recheck its quest ID against
        -- the current log instead of retaining a stale isActive flag forever.
        local questID = entry.nativeQuestID
        return type(questID) == "number" and questID > 0 and C_QuestLog.IsOnQuest(questID)
    end
    return entry.nativeActive
end

local batch, advanceScheduled
local requestedItems = {}
local lastNotice = L("Auswahl anhaken. Verkaufbare Items bleiben erhalten.", "Check the items to review. Sellable items are kept.")
local UI, C = ns.UI, ns.UI.colors

local function Money(copper)
    copper = math.floor(copper or 0)
    if GetCoinTextureString then return GetCoinTextureString(copper) end
    local gold, silver = math.floor(copper / 10000), math.floor(copper / 100) % 100
    if gold > 0 then return string.format("%d g %d s %d c", gold, silver, copper % 100) end
    if silver > 0 then return string.format("%d s %d c", silver, copper % 100) end
    return string.format("%d c", copper)
end

local function SaleStatus(entry, info)
    local price = C_Item.GetItemInfo and select(11, C_Item.GetItemInfo(entry.link or entry.itemID))
    if type(price) == "number" and price > 0 then return "sellable", price * entry.count end
    if price == 0 or (info and info.hasNoValue == true) then return "unsellable", 0 end
    if not requestedItems[entry.itemID] and C_Item.RequestLoadItemDataByID then
        requestedItems[entry.itemID] = true
        C_Item.RequestLoadItemDataByID(entry.itemID)
    end
    return "unknown"
end

local function QuestNames(entry, completedOnly)
    local _, associations = ns.classifier:Classify(entry.itemID)
    local ids, names = {}, {}
    local unavailable = {}
    for questID in pairs(associations or {}) do
        if not completedOnly or C_QuestLog.IsQuestFlaggedCompleted(questID) then ids[#ids + 1] = questID
        elseif ns.classifier:IsUnavailable(questID, entry.itemID) then
            ids[#ids + 1] = questID
            unavailable[questID] = true
        end
    end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local name = ns.provider.Quest.Get(id, "name")
        if type(name) ~= "string" or name == "" then name = L("Quest", "Quest") .. " " .. id end
        names[#names + 1] = string.format("%s (%d)", name, id) ..
            (unavailable[id] and (" — " .. L("nicht verfügbar", "unavailable")) or "")
    end
    return names
end

-- Leftovers that may still be useful outside quests: listed, but never part of
-- "Select all" and named in the row and in the confirmation.
local function Caution(entry)
    local classID = ns.GetItemCategory and ns.GetItemCategory(entry.itemID)
    if classID == 13 or (Enum.BagIndex.Keyring and entry.bag == Enum.BagIndex.Keyring) then
        return L("Schlüssel – evtl. noch nötig", "Key — may still be needed")
    end
    if C_Item.GetItemSpell and C_Item.GetItemSpell(entry.itemID) then
        return L("Benutzbar – evtl. noch nützlich", "Usable — may still be useful")
    end
    local status, associations = ns.classifier:Classify(entry.itemID)
    if status == "reward" then
        return L("Belohnung – Verwendung unbekannt", "Reward — use unknown")
    end
    if ns.classifier:GetSource(entry.itemID) == "text" then
        return L("Nur über Questtext erkannt", "Matched by quest text only")
    end
    for questID in pairs(associations or {}) do
        -- Learned from the quest log only: repeatability cannot be checked.
        if not ns.provider.Quest.Exists(questID) then
            return L("Quest unbekannt – evtl. wiederholbar", "Unknown quest — may repeat")
        end
    end
end

local function AnyCompleted(itemID)
    local _, associations = ns.classifier:Classify(itemID)
    for questID in pairs(associations or {}) do
        if C_QuestLog.IsQuestFlaggedCompleted(questID) then return true end
    end
    return false
end

local function Notice(text, chat)
    lastNotice = text
    if window and window.notice then window.notice:SetText(text) end
    if chat then ns.Message(text) end
end

local function CancelDeletion()
    local wasRunning = batch ~= nil
    batch, pendingDeletion, advanceScheduled = nil, nil, nil
    StaticPopup_Hide("QIP_DELETE_SELECTED")
    if wasRunning then Notice(L("Durchlauf gestoppt. Die übrigen Gegenstände bleiben erhalten.", "Review stopped. Remaining items are kept.")) end
    if window and window.deleteButton then UpdateFooter() end
end

local function SetSelected(entry, checked)
    local key = Key(entry)
    -- A fresh check never authorizes a previous confirmation or an existing run.
    if checked then selected[key] = selected[key] or {} else selected[key] = nil end
    if pendingDeletion and selected[pendingDeletion.key] ~= pendingDeletion.selection then CancelDeletion() end
end

local function ValidateStack(entry)
    if InCombatLockdown() then return false, L("Im Kampf nicht möglich.", "Unavailable in combat.") end
    if entry.bank and not ns.bankOpen then return false, L("Bitte zuerst die Bank öffnen.", "Open your bank first.") end
    if GetCursorInfo() ~= nil then return false, L("Bitte den Mauszeiger zuerst leeren.", "Clear the cursor first.") end
    if type(entry.guid) ~= "string" or entry.guid == "" or type(C_Item.DeleteItem) ~= "function" then
        return false, L("Dieser Stapel kann nicht sicher gelöscht werden.", "This stack cannot be safely deleted.")
    end
    if not ns.classifier or not ns.classifier.ready then return false, L("Questdaten werden geladen.", "Loading quest data.") end
    ns.classifier:Invalidate()
    if not IsCompletedItem(entry.itemID) then
        return false, L("Queststatus geändert: Der Gegenstand bleibt erhalten.", "Quest status changed: keeping this item.")
    end
    local info = C_Container.GetContainerItemInfo(entry.bag, entry.slot)
    if not info or info.itemID ~= entry.itemID or (info.stackCount or 1) ~= entry.count or info.isLocked then
        return false, L("Der Stapel wurde verändert, verschoben oder ist gesperrt.", "Stack changed, moved or locked.")
    end
    local location = Location(entry.bag, entry.slot)
    if not C_Item.DoesItemExist(location) or C_Item.GetItemGUID(location) ~= entry.guid then
        return false, L("Der angehakte Stapel befindet sich nicht mehr an diesem Platz.", "The checked stack is no longer in this slot.")
    end
    local quest = C_Container.GetContainerItemQuestInfo(entry.bag, entry.slot)
    if quest and (quest.isActive == true or (quest.questID and quest.questID > 0 and C_QuestLog.IsOnQuest(quest.questID))) then
        return false, L("Dieser Gegenstand gehört zu einer aktiven Quest.", "This item belongs to an active quest.")
    end
    -- Check the current client price at BOTH steps. Missing price data never
    -- authorizes deletion; cached bank metadata cannot bypass this guard.
    local sale, price = SaleStatus(entry, info)
    if sale == "sellable" then
        return false, string.format(L("Beim Händler für %s verkaufbar – wird nicht gelöscht.", "Can be sold to a vendor for %s — kept."), Money(price)), sale
    elseif sale == "unknown" then
        return false, L("Verkaufswert noch unbekannt – bleibt bis zur Klärung erhalten.", "Vendor value is not known yet — kept until confirmed."), sale
    end
    return true
end

local AdvanceBatch
local function AdvanceLater(run)
    if batch ~= run or advanceScheduled then return end
    advanceScheduled = run
    C_Timer.After(0.1, function()
        if advanceScheduled ~= run then return end
        advanceScheduled = nil
        if batch == run then AdvanceBatch(run) end
    end)
end

local function RecordSkip(run, request, reason, kind)
    run.skipped = run.skipped + 1
    if kind == "sellable" then run.sellable = run.sellable + 1 end
    if selected[request.key] == request.selection then selected[request.key] = nil end
    if reason then Notice((request.entry.link or (L("Gegenstand", "Item") .. " " .. request.entry.itemID)) .. ": " .. reason, true) end
end

local function DeleteConfirmed(_, request)
    if not request or request ~= pendingDeletion or request.run ~= batch then return end
    local run = batch
    pendingDeletion = nil
    if not window:IsShown() or selected[request.key] ~= request.selection or request.key ~= Key(request.entry) then
        CancelDeletion(); return
    end
    local valid, reason, kind = ValidateStack(request.entry)
    selected[request.key] = nil
    if valid then
        -- The only inventory mutation: one exact GUID, from this user's final
        -- click. Timers only advance to the next question; they never delete.
        local ok, errorText = pcall(C_Item.DeleteItem, request.entry.guid)
        if ok then run.requested = run.requested + 1
        else RecordSkip(run, request, tostring(errorText)) end
    else
        RecordSkip(run, request, reason, kind)
    end
    ns.RefreshList()
    AdvanceLater(run) -- Wait until Blizzard has closed the current popup.
end

local function SkipConfirmed(_, request)
    if not request or request ~= pendingDeletion or request.run ~= batch then return end
    local run = batch
    pendingDeletion = nil
    RecordSkip(run, request)
    ns.RefreshList()
    AdvanceLater(run)
end

local function DismissDeletion(_, request)
    if request and pendingDeletion == request then CancelDeletion() end
end

StaticPopupDialogs.QIP_DELETE_SELECTED = {
    text = L("Angehakten Stapel endgültig löschen?\n\n%s", "Permanently delete this checked stack?\n\n%s"),
    button1 = L("Stapel löschen", "Delete stack"),
    button2 = L("Durchlauf stoppen", "Stop review"), button3 = L("Überspringen", "Skip"),
    OnAccept = DeleteConfirmed, OnAlt = SkipConfirmed,
    OnCancel = DismissDeletion, OnHide = DismissDeletion,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

UpdateFooter = function()
    if not window then return end
    local count = Counts()
    window.deleteButton:SetText(string.format(L("Auswahl löschen (%d)", "Delete selection (%d)"), count))
    window.deleteButton:SetEnabled(count > 0 and not batch and not InCombatLockdown() and
        type(C_Item.DeleteItem) == "function" and ns.classifier and ns.classifier.ready)
    window.stopButton:SetShown(batch ~= nil)
    window.summary:SetText(string.format(L("%d Stapel · %d ausgewählt", "%d stacks · %d selected"), #entries, count))
    if batch then
        window.notice:SetText(string.format(L("Durchlauf: Stapel %d von %d · Jeder Stapel braucht deine Bestätigung.",
            "Review: stack %d of %d · Every stack needs your confirmation."), math.min(batch.index, #batch.requests), #batch.requests))
    else window.notice:SetText(lastNotice) end
end

AdvanceBatch = function(run)
    if batch ~= run or pendingDeletion then return end
    if not window:IsShown() or InCombatLockdown() then CancelDeletion(); return end
    while batch == run do
        run.index = run.index + 1
        local request = run.requests[run.index]
        if not request then
            batch = nil
            Notice(string.format(L("Fertig: %d Löschungen angefordert · %d übersprungen, davon %d beim Händler verkaufbar.",
                "Done: %d deletions requested · %d skipped, including %d sellable at a vendor."), run.requested, run.skipped, run.sellable), true)
            ns.RefreshList()
            return
        end
        if selected[request.key] ~= request.selection then
            RecordSkip(run, request)
        else
            local valid, reason, kind = ValidateStack(request.entry)
            if not valid then RecordSkip(run, request, reason, kind)
            else
                local entry = request.entry
                local details = string.format("%s × %d\n%s %d · %s %d", entry.link or (L("Gegenstand", "Item") .. " " .. entry.itemID), entry.count,
                    entry.bank and L("Bank", "Bank") or L("Tasche", "Bag"), entry.bag, L("Platz", "Slot"), entry.slot)
                local isStarter = next(ns.classifier:GetStartedQuests(entry.itemID)) ~= nil
                if isStarter then
                    details = details .. L("\n\nStartet nur abgegebene, nicht wiederholbare oder für diesen Charakter nicht verfügbare Quests.",
                        "\n\nStarts only turned-in, non-repeatable or unavailable quests.")
                end
                local caution = Caution(entry)
                if caution then details = details .. string.format(L("\n\nAchtung: %s", "\n\nCaution: %s"), caution) end
                if AnyCompleted(entry.itemID) then
                    details = details .. L("\n\nZugehörige bereits abgegebene Quests:\n", "\n\nAssociated turned-in quests:\n")
                else
                    details = details .. L("\n\nFür diesen Charakter nicht verfügbare Quests:\n", "\n\nQuests unavailable to this character:\n")
                end
                details = details .. table.concat(QuestNames(entry, true), "\n")
                local kind, other = ns.classifier:GetSharedQuestWarning(entry.itemID, C_QuestLog.IsQuestFlaggedCompleted)
                if kind then
                    details = details .. L("\n\nWeitere nicht abgegebene Quests:", "\n\nOther unfinished quests:")
                    for _, quest in ipairs(other) do
                        local name = ns.provider.Quest.Get(quest.id, "name") or (L("Quest", "Quest") .. " " .. quest.id)
                        details = details .. "\n" .. name .. (quest.repeatable and L(" (wiederholbar)", " (repeatable)") or "")
                    end
                end
                local _, associations = ns.classifier:Classify(entry.itemID)
                for id in pairs(associations or {}) do
                    if ns.classifier:IsRepeatableQuest(id) then
                        details = details .. L("\n\nWiederholbare Quest: Dieses Item kann erneut benötigt werden.", "\n\nRepeatable quest: this item may be needed again.")
                        break
                    end
                end
                pendingDeletion = request
                if not StaticPopup_Show("QIP_DELETE_SELECTED", details, nil, request) then CancelDeletion() end
                ns.RefreshList()
                return
            end
        end
    end
end

local function RequestDeletion()
    if batch or not window:IsShown() then return end
    local run = {requests = {}, index = 0, requested = 0, skipped = 0, sellable = 0}
    for _, entry in ipairs(entries) do
        if selected[Key(entry)] then
            local snapshot = {}
            for key, value in pairs(entry) do snapshot[key] = value end
            run.requests[#run.requests + 1] = {entry = snapshot, key = Key(entry), selection = selected[Key(entry)], run = run}
        end
    end
    if #run.requests == 0 then return end
    batch = run
    AdvanceBatch(run)
end

local function PaintRow(row)
    local checked = row.entry and selected[Key(row.entry)] ~= nil
    UI.Paint(row, checked and {0.18, 0.145, 0.075, 1} or C.panel, checked and {0.60, 0.48, 0.22, 1} or C.line)
end

-- Compact single-line rows: everything else is in the row tooltip.
local ROW_HEIGHT, ROW_STEP, ROW_WIDTH = 22, 24, 598

local function MakeRow(index)
    local row = UI.Panel(window.content)
    row:SetSize(ROW_WIDTH, ROW_HEIGHT)
    row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_STEP)
    row.check = UI.Check(row)
    row.check:SetSize(14, 14)
    row.check:SetPoint("LEFT", 5, 0)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(18, 18); row.icon:SetPoint("LEFT", 24, 0)
    row.count = UI.Text(row, 8)
    row.count:SetPoint("BOTTOMRIGHT", row.icon, "BOTTOMRIGHT", 1, 0)
    row.warning = ns.CreateQuestWarning(row, row.icon, 10)
    local function Column(x, width, size, color)
        local text = UI.Text(row, size, color)
        text:SetPoint("LEFT", x, 0); text:SetWidth(width); text:SetHeight(ROW_HEIGHT)
        text:SetWordWrap(false); text:SetJustifyV("MIDDLE")
        return text
    end
    row.name = Column(48, 168, 11)
    row.details = Column(220, 94, 9, C.muted)
    row.quest = Column(318, 150, 10, C.gold)
    row.status = Column(472, 102, 10)
    row.value = UI.Text(row, 9, C.muted)  -- shown in the row tooltip
    row.value:Hide()
    row.ignore = UI.Button(row, "×", 16, function()
        if row.entry then ns.ToggleIgnored(row.entry.itemID) end
    end, false, 16, 11)
    row.ignore:SetPoint("RIGHT", -3, 0)
    row.ignore:HookScript("OnEnter", function(button)
        GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L("Ignorieren", "Ignore"), 1, 1, 1)
        GameTooltip:Show()
    end)
    row.ignore:HookScript("OnLeave", function() GameTooltip:Hide() end)
    row.check:SetScript("OnClick", function(check)
        SetSelected(row.entry, check:GetChecked())
        ns.RefreshList()
    end)
    row:EnableMouse(true)
    row:SetScript("OnEnter", function()
        if not row.entry then return end
        row:SetBackdropBorderColor(unpack(C.gold))
        GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink(row.entry.link or ("item:" .. row.entry.itemID))
        ns.AddQuestWarningTooltip(GameTooltip, row.entry.itemID)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(row.details.text or "", 0.67, 0.63, 0.54)
        if row.entry.sale == "sellable" then
            GameTooltip:AddLine(L("QIP: Beim Händler verkaufen – nicht löschen.", "QIP: Sell to a vendor — do not delete."), 0.49, 0.8, 0.52, true)
            GameTooltip:AddLine(L("Wert dieses Stapels: ", "Stack value: ") .. Money(row.entry.value), 0.94, 0.79, 0.43)
        elseif row.entry.sale == "unknown" then
            GameTooltip:AddLine(L("QIP: Verkaufswert noch unbekannt. Löschen bleibt gesperrt.", "QIP: Vendor value not known yet. Deletion remains blocked."), 0.94, 0.79, 0.43, true)
        elseif row.value.text and row.value.text ~= "" then
            GameTooltip:AddLine(row.value.text, 0.94, 0.79, 0.43, true)
        end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() PaintRow(row); GameTooltip:Hide() end)
    rows[index] = row
    return row
end

RefreshList = function(bagEntries, bankEntries)
    entries = {}
    local retained = {}
    for _, list in ipairs({bagEntries, bankEntries}) do
        for _, entry in ipairs(list) do
            if not NativeActive(entry) and IsCompletedItem(entry.itemID) then
                entries[#entries + 1] = entry
                local key = Key(entry)
                if selected[key] then retained[key] = selected[key] end
            end
        end
    end
    selected = retained
    if batch and InCombatLockdown() then CancelDeletion() end
    if pendingDeletion and (selected[pendingDeletion.key] ~= pendingDeletion.selection or
        (pendingDeletion.entry.bank and not ns.bankOpen)) then CancelDeletion() end
    table.sort(entries, function(a, b)
        if a.bank ~= b.bank then return not a.bank end
        if a.bag ~= b.bag then return a.bag < b.bag end
        return a.slot < b.slot
    end)
    local saleCount, saleValue = 0, 0
    for index, entry in ipairs(entries) do
        local row = rows[index] or MakeRow(index)
        row.entry = entry
        local live = (not entry.bank or ns.bankOpen) and C_Container.GetContainerItemInfo(entry.bag, entry.slot) or nil
        entry.sale, entry.value = SaleStatus(entry, live)
        row.icon:SetTexture(entry.icon or 134400)
        row.count:SetText(entry.count > 1 and tostring(entry.count) or "")
        ns.UpdateQuestWarning(row.warning, entry.itemID)
        row.name:SetText(entry.link or (L("Gegenstand", "Item") .. " " .. entry.itemID))
        row.details:SetText(string.format("%s %d · %s %d%s", entry.bank and L("Bank", "Bank") or L("Tasche", "Bag"),
            entry.bag, L("Platz", "Slot"), entry.slot, entry.bank and not ns.bankOpen and L(" · gespeicherter Bankinhalt", " · cached bank contents") or ""))
        local names = QuestNames(entry, true)
        row.quest:SetText((names[1] or "—") .. (#names > 1 and string.format(L(" (+%d weitere)", " (+%d more)"), #names - 1) or ""))
        entry.caution = Caution(entry)
        if entry.sale == "sellable" then
            saleCount, saleValue = saleCount + 1, saleValue + entry.value
            row.status:SetText(L("Beim Händler verkaufen", "Sell to a vendor")); row.status:SetTextColor(unpack(C.green))
            row.value:SetText(Money(entry.value) .. L(" pro Stapel", " per stack"))
        elseif entry.sale == "unknown" then
            row.status:SetText(L("Verkaufswert wird geprüft", "Checking vendor value")); row.status:SetTextColor(unpack(C.muted))
            row.value:SetText(L("Bleibt vorerst erhalten", "Kept until confirmed"))
        elseif entry.caution then
            row.status:SetText(entry.caution); row.status:SetTextColor(1, 0.62, 0.1)
            row.value:SetText(L("Nicht in „Alle wählen“", "Not in “Select all”"))
        else
            local warning = ns.classifier:GetSharedQuestWarning(entry.itemID, C_QuestLog.IsQuestFlaggedCompleted)
            row.status:SetText(warning and L("Weitere Questverwendung", "Other quest uses") or L("Löschen prüfen", "Review for deletion"))
            row.status:SetTextColor(unpack(warning == "blue" and C.blue or C.gold))
            row.value:SetText(entry.bank and not ns.bankOpen and L("Bank zum Löschen öffnen", "Open bank to delete") or L("Einzeln bestätigen", "Confirm individually"))
        end
        row.check:SetChecked(selected[Key(entry)] ~= nil)
        row.check:SetEnabled(true)
        PaintRow(row)
        row:Show()
    end
    for index = #entries + 1, #rows do rows[index]:Hide() end
    window.content:SetHeight(math.max(1, #entries * ROW_STEP))
    window.empty:SetShown(#entries == 0)
    window.empty:SetText(ns.classifier.ready and L("Keine übrigen Questitems aus abgegebenen Quests gefunden.", "No leftover items from turned-in quests found.") or L("QuestieDB wird eingelesen …", "Reading QuestieDB …"))
    window.vendorValue:SetText(saleCount > 0 and Money(saleValue) or "")
    window.vendorLabel:SetText(string.format(L("%d Stapel beim Händler verkaufbar", "%d stacks sellable at a vendor"), saleCount))
    window.vendorLabel:SetShown(saleCount > 0)
    -- The window grows with the list: 3 to 12 visible rows, scrolling beyond.
    window:SetHeight(72 + math.min(12, math.max(3, #entries)) * ROW_STEP + 52)
    window.bankNote:SetText(ns.bankOpen and L("Bank geöffnet · aktueller Inhalt", "Bank open · current contents") or
        (QIPCharacterDB.bankScanned and L("Bank: letzter gespeicherter Besuch · zum Löschen öffnen", "Bank: last saved visit · open to delete") or L("Bank einmal öffnen, um ihren Inhalt zu erfassen.", "Visit your bank once to record its contents.")))
    UpdateFooter()
end

function ns.RefreshList()
    if not QIPCharacterDB then return end
    if ns.bankOpen then
        QIPCharacterDB.bank = Scan(true)
        QIPCharacterDB.bankScanned = true
    end
    if window and window:IsShown() then
        RefreshList(Scan(false), QIPCharacterDB.bank or {})
    end
end

local function CreateWindow()
    window = UI.Panel(UIParent, "QIPWindow", C.background)
    window:SetSize(620, 360); window:SetPoint("CENTER"); window:SetFrameStrata("DIALOG")
    window:SetClampedToScreen(true); window:SetMovable(true); window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    window.TitleText = UI.Text(window, 14, C.gold)
    window.TitleText:SetPoint("TOPLEFT", 12, -10)
    window.TitleText:SetText("Quest Item Purge (QIP)")
    window.summary = UI.Text(window, 10, C.muted)
    window.summary:SetPoint("LEFT", window.TitleText, "RIGHT", 10, -1)
    local close = UI.Button(window, "×", 18, function() window:Hide() end, false, 18, 12)
    close:SetPoint("TOPRIGHT", -8, -7)
    table.insert(UISpecialFrames, "QIPWindow")

    local all = UI.Button(window, L("Alle wählen", "Select all"), 60, function()
        for _, entry in ipairs(entries) do
            if not entry.caution then SetSelected(entry, true) end
        end
        ns.RefreshList()
    end, false, 20, 10)
    all:SetPoint("TOPLEFT", 10, -34)
    local none = UI.Button(window, L("Auswahl leeren", "Clear selection"), 60, function()
        selected = {}; CancelDeletion(); ns.RefreshList()
    end, false, 20, 10)
    none:SetPoint("LEFT", all, "RIGHT", 4, 0)
    local refresh = UI.Button(window, L("Aktualisieren", "Refresh"), 60, function()
        requestedItems = {}; ns.classifier:Invalidate(); ns.RefreshList()
    end, false, 20, 10)
    refresh:SetPoint("LEFT", none, "RIGHT", 4, 0)
    window.vendorValue = UI.Text(window, 10, C.gold)
    window.vendorValue:SetPoint("TOPRIGHT", -12, -39)
    window.vendorLabel = UI.Text(window, 10, C.green)
    window.vendorLabel:SetPoint("RIGHT", window.vendorValue, "LEFT", -6, 0)

    local function Header(text, x)
        local label = UI.Text(window, 8, C.muted)
        label:SetPoint("TOPLEFT", x, -60); label:SetText(text)
    end
    Header(L("GEGENSTAND & LAGERORT", "ITEM & LOCATION"), 58)
    Header(L("ABGEGEBENE QUEST", "TURNED-IN QUEST"), 328)
    Header(L("EMPFEHLUNG", "RECOMMENDATION"), 482)
    local scroll = CreateFrame("ScrollFrame", "QIPListScroll", window, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 10, -72); scroll:SetPoint("BOTTOMRIGHT", -30, 48)
    window.content = CreateFrame("Frame", nil, scroll)
    window.content:SetSize(ROW_WIDTH, 1); scroll:SetScrollChild(window.content)
    window.empty = UI.Text(window, 11, C.muted)
    window.empty:SetPoint("TOP", 0, -120)

    window.notice = UI.Text(window, 10, C.gold)
    window.notice:SetPoint("BOTTOMLEFT", 12, 26); window.notice:SetSize(400, 14)
    window.notice:SetWordWrap(false)
    window.bankNote = UI.Text(window, 9, C.muted)
    window.bankNote:SetPoint("BOTTOMLEFT", 12, 10); window.bankNote:SetSize(400, 12)
    window.bankNote:SetWordWrap(false)
    window.deleteButton = UI.Button(window, L("Auswahl löschen", "Delete selection"), 140, RequestDeletion, true, 24, 10)
    window.deleteButton:SetPoint("BOTTOMRIGHT", -10, 12); window.deleteButton:SetEnabled(false)
    window.stopButton = UI.Button(window, L("Durchlauf stoppen", "Stop review"), 90, CancelDeletion, false, 24, 10)
    window.stopButton:SetPoint("RIGHT", window.deleteButton, "LEFT", -6, 0); window.stopButton:Hide()
    window:SetScript("OnShow", ns.RefreshList)
    window:SetScript("OnHide", CancelDeletion)
    window:Hide()
end

function ns.ToggleList()
    if not window then CreateWindow() end
    window:SetShown(not window:IsShown())
end

function ns.InitializeList()
    QIPCharacterDB = type(QIPCharacterDB) == "table" and QIPCharacterDB or {}
    if minimapButton then return end
    minimapButton = CreateFrame("Button", "QIPMinimapButton", Minimap)
    minimapButton:SetSize(32, 32); minimapButton:SetFrameStrata("MEDIUM"); minimapButton:SetFrameLevel(8)
    minimapButton:RegisterForClicks("LeftButtonUp", "RightButtonUp"); minimapButton:RegisterForDrag("LeftButton")
    local icon = minimapButton:CreateTexture(nil, "BACKGROUND")
    icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_10_Red")
    icon:SetSize(20, 20); icon:SetPoint("CENTER")
    local ring = minimapButton:CreateTexture(nil, "OVERLAY")
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    ring:SetSize(54, 54); ring:SetPoint("TOPLEFT")
    minimapButton:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local function Position()
        local angle = math.rad(QIPDB.minimapAngle or 220)
        local radius = Minimap:GetWidth() / 2 + 8
        minimapButton:ClearAllPoints()
        minimapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
    end
    minimapButton:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            ns.SetMarkingsEnabled(not ns.MarkingsEnabled())
        else
            ns.ToggleList()
        end
    end)
    minimapButton:SetScript("OnDragStart", function(button)
        button:SetScript("OnUpdate", function()
            local x, y = GetCursorPosition()
            local centerX, centerY = Minimap:GetCenter()
            local scale = Minimap:GetEffectiveScale()
            QIPDB.minimapAngle = math.deg(math.atan2(y / scale - centerY, x / scale - centerX))
            Position()
        end)
    end)
    minimapButton:SetScript("OnDragStop", function(button) button:SetScript("OnUpdate", nil) end)
    minimapButton:SetScript("OnEnter", function(button)
        GameTooltip:SetOwner(button, "ANCHOR_LEFT")
        GameTooltip:AddLine("Quest Item Purge (QIP)", 1, 0.3, 0.3)
        GameTooltip:AddLine(L("Linksklick: Liste abgegebener Questitems", "Left-click: list items from turned-in quests"), 1, 1, 1)
        GameTooltip:AddLine(L("Rechtsklick: Markierungen ein/aus", "Right-click: toggle markings"), 1, 1, 1)
        GameTooltip:AddLine(L("Ziehen: Icon verschieben", "Drag: move icon"), 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    minimapButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    Position()
end
