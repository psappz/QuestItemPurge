-- Generic bag addon support: QIP must mark item buttons of bag addons it has no
-- code for, using only the shape every secure container item button shares, and
-- must never compare another view's items with this character's quest log.
-- The buttons below model common construction patterns, not any addon's code.

function Methods:GetTexture() return self.texture end
function Methods:GetName() return self.name end
function Methods:IsForbidden() return false end
function Methods:IsObjectType(kind)
    return self.objectType == kind or (kind == "Button" and self.objectType == "ItemButton")
end
function Methods:SetID(id) self.id = id end

local enumerations = 0
local position = setmetatable({}, { __mode = "k" })
local indexed = 0
EnumerateFrames = function(previous)
    enumerations = enumerations + 1
    if indexed < #frames then
        for i = indexed + 1, #frames do position[frames[i]] = i end
        indexed = #frames
    end
    return frames[(previous and position[previous] or 0) + 1]
end

local deletesBeforeGeneric = #deletes
for key in pairs(active) do active[key] = nil end
completed[10] = true; QIPDB.enabled = true; combat = false
ns.classifier:Invalidate()
check(ns.classifier:Classify(100) == "orphan", "Fixture: item 100 is a leftover of a turned-in quest")

local ICON = { [100] = 5100, [101] = 5101, [110] = 5110 }
local function stock(bag, slot, itemID)
    inventory[bag] = inventory[bag] or {}
    inventory[bag][slot] = itemID and { itemID = itemID, stackCount = 1, guid = "Generic-" .. bag .. "-" .. slot,
        hyperlink = "item:" .. itemID, iconFileID = ICON[itemID] } or nil
end
local function itemButton(parent, name)
    local button = frame(parent, name)
    button.objectType = "ItemButton"; button.name = name
    return button
end
local function withIcon(button, key, itemID)
    local icon = button:CreateTexture()
    if key then button[key] = icon else _G[button.name .. "IconTexture"] = icon end
    if itemID then icon:SetTexture(ICON[itemID]) end
    return icon
end
local function border(button) return button.children[1] end
local function warningOf(button) return button.children[2] end
local function marked(button) return border(button) ~= nil and border(button):IsShown() end

local genericBags = frame(UIParent)
stock(0, 1, 100); stock(0, 2, 100); stock(0, 3, 100); stock(1, 1, 100); stock(1, 2, 110)

-- Pattern A: bag number in a field, slot as the frame ID, the shown item in info.
local fieldButton = itemButton(genericBags, "GenericFieldButton1")
fieldButton.bag = 0; fieldButton.id = 1; fieldButton.info = { id = 100 }
withIcon(fieldButton, "icon", 100)
-- Pattern B: Blizzard container template, bag via GetBagID, named icon texture.
local templateButton = itemButton(genericBags, "GenericTemplateButton1")
function templateButton:GetBagID() return 0 end
templateButton.id = 2
withIcon(templateButton, nil, 100)
-- Pattern C: a holder carries the bag ID; a transparent click button and a
-- decoration button that draws the item share it.
local holder = frame(genericBags); holder.id = 0
local clickButton = itemButton(holder, "GenericClickButton1")
function clickButton:GetBagID() return self:GetParent():GetID() end
clickButton.id = 3; withIcon(clickButton, "icon", nil)
local decoration = itemButton(holder, "GenericDecoration1")
function decoration:GetBagID() return self:GetParent():GetID() end
decoration.id = 3; withIcon(decoration, "IconTexture", 100)
-- Pattern D: fields only, as a fully custom skin would keep them.
local skinButton = itemButton(genericBags, "GenericSkinButton1")
skinButton.bagID = 1; skinButton.slotID = 1
local skinIcon = withIcon(skinButton, "Icon", 100)
-- Guards: another character's view with real bag/slot numbers.
local cachedButton = itemButton(genericBags, "GenericCachedButton1")
cachedButton.bag = 0; cachedButton.id = 1; withIcon(cachedButton, "icon", 100)
function cachedButton:IsCached() return true end
local altView = frame(genericBags); altView.lastCharacter = "alt"; altView.liveCharacter = "player"
local altButton = itemButton(altView, "GenericAltButton1")
altButton.bag = 0; altButton.id = 1; withIcon(altButton, "icon", 100)
local claimButton = itemButton(genericBags, "GenericClaimButton1")
claimButton.bag = 0; claimButton.id = 1; claimButton.info = { id = 101 }; withIcon(claimButton, "icon", 100)
local otherIconButton = itemButton(genericBags, "GenericOtherIcon1")
otherIconButton.bag = 1; otherIconButton.id = 1; withIcon(otherIconButton, "icon", 101)
-- Guards: not personal inventory, not an item button.
stock(20, 1, 100)
local accountButton = itemButton(genericBags, "GenericAccountButton1")
accountButton.bag = 20; accountButton.id = 1; withIcon(accountButton, "icon", 100)
local plainButton = itemButton(genericBags, "GenericPlainButton1")
plainButton.id = 1; withIcon(plainButton, "icon", 100)
local noIcon = itemButton(genericBags, "GenericNoIcon1"); noIcon.bag = 0; noIcon.id = 1

