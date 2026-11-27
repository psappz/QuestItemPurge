local _, ns = ...

-- Kept independent of frames so the decision can be tested with the real provider.
function ns.NewClassifier(db, isOnQuest, getItemCategory)
    local self = { ready = false, cache = {}, reverse = {}, starters = {}, processed = 0 }
    local keys = { "sourceItemId", "requiredSourceItems", "objectives", "startedBy" }
    local ids, cursor

    local function add(target, itemID, questID)
        if type(itemID) ~= "number" or itemID <= 0 then return end
        target[itemID] = target[itemID] or {}
        target[itemID][questID] = true
    end

    function self:Invalidate()
        self.cache = {}
    end

    function self:GetStartedQuests(itemID)
        local quests = {}
        for questID in pairs(self.starters[itemID] or {}) do quests[questID] = true end
        local starter = db.Item.Get(itemID, "startQuest")
        if type(starter) == "number" and starter > 0 then quests[starter] = true end
        return quests
    end

    function self:IsQuestItem(itemID)
        if type(itemID) ~= "number" or itemID <= 0 then return false end
        local classID, bindType
        if getItemCategory then classID, bindType = getItemCategory(itemID) end
        if classID == nil then classID = db.Item.Get(itemID, "class") end
        return classID == 12 or bindType == 4 or next(self:GetStartedQuests(itemID)) ~= nil
    end

    function self:Begin()
        self.ready = false
        self.reverse = {}
        self.starters = {}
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
            end
            cursor = cursor + 1
            self.processed = self.processed + 1
        end
        return false
    end

    function self:Classify(itemID)
        if type(itemID) ~= "number" or itemID <= 0 then return "unrelated" end
        if not self.ready then return "loading" end
        if self.cache[itemID] then
            return self.cache[itemID].status, self.cache[itemID].quests
        end

        local quests = {}
        for questID in pairs(self.reverse[itemID] or {}) do quests[questID] = true end
        for _, questID in ipairs(db.Item.Get(itemID, "relatedQuests") or {}) do
            if type(questID) == "number" and questID > 0 then quests[questID] = true end
        end
        local starter = db.Item.Get(itemID, "startQuest")
        -- Numeric provider fields use zero for "not set".
        if type(starter) == "number" and starter > 0 then quests[starter] = true end

        local status = "unrelated"
        local questItem = self:IsQuestItem(itemID)
        if next(quests) then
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
        elseif not db.Item.Exists(itemID) or questItem then
            -- Missing associations cannot prove that a quest item is obsolete.
            status = "unknown"
        end
        self.cache[itemID] = { status = status, quests = quests }
        return status, quests
    end

    function self:IsCompletedItem(itemID, isCompleted)
        local status, quests = self:Classify(itemID)
        if status ~= "orphan" then return false end
        local started = self:GetStartedQuests(itemID)
        if next(started) then
            -- A consumed/referenced item may also start a different quest. Only
            -- offer a starter when every known start is completed and one-time.
            for questID in pairs(started) do
                if not db.Quest.Exists(questID) or not isCompleted(questID) or
                    self:IsRepeatableQuest(questID) then return false end
            end
            return true
        end
        for questID in pairs(quests) do
            -- Other uses (including faction alternatives and repeatable quests)
            -- belong in the warning, not in a filter that hides this leftover.
            if isCompleted(questID) then return true end
        end
        return false
    end

    function self:IsRepeatableQuest(questID)
        local function hasFlag(value, flag)
            return type(value) == "number" and value % (flag * 2) >= flag
        end
        local special = db.Quest.Get(questID, "specialFlags")
        local flags = db.Quest.Get(questID, "questFlags")
        return hasFlag(special, 1) or hasFlag(flags, 4096) or
            hasFlag(flags, 32768) or hasFlag(flags, 65536)
    end

    function self:GetSharedQuestWarning(itemID, isCompleted)
        local status, quests = self:Classify(itemID)
        if status ~= "orphan" and status ~= "active" and status ~= "active_material" then return nil end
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
