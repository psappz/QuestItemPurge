-- 1.6.0 detection rules: availability per character, quests still ahead,
-- recurring events, client quest data, cautions and the player's ignore list.
;(function()
    local deletesBeforeDetection = #deletes
    for key in pairs(active) do active[key] = nil end
    for key in pairs(inventory) do inventory[key] = nil end
    QIPCharacterDB.bank = {}; QIPDB.enabled = true; combat = false
    event("BANKFRAME_CLOSED")

    items[130] = { class = 12 }; quests[30] = { objectives = { [3] = { { 130 } } }, requiredRaces = 1 }
    items[131] = { class = 12 }; quests[31] = { objectives = { [3] = { { 131 } } } }
    items[132] = { class = 12 }; quests[32] = { objectives = { [3] = { { 132 } } } }
    quests[33] = { exclusiveTo = { 32 } }; quests[32].exclusiveTo = { 33 }
    items[134] = { class = 12 }; quests[34] = { objectives = { [3] = { { 134 } } }, zoneOrSort = -22 }
    items[135] = { class = 12 }; quests[35] = {}
    items[136] = { class = 12 }; quests[36] = { objectives = { [3] = { { 136 } } } }
    items[137] = { class = 12 }; quests[37] = { objectives = { [3] = { { 137 } } } }
    items[138] = { class = 12 }; quests[38] = { objectives = { [3] = { { 138 } } }, requiredClasses = 4 }
    items[139] = { class = 12 }; quests[39] = { objectives = { [3] = { { 139 } } }, requiredRaces = 16 }
    -- Delivery quest whose item QuestieDB does not link, and a reward-only quest item.
    items[142] = { class = 12, name = "Big Book of Big Lizards" }
    quests[42] = { objectivesText = { "Take the Big Book of Big Lizards to a druid at the summit." } }
    items[143] = { class = 12, name = "Cache of Things", questRewards = { 43 } }; quests[43] = {}
    items[144] = { class = 12, name = "Tome" }; quests[44] = { objectivesText = { "Read the Tome of Ages." } }
    local allIds = db.Quest.GetAllIds
    db.Quest.GetAllIds = function()
        local ids = allIds()
        for id = 30, 60 do if quests[id] then ids[#ids + 1] = id end end
        return ids
    end
    UnitRace = function() return "Orc", "Orc", 2 end
    UnitClass = function() return "Warrior", "WARRIOR", 1 end
    UnitLevel = function() return 20 end
    UnitFactionGroup = function() return "Horde", "Horde" end
    local bound = {}
    local itemInfo = C_Item.GetItemInfo
    C_Item.GetItemInfo = function(value)
        local r = { itemInfo(value) }
        local id = type(value) == "number" and value or tonumber(tostring(value):match("item:(%d+)"))
        if r[1] then r[14] = bound[id] and 1 or 2 end
        return unpack(r, 1, 14)
    end
    ns.classifier:Begin(); while not ns.classifier:Step(50) do end
    event("PLAYER_LEVEL_UP"); advance(0.2)
    local c = ns.classifier

    -- Availability per character.
    check(c:IsUnavailable(30, 130), "Quest of the other faction is unavailable")
    check(not c:IsUnavailable(39, 139), "Own-faction race quest stays possible for a tradeable item (alt)")
    check(not c:IsUnavailable(38, 138), "Other-class quest stays possible for a tradeable item (alt)")
    bound[139] = true; bound[138] = true; c:Invalidate()
    check(c:IsUnavailable(39, 139) and c:IsUnavailable(38, 138), "Bound items cannot reach an alt: race/class quests are unavailable")
    check(c:Classify(139) == "orphan" and c:IsCompletedItem(139, C_QuestLog.IsQuestFlaggedCompleted),
        "Bound item for another race's quest is a leftover")
    bound[139] = nil; c:Invalidate()
    check(c:Classify(139) == "pending", "Tradeable item for another race's quest is still ahead")
    check(not c:IsUnavailable(31), "Unrestricted quest stays available")
    check(c:Classify(131) == "pending", "Item of a quest still ahead is pending, not a leftover")
    check(not c:IsCompletedItem(131, C_QuestLog.IsQuestFlaggedCompleted), "Pending items never enter the checklist")
    check(c:Classify(130) == "orphan" and c:IsCompletedItem(130, C_QuestLog.IsQuestFlaggedCompleted),
        "Item whose only quest is unavailable is a leftover for the checklist")
    check(c:Classify(132) == "pending", "Exclusive alternative is still ahead while neither is done")
    completed[33] = true; c:Invalidate()
    check(c:IsUnavailable(32) and c:IsCompletedItem(132, C_QuestLog.IsQuestFlaggedCompleted),
        "Completing the exclusive alternative closes the other quest and lists its item")
    active[31] = true; c:Invalidate()
    check(c:Classify(131) == "active", "Accepting the quest makes the pending item active")
    active[31] = nil; completed[31] = true; c:Invalidate()
    check(c:Classify(131) == "orphan", "Turning it in makes it a leftover")
    completed[31] = nil; c:Invalidate()

    -- Recurring events count as repeatable.
    completed[34] = true; c:Invalidate()
    check(c:IsRepeatableQuest(34), "Seasonal quest sort is treated as repeatable")
    check(select(2, ns.MarkerColor(134, false)) == "blue",
        "Leftover of a yearly event gets the blue border")
    check(select(2, ns.MarkerColor(130, false)) == "red", "One-time leftover keeps the red border")
    check(select(2, ns.MarkerColor(131, false)) == "amber" and ns.MarkerColor(131, false).thin,
        "Quest still ahead gets the thin amber border")

    -- Bag contents for the list.
    local function put(index, itemID, questInfo)
        -- The inventory mock has four slots per bag.
        local bag, slot = math.floor((index - 1) / 4), (index - 1) % 4 + 1
        inventory[bag] = inventory[bag] or {}
        inventory[bag][slot] = { itemID = itemID, stackCount = 1, guid = "Det-" .. itemID, hyperlink = "item:" .. itemID,
            iconFileID = 9000 + itemID, questInfo = questInfo }
    end
    put(1, 130); put(2, 131); put(3, 132); put(4, 134)
    put(5, 135, { questID = 35, isActive = false })
    put(6, 136); put(7, 137)
    completed[35] = true; completed[36] = true; completed[37] = true
    C_Item.GetItemSpell = function(id) if id == 137 then return "Use", 1 end end

    -- Client quest log: an active objective names item 136 for a quest QuestieDB lacks.
    local log = { { questID = 99 } }
    C_QuestLog.GetNumQuestLogEntries = function() return #log end
    C_QuestLog.GetInfo = function(i) return log[i] end
    C_QuestLog.GetQuestObjectives = function(id)
        if id == 99 then return { { type = "item", text = "Item 136: 0/1", finished = false } } end
    end
    active[99] = true
    event("QUEST_LOG_UPDATE"); advance(0.2)
    check(c:Classify(136) == "active", "Active client objective protects an item QuestieDB maps elsewhere")

    -- Client starter data: item 135 has no QuestieDB relation.
    check(c:Classify(135) == "unknown", "Without client data the starter is unknown")
    if not QIPWindow or not QIPWindow:IsShown() then ns.ToggleList() end
    ns.RefreshList()
    -- Marker updates read container quest info and learn the started quest.
    ns.Audit()
    check(c:Classify(135) == "orphan" and next(c:GetStartedQuests(135)) == 35, "Client reports the quest a bag item starts")
    ns.RefreshList()

    local listed = {}
    for _, row in ipairs(visibleRows()) do listed[row.entry.itemID] = row end
    check(listed[130] and listed[132] and listed[134] and listed[135],
        "Unavailable, closed-alternative, seasonal and client-started leftovers are listed")
    check(not listed[131] and not listed[136], "Pending and client-protected items are not listed")
    check(not listed[137] and c:Classify(137) == "keep", "Usable quest item without open quest is kept, not listed")
    check(select(2, ns.MarkerColor(137, false)) == "blue", "Kept usable item gets the blue border")
    check(listed[130].quest.text:find("nicht verfügbar", 1, true), "Row names the unavailable quest")
    click(windowButton("Alle wählen"))
    check(listed[130].check:GetChecked(), "Select all checks ordinary leftovers")
    click(windowButton("Auswahl leeren"))

    -- Tooltips.
    GameTooltip:SetOwner(UIParent); GameTooltip:SetHyperlink("item:131")
    local function has(text)
        for _, line in ipairs(GameTooltip.lines or {}) do if line.text:find(text, 1, true) then return true end end
    end
    check(has("Quest steht noch aus") and has("Quest 31") and has("noch offen"), "Pending tooltip names the quest still ahead")
    GameTooltip:SetHyperlink("item:130")
    check(has("nicht verfügbar") and has("Quest 30"), "Unavailable tooltip names the closed quest")
    GameTooltip:SetHyperlink("item:137")
    check(has("Behalten") and has("Benutzen: Use"), "Kept item explains why and names its use")

    -- Ignore list.
    local messages = {}
    DEFAULT_CHAT_FRAME.AddMessage = function(_, text) messages[#messages + 1] = text end
    listed[130].ignore.scripts.OnClick(listed[130].ignore, "LeftButton")
    check(QIPDB.ignore[130] and c:Classify(130) == "ignored", "Row button adds the item to the ignore list")
    ns.RefreshList()
    local stillListed = false
    for _, row in ipairs(visibleRows()) do if row.entry.itemID == 130 then stillListed = true end end
    check(not stillListed and ns.MarkerColor(130, false) == nil, "Ignored items are neither listed nor marked")
    GameTooltip:SetHyperlink("item:130")
    check(has("/qip ignore 130"), "Tooltip explains how to undo ignoring")
    SlashCmdList.QUESTITEMPURGE("ignore")
    check(messages[#messages]:find("130", 1, true), "/qip ignore lists ignored items")
    SlashCmdList.QUESTITEMPURGE("ignore 130")
    check(not QIPDB.ignore[130] and c:Classify(130) == "orphan", "/qip ignore <ID> undoes ignoring")

    -- Audit.
    local before = #messages
    SlashCmdList.QUESTITEMPURGE("audit")
    local auditText = table.concat(messages, "\n", before + 1)
    check(auditText:find("130 ", 1, true) and auditText:find("30x", 1, true) and auditText:find("31?", 1, true),
        "Audit lists items with quest states")
    DEFAULT_CHAT_FRAME.AddMessage = function() end

    -- Objective text: an unlinked delivery item is found by its name.
    check(c:Classify(142) == "pending" and c:GetSource(142) == "text", "Item named in a quest's objective text is linked to it")
    completed[42] = true; c:Invalidate()
    check(c:Classify(142) == "orphan" and c:IsCompletedItem(142, C_QuestLog.IsQuestFlaggedCompleted),
        "Text-linked item is a leftover after the delivery quest")
    check(c:Classify(144) == "unknown", "Names shorter than five characters are not matched")
    -- Reward-only quest items: never red, listed with a caution once the quest is done.
    check(c:Classify(143) == "reward" and ns.MarkerColor(143, false) == nil, "Reward-only quest item gets no coloured border")
    completed[43] = true; c:Invalidate()
    check(c:IsCompletedItem(143, C_QuestLog.IsQuestFlaggedCompleted), "Reward item is listed after its quest")
    put(10, 142); put(11, 143)
    ns.RefreshList()
    local textRow, rewardRow
    for _, row in ipairs(visibleRows()) do
        if row.entry.itemID == 142 then textRow = row elseif row.entry.itemID == 143 then rewardRow = row end
    end
    check(textRow and textRow.status.text:find("Questtext", 1, true), "Text-linked leftover carries a caution")
    check(rewardRow and rewardRow.status.text:find("Belohnung", 1, true), "Reward leftover carries a caution")
    click(windowButton("Alle wählen"))
    check(not textRow.check:GetChecked() and not rewardRow.check:GetChecked(), "Weak matches are never part of Select all")
    click(windowButton("Auswahl leeren"))
    GameTooltip:SetOwner(UIParent); GameTooltip:SetHyperlink("item:143")
    check(has("Questbelohnung ohne bekannte Verwendung") and has("Quest 43"), "Reward tooltip names the reward quest")
    GameTooltip:SetHyperlink("item:142")
    check(has("Questtext"), "Tooltip says the item was matched by quest text")

    -- Probable quest items: "Miscellaneous" without vendor value, not a reagent, not sold.
    items[145] = { class = 15, subClass = 0, name = "Strange Trinket" }; quests[45] = { objectives = { [3] = { { 145 } } } }
    items[146] = { class = 15, subClass = 0, name = "Sold Trinket", vendors = { 1 } }
    items[147] = { class = 15, subClass = 0, name = "Vendor Junk" }; prices[147] = 5
    items[148] = { class = 7, name = "Linen Bolt" }
    c:Begin(); while not c:Step(50) do end
    check(c:IsQuestItem(145) and not c:IsQuestItem(146) and not c:IsQuestItem(147) and not c:IsQuestItem(148),
        "Misc items without value count as quest items; sold, valued or trade goods do not")
    completed[45] = true; c:Invalidate()
    check(c:Classify(145) == "orphan" and c:IsCompletedItem(145, C_QuestLog.IsQuestFlaggedCompleted),
        "Probable quest item of a turned-in quest is a leftover")
    -- Boss summons / crafting components (Black Tome, Mallet of Zul'Farrak): no quest, usable.
    items[149] = { class = 12, name = "Dark Tome" }
    C_Item.GetItemSpell = function(id) if id == 137 or id == 149 then return "Use", 1 end end
    c:Invalidate()
    check(c:Classify(149) == "keep" and not c:IsCompletedItem(149, C_QuestLog.IsQuestFlaggedCompleted),
        "Usable quest item without any quest is kept")
    GameTooltip:SetHyperlink("item:149")
    check(has("Boss beschwören"), "Kept item mentions summoning, crafting or tool use")
    items[152] = { class = 15, subClass = 0, name = "Hearthstone-like" }
    C_Item.GetItemSpell = function(id) if id == 137 or id == 149 or id == 152 then return "Use", 1 end end
    c:Invalidate()
    check(c:Classify(152) == "unrelated" and ns.MarkerColor(152, false) == nil, "A usable misc item without any quest relation stays unmarked")
    items[150] = { class = 12, name = "Odd Shard" }
    GameTooltip:SetHyperlink("item:150")
    check(has("Keine Quest") and has("nicht zum Löschen"), "Unknown quest item says QIP will not suggest deleting it")
    -- The client's own quest-item flag.
    items[151] = { class = 15, subClass = 3, name = "Festive Thing" }; prices[151] = 1
    check(not c:IsQuestItem(151), "Holiday misc item with value is no quest item by itself")
    c:LearnClientQuestItem(151)
    check(c:IsQuestItem(151), "Client quest-item flag makes it a quest item")

    -- Learning from the quest log survives turn-in, also for quests QuestieDB lacks.
    items[140] = { class = 12 }
    put(8, 140)
    log[2] = { questID = 98 }
    local objectives = C_QuestLog.GetQuestObjectives
    C_QuestLog.GetQuestObjectives = function(id)
        if id == 98 then return { { type = "item", text = "Item 140: 1/1", finished = true } } end
        return objectives(id)
    end
    active[98] = true; event("QUEST_LOG_UPDATE"); advance(0.2)
    check(QIPDB.learned[140] and QIPDB.learned[140][98], "Quest log objective is learned for the bag item")
    check(c:Classify(140) == "active", "Learned item is active while its quest is in the log")
    log[2] = nil; active[98] = nil; completed[98] = true
    event("QUEST_TURNED_IN"); advance(0.2)
    check(c:Classify(140) == "orphan" and c:IsCompletedItem(140, C_QuestLog.IsQuestFlaggedCompleted),
        "After turn-in the learned item is a leftover although QuestieDB lacks the quest")
    ns.RefreshList()
    local learnedRow
    for _, row in ipairs(visibleRows()) do if row.entry.itemID == 140 then learnedRow = row end end
    check(learnedRow and learnedRow.status.text:find("Quest unbekannt", 1, true), "Unknown-quest leftovers carry a caution")

    -- Grey "?" on quest items without any known quest.
    items[141] = { class = 12 }
    put(9, 141)
    local unknownButton = frame(UIParent, "DetUnknownButton")
    unknownButton.objectType = "ItemButton"; unknownButton.name = "DetUnknownButton"
    unknownButton.bag = 2; unknownButton.id = 1
    unknownButton.icon = unknownButton:CreateTexture(); unknownButton.icon:SetTexture(9141)
    -- Only the new button is "created" since the last scan.
    EnumerateFrames = function(previous)
        if previous ~= unknownButton then return unknownButton end
    end
    event("BAG_UPDATE_DELAYED"); advance(0.2)
    EnumerateFrames = nil
    check(c:Classify(141) == "unknown" and unknownButton.children[3]:IsShown(), "Quest item without known quest gets a grey ?")
    GameTooltip:SetOwner(UIParent); GameTooltip:SetHyperlink("item:141")
    check(has("Keine Quest zu diesem Questitem bekannt"), "Tooltip says no quest is known")

    -- Quest level coloured by difficulty.
    quests[31].questLevel = 25
    GetQuestDifficultyColor = function(level) return { r = 1, g = 0.5, b = 0.25 } end
    c:Invalidate(); GameTooltip:SetHyperlink("item:131")
    check(has("|cffff7f3f[25]|r"), "Pending quest shows its level in difficulty colour")
    GetQuestDifficultyColor = nil

    -- Tooltip lines can be switched off.
    SlashCmdList.QUESTITEMPURGE("tooltip")
    GameTooltip:SetHyperlink("item:131")
    check(QIPDB.tooltip == false and not has("Quest steht noch aus"), "/qip tooltip hides QIP tooltip lines")
    SlashCmdList.QUESTITEMPURGE("tooltip")
    GameTooltip:SetHyperlink("item:131")
    check(QIPDB.tooltip and has("Quest steht noch aus"), "/qip tooltip restores them")

    -- Never deletes anything by itself.
    check(#deletes == deletesBeforeDetection, "Detection changes never touch the inventory")

    C_Item.GetItemSpell = nil
    C_QuestLog.GetNumQuestLogEntries, C_QuestLog.GetInfo, C_QuestLog.GetQuestObjectives = nil, nil, nil
    UnitRace, UnitClass, UnitLevel, UnitFactionGroup = nil, nil, nil, nil
    C_Item.GetItemInfo = itemInfo
    active[99] = nil
    db.Quest.GetAllIds = allIds
end)()
