
-- 1.7.3: QuestieDB access through GetLibQuestieDB (contract 6), legacy fallback.
;(function()
    check(#TEST_QDB_REQUESTS == 1 and TEST_QDB_REQUESTS[1].contract == 6 and TEST_QDB_REQUESTS[1].addon == "QuestItemPurge",
        "QIP asks GetLibQuestieDB once for contract 6 with its addon name")
    check(TEST_NS.LibQuestieDB == db and not TEST_NS.legacyQuestieDB and TEST_NS.provider == db,
        "The library from GetLibQuestieDB is used, not the global")

    local messages = {}
    local chat = DEFAULT_CHAT_FRAME.AddMessage
    DEFAULT_CHAT_FRAME.AddMessage = function(_, text) messages[#messages + 1] = text end
    local function fresh(getLib, global)
        local savedGet, savedGlobal, savedSlash = GetLibQuestieDB, LibQuestieDB, SlashCmdList.QUESTITEMPURGE
        GetLibQuestieDB, LibQuestieDB = getLib, global
        local scope = {}
        for k, v in pairs(TEST_NS) do if type(v) ~= "table" or k == "L" then scope[k] = v end end
        scope.LibQuestieDB, scope.legacyQuestieDB, scope.classifier, scope.provider = nil, nil, nil, nil
        TEST_LOAD("Locale.lua", scope); TEST_LOAD("UI.lua", scope); TEST_LOAD("List.lua", scope)
        TEST_LOAD("QuestItemPurge.lua", scope)
        messages = {}
        SlashCmdList.QUESTITEMPURGE("")
        GetLibQuestieDB, LibQuestieDB = savedGet, savedGlobal
        SlashCmdList.QUESTITEMPURGE = savedSlash
        return scope
    end
    local function said(text)
        for _, line in ipairs(messages) do if line:find(text, 1, true) then return true end end
        return false
    end

    local refusedCalls = 0
    local refused = fresh(function() refusedCalls = refusedCalls + 1; return nil, "refused" end, db)
    check(refusedCalls == 1 and refused.LibQuestieDB == nil and refused.classifier == nil,
        "A refused contract stops QIP and does not fall back to the global")
    check(not said("QuestieDB fehlt"), "A refused contract adds no second message (QuestieDB explains it)")

    local legacyContract
    local old = { Quest = db.Quest, Item = db.Item, RequireContract = function(c) legacyContract = c; return true end }
    local legacy = fresh(nil, old)
    check(legacy.legacyQuestieDB and legacy.LibQuestieDB == old and legacyContract == 4 and legacy.classifier ~= nil,
        "A QuestieDB before 1.1.12 is still used through the global with RequireContract(4)")

    local missing = fresh(nil, nil)
    check(missing.classifier == nil and said("QuestieDB fehlt oder ist zu alt"), "Without QuestieDB QIP says so")

    DEFAULT_CHAT_FRAME.AddMessage = chat
end)()
