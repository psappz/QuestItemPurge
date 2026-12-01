
-- 1.7.2: targeted updates instead of full refreshes (player report: hitches on mouseover).
;(function()
    local perf, c = TEST_NS.perf, TEST_NS.classifier
    local function fire(name, ...)
        for _, f in ipairs(frames) do if f.events[name] and f.scripts.OnEvent then f.scripts.OnEvent(f, name, ...) end end
    end
    active[10] = nil
    advance(1)

    -- Item data for one item re-evaluates only that item.
    c:Classify(100); c:Classify(101)
    local invalidations, kept = perf.invalidations, c.cache[101]
    fire("GET_ITEM_INFO_RECEIVED", 100, true)
    check(c.cache[100] == nil and c.cache[101] == kept and perf.invalidations == invalidations,
        "GET_ITEM_INFO_RECEIVED invalidates only the received item")
    local refreshes = perf.refreshes
    advance(1)
    check(perf.refreshes == refreshes, "Item data triggers no full refresh")

    -- Quest events in one burst cost one invalidation.
    invalidations = perf.invalidations
    for _ = 1, 20 do fire("QUEST_LOG_UPDATE") end
    advance(0.1)
    check(perf.invalidations == invalidations + 1, "A burst of quest events is applied once per refresh")

    -- Baganator updates touch only that button.
    advance(1)
    refreshes = perf.refreshes
    local markers = perf.markers
    bagButton:UpdateTextures(); bagButton:SetItemFiltered(); bagButton:SetItemDetails({ itemID = 100 })
    advance(0.2)
    check(perf.refreshes == refreshes and perf.markers == markers + 1, "Baganator hooks update only their own button")

    -- A shown tooltip is rebuilt only when its QIP lines would change, even if the
    -- rebuild itself causes new item-data and quest events (the client does that).
    GameTooltip:SetOwner(bagButton); GameTooltip:Show(); GameTooltip:SetHyperlink("item:100")
    local rebuilt = 0
    local rebuild = Methods.RebuildFromTooltipInfo
    GameTooltip.RebuildFromTooltipInfo = function(self)
        rebuilt = rebuilt + 1
        rebuild(self)
        fire("GET_ITEM_INFO_RECEIVED", 100, true)
        fire("QUEST_LOG_UPDATE")
    end
    fire("QUEST_LOG_UPDATE"); fire("BAG_UPDATE_DELAYED")
    advance(3)
    check(rebuilt == 0, "Unchanged tooltip is not rebuilt by refreshes")
    active[10] = true; fire("QUEST_ACCEPTED")
    advance(3)
    check(rebuilt == 1, "Tooltip is rebuilt once when the item's status changes, without a feedback loop: " .. rebuilt)
    active[10] = nil; fire("QUEST_REMOVED")
    advance(3)
    check(rebuilt == 2, "... and once more when it changes back")
    GameTooltip.RebuildFromTooltipInfo = nil
    GameTooltip:Hide()

    -- Diagnostics command exists and resets.
    SlashCmdList.QUESTITEMPURGE("perf reset")
    check(perf.refreshes == 0 and c.stats.classified == 0, "/qip perf reset clears the counters")
end)()