event("BAG_UPDATE_DELAYED"); advance(0.2)
check(marked(fieldButton), "Field-based bag addon button gets the red border")
check(marked(templateButton), "Container-template button with named icon gets the red border")
check(marked(decoration) and not marked(clickButton), "Only the button that actually shows the item is marked")
check(marked(skinButton) and border(skinButton).allPoints == skinIcon, "Custom skin is marked around its icon")
check(not marked(cachedButton), "Cached (offline) views are never compared with the live quest log")
check(not marked(altButton), "Other characters' views are excluded by owner keys")
check(not marked(claimButton), "A button claiming a different item than the live slot is ignored")
check(not marked(otherIconButton), "A different icon than the live slot proves a foreign view")
check(border(accountButton) == nil or not marked(accountButton), "Non-personal containers are never marked")
check(border(plainButton) == nil and border(noIcon) == nil, "Buttons without bag data or icon are not item buttons")
check(#timers == 0, "Generic frame scan finishes and leaves no polling timer")

-- Later scans only look at frames created since the previous scan.
local before = enumerations
event("BAG_UPDATE_DELAYED"); advance(0.2)
check(enumerations - before <= 2, "Repeated scans do not walk all frames again")
local lateGeneric = itemButton(genericBags, "GenericLateButton1")
lateGeneric.bag = 0; lateGeneric.id = 2; withIcon(lateGeneric, "icon", 100)
event("BAG_UPDATE_DELAYED"); advance(0.2)
check(marked(lateGeneric), "Buttons created later (bag opened the first time) are found")

-- Combat: discovered buttons wait until combat ends.
combat = true
local combatButton = itemButton(genericBags, "GenericCombatButton1")
combatButton.bag = 0; combatButton.id = 1; withIcon(combatButton, "icon", 100)
event("BAG_UPDATE_DELAYED"); advance(0.2)
check(#combatButton.children == 0, "No overlay frames are created on item buttons during combat")
combat = false; event("PLAYER_REGEN_ENABLED"); advance(0.2)
check(marked(combatButton), "Button discovered in combat is marked after combat")

-- Material and quest changes follow the same rules as Blizzard's bags.
active[10] = true; event("QUEST_LOG_UPDATE"); advance(0.2)
check(not marked(fieldButton) and not marked(skinButton), "Accepting the quest clears generic borders")
local material = itemButton(genericBags, "GenericMaterial1")
material.bag = 1; material.id = 2; withIcon(material, "icon", 110)
event("BAG_UPDATE_DELAYED"); advance(0.2)
check(marked(material) and border(material).edges[1].color[2] == 1, "Active quest material gets the green border")
active[10] = nil; event("QUEST_REMOVED"); advance(0.2)
check(marked(fieldButton) and not marked(material), "Abandoning restores red leftovers and clears materials")

-- Pool reuse: the bag addon puts another item into the same button.
stock(0, 1, nil)
fieldButton.info = {}
fieldButton.icon:SetTexture(nil)
check(not marked(fieldButton), "Icon change hides the marker immediately")
advance(0.2)
check(not marked(fieldButton), "Empty slot stays unmarked after the update")
stock(0, 1, 100); fieldButton.info = { id = 100 }; fieldButton.icon:SetTexture(ICON[100]); advance(0.2)
check(marked(fieldButton), "Refilled slot is marked again")

-- Search filters fade markers like Blizzard's own search overlay.
fieldButton.searchOverlay = frame(fieldButton); fieldButton.searchOverlay:Show()
event("BAG_UPDATE_DELAYED"); advance(0.2)
check(border(fieldButton).alpha == 0.25, "Filtered search result fades the border")
fieldButton.searchOverlay:Hide(); event("BAG_UPDATE_DELAYED"); advance(0.2)
check(border(fieldButton).alpha == 1, "Clearing the search restores full opacity")

-- Shared-use warning triangle and the switch.
completed[11] = nil; quests[11].specialFlags = nil
stock(0, 2, 101); inventory[0][2].iconFileID = ICON[101]; templateButton.IconTexture = nil
_G["GenericTemplateButton1IconTexture"]:SetTexture(ICON[101]); advance(0.2)
check(warningOf(templateButton):IsShown(), "Generic buttons get the shared-use warning triangle")
SlashCmdList.QUESTITEMPURGE("off")
check(not marked(skinButton) and not warningOf(templateButton):IsShown(), "Off hides generic markings")
SlashCmdList.QUESTITEMPURGE("on")
check(marked(skinButton) and warningOf(templateButton):IsShown(), "On restores generic markings")
completed[11] = true

-- Tooltips: a foreign view must not receive the live character's hints.
GameTooltip:SetOwner(altButton); GameTooltip:SetHyperlink("item:100")
check(#GameTooltip.lines == 0, "Foreign generic view gets no quest tooltip")
GameTooltip:SetOwner(fieldButton); GameTooltip:SetHyperlink("item:100")
check(#GameTooltip.lines > 0, "Own generic view gets the leftover tooltip")

-- Diagnostics for unknown bag addons.
local messages = {}
DEFAULT_CHAT_FRAME.AddMessage = function(_, text) messages[#messages + 1] = text end
GetMouseFoci = function() return { skinButton.Icon } end
SlashCmdList.QUESTITEMPURGE("hover")
check(messages[#messages]:find("generic", 1, true) and messages[#messages]:find("ja", 1, true), "Hover diagnostic explains how a button was read")
GetMouseFoci = function() return { UIParent } end
SlashCmdList.QUESTITEMPURGE("hover")
check(messages[#messages]:find("Kein Item-Button", 1, true) ~= nil, "Hover diagnostic without item button")
SlashCmdList.QUESTITEMPURGE("")
local statusLine
for _, text in ipairs(messages) do if text:find("Item-Buttons", 1, true) then statusLine = text end end
check(statusLine and statusLine:find("andere Taschen-Addons", 1, true), "Status reports generic bag addon buttons")
DEFAULT_CHAT_FRAME.AddMessage = function() end
GetMouseFoci = nil
-- Forbidden or context-restricted frames (secure UI): any method call would error.
local function hostile(name, field, value)
    local f = frame(genericBags, name)
    f.objectType = "ItemButton"; f.bag = 0; f.id = 1
    withIcon(f, "icon", 100)
    f[field] = value
    f.IsObjectType = function() error("Attempt to access forbidden object from code tainted by an AddOn") end
    f.GetParent = function() error("Attempt to access forbidden object from code tainted by an AddOn") end
    return f
end
local forbidden = hostile("GenericForbidden1", "IsForbidden", function() return true end)
local restricted = hostile("GenericRestricted1", "CanBeAccessedInContext", function() return false end)
local throwing = hostile("GenericThrowing1", "IsForbidden", function() error("forbidden") end)
local ok, err = pcall(function() event("BAG_UPDATE_DELAYED"); advance(0.2) end)
check(ok, "Scanning forbidden/restricted frames raises no error: " .. tostring(err))
check(#forbidden.children == 0 and #restricted.children == 0 and #throwing.children == 0,
    "Forbidden or context-restricted frames are never decorated")
-- An unexpected error during a scan must not block later scans for the session.
local enumerate = EnumerateFrames
EnumerateFrames = function() error("unexpected") end
ok = pcall(function() event("BAG_UPDATE_DELAYED"); advance(0.2) end)
check(ok, "An error inside the frame scan is contained")
EnumerateFrames = enumerate
local afterError = itemButton(genericBags, "GenericAfterError1")
afterError.bag = 0; afterError.id = 1; withIcon(afterError, "icon", 100)
event("BAG_UPDATE_DELAYED"); advance(0.2)
check(marked(afterError), "Scanning resumes after a failed scan")
GetMouseFoci = function() return { restricted } end
ok = pcall(SlashCmdList.QUESTITEMPURGE, "hover")
check(ok, "Hover diagnostic survives a restricted frame under the mouse")
GetMouseFoci = nil
check(#deletes == deletesBeforeGeneric, "Generic bag support never touches the inventory")
EnumerateFrames = nil
