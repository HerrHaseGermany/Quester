local _, NS = ...
local cache, eventFrame
local pending = {}
local portraits
local portraitModels = {}

local function Secret(value)
    return issecretvalue and issecretvalue(value)
end

local function ObjectiveKey(text)
    if Secret(text) or type(text) ~= "string" then return nil end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        :gsub("|H.-|h(.-)|h", "%1"):gsub("\194\160", " ")
        :gsub("^%s*%d+%s*/%s*%d+%s+", "")
        :gsub("%s*:%s*%d+%s*/%s*%d+%s*$", "")
        :gsub("%s+", " "):match("^%s*(.-)%s*$")
    if text == "" then return nil end
    return text
end

local function ValidName(name)
    return not Secret(name) and type(name) == "string" and name ~= ""
        and #name <= 150 and not name:find("[\r\n%[%];|]")
end

local function ValidDisplayID(value)
    return not Secret(value) and type(value) == "number" and value > 0
        and value < 2147483648 and value == math.floor(value)
end

function NS.ApplyTargetPortrait(button, name)
    local portrait = portraits and portraits[name]
    if type(portrait) ~= "table" or not ValidDisplayID(portrait.displayID)
        or not SetPortraitTextureFromCreatureDisplayID then return end
    local ok = pcall(SetPortraitTextureFromCreatureDisplayID, button:GetNormalTexture(), portrait.displayID)
    if not ok then button:SetNormalTexture(132212) end
end

local function SavePortrait(model)
    local request = model.questerPortraitRequest
    if not request or UnitGUID(request.unit) ~= request.guid then return false end
    local displayID = model:GetDisplayInfo()
    if not ValidDisplayID(displayID) then return false end
    local previous = request.cache[request.name]
    if type(previous) == "table" and previous.displayID == displayID and previous.npcID == request.npcID then
        return false
    end
    request.cache[request.name] = { npcID = request.npcID, displayID = displayID }
    request.changed = true
    if NS.Refresh then NS.Refresh() end
    return true
end

local function CapturePortrait(unit, recognized)
    if not portraits or not SetPortraitTextureFromCreatureDisplayID
        or not UnitExists(unit) or UnitIsPlayer(unit) or not UnitCanAttack("player", unit) then return false end
    local guid, name = UnitGUID(unit), UnitName(unit)
    if Secret(guid) or type(guid) ~= "string" or not ValidName(name) then return false end
    local npcID = tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
    if not npcID then return false end
    if not recognized then
        for _, row in ipairs(NS.lastRows or {}) do
            if not row.finished and row.name == name then recognized = true; break end
        end
    end
    if not recognized then return false end
    local model = portraitModels[unit]
    if model == false then return false end
    if not model then
        model = CreateFrame("PlayerModel", nil, UIParent)
        if not model.SetUnit or not model.GetDisplayInfo or not model.ClearModel then
            portraitModels[unit] = false
            return false
        end
        model:Hide()
        model:SetScript("OnModelLoaded", function(self) pcall(SavePortrait, self) end)
        portraitModels[unit] = model
    end
    -- Clear the previous model before reading a new unit, including delayed loads.
    model.questerPortraitRequest = nil
    model:ClearModel()
    local request = { unit = unit, guid = guid, name = name, npcID = npcID, cache = portraits }
    model.questerPortraitRequest = request
    if model:SetUnit(unit) == false then model.questerPortraitRequest = nil; return false end
    SavePortrait(model)
    return request.changed or false
end

function NS.LearnPortrait(unit, recognized)
    -- Restricted unit/model values must never interrupt quest learning.
    local ok, changed = pcall(CapturePortrait, unit, recognized)
    return ok and changed or false
end

local function IsOpen(objective)
    if objective.finished or objective.completed then return false end
    return not (type(objective.numRequired) == "number" and objective.numRequired > 0
        and type(objective.numFulfilled) == "number" and objective.numFulfilled >= objective.numRequired)
end

