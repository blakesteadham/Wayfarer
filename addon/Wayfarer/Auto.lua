-- Wayfarer: auto accept / turn in, and the quest location recorder.
-- Hold Shift while talking to an NPC to bypass automation.
local _, WF = ...
local try = WF.try

local function active()
    return WF.db and WF.db.auto and not IsShiftKeyDown()
end

local f = CreateFrame("Frame")
f:RegisterEvent("GOSSIP_SHOW")
f:RegisterEvent("QUEST_GREETING")
f:RegisterEvent("QUEST_DETAIL")
f:RegisterEvent("QUEST_PROGRESS")
f:RegisterEvent("QUEST_COMPLETE")

-- Loop guard. An NPC can list a quest as "complete" that it cannot actually
-- take (one you were given here but hand in elsewhere). Auto-selecting it
-- just closes the window, every time, and hides the NPC's other options
-- such as training. So each quest is auto-selected at most once: if it is
-- still in your log (or still not accepted) afterwards, it is left alone
-- and the NPC's normal window opens.
local triedTurnIn, triedAccept = {}, {}
local toldElite = {}

local function note(msg)
    if WF.trace then WF.trace(msg) end
end

local function inLog(id)
    return id and C_QuestLog.GetLogIndexForQuestID(id) ~= nil
end

local function gossip()
    if not C_GossipInfo then return end
    local act = try(C_GossipInfo.GetActiveQuests)
    if act then
        for _, q in ipairs(act) do
            local id = q.questID
            if q.isComplete and id then
                if not inLog(id) then
                    note("  skip active " .. id .. " (not in your log)")
                elseif triedTurnIn[id] then
                    note("  skip active " .. id .. " (already tried here, still in log)")
                elseif WF:TurnInElsewhere(id) then
                    note("  skip active " .. id .. " (guide says it is handed in elsewhere)")
                else
                    triedTurnIn[id] = true
                    note("  select active " .. id)
                    C_GossipInfo.SelectActiveQuest(id)
                    return
                end
            end
        end
    end
    local avail = try(C_GossipInfo.GetAvailableQuests)
    if avail then
        for _, q in ipairs(avail) do
            local id = q.questID
            if id and not q.isTrivial and not q.repeatable then
                if WF:Elsewhere(id, "accept") then
                    note("  skip available " .. id .. " (guide says it is picked up elsewhere)")
                elseif WF:LeaveElite(id) then
                    note("  skip available " .. id .. " (elite quest, no group)")
                elseif WF.leave and WF.leave[id] then
                    note("  skip available " .. id .. " (left out of the route)")
                elseif WF.choose and WF.choose[id] then
                    note("  skip available " .. id .. " (a version you choose yourself)")
                elseif triedAccept[id] and not inLog(id) then
                    note("  skip available " .. id .. " (already tried, not accepted)")
                else
                    triedAccept[id] = true
                    note("  select available " .. id)
                    C_GossipInfo.SelectAvailableQuest(id)
                    return
                end
            end
        end
    end
end

local function greeting()
    for i = 1, (GetNumActiveQuests and GetNumActiveQuests() or 0) do
        local title, complete = GetActiveTitle(i)
        if complete and title and not triedTurnIn[title] then
            triedTurnIn[title] = true
            SelectActiveQuest(i)
            return
        end
    end
    for i = 1, (GetNumAvailableQuests and GetNumAvailableQuests() or 0) do
        local trivial, _, repeatable, _, qid = try(GetAvailableQuestInfo, i)
        local title = GetAvailableTitle and GetAvailableTitle(i) or i
        local left = type(qid) == "number" and ((WF.leave and WF.leave[qid]) or (WF.choose and WF.choose[qid]) or WF:LeaveElite(qid))
        if not trivial and not repeatable and not left and not triedAccept[title] then
            triedAccept[title] = true
            SelectAvailableQuest(i)
            return
        end
    end
end

