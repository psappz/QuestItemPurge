local ADDON, ns = ...

-- QuestieDB 1.1.12+ hands the library out per addon and contract (contract 6), so it
-- can name the addon that needs an update. The LibQuestieDB global is only read from a
-- QuestieDB older than that. A refused contract leaves this nil; QuestieDB tells the
-- player why.
if GetLibQuestieDB then
    ns.LibQuestieDB = GetLibQuestieDB(6, ADDON)
else
    ns.LibQuestieDB, ns.legacyQuestieDB = _G.LibQuestieDB, true
end
local eventFrame = CreateFrame("Frame")
local buttons = setmetatable({}, { __mode = "k" })
local containers = setmetatable({}, { __mode = "k" })
local classifier, provider, initialized, baganatorConnected
local refreshQueued, rebuildQueued, buildGeneration = false, false, 0
local Refresh, Discover, QueueRefresh, Rebuild, StatusLabel
local L = ns.L
local warningTooltips = setmetatable({}, { __mode = "k" })
local tooltipHooks = setmetatable({}, { __mode = "k" })
local tooltipProcessorHooked
local tooltipItem = setmetatable({}, { __mode = "k" })
local tooltipKey = setmetatable({}, { __mode = "k" })
local questStateDirty = false
local clock = debugprofilestop
-- /qip perf: counts and milliseconds since the last reset.
local perf = { since = 0, refreshes = 0, refreshMs = 0, refreshMax = 0, markers = 0, markerMs = 0,
    tooltips = 0, tooltipMs = 0, rebuilds = 0, invalidations = 0, itemInvalidations = 0, events = {} }
ns.perf = perf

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

-- "[23] Name (1234)" with the level coloured like the quest log.
local function QuestLevelPrefix(questID)
    local level = provider and provider.Quest.Get(questID, "questLevel")
    if type(level) ~= "number" or level <= 0 then return "" end
    local color = GetQuestDifficultyColor and GetQuestDifficultyColor(level)
    if type(color) ~= "table" or not color.r then return "[" .. level .. "] " end
    return string.format("|cff%02x%02x%02x[%d]|r ", color.r * 255, color.g * 255, color.b * 255, level)
end

