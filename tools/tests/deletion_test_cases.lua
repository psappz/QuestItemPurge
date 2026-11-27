-- This file is appended inside test_addon.lua's scope by run_tests.py.
local realDeleteAPI=C_Item.DeleteItem
local function deletionFixture()
    click(windowButton("Auswahl leeren"))
    for id in pairs(active) do active[id]=nil end
    for id in pairs(completed) do completed[id]=nil end
    completed[10]=true;completed[11]=true
    quests[11].specialFlags=nil
    combat=false;cursor=nil;C_Item.DeleteItem=realDeleteAPI;prices={};itemRequests={}
    ns.classifier.ready=true;ns.classifier:Invalidate()
    inventory={
        [0]={
            [1]={itemID=100,stackCount=2,guid="Checked-A",hyperlink="item:100"},
            [2]={itemID=100,stackCount=2,guid="Checked-B",hyperlink="item:100"},
            [3]={itemID=110,stackCount=20,guid="Never-material",hyperlink="item:110"},
        },
        [6]={[2]={itemID=100,stackCount=2,guid="Checked-bank",hyperlink="item:100"}},
    }
    QIPWindow:Show()
    event("BANKFRAME_OPENED");event("QUEST_LOG_UPDATE");advance(0.1)
    assert(#visibleRows()==3)
    assert(not TEST_POPUP)
end
local function findRow(bag,slot)
    for _, row in ipairs(visibleRows()) do
        if row.entry.bag==bag and row.entry.slot==slot then return row end
    end
    error("Missing row: "..bag..":"..slot)
end
local function mark(bag,slot,value)
    local row=findRow(bag,slot)
    row.check:SetChecked(value);click(row.check)
end
local function confirm(popup)
    popup=popup or TEST_POPUP
    assert(popup,"Expected confirmation dialog")
    StaticPopupDialogs[popup.which].OnAccept(popup,popup.data)
    if TEST_POPUP==popup then StaticPopup_Hide(popup.which) end
end
local function request(bag,slot)
    mark(bag,slot,true)
    click(QIPWindow.deleteButton)
    assert(TEST_POPUP,"Checked stack should open confirmation")
    return TEST_POPUP
end

-- Every subset of three identical items: only the checked GUIDs may be deleted.
local slots={{0,1,"Checked-A"},{0,2,"Checked-B"},{6,2,"Checked-bank"}}
for mask=0,7 do
    deletionFixture()
    local authorized={}
    local count=0
    for index,location in ipairs(slots) do
        if math.floor(mask / 2^(index-1)) % 2==1 then
            mark(location[1],location[2],true)
            authorized[location[3]]=true;count=count+1
        end
    end
    local before=#deletes
    for index=1,count do
        if index==1 then click(QIPWindow.deleteButton) end
        local popup=TEST_POPUP
        check(popup and authorized[popup.data.entry.guid], "Only a checked identical-item stack can be offered for deletion")
        check(#deletes==before+index-1,"Opening the confirmation does not delete anything")
        confirm(popup)
        check(#deletes==before+index and deletes[#deletes]==popup.data.entry.guid,"One confirmation deletes only its exact GUID")
        confirm(popup)
        check(#deletes==before+index,"Replaying an accepted confirmation cannot delete twice")
        advance(0.5)
        check(#deletes==before+index,"Advancing the queue never deletes the next stack")
        check((TEST_POPUP~=nil)==(index<count),"One click starts all selected questions, one at a time")
    end
    click(QIPWindow.deleteButton)
    check(not TEST_POPUP and #deletes==before+count,"No remaining checks means no deletion action")
    for _,location in ipairs(slots) do
        local present=inventory[location[1]][location[2]]~=nil
        check(present==not authorized[location[3]],"Unchecked inventory and bank stacks survive every selection subset")
    end
    check(inventory[0][3].guid=="Never-material","Ordinary materials cannot be touched by checklist deletion")
end

deletionFixture()
local before=#deletes
StaticPopupDialogs.QIP_DELETE_SELECTED.OnAccept(nil,{entry={bag=0,slot=1,itemID=100,count=2,guid="Checked-A"}})
check(#deletes==before,"An arbitrary item cannot invoke the private deletion action")
local old=request(0,2)
mark(0,2,false)
check(not TEST_POPUP,"Removing the check cancels the open confirmation")
confirm(old)
check(#deletes==before,"Removed checkbox cannot be bypassed by a stale confirmation")
mark(0,2,true);click(QIPWindow.deleteButton)
local fresh=TEST_POPUP
confirm(old)
check(#deletes==before and TEST_POPUP==fresh,"Rechecking does not revive earlier consent")
confirm(fresh)
check(#deletes==before+1 and deletes[#deletes]=="Checked-B" and inventory[0][1]~=nil,"New explicit consent deletes only the rechecked stack")

deletionFixture();before=#deletes
old=request(0,1)
click(windowButton("Auswahl leeren"));confirm(old)
check(#deletes==before and not TEST_POPUP,"Clear selection revokes pending deletion")
old=request(0,1)
StaticPopupDialogs.QIP_DELETE_SELECTED.OnCancel(old,old.data)
StaticPopup_Hide(old.which)
check(QIPWindow.deleteButton.enabled,"Canceling the dialog makes the delete button usable again")
confirm(old)
check(#deletes==before,"Canceled dialog cannot later delete its stack")

-- Each mutation occurs after opening the dialog and before the final click,
-- deliberately without a normal refresh event to exercise the final live checks.
local changes={
    {"changed stack size",function() inventory[0][1].stackCount=3 end},
    {"same item and count but different GUID",function() inventory[0][1].guid="Replacement" end},
    {"different item in selected slot",function() inventory[0][1].itemID=101 end},
    {"empty slot",function() inventory[0][1]=nil end},
    {"same stack moved to another slot",function() inventory[0][4]=inventory[0][1];inventory[0][1]=nil end},
    {"locked item",function() inventory[0][1].isLocked=true end},
    {"new active quest",function() active[10]=true end},
    {"completion flag removed",function() completed[10]=nil end},
    {"native active hint",function() inventory[0][1].questInfo={isActive=true} end},
    {"native quest ID active",function() active[99]=true;inventory[0][1].questInfo={questID=99} end},
    {"quest database rebuilding",function() ns.classifier.ready=false end},
    {"combat",function() combat=true end},
    {"occupied cursor",function() cursor="item" end},
    {"missing delete API",function() C_Item.DeleteItem=nil end},
    {"missing item GUID",function() inventory[0][1].guid=nil end},
}
for _,change in ipairs(changes) do
    deletionFixture();before=#deletes
    old=request(0,1)
    change[2]()
    confirm(old)
    check(#deletes==before,"Final confirmation refuses "..change[1])
end

deletionFixture();before=#deletes
mark(0,1,true)
inventory[0][1].stackCount=9
click(QIPWindow.deleteButton)
check(not TEST_POPUP and #deletes==before,"Changed selection is rejected even before opening a dialog")
check(not findRow(0,1).check:GetChecked(),"Changed stack must be explicitly checked again")

deletionFixture();before=#deletes
old=request(0,1)
QIPWindow:Hide();QIPWindow:Show();confirm(old)
check(#deletes==before and not TEST_POPUP,"Closing the checklist revokes its pending confirmation")

deletionFixture();before=#deletes
old=request(0,1)
combat=true;event("PLAYER_REGEN_DISABLED");advance(0.1)
check(not TEST_POPUP and not QIPWindow.deleteButton.enabled,"Entering combat cancels the dialog and disables the button")
confirm(old)
check(#deletes==before,"Combat-canceled confirmation cannot execute later")

deletionFixture();before=#deletes
old=request(6,2)
event("BANKFRAME_CLOSED") -- ns.bankOpen changes immediately, before the queued refresh.
confirm(old)
check(#deletes==before and inventory[6][2]~=nil,"Bank closure blocks an already offered deletion immediately")
advance(0.1)
mark(6,2,true);click(QIPWindow.deleteButton)
check(not TEST_POPUP and #deletes==before,"Cached closed-bank checks are skipped without deletion")
event("BANKFRAME_OPENED");advance(0.1)
mark(6,2,true)
check(findRow(6,2).check:GetChecked() and QIPWindow.deleteButton.enabled,"An open-bank stack can be checked for another run")
click(QIPWindow.deleteButton);confirm()
check(#deletes==before+1 and deletes[#deletes]=="Checked-bank" and inventory[0][1]~=nil,"Open-bank deletion affects only the checked bank GUID")

deletionFixture();before=#deletes
inventory[0][1].guid=nil;ns.RefreshList();mark(0,1,true)
click(QIPWindow.deleteButton)
check(not TEST_POPUP and #deletes==before and not QIPWindow.deleteButton.enabled,"A stack without GUID cannot be deleted")

deletionFixture();before=#deletes
inventory[0][1].itemID=101;inventory[0][1].hyperlink="item:101"
completed[11]=nil;quests[11].specialFlags=1
ns.classifier:Invalidate();ns.RefreshList()
old=request(0,1)
check(old.text:find("2",1,true) and old.text:find("item:101",1,true),"Confirmation displays the exact stack item and quantity")
check(old.text:find("nicht abgegebene",1,true) and old.text:find("wiederholbar",1,true),"Confirmation discloses additional unfinished and repeatable quest uses")
confirm(old)
check(#deletes==before+1 and inventory[0][2]~=nil,"Explicit selection may delete a warned leftover while unchecked stacks remain")

deletionFixture();before=#deletes
old=request(0,1)
C_Item.DeleteItem=function() error("Client denied deletion") end
local ok=pcall(confirm,old)
check(ok and #deletes==before and inventory[0][1]~=nil,"Client rejection keeps inventory and does not crash the addon")
check(not findRow(0,1).check:GetChecked(),"A rejected deletion is not retried automatically")
advance(1)
check(#deletes==before and not TEST_POPUP,"No automatic retry after client rejection")
C_Item.DeleteItem=realDeleteAPI

-- One run owns a fixed snapshot of checked stacks, not all future checks.
deletionFixture();before=#deletes
mark(0,1,true);mark(0,2,true);click(QIPWindow.deleteButton)
mark(6,2,true)
confirm();advance(0.2)
check(TEST_POPUP and TEST_POPUP.data.entry.guid=="Checked-B", "The next original selection is offered automatically")
confirm();advance(0.2)
check(#deletes==before+2 and not TEST_POPUP and inventory[6][2]~=nil,"A newly checked stack is not silently added to the running queue")
check(findRow(6,2).check:GetChecked(),"New selection remains available for a separate user-started run")

deletionFixture();before=#deletes
mark(0,1,true);mark(0,2,true);click(QIPWindow.deleteButton)
local skipping=TEST_POPUP
StaticPopupDialogs.QIP_DELETE_SELECTED.OnAlt(skipping,skipping.data)
StaticPopup_Hide(skipping.which);advance(0.2)
check(#deletes==before and TEST_POPUP.data.entry.guid=="Checked-B","Skip keeps current stack and advances to the next question")
confirm();advance(0.2)
check(#deletes==before+1 and inventory[0][1]~=nil,"Skipping does not delete the skipped stack later")

deletionFixture();before=#deletes
mark(0,1,true);mark(0,2,true);click(QIPWindow.deleteButton)
confirm();click(windowButton("Durchlauf stoppen"));advance(0.2)
check(#deletes==before+1 and not TEST_POPUP and inventory[0][2]~=nil,"Stop cancels a scheduled next question")

deletionFixture();before=#deletes
mark(0,1,true);mark(0,2,true);click(QIPWindow.deleteButton)
mark(0,2,false);confirm();advance(0.2)
check(#deletes==before+1 and inventory[0][2]~=nil and not TEST_POPUP,"Removing a future checkbox excludes it from the queued run")

deletionFixture();before=#deletes
mark(0,1,true);mark(0,2,true);click(QIPWindow.deleteButton)
confirm()
inventory[0][2].guid="Replaced-before-next-question"
advance(0.2)
check(#deletes==before+1 and inventory[0][2]~=nil and not TEST_POPUP,"Each future queue entry is revalidated before it is offered")

-- Vendor protection takes precedence over checking, quest completion and warnings.
deletionFixture();before=#deletes
prices[100]=12345
ns.RefreshList()
check(findRow(0,1).status.text=="Beim Händler verkaufen" and findRow(0,1).value.text:find("2 g",1,true),"Overview identifies sellable items and shows total stack value")
findRow(0,1).scripts.OnEnter()
check(tooltipLine("Beim Händler verkaufen")~=nil,"Vendor protection is also explained in the item tooltip")
click(windowButton("Alle wählen"));click(QIPWindow.deleteButton);advance(0.2)
check(#deletes==before and not TEST_POPUP and #visibleRows()==3,"Sellable stacks are never offered for deletion even when all are checked")
check(QIPWindow.notice.text:find("3 beim Händler verkaufbar",1,true)~=nil,"Run reports all sellable stacks kept for the vendor")
check(QIPWindow.vendorLabel.text:find("3 Stapel",1,true)~=nil,"Vendor summary covers all protected stacks")

deletionFixture();before=#deletes
prices[100]=5
inventory[0][2].itemID=101;inventory[0][2].hyperlink="item:101"
ns.RefreshList();click(windowButton("Alle wählen"));click(QIPWindow.deleteButton)
check(TEST_POPUP and TEST_POPUP.data.entry.itemID==101 and #deletes==before,"Sellable first stack is skipped and the next unsellable stack is offered")
check(TEST_POPUP.text:find("Quest 10 (10)",1,true) and TEST_POPUP.text:find("Quest 11 (11)",1,true),"Confirmation names every completed quest associated with the item")
confirm();advance(0.2)
check(#deletes==before+1 and inventory[0][1] and inventory[6][2],"Mixed run deletes only the confirmed unsellable stack")
check(QIPWindow.notice.text:find("2 beim Händler verkaufbar",1,true)~=nil,"Mixed run reports sellable skips")

deletionFixture();before=#deletes
old=request(0,1);prices[100]=75;confirm(old);advance(0.2)
check(#deletes==before and inventory[0][1]~=nil,"A price learned after opening confirmation still prevents deletion")
check(QIPWindow.notice.text:find("1 beim Händler verkaufbar",1,true)~=nil,"Late vendor protection is reported")

deletionFixture();before=#deletes
prices[100]=false;ns.RefreshList();mark(0,1,true);click(QIPWindow.deleteButton)
check(#deletes==before and not TEST_POPUP and itemRequests[100]==1,"Uncached price blocks deletion and requests item data once")
check(findRow(0,1).status.text=="Verkaufswert wird geprüft","Unknown vendor value has a visible pending state")
prices[100]=99;event("GET_ITEM_INFO_RECEIVED");advance(0.2)
check(findRow(0,1).status.text=="Beim Händler verkaufen","Loaded price updates the overview without deleting the item")

deletionFixture();before=#deletes
old=request(0,1);prices[100]=false;confirm(old);advance(0.2)
check(#deletes==before and inventory[0][1]~=nil,"Losing price information before confirmation fails closed")

deletionFixture();before=#deletes
prices[100]=false;inventory[0][1].hasNoValue=true
old=request(0,1);confirm(old);advance(0.2)
check(#deletes==before+1 and inventory[0][2]~=nil,"Live no-value flag permits only the confirmed unsellable stack")

deletionFixture();before=#deletes
prices[100]=1;inventory[0][1].hasNoValue=true
mark(0,1,true);click(QIPWindow.deleteButton)
check(#deletes==before and not TEST_POPUP,"A positive vendor price overrides a contradictory no-value flag")

deletionFixture();before=#deletes
mark(0,1,true);mark(0,2,true);click(QIPWindow.deleteButton)
confirm();QIPWindow:Hide();advance(0.2)
check(#deletes==before+1 and not TEST_POPUP and inventory[0][2]~=nil,"Closing the overview between questions cancels scheduled continuation")

-- Capture the real Lua-created frame tree for an offline layout preview.
deletionFixture()
prices[100]=3150
inventory[0][2].itemID=101;inventory[0][2].hyperlink="|cffffffffDrachenschuppenfragment|r"
-- Item links for lookup remain proper even when display names are available.
inventory[0][2].hyperlink="|cffffffff|Hitem:101|h[Drachenschuppenfragment]|h|r"
inventory[0][1].hyperlink="|cffffffff|Hitem:100|h[Verzauberte Mondsteinphiole]|h|r"
inventory[6][2].itemID=109;inventory[6][2].hyperlink="|cffffffff|Hitem:109|h[Altes Relikt des Ordens]|h|r"
completed[14]=true;completed[11]=nil;quests[11].specialFlags=1
local originalQuestGet=db.Quest.Get
db.Quest.Get=function(id,key)
    if key=="name" then return ({[10]="Die Rückkehr des Drachen",[11]="Erneute Vorräte für den Orden",[14]="Das vergessene Vermächtnis"})[id] or originalQuestGet(id,key) end
    return originalQuestGet(id,key)
end
ns.classifier:Invalidate();ns.RefreshList();mark(0,2,true)
TEST_PREVIEW_FRAME=QIPWindow