function NS.GetLearnedTargets(questID, objective)
    local names = {}
    if not cache or not questID or (objective.type ~= "item" and objective.type ~= "monster")
        or not IsOpen(objective) then return names end
    local key = ObjectiveKey(objective.text)
    local quests = cache[questID]
    local targets = type(quests) == "table" and key and quests[objective.type .. ":" .. key]
    if type(targets) ~= "table" then return names end
    local seen = {}
    for _, name in pairs(targets) do
        if ValidName(name) and not seen[name] then names[#names + 1] = name; seen[name] = true end
    end
    table.sort(names)
    return names
end

-- Validate against the current questlog; a tooltip header alone is insufficient.
local function Observe(unit)
    if not UnitExists(unit) or UnitIsPlayer(unit) or not UnitCanAttack("player", unit) then return {} end
    local guid, name = UnitGUID(unit), UnitName(unit)
    if Secret(guid) or type(guid) ~= "string" or not ValidName(name) then return {} end
    local npcID = tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
    if not npcID then return {} end
    local data = C_TooltipInfo.GetUnit(unit)
    if not data or not data.lines then return {} end
    local active = {}
    for index = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(index)
        if info and not info.isHeader and not info.isHidden and info.questID and info.questID > 0 then
            active[info.questID] = true
        end
    end
    local kinds = Enum and Enum.TooltipDataLineType or {}
    -- 17/8 are confirmed by the Forever 1.60.1 client diagnostic.
    local titleType, objectiveType = kinds.QuestTitle or 17, kinds.QuestObjective or 8
    local questID, objectives
    local observations = {}
    for _, line in ipairs(data.lines) do
        if line.type == titleType then
            questID = line.id
            objectives = active[questID] and C_QuestLog.GetQuestObjectives(questID) or nil
        elseif line.type == objectiveType and objectives and IsOpen(line) then
            local key = ObjectiveKey(line.leftText)
            local match, ambiguous
            for _, objective in ipairs(objectives) do
                if (objective.type == "monster" or objective.type == "item") and IsOpen(objective)
                    and key and key == ObjectiveKey(objective.text) then
                    if match then ambiguous = true end
                    match = objective
                end
            end
            if match and not ambiguous then
                observations[#observations + 1] = {
                    questID = questID, key = match.type .. ":" .. key, npcID = npcID, name = name,
                }
            end
        end
    end
    if UnitGUID(unit) ~= guid then return {} end
    return observations
end

function NS.LearnUnit(unit)
    if not cache or not C_TooltipInfo or not C_TooltipInfo.GetUnit then return NS.LearnPortrait(unit) end
    -- Beta APIs can return restricted data: discard the observation, never infer a match.
    local ok, observations = pcall(Observe, unit)
    if not ok then return NS.LearnPortrait(unit) end
    local changed = false
    for _, observation in ipairs(observations) do
        local quest = cache[observation.questID]
        if type(quest) ~= "table" then quest = {}; cache[observation.questID] = quest end
        local targets = quest[observation.key]
        if type(targets) ~= "table" then targets = {}; quest[observation.key] = targets end
        if targets[observation.npcID] ~= observation.name then
            targets[observation.npcID] = observation.name
            changed = true
        end
    end
    if changed and NS.Refresh then NS.Refresh() end
    local portraitChanged = NS.LearnPortrait(unit, #observations > 0)
    return changed or portraitChanged
end

local function QueueUnit(unit)
    if pending[unit] then return end
    pending[unit] = true
    C_Timer.After(0.2, function()
        pending[unit] = nil
        NS.LearnUnit(unit)
    end)
end

function NS.InitLearning()
    if type(QuesterDB.learnedTargets) ~= "table" then QuesterDB.learnedTargets = {} end
    local _, build, _, interface = GetBuildInfo()
    -- Keep local NPC names separate, and re-learn after beta builds change.
    local bucket = "v1:" .. tostring(interface) .. ":" .. tostring(build) .. ":" .. GetLocale()
    if type(QuesterDB.learnedTargets[bucket]) ~= "table" then QuesterDB.learnedTargets[bucket] = {} end
    cache = QuesterDB.learnedTargets[bucket]
    if type(QuesterDB.learnedPortraits) ~= "table" then QuesterDB.learnedPortraits = {} end
    if type(QuesterDB.learnedPortraits[bucket]) ~= "table" then QuesterDB.learnedPortraits[bucket] = {} end
    portraits = QuesterDB.learnedPortraits[bucket]
    if eventFrame then return end
    eventFrame = CreateFrame("Frame")
    eventFrame:SetScript("OnEvent", function(_, event, unit)
        if event == "UNIT_PORTRAIT_UPDATE" or event == "UNIT_MODEL_CHANGED" then
            if unit == "target" or unit == "mouseover" then NS.LearnPortrait(unit) end
        elseif event == "UPDATE_MOUSEOVER_UNIT" then NS.LearnPortrait("mouseover"); QueueUnit("mouseover")
        elseif event == "PLAYER_TARGET_CHANGED" then NS.LearnPortrait("target"); QueueUnit("target")
        else QueueUnit("target"); QueueUnit("mouseover") end
    end)
    for _, event in ipairs({ "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "PLAYER_LOGIN", "QUEST_LOG_UPDATE",
        "UNIT_PORTRAIT_UPDATE", "UNIT_MODEL_CHANGED" }) do
        eventFrame:RegisterEvent(event)
    end
end
