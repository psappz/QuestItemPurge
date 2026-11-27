local ADDON, ns = ...
local eventFrame = CreateFrame("Frame")
local buttons = setmetatable({}, { __mode = "k" })
local containers = setmetatable({}, { __mode = "k" })
local classifier, provider, initialized, baganatorConnected
local refreshQueued, rebuildQueued, buildGeneration = false, false, 0
local Refresh, Discover, QueueRefresh, Rebuild
local L = ns.L
local warningTooltips = setmetatable({}, { __mode = "k" })
local tooltipHooks = setmetatable({}, { __mode = "k" })
local tooltipProcessorHooked

local function Message(text)
    DEFAULT_CHAT_FRAME:AddMessage("|cffff4444Quest Item Purge (QIP):|r " .. text)
end
ns.Message = Message

local function Enabled()
    return initialized and QIPDB.enabled ~= false
end
ns.MarkingsEnabled = Enabled

function ns.SetMarkingsEnabled(enabled)
    QIPDB.enabled = enabled == true
    Refresh()
    Message(QIPDB.enabled and (L("Markierungen aktiviert.", "Markings enabled.")) or
        (L("Markierungen deaktiviert.", "Markings disabled.")))
end

function ns.CreateQuestWarning(parent, anchor, size)
    local warning = CreateFrame("Frame", nil, parent)
    warning.qipQuestWarning = true
    warning:EnableMouse(false)
    warning:SetSize(size or 16, size or 16)
    warning:SetPoint("TOPRIGHT", anchor or parent, "TOPRIGHT", -1, -1)
    warning:SetFrameLevel(parent:GetFrameLevel() + 6)
    warning.texture = warning:CreateTexture(nil, "OVERLAY", nil, 7)
    warning.texture:SetAllPoints(warning)
    warning.texture:SetTexture("Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew")
    warning:Hide()
    return warning
end

function ns.UpdateQuestWarning(warning, itemID)
    if not Enabled() then warning:Hide(); return end
    local kind = classifier and classifier:GetSharedQuestWarning(itemID, C_QuestLog.IsQuestFlaggedCompleted)
    if not kind then warning:Hide(); return end
    -- Desaturate before tinting: multiplying the yellow source texture by blue
    -- would otherwise make the triangle dark instead of blue.
    warning.texture:SetDesaturated(kind == "blue")
    if kind == "blue" then warning.texture:SetVertexColor(0.2, 0.65, 1)
    else warning.texture:SetVertexColor(1, 1, 1) end
    warning:SetFrameLevel(warning:GetParent():GetFrameLevel() + 6)
    warning:Show()
end