-- Trace of what the automation saw and did, saved for troubleshooting.
local function trace(msg)
    local db = WF.db
    if not db then return end
    db.trace = db.trace or {}
    if #db.trace >= 80 then table.remove(db.trace, 1) end
    db.trace[#db.trace + 1] = date("%H:%M:%S") .. " " .. msg
end
WF.trace = trace

pcall(f.RegisterEvent, f, "ADDON_ACTION_BLOCKED")
pcall(f.RegisterEvent, f, "ADDON_ACTION_FORBIDDEN")

local function haveQuest(id)
    return id and id ~= 0 and C_QuestLog.GetLogIndexForQuestID(id) ~= nil
end

-- Tell the route what the open quest giver offers (WF:SeeOffers): a pick-up
-- it expects from this NPC that is not in the list is set aside at once.
-- Runs whether or not the automation is on.
local function offers(event)
    local ids, titles, handIn = {}, {}, false
    if event == "GOSSIP_SHOW" then
        if not C_GossipInfo then return end
        for _, q in ipairs(try(C_GossipInfo.GetAvailableQuests) or {}) do
            if q.questID then ids[q.questID] = true end
            if q.title then titles[q.title] = true end
        end
        for _, q in ipairs(try(C_GossipInfo.GetActiveQuests) or {}) do
            if q.isComplete then handIn = true end
        end
    else
        for i = 1, (GetNumAvailableQuests and GetNumAvailableQuests() or 0) do
            local title = GetAvailableTitle and GetAvailableTitle(i)
            if title then titles[title] = true end
            local _, _, _, _, id = try(GetAvailableQuestInfo, i)
            if type(id) == "number" then ids[id] = true end
        end
        for i = 1, (GetNumActiveQuests and GetNumActiveQuests() or 0) do
            local _, complete = GetActiveTitle(i)
            if complete then handIn = true end
        end
    end
    WF:SeeOffers(UnitName("npc"), ids, titles, handIn)
end

f:SetScript("OnEvent", WF.safe(function(_, event, ...)
    if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        trace(event .. " " .. table.concat({ tostringall(...) }, " "))
        return
    end
    if (event == "GOSSIP_SHOW" or event == "QUEST_GREETING") and WF.db then
        local ok, err = pcall(offers, event)
        if not ok then trace("offers: " .. tostring(err)) end
    end
    if not active() then
        trace(event .. " (automation off or Shift held)")
        return
    end
    if event == "GOSSIP_SHOW" then
        trace("GOSSIP_SHOW")
        gossip()
    elseif event == "QUEST_GREETING" then
        trace("QUEST_GREETING")
        greeting()
    elseif event == "QUEST_DETAIL" then
        local id = GetQuestID and GetQuestID() or 0
        local auto = QuestGetAutoAccept and QuestGetAutoAccept() or false
        local have = haveQuest(id)
        trace(string.format("QUEST_DETAIL id=%s autoFlag=%s inLog=%s", tostring(id), tostring(auto), tostring(have)))
        if have then
            -- Already in the log (a true auto-accept quest): just dismiss it.
            if AcknowledgeAutoAcceptQuest then AcknowledgeAutoAcceptQuest() end
        elseif WF:LeaveElite(id) then
            -- A group quest and you have not said you have a group: the
            -- window stays open and the choice is yours.
            trace("  left to you: elite quest " .. tostring(id))
            if not toldElite[id] then
                toldElite[id] = true
                local title = try(C_QuestLog.GetTitleForQuestID, id) or (GetTitleText and GetTitleText()) or "This"
                WF:Print(tostring(title) .. " is an elite (group) quest, so it was not taken for you. Accept it yourself if you want it.")
            end
        elseif WF.choose and WF.choose[id] then
            -- One of several versions (a Tier 0.5 piece per spec): yours to pick.
            trace("  left to you: a version you choose " .. tostring(id))
            if not toldElite[id] then
                toldElite[id] = true
                local title = try(C_QuestLog.GetTitleForQuestID, id) or (GetTitleText and GetTitleText()) or "This quest"
                local why = WF.choose[id]
                if type(why) == "string" then
                    WF:Print(tostring(title) .. " " .. why)
                else
                    WF:Print(tostring(title) .. " comes in a version for each spec, so it was not accepted for you. Read the reward and accept the one you want.")
                end
            end
        elseif WF.leave and WF.leave[id] then
            -- Left out of the route on purpose: the window stays open.
            trace("  left to you: not part of the route " .. tostring(id))
            if not toldElite[id] then
                toldElite[id] = true
                local title = try(C_QuestLog.GetTitleForQuestID, id) or (GetTitleText and GetTitleText()) or "This quest"
                WF:Print(tostring(title) .. " is not part of the route (" .. tostring(WF.leave[id]) .. "), so it was not taken for you. Accept it yourself if you want it.")
            end
        else
            AcceptQuest()
            C_Timer.After(0.7, function()
                trace(string.format("  after AcceptQuest id=%s inLog=%s frameShown=%s", tostring(id),
                    tostring(haveQuest(id)), tostring(QuestFrame and QuestFrame:IsShown())))
            end)
        end
    elseif event == "QUEST_PROGRESS" then
        local can = IsQuestCompletable()
        trace("QUEST_PROGRESS completable=" .. tostring(can))
        if can then CompleteQuest() end
    elseif event == "QUEST_COMPLETE" then
        local n = GetNumQuestChoices()
        trace("QUEST_COMPLETE choices=" .. tostring(n))
        -- Only finish automatically when there is no reward to choose.
        if n <= 1 then GetQuestReward(1) end
    end
end))

---------------------------------------------------------------------------
-- Recorder: where each quest was picked up and handed in. This is how
-- gaps in the guide data (new Forever quests) get filled.
---------------------------------------------------------------------------

local function record(kind, id)
    if not (WF.db and WF.db.record and id) then return end
    local zone, x, y = WF:PlayerZonePos()
    local npc = UnitName("npc") or UnitName("target") or "?"
    local title = try(C_QuestLog.GetTitleForQuestID, id) or "?"
    table.insert(WF.db.log, string.format("%s|%d|%s|%s|%s|%.2f|%.2f|%d",
        kind, id, title, npc, zone or "?", x or 0, y or 0, UnitLevel("player")))
end

function WF:OnQuestEvent(event, ...)
    if event == "QUEST_ACCEPTED" then
        -- Retail passes (questID); Classic-style clients pass (logIndex, questID).
        local a, b = ...
        record("A", b or a)
    elseif event == "QUEST_TURNED_IN" then
        local id = (...)
        triedTurnIn[id], triedAccept[id] = nil, nil
        record("T", id)
    end
end
