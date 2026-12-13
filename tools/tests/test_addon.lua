local ns = TEST_NS
local passed = 0
local function check(value, message)
    assert(value, message)
    passed = passed + 1
end

local items = {
    [100] = {class = 12, relatedQuests = {10}}, [101] = {class = 12, relatedQuests = {10, 11}},
    [102] = {startQuest = 12}, [103] = {class = 12}, [104] = {questRewards = {10}},
    [105] = {startQuest = 0}, [106] = {class = 12}, [107] = {class = 12}, [108] = {class = 12}, [109] = {class = 12},
    [110] = {class = 7, relatedQuests = {10, 11}}, [111] = {class = 7, relatedQuests = {10}},
}
local quests = {
    [10] = {objectives = {[3] = {{100, nil, 2}}}},
    [11] = {sourceItemId = 106}, [12] = {requiredSourceItems = {107}},
    [13] = {startedBy = {[3] = {108}}}, [14] = {objectives = {[3] = {{109}}}},
}
local active, completed = {}, {}
local db = { Quest = {}, Item = {}, RequireContract = function() return true end }
db.Item.Get = function(id, key) return items[id] and items[id][key] end
db.Item.Exists = function(id) return items[id] ~= nil end
db.Quest.Exists = function(id) return quests[id] ~= nil end
db.Quest.GetAllIds = function() return {10, 11, 12, 13, 14} end
db.Quest.GetAll = function(id, keys)
    local result = { n = #keys }
    for i, key in ipairs(keys) do result[i] = quests[id][key] end
    return result
end
db.Quest.Get = function(id, key)
    if key == "name" then return "Quest " .. id end
    return quests[id] and quests[id][key]
end
db.Quest.SetOverlay = function() end
db.Item.SetOverlay = function() end
db.InvalidateCache = function() end
local function onQuest(id) return active[id] == true end
local function isCompleted(id) return completed[id] == true end
local c = ns.NewClassifier(db, onQuest)
c:Begin()
check(c:Classify(100) == "loading", "No red border before indexing finishes")
while not c:Step(2) do end
check(c.processed == 5, "Every quest indexed in chunks")
check(c:Classify(100) == "orphan", "Known objective without log quest")
active[10] = true; c:Invalidate()
check(c:Classify(100) == "active", "Active objective")
check(c:Classify(101) == "active", "Any active association protects shared item")
completed[10] = true; c:Invalidate()
active[10] = nil; c:Invalidate()
completed[11] = true
check(c:Classify(102) == "orphan", "Quest starter")
check(c:Classify(103) == "unknown", "Unmapped quest-class item stays unmarked")
check(c:Classify(104) == "unrelated", "Rewards are not quest items")
check(c:Classify(105) == "unrelated", "Zero is not a quest ID")
check(c:Classify(999) == "unknown", "Missing DB item")
for _, id in ipairs({106,107,108,109}) do check(c:Classify(id) == "orphan", "Reverse quest association " .. id) end
active[11] = true; c:Invalidate()
check(c:Classify(106) == "active", "Source item protected even without reverse item record")
active[11] = nil; c:Invalidate()

check(c:GetSharedQuestWarning(100, isCompleted) == nil, "Duplicate references to one quest do not warn")
check(c:GetSharedQuestWarning(101, isCompleted) == nil, "All associated quests completed suppress warning")
completed[11] = nil
local warningKind, warningQuests = c:GetSharedQuestWarning(101, isCompleted)
check(warningKind == "yellow" and #warningQuests == 1 and warningQuests[1].id == 11,
    "Other unfinished quest warns and completed quest is omitted")
quests[11].specialFlags = 1
check(c:GetSharedQuestWarning(101, isCompleted) == "blue", "Unfinished repeatable quest uses blue")
completed[10] = nil
check(c:GetSharedQuestWarning(101, isCompleted) == "yellow", "Mixed unfinished quests prefer yellow")
completed[10] = true; completed[11] = true
check(c:GetSharedQuestWarning(101, isCompleted) == nil, "Turned-in repeatable quest does not keep warning")
active[11] = true
check(c:GetSharedQuestWarning(101, isCompleted) == "blue", "Reaccepted repeatable quest warns despite historical completion")
active[11] = nil; completed[11] = nil; quests[11].specialFlags = 0
for _, flag in ipairs({4096,32768,65536}) do
    quests[11].questFlags = flag
    check(c:GetSharedQuestWarning(101, isCompleted) == "blue", "Recurring quest flag " .. flag)
end
quests[11].questFlags = nil; completed[11] = true
check(c:GetSharedQuestWarning(999, isCompleted) == nil, "Unknown item has no warning")
check(c:Classify(110) == "unrelated", "Normal material with completed quests remains unmarked")
check(not c:IsCompletedItem(110, isCompleted), "Normal materials never enter leftover checklist")
active[10] = true; c:Invalidate()
check(c:Classify(110) == "active_material", "Normal material is marked only for an active requirement")
active[10] = nil; c:Invalidate()
check(c:Classify(110) == "unrelated", "Abandoning or turning in removes normal material eligibility")
local categoryClassifier = ns.NewClassifier(db, onQuest, function(id) if id == 111 then return 7, 4 end end)
categoryClassifier:Begin(); while not categoryClassifier:Step(10) do end
check(categoryClassifier:Classify(111) == "orphan", "Client quest binding identifies a quest item outside class 12")
check(categoryClassifier:Classify(110) == "unrelated", "Ordinary goods without quest binding stay excluded")

c:Begin()
check(c:GetSharedQuestWarning(101, isCompleted) == nil, "No warning during rebuild")
while not c:Step(2) do end

-- A frame harness intentionally leaves unknown members nil, catching nonexistent APIs.
local frames, timers, time, combat, cursor, inventory, deletes = {}, {}, 0, false, nil, {}, {}
local prices, itemRequests = {}, {}
local Methods = {}
local noop = function() end
for _, method in ipairs({"SetPoint","ClearAllPoints","SetAllPoints","EnableMouse","SetFrameStrata","SetClampedToScreen",
    "SetMovable","RegisterForDrag","RegisterForClicks","SetHighlightTexture","SetJustifyH","SetColorTexture",
    "SetVertexColor","StartMoving","StopMovingOrSizing","SetOwner","SetHyperlink","AddLine"}) do Methods[method] = noop end
function Methods:SetSize(w,h) self.w,self.h=w,h end
function Methods:SetWidth(w) self.w=w end
function Methods:SetHeight(h) self.h=h end
function Methods:GetWidth() return self.w or 140 end
function Methods:SetText(t) self.text=t; if self.fontString then self.fontString.text=t end end
function Methods:SetFontString(f) self.fontString=f end
function Methods:SetFont(path,size,flags) self.fontSize=size end
function Methods:GetStringWidth() return #(self.text or "") * (self.fontSize or 11) * 0.6 end
function Methods:SetTextColor(r,g,b) self.textColor={r,g,b} end
function Methods:SetJustifyV(v) self.justifyV=v end
function Methods:SetWordWrap(v) self.wordWrap=v end
function Methods:SetBackdrop(v) self.backdrop=v end
function Methods:SetBackdropColor(r,g,b,a) self.background={r,g,b,a} end
function Methods:SetBackdropBorderColor(r,g,b,a) self.borderColor={r,g,b,a} end
function Methods:SetCheckedTexture(v) self.checkedTexture=v end
function Methods:IsEnabled() return self.enabled~=false end
function Methods:GetHeight() return self.h or 0 end
function Methods:SetPoint(...) self.points=self.points or {};self.points[#self.points+1]={...} end
function Methods:ClearAllPoints() self.points={} end
function Methods:SetAllPoints(target) self.allPoints=target or self.parent end
function Methods:SetTexture(t) self.texture=t end
function Methods:SetDesaturated(v) self.desaturated=v end
function Methods:SetVertexColor(r,g,b) self.color={r,g,b} end
function Methods:SetColorTexture(r,g,b,a) self.color={r,g,b,a} end
function Methods:SetAlpha(a) self.alpha=a end
function Methods:SetFrameLevel(l) self.level=l end
function Methods:GetFrameLevel() return self.level or 1 end
function Methods:GetEffectiveScale() return 1 end
function Methods:GetCenter() return 100,100 end
function Methods:GetID() return self.id or 0 end
function Methods:GetParent() return self.parent end
function Methods:GetOwner() return self.owner end
function Methods:SetOwner(owner) self.owner=owner end
function Methods:GetPrimaryTooltipData() return self.tooltipData end
function Methods:ClearLines() self.lines={} end
function Methods:AddLine(text,r,g,b) self.lines=self.lines or {};self.lines[#self.lines+1]={text=text,r=r,g=g,b=b} end
function Methods:SetHyperlink(link)
    self:ClearLines()
    self.tooltipData={id=tonumber(link:match("item:(%d+)"))}
    if TEST_TOOLTIP_CALLBACK then TEST_TOOLTIP_CALLBACK(self,self.tooltipData) end
end
function Methods:RebuildFromTooltipInfo()
    if not self.tooltipData then return end
    self:ClearLines()
    TEST_TOOLTIP_CALLBACK(self,self.tooltipData)
end
function Methods:GetChildren() return unpack(self.children) end
function Methods:IsShown() return self.shown ~= false end
function Methods:IsVisible() return self:IsShown() and (not self.parent or self.parent:IsVisible()) end
function Methods:SetScript(key, callback) self.scripts[key]=callback end
function Methods:HookScript(key, callback)
    local previous=self.scripts[key]
    self.scripts[key]=function(...) if previous then previous(...) end; callback(...) end
end
function Methods:Show()
    local was=self:IsShown();self.shown=true
    if not was and self.scripts.OnShow then self.scripts.OnShow(self) end
end
function Methods:Hide()
    local was=self:IsShown();self.shown=false
    if was and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function Methods:SetShown(value) if value then self:Show() else self:Hide() end end
function Methods:SetChecked(v) self.checked=v end
function Methods:GetChecked() return self.checked end
function Methods:SetEnabled(v)
    local before=self:IsEnabled();self.enabled=not not v
    local callback=self.scripts[self.enabled and "OnEnable" or "OnDisable"]
    if before~=self.enabled and callback then callback(self) end
end
function Methods:SetScrollChild(v) self.scrollChild=v end
function Methods:RegisterEvent(e) self.events[e]=true end
local function frame(parent, name)
    local result=setmetatable({parent=parent,children={},scripts={},events={}}, {__index=Methods})
    if parent then table.insert(parent.children,result) end
    if name then _G[name]=result end
    frames[#frames+1]=result
    return result
end
function Methods:CreateTexture()
    local r=frame(nil);r.parent=self;r.regionKind="texture";self.regions=self.regions or {};table.insert(self.regions,r);return r
end
function Methods:CreateFontString()
    local r=frame(nil);r.parent=self;r.regionKind="text";self.regions=self.regions or {};table.insert(self.regions,r);return r
end
function CreateFrame(kind,name,parent,template)
    local result=frame(parent,name)
    if template == "BasicFrameTemplateWithInset" then result.TitleText=frame(nil) end
    return result
end
function hooksecurefunc(target,key,callback)
    if type(target)=="string" then target,key,callback=_G,target,key end
    local old=target[key]
    assert(type(old)=="function", "Hook must target an existing function")
    target[key]=function(...) local result={old(...)};callback(...);return unpack(result) end
end
UIParent=frame(nil);Minimap=frame(UIParent);GameTooltip=frame(nil)
DEFAULT_CHAT_FRAME={AddMessage=function(_, text) end}
UISpecialFrames={};SlashCmdList={};StaticPopupDialogs={};CANCEL="Abbrechen"
function StaticPopup_Hide(which)
    local popup=TEST_POPUP
    if popup and popup.which==which then
        TEST_POPUP=nil
        local handler=StaticPopupDialogs[which].OnHide
        if handler then handler(popup,popup.data) end
    end
end
function StaticPopup_Show(which, text, unused, data)
    StaticPopup_Hide(which)
    TEST_POPUP={which=which,data=data,text=text}
    return TEST_POPUP
end
function GetLocale() return TEST_LOCALE or "deDE" end
function InCombatLockdown() return combat end
function GetCursorInfo() return cursor end
function debugprofilestop() return time*1000 end
C_Timer={After=function(delay,callback) timers[#timers+1]={due=time+math.max(delay,0.001),callback=callback} end}
local function advance(seconds)
    local stop=time+seconds
    local n=0
    while true do
        table.sort(timers,function(a,b)return a.due<b.due end)
        if not timers[1] or timers[1].due>stop then break end
        local task=table.remove(timers,1);time=task.due;task.callback();n=n+1
        assert(n<10000,"Timer feedback loop")
    end
    time=stop
end
ItemLocation={CreateFromBagAndSlot=function(_,bag,slot)return {bagID=bag,slotIndex=slot} end}
C_QuestLog={IsOnQuest=onQuest,IsQuestFlaggedCompleted=isCompleted}
Enum={BagIndex={CharacterBankTab_1=6,CharacterBankTab_9=14},BankType={Character=0},TooltipDataType={Item=0}}
TooltipDataProcessor={AddTooltipPostCall=function(_,callback) TEST_TOOLTIP_CALLBACK=callback end}
NUM_TOTAL_BAG_FRAMES=4;NUM_CONTAINER_FRAMES=5
C_Container={
    GetContainerNumSlots=function(bag)return inventory[bag] and 4 or 0 end,
    GetContainerItemInfo=function(bag,slot)return inventory[bag] and inventory[bag][slot] end,
    GetContainerItemQuestInfo=function(bag,slot)local i=inventory[bag] and inventory[bag][slot];return i and i.questInfo end,
}
C_Item={
    GetItemInfo=function(value)
        local id=type(value)=="number" and value or tonumber(value:match("item:(%d+)"))
        if prices[id]==false then return nil end
        return "Item "..tostring(id),nil,nil,nil,nil,nil,nil,nil,nil,134400,prices[id] or 0
    end,
    RequestLoadItemDataByID=function(id) itemRequests[id]=(itemRequests[id] or 0)+1 end,
    DoesItemExist=function(loc)return inventory[loc.bagID] and inventory[loc.bagID][loc.slotIndex]~=nil end,
    GetItemGUID=function(loc)return inventory[loc.bagID][loc.slotIndex].guid end,
    DeleteItem=function(guid)
        deletes[#deletes+1]=guid
        for _,bag in pairs(inventory) do for slot,item in pairs(bag) do if item.guid==guid then bag[slot]=nil end end end
    end,
}
local function event(name)
    for _,f in ipairs(frames) do if f.events[name] and f.scripts.OnEvent then f.scripts.OnEvent(f,name) end end
end

TEST_QDB_REQUESTS={}
function GetLibQuestieDB(contract,addonName)
    TEST_QDB_REQUESTS[#TEST_QDB_REQUESTS+1]={contract=contract,addon=addonName}
    return db
end
local view=frame(UIParent);view.lastCharacter="player";view.liveCharacter="player"
local bagButton=frame(view)
function bagButton:SetItemDetails(info) self.BGR=info end
function bagButton:UpdateTextures() end
function bagButton:SetItemFiltered() end
local skinFrames={{regionType="ItemButton",region=bagButton}}
Baganator={API={Skins={GetAllFrames=function()return skinFrames end,RegisterListener=function(callback)TEST_SKIN_CALLBACK=callback end}}}
ContainerFrame1=frame(UIParent)
local native=frame(ContainerFrame1);native.icon=frame(nil);native.id=1
function native:GetBagID() return 0 end
inventory[0]={[1]={itemID=100,stackCount=2,guid="Item-100-a",hyperlink="item:100"}}
bagButton:SetItemDetails({itemID=100})
TEST_LOAD("Locale.lua",ns)
TEST_LOAD("UI.lua",ns)
TEST_LOAD("List.lua",ns)
TEST_LOAD("QuestItemPurge.lua",ns)
event("PLAYER_LOGIN");advance(1)
check(QIPMinimapButton~=nil and QIPWindow==nil,"Minimap button exists; checklist opens on demand")
check(ns.DeleteEntry==nil and ns.ValidateDeletion==nil and StaticPopupDialogs.FOREVERQUESTBORDER_DELETE==nil,"No unchecked deletion API or legacy dialog is exported")
check(ns.classifier.ready,"Full initialization finishes")
check(bagButton.children[1]:IsShown(),"Baganator orphan border")
check(native.children[1]:IsShown(),"Blizzard orphan border")
active[10]=true;event("QUEST_LOG_UPDATE");advance(0.1)
check(not bagButton.children[1]:IsShown(),"Accepting quest clears existing border")
check(not native.children[1]:IsShown(),"Native border follows quest changes")
active[10]=nil;event("QUEST_REMOVED");advance(0.1)
view.lastCharacter="alt";bagButton:SetItemDetails({itemID=100});advance(0.1)
check(not bagButton.children[1]:IsShown(),"Offline alt never compared with player's quests")
view.lastCharacter="player";bagButton:SetItemDetails({itemID=100});advance(0.1)
check(bagButton.children[1]:IsShown(),"Own cached view is supported")
bagButton:SetItemDetails({});advance(0.1)
check(not bagButton.children[1]:IsShown(),"Reused empty button clears border")
bagButton:SetItemDetails({itemID=100});advance(0.1)
SlashCmdList.QUESTITEMPURGE("off")
check(not bagButton.children[1]:IsShown(),"Off removes border")
SlashCmdList.QUESTITEMPURGE("on")
check(bagButton.children[1]:IsShown(),"On restores border")
inventory[0][1].questInfo={isActive=true};event("BAG_UPDATE_DELAYED");advance(0.1)
check(not native.children[1]:IsShown(),"Native active hint protects item missing DB association")
inventory[0][1].questInfo=nil

inventory[6]={[2]={itemID=100,stackCount=1,guid="Item-bank",hyperlink="item:100"}}
BankFrame=frame(UIParent)
local nativeBank=frame(BankFrame);nativeBank.Icon=frame(nil)
function nativeBank:GetBankTabID() return 6 end
function nativeBank:GetContainerSlotID() return 2 end
event("BANKFRAME_OPENED");advance(0.1)
check(nativeBank.children[1]:IsShown(),"Forever bank tab API gets its border")
active[10]=true;event("QUEST_LOG_UPDATE");advance(0.1)
check(not nativeBank.children[1]:IsShown(),"Active quest removes bank border")
active[10]=nil;event("QUEST_REMOVED");advance(0.1)
check(QIPCharacterDB.bankScanned and #QIPCharacterDB.bank==1,"Bank snapshot is maintained for checklist")

local lateButton=frame(view)
function lateButton:SetItemDetails(info) self.BGR=info end
lateButton:SetItemDetails({itemID=100})
skinFrames[#skinFrames+1]={regionType="ItemButton",region=lateButton}
combat=true;TEST_SKIN_CALLBACK(skinFrames[#skinFrames])
check(#lateButton.children==0,"New borders are deferred during combat")
combat=false;event("PLAYER_REGEN_ENABLED");advance(0.1)
check(lateButton.children[1]:IsShown(),"Deferred Baganator button attaches after combat")

-- Warning overlays and tooltip callbacks share exactly the same eligibility.
completed[10]=true;completed[11]=nil
bagButton:SetItemDetails({itemID=101})
inventory[0][1]={itemID=101,stackCount=1,guid="Shared-101"}
inventory[6][2]={itemID=101,stackCount=1,guid="Shared-bank-101"}
event("QUEST_LOG_UPDATE");advance(0.1)
local warning=bagButton.children[2]
check(warning:IsShown() and not warning.texture.desaturated,"Baganator yellow warning visible")
check(native.children[2]:IsShown(),"Blizzard bag warning visible")
check(nativeBank.children[2]:IsShown(),"Blizzard bank warning visible")
check(bagButton.children[1]:IsShown(),"Warning can coexist with red border")
GameTooltip:SetOwner(bagButton);GameTooltip:SetHyperlink("item:101")
local function tooltipLine(text)
    for _, line in ipairs(GameTooltip.lines) do
        if line.text:find(text,1,true) then return line end
    end
end
check(tooltipLine("Quest bereits abgegeben")~=nil,"Leftover quest item has its primary red tooltip warning")
check(tooltipLine("Weitere Quests")~=nil,"Tooltip additionally warns about unfinished quest")
check(tooltipLine("Quest 11")~=nil,"Tooltip names the other quest")
check(tooltipLine("noch nicht abgegeben")~=nil,"Tooltip includes unfinished status")
local tooltipSize=#GameTooltip.lines
ns.AddQuestWarningTooltip(GameTooltip,101)
check(#GameTooltip.lines==tooltipSize,"Repeated tooltip hook does not duplicate warning")
GameTooltip:SetHyperlink("item:101")
check(#GameTooltip.lines==tooltipSize,"Tooltip clear permits fresh warning")
quests[11].specialFlags=1;event("QUEST_LOG_UPDATE");advance(0.1)
check(warning.texture.desaturated and warning.texture.color[3]==1 and warning.texture.color[1]<0.3,
    "Repeatable warning converts yellow source to blue")
check(tooltipLine("wiederholbar")~=nil,"Tooltip names repeatability")
completed[11]=true;event("QUEST_LOG_UPDATE");advance(0.1)
check(not warning:IsShown(),"Turning in the last other quest removes warning")
check(tooltipLine("Weitere Quests")==nil,"Completed quests remove the secondary warning from open tooltip")
check(tooltipLine("Quest bereits abgegeben").r==1 and tooltipLine("Quest bereits abgegeben").g<0.3,
    "Fully completed quest items keep the primary red tooltip warning")
check(bagButton.children[1]:IsShown(),"Fully completed quest items keep their red border")
active[11]=true;event("QUEST_LOG_UPDATE");advance(0.1)
check(warning:IsShown() and not bagButton.children[1]:IsShown(),"Active repeatable warning is independent of orphan border")
check(tooltipLine("aktiv")~=nil,"Tooltip reports reaccepted repeatable quest as active")
check(tooltipLine("Quest bereits abgegeben")==nil,"Actively needed items do not get an obsolete-item warning")
active[11]=nil;completed[11]=nil;event("QUEST_LOG_UPDATE");advance(0.1)
view.lastCharacter="alt";bagButton:SetItemDetails({itemID=101});advance(0.1)
GameTooltip:SetHyperlink("item:101")
check(not warning:IsShown() and #GameTooltip.lines==0,"Alt inventory neither warns nor gets current-player tooltip")
view.lastCharacter="player";bagButton:SetItemDetails({itemID=101});advance(0.1)
bagButton:SetItemDetails({})
check(not warning:IsShown(),"Recycling a button hides warning immediately")
advance(0.1)
check(not warning:IsShown(),"Empty button keeps warning hidden")
bagButton:SetItemDetails({itemID=101});advance(0.1)
SlashCmdList.QUESTITEMPURGE("off")
check(not warning:IsShown(),"Disabling bag markings hides warning")
SlashCmdList.QUESTITEMPURGE("on")
check(warning:IsShown(),"Re-enabling bag markings restores warning")
completed[11]=true;event("QUEST_LOG_UPDATE");advance(0.1)
bagButton:SetItemDetails({itemID=100});advance(0.1)
GameTooltip:SetOwner(bagButton);GameTooltip:SetHyperlink("item:100")
check(tooltipLine("Quest bereits abgegeben")~=nil and not warning:IsShown(),
    "Single completed quest warns even without any additional quest")
quests[11].specialFlags=nil

db.Quest.SetOverlay();advance(1)
check(ns.classifier.ready,"Provider correction triggers complete rebuild")
check(#timers==0,"No perpetual polling or frame-discovery loop")
SlashCmdList.QUESTITEMPURGE("list")
check(QIPWindow:IsShown() and TEST_POPUP==nil,"List command opens review checklist without deletion prompt")
check(not QIPWindow.deleteButton.enabled and type(QIPWindow.deleteButton.scripts.OnClick)=="function","Deletion button requires a checkbox selection")

local function visibleRows()
    local result = {}
    for _, row in ipairs(QIPWindow.content.children) do
        if row.entry and row:IsShown() then result[#result + 1] = row end
    end
    return result
end
local function windowButton(text)
    for _, child in ipairs(QIPWindow.children) do if child.text==text then return child end end
    error("Window button missing: " .. text)
end
local function click(button, which)
    if button.scripts.OnClick then button.scripts.OnClick(button, which or "LeftButton") end
end
check(#visibleRows()==2, "Completed quest items from bags and bank remain in checklist")
click(windowButton("Alle wählen"))
check(visibleRows()[1].check:GetChecked() and visibleRows()[2].check:GetChecked(), "Checklist select-all preserves both locations")
local row=visibleRows()[1]
row.check:SetChecked(false);click(row.check)
check(not row.check:GetChecked() and visibleRows()[2].check:GetChecked(), "Each checklist checkbox can be changed independently")
click(QIPMinimapButton)
check(not QIPWindow:IsShown(), "Minimap left-click closes checklist")
click(QIPMinimapButton)
check(QIPWindow:IsShown() and visibleRows()[2].check:GetChecked(), "Minimap left-click reopens list with selection retained")
click(QIPMinimapButton,"RightButton")
check(not QIPDB.enabled and not bagButton.children[1]:IsShown() and not nativeBank.children[1]:IsShown(), "Minimap right-click hides bag and bank markings")
check(QIPWindow:IsShown() and visibleRows()[2].check:GetChecked(), "Right-click does not close list or clear selection")
click(QIPMinimapButton,"RightButton")
check(QIPDB.enabled and bagButton.children[1]:IsShown(), "Second right-click restores markings")
click(windowButton("Auswahl leeren"))
check(not visibleRows()[1].check:GetChecked() and not visibleRows()[2].check:GetChecked(), "Clear selection works without inventory changes")
click(QIPWindow.deleteButton)
check(#deletes==0 and inventory[0][1].itemID==101 and inventory[6][2].itemID==101, "Delete button without any selection cannot request or delete an item")

-- Bank snapshots must use today's quest log, not a stale active flag.
active[10]=true
inventory[6][2].questInfo={isActive=true,questID=10}
event("QUEST_LOG_UPDATE");advance(0.1)
check(#visibleRows()==0, "Active quest removes needed items from checklist")
event("BANKFRAME_CLOSED");advance(0.1)
active[10]=nil;event("QUEST_TURNED_IN");advance(0.1)
check(#visibleRows()==2 and visibleRows()[2].check.enabled, "Turned-in quest reveals cached bank leftover while bank is closed")
check(visibleRows()[2].details.text:find("gespeicherter Bankinhalt",1,true)~=nil, "Closed bank rows are labelled as cached")
QIPCharacterDB.bank[1].nativeQuestID=nil
ns.RefreshList()
check(#visibleRows()==2, "Older bank snapshots with only stale active flag are re-evaluated")
click(windowButton("Alle wählen"))
check(visibleRows()[2].check:GetChecked(), "Cached bank entries remain checkable")
completed[11]=nil;event("QUEST_LOG_UPDATE");advance(0.1)
check(#visibleRows()==2, "Another unfinished quest does not hide a leftover from an already turned-in quest")
check(visibleRows()[1].warning:IsShown() and visibleRows()[2].warning:IsShown(), "Shared-use warnings appear in both bag and cached-bank checklist rows")
check(not visibleRows()[1].warning.texture.desaturated, "Unfinished one-time quest gives yellow warning in checklist")
visibleRows()[1].scripts.OnEnter()
check(tooltipLine("Quest bereits abgegeben")~=nil and tooltipLine("Quest 11")~=nil, "Checklist tooltip explains both the completed quest and the unfinished use")
quests[11].specialFlags=1;event("QUEST_LOG_UPDATE");advance(0.1)
check(visibleRows()[1].warning.texture.desaturated and #visibleRows()==2, "Unfinished repeatable quest gives blue warning without hiding list entry")
click(QIPMinimapButton,"RightButton")
check(#visibleRows()==2 and not visibleRows()[1].warning:IsShown(), "Right-click hides list warnings without removing the entries")
click(QIPMinimapButton,"RightButton")
check(visibleRows()[1].warning:IsShown(), "Right-click restores checklist warning")
quests[11].specialFlags=nil
completed[10]=nil;event("QUEST_LOG_UPDATE");advance(0.1)
check(#visibleRows()==0, "Items with no completed associated quest do not enter leftover checklist")
completed[10]=true;event("QUEST_LOG_UPDATE");advance(0.1)
check(#visibleRows()==2, "Turning in just one association adds leftovers to the checklist")
completed[11]=true;event("QUEST_LOG_UPDATE");advance(0.1)
check(#visibleRows()==2 and not visibleRows()[1].warning:IsShown(), "Completing all related quests clears warning but retains checklist entries")

-- Trade goods share quest data, but must never become red leftovers.
inventory[0][1]={itemID=110,stackCount=20,guid="Trade-bag",hyperlink="item:110"}
inventory[6][2]={itemID=110,stackCount=20,guid="Trade-bank",hyperlink="item:110"}
bagButton:SetItemDetails({itemID=110})
event("BANKFRAME_OPENED");event("BAG_UPDATE_DELAYED");advance(0.1)
GameTooltip:SetOwner(bagButton);GameTooltip:SetHyperlink("item:110")
check(not bagButton.children[1]:IsShown() and not native.children[1]:IsShown() and not nativeBank.children[1]:IsShown(), "Normal materials have no red border after completed quests")
check(not warning:IsShown() and #GameTooltip.lines==0 and #visibleRows()==0, "Inactive materials have no triangle, tooltip warning or list entry")
active[11]=true;quests[11].specialFlags=1;event("QUEST_ACCEPTED");advance(0.1)
GameTooltip:SetHyperlink("item:110")
check(bagButton.children[1]:IsShown() and native.children[1]:IsShown() and nativeBank.children[1]:IsShown(), "Active quest material is marked in both bag UIs and bank")
check(bagButton.children[1].edges[1].color[2]==1 and bagButton.children[1].edges[1].color[1]<0.2, "Active material border is green")
check(tooltipLine("Material für eine aktive Quest")~=nil and tooltipLine("Quest 11")~=nil and tooltipLine("Quest 10")==nil, "Material tooltip lists only currently active requirements")
check(warning:IsShown() and warning.texture.desaturated and tooltipLine("wiederholbar")~=nil, "Material repeatable triangle has a matching tooltip explanation")
check(#visibleRows()==0, "Active materials never enter completed-item checklist")
click(QIPMinimapButton,"RightButton")
check(not bagButton.children[1]:IsShown() and not warning:IsShown() and not nativeBank.children[1]:IsShown(), "Right-click also hides green borders and warning triangles")
click(QIPMinimapButton,"RightButton")
check(bagButton.children[1]:IsShown() and warning:IsShown(), "Right-click restores green border and triangle")
active[11]=nil;event("QUEST_TURNED_IN");advance(0.1)
check(not bagButton.children[1]:IsShown() and not nativeBank.children[1]:IsShown() and not warning:IsShown(), "Turning in removes all material markings")
check(#GameTooltip.lines==0, "Turning in clears material information from already open tooltip")
active[10]=true;event("QUEST_ACCEPTED");advance(0.1)
check(native.children[1]:IsShown(), "Another accepted quest marks material again")
active[10]=nil;event("QUEST_REMOVED");advance(0.1)
check(not native.children[1]:IsShown() and #visibleRows()==0, "Abandoning quest clears material marking without listing leftovers")
check(SLASH_QUESTITEMPURGE1=="/qip" and QIPWindow.TitleText.text:find("Quest Item Purge (QIP)",1,true), "Addon uses QIP command and branding")
check(#deletes==0 and TEST_POPUP==nil, "All list, tooltip and marker interactions leave inventory untouched")

return passed