function ns.AddQuestWarningTooltip(tooltip, itemID)
    if issecretvalue and issecretvalue(itemID) then return end
    if not classifier or not classifier.ready or type(itemID) ~= "number" then return end
    if warningTooltips[tooltip] == itemID then return end
    local status, associations = classifier:Classify(itemID)
    if status == "unrelated" or status == "unknown" or status == "loading" then return end
    if status == "active_material" then
        warningTooltips[tooltip] = itemID
        tooltip:AddLine(" ")
        tooltip:AddLine(L("QIP: Material für eine aktive Quest", "QIP: Material for an active quest"), 0.2, 1, 0.35, true)
        local active = {}
        for questID in pairs(associations or {}) do
            if C_QuestLog.IsOnQuest(questID) then active[#active + 1] = questID end
        end
        table.sort(active)
        for _, questID in ipairs(active) do
            tooltip:AddLine(string.format("%s (%d)", provider.Quest.Get(questID, "name") or (L("Quest", "Quest") .. " " .. questID), questID), 0.6, 1, 0.6, true)
        end
    end
    local completed, total = {}, 0
    for questID in pairs(associations or {}) do
        total = total + 1
        if status == "orphan" and C_QuestLog.IsQuestFlaggedCompleted(questID) then
            completed[#completed + 1] = questID
        end
    end
    local kind, quests = classifier:GetSharedQuestWarning(itemID, C_QuestLog.IsQuestFlaggedCompleted)
    if not kind and #completed == 0 then return end
    warningTooltips[tooltip] = itemID
    if #completed > 0 then
        table.sort(completed)
        tooltip:AddLine(" ")
        tooltip:AddLine(L("Quest Item Purge (QIP): Quest bereits abgegeben – Questitem übrig", "Quest Item Purge (QIP): Quest turned in — leftover quest item"), 1, 0.2, 0.2, true)
        if #completed == total then
            tooltip:AddLine(L("Keine aktive Quest. Alle bekannten zugehörigen Quests sind abgegeben.", "No active quest. All known associated quests have been turned in."), 1, 0.45, 0.35, true)
        else
            tooltip:AddLine(L("Keine aktive Quest. Weitere Questverwendungen siehe unten.", "No active quest. See other quest uses below."), 1, 0.45, 0.35, true)
        end
        local repeatable = false
        for _, questID in ipairs(completed) do
            local name = provider.Quest.Get(questID, "name")
            if type(name) ~= "string" or name == "" then name = L("Quest", "Quest") .. " " .. questID end
            tooltip:AddLine(string.format("%s (%d) — %s", name, questID, L("abgegeben", "turned in")), 1, 0.65, 0.6, true)
            repeatable = repeatable or classifier:IsRepeatableQuest(questID)
        end
        if repeatable then
            tooltip:AddLine(L("Eine abgegebene Quest ist wiederholbar; das Item kann später erneut benötigt werden.", "A turned-in quest is repeatable; this item may be needed again later."), 0.2, 0.65, 1, true)
        end
    end
    if not kind then return end
    local red, green, blue = 1, 0.85, 0.15
    if kind == "blue" then red, green, blue = 0.2, 0.65, 1 end
    tooltip:AddLine(" ")
    tooltip:AddLine(L("Quest Item Purge (QIP): Weitere Quests benötigen dieses Item", "Quest Item Purge (QIP): Other quests need this item"), red, green, blue, true)
    for _, quest in ipairs(quests) do
        local state = quest.active and (L("aktiv", "active")) or (L("noch nicht abgegeben", "not turned in"))
        if quest.repeatable then state = state .. (L(", wiederholbar", ", repeatable")) end
        local name = provider.Quest.Get(quest.id, "name")
        if type(name) ~= "string" or name == "" then name = L("Quest", "Quest") .. " " .. quest.id end
        tooltip:AddLine(string.format("%s (%d) — %s", name, quest.id, state),
            quest.repeatable and 0.2 or 1, quest.repeatable and 0.65 or 0.85, quest.repeatable and 1 or 0.15, true)
    end
end

local function NewBorder(button)
    local border = CreateFrame("Frame", nil, button)
    border:EnableMouse(false)
    border:SetAllPoints(button)
    border:SetFrameLevel(button:GetFrameLevel() + 5)
    border.edges = {}
    for i = 1, 4 do
        local edge = border:CreateTexture(nil, "OVERLAY", nil, 7)
        edge:SetColorTexture(1, 0.08, 0.08, 1)
        border.edges[i] = edge
    end
    local top, bottom, left, right = unpack(border.edges)
    top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT")
    bottom:SetPoint("BOTTOMLEFT"); bottom:SetPoint("BOTTOMRIGHT")
    left:SetPoint("TOPLEFT"); left:SetPoint("BOTTOMLEFT")
    right:SetPoint("TOPRIGHT"); right:SetPoint("BOTTOMRIGHT")
    border:Hide()
    return border
end

local function IsOwnBaganatorView(button)
    local parent = button
    for _ = 1, 14 do
        if not parent then break end
        -- The view stores both keys, including when showing this character's cached bank.
        -- Never compare another character's inventory with the logged-in quest log.
        if parent.lastCharacter ~= nil and parent.liveCharacter ~= nil then
            return parent.lastCharacter == parent.liveCharacter
        end
        parent = parent:GetParent()
    end
    return false
end

local function InitializeWarningTooltips()
    local function Add(tooltip, data)
        if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
        local owner = tooltip.GetOwner and tooltip:GetOwner()
        local record = owner and buttons[owner]
        if record and record.kind == "baganator" and not IsOwnBaganatorView(owner) then return end
        local itemID = data and data.id
        if issecretvalue and issecretvalue(itemID) then return end
        if not itemID and tooltip.GetItem then
            local _, link = tooltip:GetItem()
            if issecretvalue and issecretvalue(link) then return end
            itemID = type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
        end
        ns.AddQuestWarningTooltip(tooltip, itemID)
    end
    local modern = TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and
        Enum.TooltipDataType and type(GameTooltip.GetPrimaryTooltipData) == "function"
    if modern and not tooltipProcessorHooked then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, Add)
        tooltipProcessorHooked = true
    end
    for _, tooltip in pairs({ GameTooltip, ItemRefTooltip }) do
        if not tooltipHooks[tooltip] then
            tooltipHooks[tooltip] = true
            hooksecurefunc(tooltip, "ClearLines", function() warningTooltips[tooltip] = nil end)
            tooltip:HookScript("OnHide", function() warningTooltips[tooltip] = nil end)
            if not modern and tooltip:HasScript("OnTooltipSetItem") then
                tooltip:HookScript("OnTooltipSetItem", Add)
            end
        end
    end
end

local function NativeActive(bag, slot)
    if not C_Container.GetContainerItemQuestInfo then return false end
    local info = C_Container.GetContainerItemQuestInfo(bag, slot)
    if not info then return false end
    -- For starter items isActive=false means "not accepted"; the quest marker alone
    -- is not proof that this item belongs to the current log.
    return info.isActive == true or
        (type(info.questID) == "number" and info.questID > 0 and C_QuestLog.IsOnQuest(info.questID))
end

local function ReadButton(button, record)
    if record.kind == "baganator" then
        if not IsOwnBaganatorView(button) then return nil end
        local info = button.BGR
        if not info then return nil end
        local itemID = info.itemID or tonumber((info.itemLink or ""):match("item:(%d+)"))
        local location = info.itemLocation
        if location and type(location.bagID) == "number" and type(location.slotIndex) == "number" then
            return itemID, NativeActive(location.bagID, location.slotIndex)
        end
        return itemID, false
    end
    local bag, slot
    if record.kind == "bank" then
        bag, slot = button:GetBankTabID(), button:GetContainerSlotID()
    else
        bag, slot = button:GetBagID(), button:GetID()
    end
    if type(bag) ~= "number" or type(slot) ~= "number" or slot <= 0 then return nil end
    local info = C_Container.GetContainerItemInfo(bag, slot)
    return info and info.itemID, info and NativeActive(bag, slot)
end

local function UpdateButton(button)
    local record = buttons[button]
    if not record then return end
    local border = record.border
    if not Enabled() or not classifier or not classifier.ready or not button:IsVisible() then
        border:Hide()
        record.warning:Hide()
        return
    end
    local itemID, nativeActive = ReadButton(button, record)
    ns.UpdateQuestWarning(record.warning, itemID)
    record.warning:SetAlpha(button.BGR and button.BGR.matchesSearch == false and 0.25 or 1)
    local status = itemID and classifier:Classify(itemID)
    local orphan = itemID and not nativeActive and status == "orphan"
    local material = status == "active_material"
    if orphan or material then
        local width = QIPDB.width
        border.edges[1]:SetHeight(width); border.edges[2]:SetHeight(width)
        border.edges[3]:SetWidth(width); border.edges[4]:SetWidth(width)
        for _, edge in ipairs(border.edges) do
            if material then edge:SetColorTexture(0.15, 1, 0.3, 1)
            else edge:SetColorTexture(1, 0.08, 0.08, 1) end
        end
        border:SetFrameLevel(button:GetFrameLevel() + 5)
        border:SetAlpha(button.BGR and button.BGR.matchesSearch == false and 0.25 or 1)
        border:Show()
    else
        border:Hide()
    end
end

local function Attach(button, kind)
    if not button or buttons[button] or InCombatLockdown() then return end
    buttons[button] = { kind = kind, border = NewBorder(button), warning = ns.CreateQuestWarning(button) }
    button:HookScript("OnShow", function() QueueRefresh() end)
    button:HookScript("OnHide", function()
        buttons[button].border:Hide()
        buttons[button].warning:Hide()
    end)
    if kind == "baganator" then
        for _, method in ipairs({ "SetItemDetails", "UpdateTextures", "SetItemFiltered" }) do
            if type(button[method]) == "function" then
                hooksecurefunc(button, method, function()
                    -- Clear immediately on pool reuse; the owning view can update later
                    -- in the same frame, so classify after its update has finished.
                    buttons[button].border:Hide()
                    buttons[button].warning:Hide()
                    QueueRefresh()
                end)
            end
        end
    end
    UpdateButton(button)
end

local function ConnectBaganator()
    local api = Baganator and Baganator.API and Baganator.API.Skins
    if not api or not api.RegisterListener or not api.GetAllFrames then return end
    local function OnRegion(details)
        if details.regionType == "ItemButton" then Attach(details.region, "baganator") end
    end
    if not baganatorConnected then
        api.RegisterListener(OnRegion)
        baganatorConnected = true
    end
    for _, details in ipairs(api.GetAllFrames()) do OnRegion(details) end
end

local function DiscoverContainer(frame, depth)
    if not frame or not frame:IsShown() or depth > 8 then return end
    if type(frame.GetBankTabID) == "function" and type(frame.GetContainerSlotID) == "function" and
        (frame.icon or frame.Icon) then
        Attach(frame, "bank")
    elseif type(frame.GetBagID) == "function" and type(frame.GetID) == "function" and
        (frame.icon or frame.Icon) and not frame.BGR and not frame.SetItemDetails then
        Attach(frame, "blizzard")
    end
    if not containers[frame] and not InCombatLockdown() then
        containers[frame] = true
        for _, method in ipairs({ "UpdateItems", "UpdateItemSlots", "Refresh", "RefreshBankPanel" }) do
            if type(frame[method]) == "function" then hooksecurefunc(frame, method, QueueRefresh) end
        end
        frame:HookScript("OnShow", QueueRefresh)
    end
    if frame.GetChildren then
        for _, child in ipairs({ frame:GetChildren() }) do
            -- Our own overlay has no bag methods and doesn't need to be traversed.
            if not child.edges and not child.qipQuestWarning then DiscoverContainer(child, depth + 1) end
        end
    end
end

Discover = function()
    ConnectBaganator()
    DiscoverContainer(ContainerFrameCombinedBags, 0)
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do DiscoverContainer(_G["ContainerFrame" .. i], 0) end
    DiscoverContainer(BankFrame, 0)
end

Refresh = function()
    refreshQueued = false
    if not initialized then return end
    Discover()
    for button in pairs(buttons) do UpdateButton(button) end
    if ns.RefreshList then ns.RefreshList() end
    for tooltip in pairs(tooltipHooks) do
        if tooltip:IsShown() and type(tooltip.RebuildFromTooltipInfo) == "function" then
            local owner = tooltip:GetOwner()
            if warningTooltips[tooltip] or (owner and buttons[owner]) then tooltip:RebuildFromTooltipInfo() end
        end
    end
end

QueueRefresh = function()
    if refreshQueued then return end
    refreshQueued = true
    C_Timer.After(0.05, Refresh)
end

Rebuild = function()
    rebuildQueued = false
    if not classifier then return end
    buildGeneration = buildGeneration + 1
    local generation = buildGeneration
    classifier:Begin()
    QueueRefresh()
    local function Chunk()
        if generation ~= buildGeneration then return end
        -- Cap both work units and the time slice; never scan the full DB in OnUpdate.
        local start = debugprofilestop()
        for _ = 1, 8 do
            if classifier:Step(10) then QueueRefresh(); return end
            if debugprofilestop() - start >= 3 then break end
        end
        C_Timer.After(0, Chunk)
    end
    C_Timer.After(0, Chunk)
end

local function QueueRebuild()
    if not initialized or rebuildQueued then return end
    rebuildQueued = true
    buildGeneration = buildGeneration + 1
    classifier.ready = false
    QueueRefresh()
    C_Timer.After(0.2, Rebuild)
end

local function Initialize()
    if initialized then return end
    provider = LibQuestieDB
    if not provider or not provider.RequireContract then
        Message(L("QuestieDB fehlt oder ist zu alt.", "QuestieDB is missing or too old."))
        return
    end
    local compatible, reason = provider.RequireContract(4)
    if not compatible then Message(tostring(reason)); return end
    if not C_QuestLog or not C_QuestLog.IsOnQuest or not C_Container then
        Message(L("Dieser Client wird nicht unterstützt (Forever 16001 erforderlich).", "Unsupported client (Forever 16001 required)."))
        return
    end
    QIPDB = type(QIPDB) == "table" and QIPDB or {}
    local settings = QIPDB
    settings.width = math.max(1, math.min(6, tonumber(settings.width) or 2))
    if settings.enabled == nil then settings.enabled = true end
    classifier = ns.NewClassifier(provider, C_QuestLog.IsOnQuest, function(itemID)
        local classID = C_Item and C_Item.GetItemInfoInstant and select(6, C_Item.GetItemInfoInstant(itemID))
        local bindType = C_Item and C_Item.GetItemInfo and select(14, C_Item.GetItemInfo(itemID))
        return classID or nil, bindType or nil
    end)
    ns.classifier, ns.provider = classifier, provider
    initialized = true
    InitializeWarningTooltips()
    ns.InitializeList()

    -- Corrections may be published after login by Questie. Rebuild only after the
    -- burst of changes; all data is read from the composed provider view.
    for _, entity in ipairs({ provider.Quest, provider.Item }) do
        if type(entity.SetOverlay) == "function" then hooksecurefunc(entity, "SetOverlay", QueueRebuild) end
    end
    if type(provider.InvalidateCache) == "function" then
        hooksecurefunc(provider, "InvalidateCache", QueueRebuild)
    end
    for _, name in ipairs({ "OpenBackpack", "OpenAllBags", "ToggleAllBags", "ToggleBag", "OpenBankFrame" }) do
        if type(_G[name]) == "function" then hooksecurefunc(name, QueueRefresh) end
    end
    Discover()
    Rebuild()
end

eventFrame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then Initialize(); return end
    if not initialized then return end
    if event == "ADDON_LOADED" then InitializeWarningTooltips() end
    if event == "BANKFRAME_OPENED" then ns.bankOpen = true end
    if event == "BANKFRAME_CLOSED" or event == "PLAYER_ENTERING_WORLD" then ns.bankOpen = false end
    if event == "QUEST_LOG_UPDATE" or event == "QUEST_ACCEPTED" or
        event == "QUEST_REMOVED" or event == "QUEST_TURNED_IN" or event == "PLAYER_ENTERING_WORLD" or
        event == "GET_ITEM_INFO_RECEIVED" then
        classifier:Invalidate()
    end
    QueueRefresh()
end)
for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "QUEST_LOG_UPDATE", "QUEST_ACCEPTED",
    "QUEST_REMOVED", "QUEST_TURNED_IN", "BAG_UPDATE_DELAYED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
    "PLAYERBANKSLOTS_CHANGED", "GET_ITEM_INFO_RECEIVED", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "ADDON_LOADED" }) do
    eventFrame:RegisterEvent(event)
