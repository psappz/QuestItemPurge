local _, ns = ...

-- Kept independent of frames so the decision can be tested with the real provider.
-- QuestSort IDs (negative zoneOrSort) of holidays and recurring events: their
-- quests come back every year, so their items count as repeatable uses.
local RECURRING_SORTS = {
    [-404] = true, [-402] = true, [-378] = true, [-376] = true, [-375] = true, [-374] = true,
    [-370] = true, [-369] = true, [-366] = true, [-364] = true, [-41] = true, [-22] = true, [-21] = true,
}

local function HasFlag(value, flag)
    return type(value) == "number" and flag > 0 and value % (flag * 2) >= flag
end

-- isCompleted is optional: without it the classifier keeps the 1.5 rules (no
-- "pending" state, no availability checks that depend on quest history).
function ns.NewClassifier(db, isOnQuest, getItemCategory, isCompleted)
    local self = { ready = false, cache = {}, reverse = {}, starters = {}, clientStarters = {}, clientQuestItems = {},
        texts = {}, textMatches = {}, processed = 0, stats = { classified = 0, textScans = 0, textMs = 0 } }
    local clock = type(debugprofilestop) == "function" and debugprofilestop or nil
    local character, clientNeeds, ignored, learned, itemUse
    local keys = { "sourceItemId", "requiredSourceItems", "objectives", "startedBy", "objectivesText" }
    local ids, cursor

    local function add(target, itemID, questID)
        if type(itemID) ~= "number" or itemID <= 0 then return end
        target[itemID] = target[itemID] or {}
        target[itemID][questID] = true
    end

    function self:Invalidate()
        self.cache = {}
    end

    -- New client data for one item (e.g. GET_ITEM_INFO_RECEIVED) only affects that item.
    function self:InvalidateItem(itemID)
        if itemID ~= nil then self.cache[itemID] = nil end
    end

    -- raceID/classID as returned by UnitRace/UnitClass; masks use bit (id - 1).
    -- factionMask: race bits of the character's faction (other-faction quests
    -- can never be done; another race or class of the own faction could be an
    -- alt, so those only count when the item itself is bound).
    function self:SetCharacter(raceID, classID, level, factionMask)
        character = {
            raceBit = type(raceID) == "number" and raceID > 0 and 2 ^ (raceID - 1) or nil,
            classBit = type(classID) == "number" and classID > 0 and 2 ^ (classID - 1) or nil,
            level = type(level) == "number" and level or nil,
            factionMask = type(factionMask) == "number" and factionMask > 0 and factionMask or nil,
        }
        self:Invalidate()
    end

    -- fn(itemID) -> use spell name (or nil): a usable quest item without an open
    -- quest is kept (summons, crafting, tools), never offered for deletion.
    function self:SetItemUse(fn) itemUse = fn; self:Invalidate() end

    -- The client flags bag items as quest items (container quest info).
    function self:LearnClientQuestItem(itemID)
        if type(itemID) ~= "number" or self.clientQuestItems[itemID] then return end
        self.clientQuestItems[itemID] = true
        self.cache[itemID] = nil
    end

    -- Not trade goods, equipment, consumable, reagent or recipe: "Miscellaneous"
    -- junk/other without vendor value, not a crafting reagent, not sold by vendors
    -- and teaching no spell is very likely a quest item.
    function self:IsProbableQuestItem(itemID)
        if not getItemCategory then return false end
        local classID, _, subclassID, sellPrice, craftingReagent = getItemCategory(itemID)
        if classID == nil then classID = db.Item.Get(itemID, "class") end
        if subclassID == nil then subclassID = db.Item.Get(itemID, "subClass") end
        if classID ~= 15 or (subclassID ~= 0 and subclassID ~= 4) then return false end
        if sellPrice ~= 0 or craftingReagent == true then return false end
        local vendors = db.Item.Get(itemID, "vendors")
        if type(vendors) == "table" and next(vendors) then return false end
        local teaches = db.Item.Get(itemID, "teachesSpell")
        return not (type(teaches) == "number" and teaches > 0)
    end

    function self:GetUse(itemID)
        local use = itemUse and itemUse(itemID)
        return type(use) == "string" and use ~= "" and use or nil
    end

    -- Account-wide itemID -> {questID = true} learned from the quest log.
    function self:SetLearned(set) learned = set; self:Invalidate() end

    -- Soulbound or quest-bound: cannot be handed to an alt.
    function self:IsBound(itemID)
        if not getItemCategory or type(itemID) ~= "number" then return false end
        local _, bindType = getItemCategory(itemID)
        return bindType == 1 or bindType == 4
    end

    -- fn(itemID) -> questID when an active quest log objective names this item.
    function self:SetClientObjectiveCheck(fn) clientNeeds = fn; self:Invalidate() end

    -- Account-wide set of item IDs the player never wants marked or listed.
    function self:SetIgnored(set) ignored = set; self:Invalidate() end

    -- The client reports the quest a bag item starts; remember it for items
    -- QuestieDB does not connect to that quest.
    function self:LearnClientStarter(itemID, questID)
        if type(itemID) ~= "number" or type(questID) ~= "number" or questID <= 0 then return end
        if self.clientStarters[itemID] and self.clientStarters[itemID][questID] then return end
        add(self.clientStarters, itemID, questID)
        self.cache[itemID] = nil
    end

    function self:GetStartedQuests(itemID)
        local quests = {}
        for questID in pairs(self.starters[itemID] or {}) do quests[questID] = true end
        for questID in pairs(self.clientStarters[itemID] or {}) do quests[questID] = true end
        local starter = db.Item.Get(itemID, "startQuest")
        if type(starter) == "number" and starter > 0 then quests[starter] = true end
        return quests
    end

    function self:IsQuestItem(itemID)
        if type(itemID) ~= "number" or itemID <= 0 then return false end
        local classID, bindType
        if getItemCategory then classID, bindType = getItemCategory(itemID) end
        if classID == nil then classID = db.Item.Get(itemID, "class") end
        if classID == 12 or bindType == 4 or next(self:GetStartedQuests(itemID)) ~= nil or
            self.clientQuestItems[itemID] == true then return true, "strong" end
        if self:IsProbableQuestItem(itemID) then return true, "probable" end
        return false
    end

    function self:Begin()
        self.ready = false
        self.reverse = {}
        self.starters = {}
        self.texts = {}
        self.textMatches = {}
        self:Invalidate()
        ids = db.Quest.GetAllIds() -- Shared provider table: never change it.
        cursor, self.processed = 1, 0
    end

    function self:Step(limit)
        for _ = 1, limit do
            local questID = ids[cursor]
            if not questID then
                self.ready = true
                self:Invalidate()
                return true
            end
            local fields = db.Quest.GetAll(questID, keys)
            if fields then
                add(self.reverse, fields[1], questID)
                for _, itemID in ipairs(fields[2] or {}) do
                    add(self.reverse, itemID, questID)
                end
                for _, objective in ipairs((fields[3] or {})[3] or {}) do
                    add(self.reverse, objective[1], questID)
                end
                for _, itemID in ipairs((fields[4] or {})[3] or {}) do
                    add(self.reverse, itemID, questID)
                    add(self.starters, itemID, questID)
                end
                -- Objective text, lower-cased: delivery items QuestieDB does not link
                -- ("Take X to ...") are found by their name (see TextQuests).
                if type(fields[5]) == "table" then
                    local parts = {}
                    for _, line in ipairs(fields[5]) do
                        if type(line) == "string" then parts[#parts + 1] = line end
                    end
                    if #parts > 0 then self.texts[questID] = table.concat(parts, " "):lower() end
                end
            end
            cursor = cursor + 1
            self.processed = self.processed + 1
        end
        return false
    end

    -- Permanently unavailable to this character: wrong race/class, too high a
    -- level, or closed by a mutually exclusive / follow-up / breadcrumb target
    -- quest. Missing prerequisites are NOT unavailability (they can still come).
    local function SharesBit(mask, other)
        local bit = 1
        while bit <= other do
            if HasFlag(other, bit) and HasFlag(mask, bit) then return true end
            bit = bit * 2
        end
        return false
    end

    function self:IsUnavailable(questID, itemID)
        if type(questID) ~= "number" or not db.Quest.Exists(questID) then return false end
        if character then
            local races = db.Quest.Get(questID, "requiredRaces")
            if character.raceBit and type(races) == "number" and races > 0 and not HasFlag(races, character.raceBit) then
                -- Other faction: never. Other race of the own faction: only for bound items.
                if character.factionMask and not SharesBit(races, character.factionMask) then return true end
                if self:IsBound(itemID) then return true end
            end
            local classes = db.Quest.Get(questID, "requiredClasses")
            if character.classBit and type(classes) == "number" and classes > 0 and not HasFlag(classes, character.classBit) and
                self:IsBound(itemID) then return true end
            local maxLevel = db.Quest.Get(questID, "requiredMaxLevel")
            if character.level and type(maxLevel) == "number" and maxLevel > 0 and character.level > maxLevel then return true end
        end
        if not isCompleted then return false end
        local function closed(other, activeCounts)
            return type(other) == "number" and other > 0 and other ~= questID and
                (isCompleted(other) or (activeCounts and isOnQuest(other)))
        end
        for _, other in ipairs(db.Quest.Get(questID, "exclusiveTo") or {}) do
            if closed(other, true) then return true end
        end
        return closed(db.Quest.Get(questID, "nextQuestInChain"), true) or
            closed(db.Quest.Get(questID, "breadcrumbForQuestId"), true) or
            closed(db.Quest.Get(questID, "availableUntilCompleted"), false)
    end

    -- Quests whose objective text names this item (only for quest items without
    -- any other relation; names shorter than five characters are ignored).
    -- The texts only change with a rebuild (Begin), so each item is scanned once.
    function self:TextQuests(itemID)
        local known = self.textMatches[itemID]
        if known ~= nil then return known or nil end
        local name = db.Item.Get(itemID, "name")
        if type(name) ~= "string" or #name < 5 then
            self.textMatches[itemID] = false
            return nil
        end
        name = name:lower()
        local start = clock and clock()
        local found
        for questID, text in pairs(self.texts) do
            if text:find(name, 1, true) then
                found = found or {}
                found[questID] = true
            end
        end
        self.stats.textScans = self.stats.textScans + 1
        if start then self.stats.textMs = self.stats.textMs + clock() - start end
        self.textMatches[itemID] = found or false
        return found
    end

    -- "text" or "reward" when the association is weaker than QuestieDB's links.
    function self:GetSource(itemID)
        local cached = self.cache[itemID]
        return cached and cached.source
    end

    function self:Classify(itemID)
        if type(itemID) ~= "number" or itemID <= 0 then return "unrelated" end
        if ignored and ignored[itemID] then return "ignored", {} end
        if not self.ready then return "loading" end
        if self.cache[itemID] then
            return self.cache[itemID].status, self.cache[itemID].quests
        end

        self.stats.classified = self.stats.classified + 1
        local quests = {}
        for questID in pairs(self.reverse[itemID] or {}) do quests[questID] = true end
        for _, questID in ipairs(db.Item.Get(itemID, "relatedQuests") or {}) do
            if type(questID) == "number" and questID > 0 then quests[questID] = true end
        end
        local starter = db.Item.Get(itemID, "startQuest")
        -- Numeric provider fields use zero for "not set".
        if type(starter) == "number" and starter > 0 then quests[starter] = true end
        for questID in pairs(self.clientStarters[itemID] or {}) do quests[questID] = true end
        for questID in pairs(learned and learned[itemID] or {}) do
            if type(questID) == "number" and questID > 0 then quests[questID] = true end
        end

        local status = "unrelated"
        local questItem, strength = self:IsQuestItem(itemID)
        local source
        if not next(quests) and questItem then
            local byText = self:TextQuests(itemID)
            if byText then
                for questID in pairs(byText) do quests[questID] = true end
                source = "text"
            end
        end
        -- The client's own quest log is a second source: an item named by an
        -- active objective is needed, even when QuestieDB lacks the association.
        local logQuest = clientNeeds and clientNeeds(itemID)
        if type(logQuest) == "number" and logQuest > 0 then
            quests[logQuest] = true
            status = questItem and "active" or "active_material"
        elseif next(quests) then
            -- Normal goods never become obsolete quest items merely because
            -- they occur in the database (cloth turn-ins, food, ore, etc.).
            status = questItem and "orphan" or "unrelated"
            for questID in pairs(quests) do
                -- IsOnQuest includes untracked, collapsed, completed and failed log entries.
                -- Only turning in or abandoning the quest removes the association.
                if isOnQuest(questID) then
                    status = questItem and "active" or "active_material"
                    break
                end
            end
            if status == "orphan" and isCompleted then
                -- Nothing turned in yet, but a quest this character can still do:
                -- the item is ahead of its quest, not left over.
                local anyCompleted, anyAhead = false, false
                for questID in pairs(quests) do
                    if isCompleted(questID) then anyCompleted = true
                    elseif not self:IsUnavailable(questID, itemID) then anyAhead = true end
                end
                if anyAhead and not anyCompleted then status = "pending" end
            end
        elseif strength == "probable" then
            -- A guess by item type alone never marks anything (Hearthstone & co.):
            -- only a quest relation turns a probable quest item into one.
            status = "unrelated"
        elseif questItem and type(db.Item.Get(itemID, "questRewards")) == "table" and
            next(db.Item.Get(itemID, "questRewards")) then
            -- Only known as a quest reward: the use is unknown (could be a key), so
            -- it is never red; once the reward quest is done it is listed with a caution.
            for _, questID in ipairs(db.Item.Get(itemID, "questRewards")) do
                if type(questID) == "number" and questID > 0 then quests[questID] = true end
            end
            status, source = "reward", "reward"
        elseif not db.Item.Exists(itemID) or questItem then
            -- Missing associations cannot prove that a quest item is obsolete.
            status = "unknown"
        end
        if questItem and (status == "orphan" or status == "reward" or status == "unknown") and self:GetUse(itemID) then
            -- Usable and no open quest: e.g. summons a boss, creates an item or is a tool.
            status = "keep"
        end
        self.cache[itemID] = { status = status, quests = quests, source = source }
        return status, quests
    end

    function self:IsCompletedItem(itemID, isCompleted)
        local status, quests = self:Classify(itemID)
        if status == "reward" then
            for questID in pairs(quests) do
                if isCompleted(questID) then return true end
            end
            return false
        end
        if status ~= "orphan" then return false end
        local started = self:GetStartedQuests(itemID)
        if next(started) then
            -- A consumed/referenced item may also start a different quest. Only
            -- offer a starter when every known start is completed and one-time,
            -- or permanently unavailable to this character.
            for questID in pairs(started) do
                if not db.Quest.Exists(questID) then return false end
                local done = isCompleted(questID) and not self:IsRepeatableQuest(questID)
                if not done and not self:IsUnavailable(questID, itemID) then return false end
            end
            return true
        end
        local allUnavailable = next(quests) ~= nil
        for questID in pairs(quests) do
            -- Other uses (including faction alternatives and repeatable quests)
            -- belong in the warning, not in a filter that hides this leftover.
            if isCompleted(questID) then return true end
            if not self:IsUnavailable(questID, itemID) then allUnavailable = false end
        end
        -- Never turned in, but no associated quest can ever be done by this
        -- character (other faction/race/class, closed alternative).
        return allUnavailable
    end

    function self:IsRepeatableQuest(questID)
        local function hasFlag(value, flag)
            return type(value) == "number" and value % (flag * 2) >= flag
        end
        local special = db.Quest.Get(questID, "specialFlags")
        local flags = db.Quest.Get(questID, "questFlags")
        return hasFlag(special, 1) or hasFlag(flags, 4096) or
            hasFlag(flags, 32768) or hasFlag(flags, 65536) or
            RECURRING_SORTS[db.Quest.Get(questID, "zoneOrSort")] == true
    end

    function self:GetSharedQuestWarning(itemID, isCompleted)
        local status, quests = self:Classify(itemID)
        if status ~= "orphan" and status ~= "pending" and status ~= "keep" and status ~= "active" and status ~= "active_material" then return nil end
        local total, pending, kind = 0, {}, nil
        for questID in pairs(quests or {}) do
            total = total + 1
            local active = isOnQuest(questID)
            -- A completed repeatable quest does not warn again until it is
            -- accepted again or the client resets its completion flag.
            if active or (status ~= "active_material" and not isCompleted(questID)) then
                local repeatable = self:IsRepeatableQuest(questID)
                pending[#pending + 1] = { id = questID, repeatable = repeatable, active = active }
                if not repeatable then kind = "yellow" elseif not kind then kind = "blue" end
            end
        end
        -- A single quest, including multiple references to it, is not "other quests".
        if total < 2 or #pending == 0 then return nil end
        table.sort(pending, function(a, b) return a.id < b.id end)
        return kind, pending
    end

    return self
end
