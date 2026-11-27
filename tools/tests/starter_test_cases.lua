-- Quest starters must be evaluated using their actual starting quests.
items[112]={class=15}
quests[13].startedBy[3]={108,112}
ns.classifier:Begin();while not ns.classifier:Step(10) do end
check(ns.classifier:IsQuestItem(112),"Reverse-only quest starter is a quest item even outside class 12")
local starterStatus=ns.classifier:Classify(112)
check(starterStatus=="orphan" or starterStatus=="pending","Reverse-only starter is not treated as ordinary trade goods")
check(starterStatus==(completed[13] and "orphan" or "pending"),"Starter of a quest still ahead is pending, not a leftover")
local function starterFixture(itemID,questID)
    deletionFixture()
    completed[questID]=true
    inventory[0][1].itemID=itemID;inventory[0][1].hyperlink="item:"..itemID
    ns.classifier:Invalidate();ns.RefreshList()
end
for _,fixture in ipairs({{102,12},{112,13}}) do
    starterFixture(fixture[1],fixture[2]);before=#deletes
    check(findRow(0,1).entry.itemID==fixture[1],"Completed one-time starter is in the list")
    old=request(0,1)
    check(old.text:find("nicht wiederholbare",1,true) and old.text:find("Quest "..fixture[2],1,true),"Starter confirmation explains the completed starting quest")
    confirm(old);advance(0.2)
    check(#deletes==before+1 and inventory[0][2]~=nil,"Only the checked and confirmed starter stack is deleted")
end
starterFixture(102,12)
items[102].relatedQuests={10};completed[12]=nil
ns.classifier:Invalidate();ns.RefreshList()
check(#visibleRows()==2,"A completed consumption quest cannot release an unfinished starter")
completed[12]=true;ns.classifier:Invalidate();ns.RefreshList()
check(#visibleRows()==3,"Completing the actual starting quest releases the starter")
active[12]=true;ns.classifier:Invalidate();ns.RefreshList()
check(#visibleRows()==2,"A starter for an accepted quest is protected even if historically completed")
active[12]=nil;items[102].relatedQuests=nil
for _,flags in ipairs({{1,0},{0,4096},{0,32768},{0,65536}}) do
    starterFixture(102,12);before=#deletes
    old=request(0,1)
    quests[12].specialFlags=flags[1];quests[12].questFlags=flags[2]
    confirm(old);advance(0.2)
    check(#deletes==before and inventory[0][1]~=nil,"Repeatability learned after confirmation opens blocks deletion")
    check(#visibleRows()==2,"Completed repeatable, daily, weekly or monthly starters are excluded")
    quests[12].specialFlags=nil;quests[12].questFlags=nil
end
starterFixture(112,13)
quests[13].specialFlags=1;ns.RefreshList()
check(#visibleRows()==2,"Reverse-only repeatable starters are excluded too")
quests[13].specialFlags=nil
starterFixture(102,12);before=#deletes
prices[102]=120;ns.RefreshList();mark(0,1,true);click(QIPWindow.deleteButton)
check(#deletes==before and not TEST_POPUP and findRow(0,1).status.text=="Beim Händler verkaufen","Completed starters retain vendor protection")
-- Two distinct start quests: never discard the remaining uncompleted start.
items[112].startQuest=12
starterFixture(112,13)
check(#visibleRows()==2,"Multi-quest starter stays protected while any starting quest is unfinished")
completed[12]=true;ns.RefreshList()
check(#visibleRows()==3,"All starting quests completed and one-time permits listing")
items[112].startQuest=9999;completed[9999]=true;ns.RefreshList()
check(#visibleRows()==2,"Missing starting quest metadata cannot prove non-repeatability")
items[112].startQuest=nil
-- Bank snapshots follow the same starter rules as bags.
starterFixture(102,12)
inventory[6][2].itemID=102;inventory[6][2].hyperlink="item:102"
ns.RefreshList();event("BANKFRAME_CLOSED");advance(0.2)
check(findRow(6,2).entry.itemID==102,"Completed one-time starters also appear from a saved bank visit")
quests[12].specialFlags=1;ns.RefreshList()
check(#visibleRows()==1,"Repeatable starters are removed from both bags and cached bank")
quests[12].specialFlags=nil
deletionFixture()
items[112]=nil;quests[13].startedBy[3]={108}
ns.classifier:Begin();while not ns.classifier:Step(10) do end