end

SLASH_QUESTITEMPURGE1 = "/qip"
SLASH_QUESTITEMPURGE2 = "/questitempurge"
SLASH_QUESTITEMPURGE3 = "/fqb"
SLASH_QUESTITEMPURGE4 = "/questborder"
SlashCmdList.QUESTITEMPURGE = function(input)
    local command, argument = (input or ""):match("^%s*(%S*)%s*(.-)%s*$")
    command = command:lower()
    if not initialized then Initialize() end
    if not initialized then return end
    if command == "on" or command == "off" then
        ns.SetMarkingsEnabled(command == "on")
    elseif command == "width" and tonumber(argument) then
        QIPDB.width = math.max(1, math.min(6, tonumber(argument)))
        Refresh()
    elseif command == "refresh" then
        Rebuild()
        Message(L("QuestieDB-Zuordnungen werden neu eingelesen.", "Rebuilding QuestieDB associations."))
    elseif command == "list" then
        ns.ToggleList()
    elseif command == "item" then
        local itemID = tonumber(argument) or tonumber(argument:match("item:(%d+)"))
        if not itemID then Message("/qip item <ID>"); return end
        local status, quests = classifier:Classify(itemID)
        local labels = {
            orphan = L("Keine aktive Quest", "No active quest"), active = L("Aktive Quest", "Active quest"),
            active_material = L("Material für aktive Quest", "Material for an active quest"),
            loading = L("Daten werden geladen", "Loading data"),
            unknown = L("Keine verlässliche Zuordnung", "No reliable association"), unrelated = L("Kein Questbezug", "No quest association"),
        }
        Message(tostring(itemID) .. ": " .. (labels[status] or status))
        local sorted = {}
        for questID in pairs(quests or {}) do sorted[#sorted + 1] = questID end
        table.sort(sorted)
        for _, questID in ipairs(sorted) do
            Message(string.format("%d — %s%s", questID, provider.Quest.Get(questID, "name") or "?",
                C_QuestLog.IsOnQuest(questID) and (L(" (aktiv)", " (active)")) or ""))
        end
    else
        local state = Enabled() and (L("an", "on")) or (L("aus", "off"))
        Message(string.format(L("%s; QuestieDB: %s (%d Quests); Baganator: %s", "%s; QuestieDB: %s (%d quests); Baganator: %s"), state,
            classifier.ready and "OK" or "...", classifier.processed, baganatorConnected and "OK" or "—"))
        Message("/qip list | on | off | refresh | width 1–6 | item <ID>")
    end
end