function ns.AddQuestWarningTooltip(tooltip, itemID)
    if issecretvalue and issecretvalue(itemID) then return end
    if QIPDB and QIPDB.tooltip == false then return end
    if not classifier or not classifier.ready or type(itemID) ~= "number" then return end
    if warningTooltips[tooltip] == itemID then return end
    local status, associations = classifier:Classify(itemID)
    local function QuestLabel(questID)
        local name = provider.Quest.Get(questID, "name")
        if type(name) ~= "string" or name == "" then name = L("Quest", "Quest") .. " " .. questID end
        return QuestLevelPrefix(questID) .. string.format("%s (%d)", name, questID)
    end
    if status == "unknown" and classifier:IsQuestItem(itemID) then
        warningTooltips[tooltip] = itemID
        tooltip:AddLine(L("QIP: Keine Quest zu diesem Questitem bekannt", "QIP: No quest known for this quest item"), 0.6, 0.6, 0.6, true)
        tooltip:AddLine(L("Solche Items dienen oft Dungeons, Beschwörungen oder der Herstellung. QIP schlägt es nicht zum Löschen vor.",
            "Such items often serve dungeons, summonings or crafting. QIP does not suggest deleting it."), 0.6, 0.6, 0.6, true)
        return
    end
    if status == "keep" then
        warningTooltips[tooltip] = itemID
        tooltip:AddLine(" ")
        tooltip:AddLine(L("QIP: Behalten – benutzbarer Gegenstand ohne offene Quest", "QIP: Keep — usable item without an open quest"), 0.2, 0.65, 1, true)
        tooltip:AddLine(L("Kann z. B. einen Boss beschwören, etwas herstellen oder als Werkzeug dienen. QIP schlägt es nicht zum Löschen vor.",
            "It may summon a boss, create an item or serve as a tool. QIP does not suggest deleting it."), 0.55, 0.75, 1, true)
        tooltip:AddLine(L("Benutzen: ", "Use: ") .. classifier:GetUse(itemID), 0.55, 0.75, 1, true)
        local known = {}
        for questID in pairs(associations or {}) do known[#known + 1] = questID end
        table.sort(known)
        for _, questID in ipairs(known) do
            tooltip:AddLine(QuestLabel(questID) .. " — " .. (C_QuestLog.IsQuestFlaggedCompleted(questID) and L("abgegeben", "turned in") or
                classifier:IsUnavailable(questID, itemID) and L("nicht verfügbar", "unavailable") or L("noch offen", "still open")), 0.75, 0.75, 0.75, true)
        end
        return
    end
    if status == "unrelated" or status == "unknown" or status == "loading" then return end
    if status == "ignored" then
        warningTooltips[tooltip] = itemID
        tooltip:AddLine(string.format(L("QIP: ignoriert (/qip ignore %d zum Aufheben)", "QIP: ignored (/qip ignore %d to undo)"), itemID), 0.6, 0.6, 0.6, true)
        return
    end
    if status == "reward" then
        warningTooltips[tooltip] = itemID
        tooltip:AddLine(" ")
        tooltip:AddLine(L("QIP: Questbelohnung ohne bekannte Verwendung", "QIP: Quest reward with no known use"), 0.6, 0.6, 0.6, true)
        local rewards = {}
        for questID in pairs(associations or {}) do rewards[#rewards + 1] = questID end
        table.sort(rewards)
        for _, questID in ipairs(rewards) do
            local done = C_QuestLog.IsQuestFlaggedCompleted(questID)
            tooltip:AddLine(QuestLabel(questID) .. " — " .. (done and L("abgegeben", "turned in") or L("noch offen", "still open")), 0.75, 0.75, 0.75, true)
        end
        return
    end
    if classifier:GetSource(itemID) == "text" then
        warningTooltips[tooltip] = itemID
        tooltip:AddLine(L("QIP: Zuordnung über den Questtext (Itemname)", "QIP: Matched by quest text (item name)"), 0.6, 0.6, 0.6, true)
    end
    if status == "pending" then
        warningTooltips[tooltip] = itemID
        tooltip:AddLine(" ")
        tooltip:AddLine(L("QIP: Quest steht noch aus", "QIP: Quest still ahead"), 1, 0.65, 0.1, true)
        tooltip:AddLine(L("Noch nicht erledigt, für diesen Charakter verfügbar. Kein Rest.", "Not done yet and available to this character. Not a leftover."), 1, 0.8, 0.5, true)
        local ahead = {}
        for questID in pairs(associations or {}) do
            if not classifier:IsUnavailable(questID, itemID) then ahead[#ahead + 1] = questID end
        end
        table.sort(ahead)
        for _, questID in ipairs(ahead) do
            tooltip:AddLine(QuestLabel(questID) .. " — " .. L("noch offen", "still open"), 1, 0.8, 0.5, true)
        end
        return
    end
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
    local completed, unavailable, total = {}, {}, 0
    for questID in pairs(associations or {}) do
        total = total + 1
        if status == "orphan" and C_QuestLog.IsQuestFlaggedCompleted(questID) then
            completed[#completed + 1] = questID
        elseif status == "orphan" and classifier:IsUnavailable(questID, itemID) then
            unavailable[#unavailable + 1] = questID
        end
    end
    local kind, quests = classifier:GetSharedQuestWarning(itemID, C_QuestLog.IsQuestFlaggedCompleted)
    if #completed == 0 and #unavailable > 0 then
        warningTooltips[tooltip] = itemID
        table.sort(unavailable)
        tooltip:AddLine(" ")
        tooltip:AddLine(L("QIP: Zugehörige Quests sind für diesen Charakter nicht verfügbar – Questitem übrig",
            "QIP: Associated quests are unavailable to this character — leftover quest item"), 1, 0.2, 0.2, true)
        for _, questID in ipairs(unavailable) do
            tooltip:AddLine(QuestLabel(questID) .. " — " .. L("nicht verfügbar", "unavailable"), 1, 0.65, 0.6, true)
        end
    end
    if not kind and #completed == 0 then return end
    warningTooltips[tooltip] = itemID
    if #completed > 0 then
        table.sort(completed)
        tooltip:AddLine(" ")
        tooltip:AddLine(L("Quest Item Purge (QIP): Quest bereits abgegeben – Questitem übrig", "Quest Item Purge (QIP): Quest turned in — leftover quest item"), 1, 0.2, 0.2, true)
        if #completed + #unavailable == total then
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
        table.sort(unavailable)
        for _, questID in ipairs(unavailable) do
            tooltip:AddLine(QuestLabel(questID) .. " — " .. L("nicht verfügbar", "unavailable"), 1, 0.65, 0.6, true)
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
        tooltip:AddLine(QuestLevelPrefix(quest.id) .. string.format("%s (%d) — %s", name, quest.id, state),
            quest.repeatable and 0.2 or 1, quest.repeatable and 0.65 or 0.85, quest.repeatable and 1 or 0.15, true)
    end
end

local COLORS = {
    red = { 1, 0.08, 0.08 },
    blue = { 0.2, 0.65, 1 },          -- leftover, but every use is a repeatable or yearly quest
    amber = { 1, 0.62, 0.1, thin = true }, -- quest still ahead for this character
    green = { 0.15, 1, 0.3 },
}

-- Border colour for an item, or nil. Shared by bag buttons and the audit.
function ns.MarkerColor(itemID, nativeActive)
    local status, quests = classifier:Classify(itemID)
    if status == "active_material" then return COLORS.green, "green" end
    if nativeActive then return nil end
    if status == "pending" then return COLORS.amber, "amber" end
    if status == "keep" then return COLORS.blue, "blue" end
    if status ~= "orphan" then return nil end
    for questID in pairs(quests or {}) do
        if not classifier:IsRepeatableQuest(questID) then return COLORS.red, "red" end
    end
    return COLORS.blue, "blue"
end

local function NewBorder(button, anchor)
    local border = CreateFrame("Frame", nil, button)
    border:EnableMouse(false)
    border:SetAllPoints(anchor or button)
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

-- Generic bag addon support -------------------------------------------------
-- Bag addons (Bagnon, AdiBags, BetterBags, ArkInventory, ElvUI, EllesmereUI, LiteBag,
-- Inventorian, ...) have to use Blizzard's secure container item button so that a
-- click can use an item. QIP therefore never asks *which* addon drew a button. It looks
-- for item buttons by their shape, reads bag and slot the way Blizzard's template does,
-- and only marks a button when the live slot really holds the item the button shows.
-- No addon-specific code, nothing to update when one of them changes its internals.
local personalBags
local function PersonalBags()
    if personalBags then return personalBags end
    personalBags = {}
    local index = Enum and Enum.BagIndex
    if type(index) == "table" then
        for name, id in pairs(index) do
            if type(name) == "string" and type(id) == "number" and (name:match("^Backpack") or
                name:match("^Bag_%d") or name:match("^ReagentBag") or name == "Keyring" or name == "Bank" or
                name:match("^BankBag_%d") or name:match("^CharacterBankTab_%d")) then
                personalBags[id] = true
            end
        end
    end
    for id = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do personalBags[id] = true end
    if type(KEYRING_CONTAINER) == "number" then personalBags[KEYRING_CONTAINER] = true end
    if type(BANK_CONTAINER) == "number" then personalBags[BANK_CONTAINER] = true end
    -- Account/warband and guild banks are not personal inventory and are never added.
    return personalBags
end

local function IconOf(button)
    local icon = button.icon or button.Icon or button.IconTexture
    if not icon and type(button.GetName) == "function" then
        local name = button:GetName()
        icon = name and _G[name .. "IconTexture"]
    end
    if type(icon) == "table" and type(icon.SetTexture) == "function" then return icon end
end

local function NumberField(object, ...)
    for i = 1, select("#", ...) do
        local value = object[select(i, ...)]
        if type(value) == "number" then return value end
    end
end

-- The item the button itself claims to show, when it exposes one (e.g. Bagnon's
-- info.id). A mismatch with the live slot means a cached or foreign view.
local function ClaimedItemID(button)
    local info = type(button.info) == "table" and button.info
    local id = (info and (NumberField(info, "id", "itemID"))) or NumberField(button, "itemID", "itemId")
    if id then return id end
    local link = (info and info.link) or button.itemLink or button.link
    if type(link) == "string" then return tonumber(link:match("item:(%d+)")) end
end

-- Views of other characters: Bagnon/Inventorian expose IsCached(), Baganator-style
-- views keep lastCharacter/liveCharacter on an ancestor. Unknown views pass.
local Accessible
local function ForeignView(button)
    if type(button.IsCached) == "function" and button:IsCached() then return true end
    local parent = button
    for _ = 1, 14 do
        -- An unreadable ancestor proves nothing about ownership: treat it as foreign.
        if not Accessible(parent) then return true end
        if parent.lastCharacter ~= nil and parent.liveCharacter ~= nil then
            return parent.lastCharacter ~= parent.liveCharacter
        end
        if type(parent.GetParent) ~= "function" then return false end
        parent = parent:GetParent()
        if parent == nil then return false end
    end
    return false
end

local function ResolveSlot(button)
    local bag
    if type(button.GetBagID) == "function" then
        local value = button:GetBagID()
        if type(value) == "number" then bag = value end
    end
    bag = bag or NumberField(button, "bagID", "bagId", "bag")
    if not bag then
        local parent = button:GetParent()
        if parent and type(parent.GetID) == "function" then bag = parent:GetID() end
    end
    local slot = NumberField(button, "slotIndex", "slotID", "slotId", "slot")
    if not slot and type(button.GetID) == "function" then slot = button:GetID() end
    return bag, slot
end

-- Returns bag, slot and the live container info only if the button provably shows
-- this character's item in that slot.
local function VerifyGeneric(button)
    if ForeignView(button) then return nil end
    local bag, slot = ResolveSlot(button)
    if type(bag) ~= "number" or type(slot) ~= "number" or slot < 1 or not PersonalBags()[bag] then return nil end
    local info = C_Container.GetContainerItemInfo(bag, slot)
    if not info or type(info.itemID) ~= "number" then return nil end
    local claimed = ClaimedItemID(button)
    if claimed then
        if claimed == info.itemID then return bag, slot, info end
        return nil
    end
    local icon = IconOf(button)
    local texture = icon and type(icon.GetTexture) == "function" and icon:GetTexture()
    if issecretvalue and issecretvalue(texture) then return nil end
    if texture ~= nil and info.iconFileID ~= nil and
        (texture == info.iconFileID or tostring(texture) == tostring(info.iconFileID)) then
        return bag, slot, info
    end
    return nil
end

-- Frames of other UI code can be forbidden or restricted to a secure context;
-- calling other methods on them from addon code raises an error. These two
-- checks are allowed on any frame, so look before touching it (no pcall).
Accessible = function(frame)
    if type(frame) ~= "table" then return false end
    if type(frame.CanBeAccessedInContext) == "function" and not frame:CanBeAccessedInContext() then return false end
    if type(frame.IsForbidden) == "function" and frame:IsForbidden() then return false end
    return true
end

local function CandidateCheck(frame)
    if type(frame.IsObjectType) ~= "function" or not frame:IsObjectType("Button") then return false end
    -- Baganator buttons are handled through its public skin API while it is connected.
    if baganatorConnected and (frame.BGR ~= nil or type(frame.SetItemDetails) == "function") then return false end
    if frame.qipQuestWarning or not IconOf(frame) then return false end
    return type(frame.GetBagID) == "function" or NumberField(frame, "bagID", "bagId", "bag") ~= nil
end

local function IsGenericCandidate(frame)
    if frame == nil or buttons[frame] or not Accessible(frame) then return false end
    return CandidateCheck(frame) == true
end

local function IsFaded(button)
    if button.BGR and button.BGR.matchesSearch == false then return true end
    if button.matchesSearch == false then return true end
    local overlay = button.searchOverlay or button.SearchOverlay
    return type(overlay) == "table" and type(overlay.IsShown) == "function" and overlay:IsShown() or false
end

-- What the QIP tooltip lines of an item depend on; compared before rebuilding a shown tooltip.
function ns.TooltipKey(itemID)
    if not classifier then return "none" end
    local status, quests = classifier:Classify(itemID)
    local done = 0
    for questID in pairs(quests or {}) do
        if C_QuestLog.IsQuestFlaggedCompleted(questID) then done = done + 1 end
    end
    local kind = classifier:GetSharedQuestWarning(itemID, C_QuestLog.IsQuestFlaggedCompleted)
    return string.format("%s:%s:%d:%s", tostring(status), tostring(kind), done, tostring(Enabled()))
end

local function InitializeWarningTooltips()
    local function Add(tooltip, data)
        if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
        local owner = tooltip.GetOwner and tooltip:GetOwner()
        local record = owner and buttons[owner]
        if record and record.kind == "baganator" and not IsOwnBaganatorView(owner) then return end
        if record and record.kind == "generic" and ForeignView(owner) then return end
        local itemID = data and data.id
        if issecretvalue and issecretvalue(itemID) then return end
        if not itemID and tooltip.GetItem then
            local _, link = tooltip:GetItem()
            if issecretvalue and issecretvalue(link) then return end
            itemID = type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
        end
        local start = clock()
        -- Remember what the lines were built from: a refresh rebuilds the tooltip only if that changed.
        tooltipItem[tooltip] = type(itemID) == "number" and itemID or nil
        tooltipKey[tooltip] = tooltipItem[tooltip] and ns.TooltipKey(itemID)
        ns.AddQuestWarningTooltip(tooltip, itemID)
        perf.tooltips = perf.tooltips + 1
        perf.tooltipMs = perf.tooltipMs + clock() - start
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
            tooltip:HookScript("OnHide", function()
                warningTooltips[tooltip], tooltipItem[tooltip], tooltipKey[tooltip] = nil, nil, nil
            end)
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
    if classifier and ((type(info.questID) == "number" and info.questID > 0) or info.isQuestItem == true) then
        local item = C_Container.GetContainerItemInfo(bag, slot)
        if item and item.itemID then
            if info.isQuestItem == true then classifier:LearnClientQuestItem(item.itemID) end
            if type(info.questID) == "number" and info.questID > 0 then classifier:LearnClientStarter(item.itemID, info.questID) end
        end
    end
    -- For starter items isActive=false means "not accepted"; the quest marker alone
    -- is not proof that this item belongs to the current log.
    return info.isActive == true or
        (type(info.questID) == "number" and info.questID > 0 and C_QuestLog.IsOnQuest(info.questID))
end

local function ReadButton(button, record)
    if record.kind == "generic" then
        local bag, slot, info = VerifyGeneric(button)
        record.bag, record.slot, record.verified = bag, slot, info ~= nil
        if not info then return nil end
        return info.itemID, NativeActive(bag, slot)
    end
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
        record.unknown:Hide()
        return
    end
    local itemID, nativeActive = ReadButton(button, record)
    record.itemID = itemID
    -- Grey "?": a quest item QIP could not connect to any quest.
    local itemStatus = itemID and classifier:Classify(itemID)
    record.unknown:SetShown(itemID ~= nil and not nativeActive and
        ((itemStatus == "unknown" and classifier:IsQuestItem(itemID)) or itemStatus == "reward"))
    ns.UpdateQuestWarning(record.warning, itemID)
    local faded = IsFaded(button)
    record.warning:SetAlpha(faded and 0.25 or 1)
    local color = itemID and ns.MarkerColor(itemID, nativeActive)
    if color then
        local width = color.thin and 1 or QIPDB.width
        border.edges[1]:SetHeight(width); border.edges[2]:SetHeight(width)
        border.edges[3]:SetWidth(width); border.edges[4]:SetWidth(width)
        for _, edge in ipairs(border.edges) do edge:SetColorTexture(color[1], color[2], color[3], 1) end
        border:SetFrameLevel(button:GetFrameLevel() + 5)
        border:SetAlpha(faded and 0.25 or 1)
        border:Show()
    else
        border:Hide()
    end
end

local pendingButtons = setmetatable({}, { __mode = "k" })
local dirtyButtons, markersQueued = setmetatable({}, { __mode = "k" }), false

-- Light update for buttons whose icon changed; avoids a full refresh per bag update.
local function QueueMarkerUpdate(button)
    dirtyButtons[button] = true
    if markersQueued then return end
    markersQueued = true
    C_Timer.After(0.05, function()
        markersQueued = false
        local start = clock()
        for dirty in pairs(dirtyButtons) do
            dirtyButtons[dirty] = nil
            UpdateButton(dirty)
            perf.markers = perf.markers + 1
        end
        perf.markerMs = perf.markerMs + clock() - start
    end)
end

local function HideMarkers(record)
    record.border:Hide()
    record.warning:Hide()
    record.unknown:Hide()
end

local function NewUnknownMark(button, anchor)
    local mark = CreateFrame("Frame", nil, button)
    mark.qipQuestWarning = true
    mark:EnableMouse(false)
    mark:SetSize(14, 14)
    mark:SetPoint("TOPLEFT", anchor or button, "TOPLEFT", 2, -1)
    mark:SetFrameLevel(button:GetFrameLevel() + 6)
    mark.text = mark:CreateFontString(nil, "OVERLAY")
    mark.text:SetFont("Fonts\\FRIZQT__.TTF", 12, "OUTLINE")
    mark.text:SetPoint("TOPLEFT")
    mark.text:SetText("?")
    mark.text:SetTextColor(0.75, 0.75, 0.75)
    mark:Hide()
    return mark
end

local function HookBaganatorButton(button)
    for _, method in ipairs({ "SetItemDetails", "UpdateTextures", "SetItemFiltered" }) do
        if type(button[method]) == "function" then
            hooksecurefunc(button, method, function()
                -- Clear immediately on pool reuse; the owning view can update later
                -- in the same frame, so classify after its update has finished.
                HideMarkers(buttons[button])
                QueueMarkerUpdate(button)
            end)
        end
    end
end

local function Attach(button, kind)
    if not button then return end
    local existing = buttons[button]
    if existing then
        -- A Baganator button found by the generic scan first is handed over to the API path.
        if existing.kind == "generic" and kind == "baganator" then
            existing.kind = kind
            HookBaganatorButton(button)
        end
        return
    end
    if InCombatLockdown() then pendingButtons[button] = kind; return end
    pendingButtons[button] = nil
    local anchor = kind == "generic" and IconOf(button) or nil
    buttons[button] = { kind = kind, border = NewBorder(button, anchor), warning = ns.CreateQuestWarning(button, anchor),
        unknown = NewUnknownMark(button, anchor) }
    button:HookScript("OnShow", function() QueueMarkerUpdate(button) end)
    button:HookScript("OnHide", function() HideMarkers(buttons[button]) end)
    if kind == "generic" then
        -- Every bag addon finally sets the icon texture, whatever its own update path is.
        local icon = IconOf(button)
        if icon then
            hooksecurefunc(icon, "SetTexture", function()
                HideMarkers(buttons[button])
                QueueMarkerUpdate(button)
            end)
        end
    end
    if kind == "baganator" then
        HookBaganatorButton(button)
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

-- Frames are enumerated in creation order and never destroyed, so each scan only
-- continues after the last frame seen: the first scan is spread over several
-- frames with a small time budget, later scans only look at newly created frames.
local scanLast, scanRunning
local function ScanForItemButtons()
    if scanRunning or type(EnumerateFrames) ~= "function" then return end
    scanRunning = true
    local found = false
    -- Returns true when more frames remain for the next chunk.
    local function Step()
        local start, count = debugprofilestop(), 0
        local frame = EnumerateFrames(scanLast)
        while frame do
            -- Remember the frame first: a frame that fails is skipped next time.
            scanLast = frame
            if IsGenericCandidate(frame) then Attach(frame, "generic"); found = true end
            count = count + 1
            if count % 250 == 0 and debugprofilestop() - start >= 2 then return true end
            frame = EnumerateFrames(frame)
        end
        return false
    end
    local function Chunk()
        -- The one deliberate pcall of the scan: foreign frames are outside our
        -- control, and a failing chunk must never block scanning for the session.
        local ok, more = pcall(Step)
        if ok and more then
            C_Timer.After(0, Chunk)
            return
        end
        -- Finished or failed: never leave the scan blocked for the session.
        scanRunning = false
        if found then QueueRefresh() end
    end
    Chunk()
end

Discover = function()
    ConnectBaganator()
    if not InCombatLockdown() then
        for button, kind in pairs(pendingButtons) do Attach(button, kind) end
    end
    DiscoverContainer(ContainerFrameCombinedBags, 0)
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do DiscoverContainer(_G["ContainerFrame" .. i], 0) end
    DiscoverContainer(BankFrame, 0)
    ScanForItemButtons()
end

local ApplyQuestState
Refresh = function()
    refreshQueued = false
    if not initialized then return end
    local start = clock()
    -- Quest events come in bursts; their effects are applied once per refresh.
    if questStateDirty then ApplyQuestState() end
    Discover()
    for button in pairs(buttons) do UpdateButton(button) end
    if ns.RefreshList then ns.RefreshList() end
    -- Rebuilding a tooltip can request item data and so trigger new events: only
    -- rebuild when what its QIP lines show has actually changed.
    for tooltip in pairs(tooltipHooks) do
        local itemID = tooltipItem[tooltip]
        if itemID and tooltip:IsShown() and type(tooltip.RebuildFromTooltipInfo) == "function" and
            ns.TooltipKey(itemID) ~= tooltipKey[tooltip] then
            perf.rebuilds = perf.rebuilds + 1
            tooltip:RebuildFromTooltipInfo()
        end
    end
    local elapsed = clock() - start
    perf.refreshes = perf.refreshes + 1
    perf.refreshMs = perf.refreshMs + elapsed
    if elapsed > perf.refreshMax then perf.refreshMax = elapsed end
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

-- Item names of the objectives in the client's own quest log ("Name: 2/10").
local objectiveNames = {}
local function ObjectiveItemName(text)
    if type(text) ~= "string" then return nil end
    local name = text:match("^%s*(.-)%s*:%s*%d+%s*/%s*%d+%s*$") or text:match("^%s*%d+%s*/%s*%d+%s+(.-)%s*$")
    return name ~= "" and name or nil
end
local function RebuildObjectives()
    objectiveNames = {}
    if not (C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo and C_QuestLog.GetQuestObjectives) then return end
    for index = 1, C_QuestLog.GetNumQuestLogEntries() or 0 do
        local info = C_QuestLog.GetInfo(index)
        if info and not info.isHeader and type(info.questID) == "number" and info.questID > 0 then
            for _, objective in ipairs(C_QuestLog.GetQuestObjectives(info.questID) or {}) do
                local name = objective.type == "item" and ObjectiveItemName(objective.text)
                if name then objectiveNames[name] = info.questID end
            end
        end
    end
end
local function ClientNeeds(itemID)
    if not next(objectiveNames) then return nil end
    local name = C_Item.GetItemInfo and C_Item.GetItemInfo(itemID)
    if issecretvalue and issecretvalue(name) then return nil end
    return type(name) == "string" and objectiveNames[name] or nil
end

-- Race bits per faction (QuestieDB requiredRaces): Horde = Orc, Undead, Tauren,
-- Troll; Alliance = Human, Dwarf, Night Elf, Gnome.
local FACTION_RACES = { Horde = 2 + 16 + 32 + 128, Alliance = 1 + 4 + 8 + 64 }

local function UpdateCharacter()
    if not classifier then return end
    local raceID = UnitRace and select(3, UnitRace("player"))
    local classID = UnitClass and select(3, UnitClass("player"))
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    classifier:SetCharacter(raceID, classID, UnitLevel and UnitLevel("player"), FACTION_RACES[faction])
end

-- While a quest is in the log, remember which bag item its objectives name, so
-- the item is still recognised after turn-in (also for quests QuestieDB lacks).
local function LearnFromBags()
    if not next(objectiveNames) or not QIPDB then return end
    for bag = 0, (NUM_TOTAL_BAG_FRAMES or NUM_BAG_SLOTS or 4) do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local questID = info and ClientNeeds(info.itemID)
            if questID then
                local known = QIPDB.learned[info.itemID]
                if not known then known = {}; QIPDB.learned[info.itemID] = known end
                if not known[questID] then known[questID] = true; classifier:InvalidateItem(info.itemID) end
            end
        end
    end
end

ApplyQuestState = function()
    questStateDirty = false
    RebuildObjectives()
    classifier:Invalidate()
    perf.invalidations = perf.invalidations + 1
    LearnFromBags()
end

local function Initialize()
    if initialized then return end
    provider = ns.LibQuestieDB
    if not provider then
        -- Refused by GetLibQuestieDB: QuestieDB has already told the player.
        if not ns.legacyQuestieDB then return end
        Message(L("QuestieDB fehlt oder ist zu alt.", "QuestieDB is missing or too old."))
        return
    end
    if ns.legacyQuestieDB then
        -- Only a QuestieDB from before GetLibQuestieDB needs the separate contract check.
        if not provider.RequireContract then
            Message(L("QuestieDB fehlt oder ist zu alt.", "QuestieDB is missing or too old."))
            return
        end
        local compatible, reason = provider.RequireContract(4)
        if not compatible then Message(tostring(reason)); return end
    end
    if not C_QuestLog or not C_QuestLog.IsOnQuest or not C_Container then
        Message(L("Dieser Client wird nicht unterstützt (Forever 16001 erforderlich).", "Unsupported client (Forever 16001 required)."))
        return
    end
    QIPDB = type(QIPDB) == "table" and QIPDB or {}
    local settings = QIPDB
    settings.width = math.max(1, math.min(6, tonumber(settings.width) or 2))
    if settings.enabled == nil then settings.enabled = true end
    -- classID, bindType, subclassID, sellPrice, isCraftingReagent (nil while unknown).
    ns.GetItemCategory = function(itemID)
        local classID, subclassID
        if C_Item and C_Item.GetItemInfoInstant then
            local _
            _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(itemID)
        end
        local sellPrice, bindType, craftingReagent
        if C_Item and C_Item.GetItemInfo then
            local name, _
            name, _, _, _, _, _, _, _, _, _, sellPrice, _, _, bindType, _, _, craftingReagent = C_Item.GetItemInfo(itemID)
            if name == nil then sellPrice, bindType, craftingReagent = nil, nil, nil end
        end
        if issecretvalue and (issecretvalue(classID) or issecretvalue(sellPrice)) then return nil end
        return classID or nil, bindType or nil, subclassID or nil, sellPrice, craftingReagent
    end
    classifier = ns.NewClassifier(provider, C_QuestLog.IsOnQuest, ns.GetItemCategory, C_QuestLog.IsQuestFlaggedCompleted)
    ns.classifier, ns.provider = classifier, provider
    settings.ignore = type(settings.ignore) == "table" and settings.ignore or {}
    settings.learned = type(settings.learned) == "table" and settings.learned or {}
    classifier:SetIgnored(settings.ignore)
    classifier:SetItemUse(function(itemID)
        return C_Item and C_Item.GetItemSpell and (C_Item.GetItemSpell(itemID)) or nil
    end)
    classifier:SetLearned(settings.learned)
    UpdateCharacter()
    RebuildObjectives()
    classifier:SetClientObjectiveCheck(ClientNeeds)
    initialized = true
    perf.since = GetTime and GetTime() or 0
    InitializeWarningTooltips()
    ns.InitializeList()

    -- Corrections may be published after login by Questie. GetLibQuestieDB returns the
    -- library itself while nothing QIP uses is deprecated; a deprecation view would copy
    -- these tables, and hooks on the copy would no longer see QuestieDB's own calls. Rebuild only after the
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

-- Buttons and list show an item whose client data has just arrived: update only those.
local listQueued = false
local function ItemDataReceived(itemID)
    classifier:InvalidateItem(itemID)
    perf.itemInvalidations = perf.itemInvalidations + 1
    for button, record in pairs(buttons) do
        if record.itemID == itemID then QueueMarkerUpdate(button) end
    end
    if not listQueued and ns.RefreshList then
        listQueued = true
        C_Timer.After(0.2, function() listQueued = false; ns.RefreshList() end)
    end
end

eventFrame:SetScript("OnEvent", function(_, event, arg1)
    perf.events[event] = (perf.events[event] or 0) + 1
    if event == "PLAYER_LOGIN" then Initialize(); return end
    if not initialized then return end
    if event == "GET_ITEM_INFO_RECEIVED" and type(arg1) == "number" then
        ItemDataReceived(arg1)
        return
    end
    if event == "ADDON_LOADED" then InitializeWarningTooltips() end
    if event == "BANKFRAME_OPENED" then ns.bankOpen = true end
    if event == "BANKFRAME_CLOSED" or event == "PLAYER_ENTERING_WORLD" then ns.bankOpen = false end
    if event == "PLAYER_LEVEL_UP" or event == "PLAYER_ENTERING_WORLD" then UpdateCharacter() end
    if event == "QUEST_LOG_UPDATE" or event == "QUEST_ACCEPTED" or
        event == "QUEST_REMOVED" or event == "QUEST_TURNED_IN" or event == "PLAYER_ENTERING_WORLD" or
        event == "GET_ITEM_INFO_RECEIVED" or event == "PLAYER_LEVEL_UP" then
        questStateDirty = true
    end
    QueueRefresh()
end)
for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "QUEST_LOG_UPDATE", "QUEST_ACCEPTED",
    "QUEST_REMOVED", "QUEST_TURNED_IN", "BAG_UPDATE_DELAYED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
    "PLAYERBANKSLOTS_CHANGED", "GET_ITEM_INFO_RECEIVED", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "ADDON_LOADED",
    "PLAYER_LEVEL_UP" }) do
    eventFrame:RegisterEvent(event)
end

StatusLabel = function(status)
    local labels = {
        orphan = L("Keine aktive Quest", "No active quest"), active = L("Aktive Quest", "Active quest"),
        active_material = L("Material für aktive Quest", "Material for an active quest"),
        loading = L("Daten werden geladen", "Loading data"),
        unknown = L("Keine verlässliche Zuordnung", "No reliable association"), unrelated = L("Kein Questbezug", "No quest association"),
        pending = L("Quest steht noch aus", "Quest still ahead"), ignored = L("Ignoriert", "Ignored"),
        reward = L("Questbelohnung", "Quest reward"),
        keep = L("Behalten (benutzbar)", "Keep (usable)"),
    }
    return labels[status] or tostring(status)
end

local function ItemText(itemID)
    local name = C_Item.GetItemInfo and C_Item.GetItemInfo(itemID)
    return type(name) == "string" and name or (L("Gegenstand", "Item") .. " " .. itemID)
end

function ns.ToggleIgnored(itemID)
    if QIPDB.ignore[itemID] then
        QIPDB.ignore[itemID] = nil
        Message(string.format(L("%s wird wieder markiert.", "%s will be marked again."), ItemText(itemID)))
    else
        QIPDB.ignore[itemID] = true
        Message(string.format(L("%s wird nicht mehr markiert. Rückgängig: /qip ignore %d",
            "%s will no longer be marked. Undo: /qip ignore %d"), ItemText(itemID), itemID))
    end
    classifier:Invalidate()
    Refresh()
end

-- One chat line per item with a quest relation: status, border and quest states.
function ns.Audit()
    local seen, lines = {}, {}
    local function Visit(itemID)
        if not itemID or seen[itemID] then return end
        seen[itemID] = true
        local status, quests = classifier:Classify(itemID)
        if status == "unrelated" or status == "loading" then return end
        local marks = {}
        for questID in pairs(quests or {}) do
            local mark = C_QuestLog.IsOnQuest(questID) and "!" or C_QuestLog.IsQuestFlaggedCompleted(questID) and "+" or
                classifier:IsUnavailable(questID, itemID) and "x" or "?"
            marks[#marks + 1] = questID .. mark
        end
        table.sort(marks)
        local _, colorName = ns.MarkerColor(itemID, false)
        lines[#lines + 1] = string.format("%d %s: %s [%s]%s", itemID, ItemText(itemID), StatusLabel(status),
            table.concat(marks, " "), colorName and (" — " .. colorName) or "")
    end
    for bag = 0, (NUM_TOTAL_BAG_FRAMES or NUM_BAG_SLOTS or 4) do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info then NativeActive(bag, slot); Visit(info.itemID) end
        end
    end
    for _, entry in ipairs(QIPCharacterDB and QIPCharacterDB.bank or {}) do Visit(entry.itemID) end
    table.sort(lines)
    Message(string.format(L("Audit: %d Items mit Questbezug in Taschen und Bank", "Audit: %d items with quest relations in bags and bank"), #lines))
    Message(L("Legende: + abgegeben, ! aktiv, ? offen, x nicht verfügbar", "Legend: + turned in, ! active, ? open, x unavailable"))
    for _, line in ipairs(lines) do Message(line) end
end

-- Technical diagnostics for bug reports (English only, like Blizzard's own profiling output).
function ns.PrintPerf(reset)
    local stats = classifier.stats
    local seconds = math.max(0.001, (GetTime and GetTime() or 0) - perf.since)
    Message(string.format("perf (%.0f s): refresh %d× %.1f ms (max %.1f) | markers %d× %.1f ms | tooltip %d× %.1f ms, rebuilt %d×",
        seconds, perf.refreshes, perf.refreshMs, perf.refreshMax, perf.markers, perf.markerMs, perf.tooltips, perf.tooltipMs,
        perf.rebuilds))
    Message(string.format("perf: classified %d | text scans %d× %.1f ms | full invalidations %d | item data %d",
        stats.classified, stats.textScans, stats.textMs, perf.invalidations, perf.itemInvalidations))
    local names = {}
    for event, count in pairs(perf.events) do names[#names + 1] = event .. " " .. count end
    table.sort(names)
    Message("perf events: " .. table.concat(names, ", "))
    if reset then
        for key, value in pairs(perf) do if type(value) == "number" then perf[key] = 0 end end
        perf.events, perf.since = {}, GetTime and GetTime() or 0
        stats.classified, stats.textScans, stats.textMs = 0, 0, 0
        Message("perf: reset")
    end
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
    elseif command == "hover" then
        local focus = GetMouseFoci and GetMouseFoci()[1] or (GetMouseFocus and GetMouseFocus())
        local button = focus
        for _ = 1, 3 do
            if not button or buttons[button] or IsGenericCandidate(button) or not Accessible(button) then break end
            button = type(button.GetParent) == "function" and button:GetParent() or nil
        end
        if not button or not (buttons[button] or IsGenericCandidate(button)) then
            Message(L("Kein Item-Button unter dem Mauszeiger.", "No item button under the mouse cursor."))
            return
        end
        local record = buttons[button]
        local kind = record and record.kind or "generic"
        local bag, slot, info = VerifyGeneric(button)
        if not bag then bag, slot = ResolveSlot(button) end
        Message(string.format(L("Button: Quelle %s, Tasche %s, Platz %s, Item %s, geprüft: %s",
            "Button: source %s, bag %s, slot %s, item %s, verified: %s"), kind, tostring(bag), tostring(slot),
            tostring(info and info.itemID or ClaimedItemID(button) or "?"), info and L("ja", "yes") or L("nein", "no")))
    elseif command == "item" then
        local itemID = tonumber(argument) or tonumber(argument:match("item:(%d+)"))
        if not itemID then Message("/qip item <ID>"); return end
        local status, quests = classifier:Classify(itemID)
        Message(tostring(itemID) .. ": " .. StatusLabel(status))
        local sorted = {}
        for questID in pairs(quests or {}) do sorted[#sorted + 1] = questID end
        table.sort(sorted)
        for _, questID in ipairs(sorted) do
            local state = C_QuestLog.IsOnQuest(questID) and L(" (aktiv)", " (active)") or
                C_QuestLog.IsQuestFlaggedCompleted(questID) and " (" .. L("abgegeben", "turned in") .. ")" or
                classifier:IsUnavailable(questID, itemID) and " (" .. L("nicht verfügbar", "unavailable") .. ")" or
                " (" .. L("noch offen", "still open") .. ")"
            Message(string.format("%d — %s%s", questID, provider.Quest.Get(questID, "name") or "?", state))
        end
    elseif command == "ignore" then
        local itemID = tonumber(argument) or tonumber(argument:match("item:(%d+)"))
        if not itemID then
            local ids = {}
            for id in pairs(QIPDB.ignore) do ids[#ids + 1] = id end
            table.sort(ids)
            if #ids == 0 then Message(L("Keine ignorierten Items.", "No ignored items."))
            else Message(string.format(L("Ignorierte Items: %s", "Ignored items: %s"), table.concat(ids, ", "))) end
            return
        end
        ns.ToggleIgnored(itemID)
    elseif command == "tooltip" then
        QIPDB.tooltip = QIPDB.tooltip == false
        Message(QIPDB.tooltip and L("Tooltip-Hinweise aktiviert.", "Tooltip hints enabled.") or
            L("Tooltip-Hinweise deaktiviert.", "Tooltip hints disabled."))
    elseif command == "audit" then
        ns.Audit()
    elseif command == "perf" then
        ns.PrintPerf(argument == "reset")
    else
        local state = Enabled() and (L("an", "on")) or (L("aus", "off"))
        Message(string.format(L("%s; QuestieDB: %s (%d Quests)", "%s; QuestieDB: %s (%d quests)"), state,
            classifier.ready and "OK" or "...", classifier.processed))
        local counts, total = { blizzard = 0, baganator = 0, generic = 0 }, 0
        for _, record in pairs(buttons) do
            local kind = record.kind == "bank" and "blizzard" or record.kind
            counts[kind] = (counts[kind] or 0) + 1
            total = total + 1
        end
        Message(string.format(L("Item-Buttons: %d (Blizzard %d, Baganator %d, andere Taschen-Addons %d)",
            "Item buttons: %d (Blizzard %d, Baganator %d, other bag addons %d)"), total, counts.blizzard,
            counts.baganator, counts.generic))
        Message("/qip list | on | off | refresh | width 1–6 | item <ID> | ignore <ID> | tooltip | audit | hover | perf")
    end
end
