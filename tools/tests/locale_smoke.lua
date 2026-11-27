local function click(button,which) button.scripts.OnClick(button,which or "LeftButton") end
local function rows()
    local found={}
    for _,row in ipairs(QIPWindow.content.children) do if row.entry and row:IsShown() then found[#found+1]=row end end
    return found
end
local function hasLine(text)
    for _,line in ipairs(GameTooltip.lines or {}) do if line.text:find(text,1,true) then return true end end
    return false
end
local function button(text)
    for _,child in ipairs(QIPWindow.children) do if child.text==text then return child end end
    error("Missing localized button: "..text)
end
local function confirm()
    local popup=assert(TEST_POPUP)
    StaticPopupDialogs[popup.which].OnAccept(popup,popup.data)
    StaticPopup_Hide(popup.which)
    advance(0.2)
end
inventory[0][2]={itemID=100,stackCount=3,guid="Locale-unchecked",hyperlink="item:100"}
click(QIPMinimapButton)
check(QIPWindow:IsShown() and #rows()==2,"Localized minimap opens populated list")
check(QIPWindow.deleteButton.text==string.format(EXPECTED["Delete selection (%d)"],0),"Localized selection button")
button(EXPECTED["Select all"]);button(EXPECTED["Clear selection"]);button(EXPECTED["Refresh"])
rows()[1].check:SetChecked(true);click(rows()[1].check)
click(QIPWindow.deleteButton)
check(TEST_POPUP and #deletes==0,"Localized delete action still requires confirmation")
check(TEST_POPUP.text:find(EXPECTED["\n\nAssociated turned-in quests:\n"],1,true),"Localized confirmation includes quest heading")
check(TEST_POPUP.text:find("Quest 10 (10)",1,true),"Localized confirmation preserves provider quest names")
check(StaticPopupDialogs.QIP_DELETE_SELECTED.button1==EXPECTED["Delete stack"] and
    StaticPopupDialogs.QIP_DELETE_SELECTED.button2==EXPECTED["Stop review"] and
    StaticPopupDialogs.QIP_DELETE_SELECTED.button3==EXPECTED["Skip"],"All confirmation choices localized")
confirm()
check(#deletes==1 and inventory[0][2]~=nil,"Localized confirmation deletes only the checked stack")
prices[100]=5;ns.RefreshList()
check(rows()[1].status.text==EXPECTED["Sell to a vendor"],"Localized vendor recommendation")
click(button(EXPECTED["Select all"]));click(QIPWindow.deleteButton)
check(not TEST_POPUP and #deletes==1,"Vendor guard survives in every locale")
rows()[1].scripts.OnEnter()
check(hasLine(EXPECTED["QIP: Sell to a vendor — do not delete."]),"Vendor tooltip localized")
QIPMinimapButton.scripts.OnEnter()
check(hasLine(EXPECTED["Right-click: toggle markings"]),"Minimap instructions localized")
click(QIPMinimapButton,"RightButton");check(QIPDB.enabled==false,"Locale does not affect toggle")
click(QIPMinimapButton,"RightButton")
-- Actual starter labels, missing provider names, and repeatability protection.
prices[102]=0;completed[12]=true
inventory[0][1]={itemID=102,stackCount=1,guid="Locale-starter"}
local getQuest=db.Quest.Get
db.Quest.Get=function(id,key) if key=="name" then return nil end return getQuest(id,key) end
ns.classifier:Invalidate();ns.RefreshList()
check(rows()[1].name.text==EXPECTED["Item"].." 102","Missing item name fallback localized")
check(rows()[1].quest.text==EXPECTED["Quest"].." 12 (12)","Missing quest name fallback localized")
rows()[1].check:SetChecked(true);click(rows()[1].check);click(QIPWindow.deleteButton)
check(TEST_POPUP.text:find(EXPECTED["\n\nStarts only turned-in, non-repeatable or unavailable quests."],1,true),"Starter explanation localized")
quests[12].specialFlags=1;confirm()
check(#deletes==1 and #rows()==1,"Repeatable starter remains protected in every locale")
quests[12].specialFlags=nil;db.Quest.Get=getQuest
-- Exercise localized chat, status diagnostics and empty/reloading list.
SlashCmdList.QUESTITEMPURGE("item 100");SlashCmdList.QUESTITEMPURGE("")
inventory[0][1]=nil;completed[10]=nil;ns.classifier:Invalidate();ns.RefreshList()
check(QIPWindow.empty.text==EXPECTED["No leftover items from turned-in quests found."],"Empty list localized")
SlashCmdList.QUESTITEMPURGE("refresh")
ns.RefreshList()
check(QIPWindow.empty.text==EXPECTED["Reading QuestieDB …"],"Loading message localized")
advance(1)
completed[10]=true;completed[12]=true;ns.classifier:Invalidate();ns.RefreshList()
inventory[0][1]={itemID=102,stackCount=1,guid="Preview-starter"}
inventory[6]={[1]={itemID=101,stackCount=2,guid="Preview-shared",hyperlink="item:101"}}
completed[11]=nil;quests[11].specialFlags=1
event("BANKFRAME_OPENED");advance(0.2)
rows()[1].check:SetChecked(true);click(rows()[1].check)
TEST_PREVIEW_FRAME=QIPWindow
return passed
