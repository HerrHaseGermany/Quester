local _, NS = ...
local window, handle
local buttons, latestRows = {}, {}
local itemButtons, latestItems = {}, {}
local latestStatus = "Loading quest objectives …"
local SIZE, GAP, COLUMNS = 30, 4, 8
local PADDING, GRIP = 8, 12
local questMenu, menuButtons

local function Safe(text)
    -- gsub also returns a replacement count; UI calls must receive only the text.
    local escaped = tostring(text or ""):gsub("|", "||")
    return escaped
end

function NS.HideWindow()
    QuesterDB.windowHidden = true
    if window and not InCombatLockdown() then window:Hide() end
end

function NS.ShowWindow()
    QuesterDB.windowHidden = false
    NS.Render(latestRows, latestStatus, nil, nil, latestItems)
end

function NS.ToggleCollapsed()
    QuesterDB.windowCollapsed = not QuesterDB.windowCollapsed
    NS.Render(latestRows, latestStatus, nil, nil, latestItems)
    GameTooltip:Hide()
end

local function ManageIconQuest(self, mouseButton, down)
    -- Secure buttons receive both edges; perform management once on release.
    if down or (mouseButton ~= "MiddleButton" and mouseButton ~= "RightButton") then return end
    local action = mouseButton == "MiddleButton" and "priority" or "hide"
    if InCombatLockdown() then
        NS.ManageBarQuest({}, action)
        return
    end
    GameTooltip:Hide()
    if questMenu then questMenu:Hide() end
    local quests, seen = {}, {}
    for _, row in ipairs(self.rows or {}) do
        local key = type(row.questID) == "number" and row.questID > 0 and row.questID or row.title
        if key and not seen[key] then
            seen[key] = true
            quests[#quests + 1] = { questID = row.questID, title = row.title }
        end
    end
    if #quests == 0 then return end
    if #quests == 1 then NS.ManageBarQuest(quests[1], action); return end
    if not questMenu then
        -- Keep the menu independent of the protected target window.
        questMenu = CreateFrame("Frame", "QuesterQuestMenu", UIParent, "BackdropTemplate")
        questMenu:SetFrameStrata("DIALOG")
        questMenu:SetClampedToScreen(true)
        questMenu:SetBackdrop({ bgFile = "Interface/DialogFrame/UI-DialogBox-Background",
            edgeFile = "Interface/Tooltips/UI-Tooltip-Border", edgeSize = 16,
            insets = { left = 4, right = 4, top = 4, bottom = 4 } })
        questMenu.title = questMenu:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        questMenu.title:SetPoint("TOPLEFT", 10, -10)
        questMenu:RegisterEvent("PLAYER_REGEN_DISABLED")
        questMenu:SetScript("OnEvent", function(self) self:Hide() end)
        UISpecialFrames[#UISpecialFrames + 1] = "QuesterQuestMenu"
        menuButtons = {}
        local close = CreateFrame("Button", nil, questMenu, "UIPanelButtonTemplate")
        close:SetSize(280, 22)
        close:SetPoint("BOTTOMLEFT", 10, 10)
        close:SetText("Cancel")
        close:SetScript("OnClick", function() questMenu:Hide() end)
    end
    questMenu.title:SetText(action == "priority" and "Toggle priority for which quest?" or "Hide which quest until reload/logout?")
    for index, quest in ipairs(quests) do
        local button = menuButtons[index]
        if not button then
            button = CreateFrame("Button", nil, questMenu, "UIPanelButtonTemplate")
            menuButtons[index] = button
            button:SetSize(280, 24)
            button:SetPoint("TOPLEFT", 10, -30 - (index - 1) * 26)
        end
        button:SetText(Safe(quest.title) .. (quest.questID and quest.questID > 0 and " [" .. quest.questID .. "]" or ""))
        button:SetScript("OnClick", function()
            questMenu:Hide()
            NS.ManageBarQuest(quest, action)
        end)
        button:Show()
    end
    for index = #quests + 1, #menuButtons do menuButtons[index]:Hide() end
    questMenu:SetSize(300, 68 + #quests * 26)
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    questMenu:ClearAllPoints()
    questMenu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
    questMenu:Show()
end

function NS.InitWindow()
    if window or InCombatLockdown() then return end
    window = CreateFrame("Frame", "QuesterWindow", UIParent, "BackdropTemplate")
    window:SetSize(PADDING * 2 + GRIP, PADDING * 2 + SIZE)
    window:SetBackdrop({
        bgFile = "Interface/DialogFrame/UI-DialogBox-Background",
        edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    window:SetBackdropColor(0.8, 0.8, 0.8, 0.95)
    window:SetBackdropBorderColor(0.85, 0.75, 0.55, 1)
    window:SetFrameStrata("MEDIUM")
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    local position = QuesterDB.windowPosition
    if type(position) == "table" and type(position.x) == "number" and type(position.y) == "number" then
        if position.point == "TOPLEFT" then
            window:SetPoint("TOPLEFT", UIParent, "CENTER", position.x, position.y)
        else
            -- Legacy positions describe the center of the initial 28 x 46 frame.
            window:SetPoint("TOPLEFT", UIParent, "CENTER",
                position.x - (PADDING * 2 + GRIP) / 2, position.y + (PADDING * 2 + SIZE) / 2)
        end
    else
        window:SetPoint("TOPLEFT", UIParent, "CENTER",
            260 - (PADDING * 2 + GRIP) / 2, (PADDING * 2 + SIZE) / 2)
    end
    handle = CreateFrame("Button", nil, window)
    handle:SetSize(GRIP, SIZE)
    handle:SetPoint("TOPLEFT", PADDING, -PADDING)
    handle:RegisterForDrag("LeftButton")
    handle:RegisterForClicks("RightButtonUp", "MiddleButtonUp")
    -- Textures avoid missing-glyph boxes in the client's font.
    for index = -1, 1 do
        local dot = handle:CreateTexture(nil, "ARTWORK")
        dot:SetSize(3, 3)
        dot:SetPoint("CENTER", 0, index * 6)
        dot:SetColorTexture(0.8, 0.66, 0.36, 0.9)
    end
    handle:SetHighlightTexture("Interface/Buttons/ButtonHilight-Square", "ADD")
    handle:SetScript("OnDragStart", function()
        if not InCombatLockdown() then window:StartMoving() end
    end)
    handle:SetScript("OnDragStop", function()
        if InCombatLockdown() then return end
        window:StopMovingOrSizing()
        local x, y = window:GetLeft(), window:GetTop()
        local px, py = UIParent:GetCenter()
        -- StartMoving can change the anchor; restore it before the next resize.
        window:ClearAllPoints()
        window:SetPoint("TOPLEFT", UIParent, "CENTER", x - px, y - py)
        QuesterDB.windowPosition = { point = "TOPLEFT", x = x - px, y = y - py }
    end)
    handle:SetScript("OnClick", function(_, mouseButton)
        if mouseButton == "MiddleButton" then NS.OpenSettings() else NS.ToggleCollapsed() end
    end)
    handle:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Quester")
        GameTooltip:AddLine(Safe(latestStatus), 1, 1, 1, true)
        local overview = NS.objectiveOverview
        if overview then
            GameTooltip:AddLine(overview.completed .. "/" .. overview.total .. " quest objectives completed", 1, 0.82, 0.35)
            local readyQuests = overview.readyQuests or {}
            GameTooltip:AddLine(#readyQuests .. " quests ready for turn-in", 0.3, 1, 0.3)
            for _, quest in ipairs(readyQuests) do
                GameTooltip:AddLine(Safe(quest.title), 0.3, 1, 0.3, true)
            end
            if #overview.unknown > 0 then
                GameTooltip:AddLine("Unfinished objectives without a detected enemy:", 1, 0.82, 0.35)
                for index = 1, math.min(8, #overview.unknown) do
                    local row = overview.unknown[index]
                    GameTooltip:AddLine(Safe(row.title .. ": " .. row.text), 1, 1, 1, true)
                end
            end
        end
        GameTooltip:AddLine("All unfinished objectives: /quester objectives", 0.7, 0.7, 0.7)
        local action = QuesterDB.windowCollapsed and "expand" or "collapse"
        GameTooltip:AddLine("Drag to move · Right-click to " .. action, 0.7, 0.7, 0.7)
        GameTooltip:AddLine("Middle-click for settings / restore hidden quests", 0.7, 0.7, 0.7)
        if InCombatLockdown() then
            GameTooltip:AddLine("Changes will be applied after combat ends.", 0.7, 0.7, 0.7)
        end
        GameTooltip:Show()
    end)
    handle:SetScript("OnLeave", function() GameTooltip:Hide() end)
    if QuesterDB.windowHidden then window:Hide() end
end

local function NewButton(index)
    local button = CreateFrame("Button", "QuesterTargetButton" .. index, window, "SecureActionButtonTemplate")
    button:SetSize(SIZE, SIZE)
    button:RegisterForClicks("AnyDown", "AnyUp")
    button:SetAttribute("type1", "macro")
    button:HookScript("PostClick", ManageIconQuest)
    button:SetNormalTexture(132212)
    button:SetHighlightTexture("Interface/Buttons/ButtonHilight-Square", "ADD")
    local number = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    number:SetPoint("TOPRIGHT", -2, -2)
    number:SetText(index)
    button.number = number
    button.progress = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    button.progress:SetPoint("BOTTOM", 0, 2)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(Safe(self.targetName))
        for _, row in ipairs(self.rows) do
            GameTooltip:AddLine(Safe(row.title), 1, 0.82, 0.35)
            if row.priority then GameTooltip:AddLine("Prioritized quest", 0.4, 1, 0.4) end
            GameTooltip:AddLine(Safe(row.text), 1, 1, 1, true)
        end
        GameTooltip:AddLine("Left-click to target this enemy", 0.7, 0.7, 0.7)
        GameTooltip:AddLine("Middle-click to toggle quest priority", 0.7, 0.7, 0.7)
        GameTooltip:AddLine("Right-click to hide a quest until reload/logout", 0.7, 0.7, 0.7)
        if InCombatLockdown() then
            GameTooltip:AddLine("Quest bar actions are unavailable during combat.", 0.7, 0.7, 0.7)
        end
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return button
end

local function NewItemButton(index)
    local button = CreateFrame("Button", "QuesterItemButton" .. index, window, "SecureActionButtonTemplate")
    button:SetSize(SIZE, SIZE)
    button:RegisterForClicks("AnyDown", "AnyUp")
    button:SetAttribute("type1", "item")
    button:SetHighlightTexture("Interface/Buttons/ButtonHilight-Square", "ADD")
    button.charges = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    button.charges:SetPoint("BOTTOMRIGHT", -2, 2)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetHyperlink(self.item.link)
        for _, quest in ipairs(self.item.quests) do
            GameTooltip:AddLine(Safe(quest.title), 1, 0.82, 0.35)
        end
        GameTooltip:AddLine("Left-click to use this quest item", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return button
end

function NS.Render(rows, status, _, _, items)
    latestRows, latestStatus, latestItems = rows, status, items or {}
    -- The parent of secure buttons is protected too: defer all layout/visibility changes.
    if InCombatLockdown() then return end
    if questMenu then questMenu:Hide() end
    NS.InitWindow()
    local targets, byName = {}, {}
    for _, row in ipairs(rows) do
        if row.name and not row.finished then
            if not byName[row.name] then
                byName[row.name] = { name = row.name, rows = {} }
                targets[#targets + 1] = byName[row.name]
            end
            local entries = byName[row.name].rows
            entries[#entries + 1] = row
        end
    end
    for index, target in ipairs(targets) do
        local button = buttons[index] or NewButton(index)
        buttons[index] = button
        button.targetName, button.rows = target.name, target.rows
        -- Reused slots must never retain the previous enemy's portrait.
        button:SetNormalTexture(132212)
        if NS.ApplyTargetPortrait then NS.ApplyTargetPortrait(button, target.name) end
        local fulfilled, required, priority = 0, 0, false
        local seen = {}
        for _, row in ipairs(target.rows) do
            priority = priority or row.priority
            local key = row.objective or row
            if not seen[key] and type(row.fulfilled) == "number"
                and type(row.required) == "number" and row.required > 0 then
                seen[key] = true
                fulfilled = fulfilled + row.fulfilled
                required = required + row.required
            end
        end
        button.number:SetText((priority and "*" or "") .. index)
        button.progress:SetText(required > 0 and (fulfilled .. "/" .. required) or "")
        button:SetAttribute("macrotext1", "/cleartarget\n/targetexact " .. target.name)
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", PADDING + GRIP + GAP + ((index - 1) % COLUMNS) * (SIZE + GAP),
            -PADDING - math.floor((index - 1) / COLUMNS) * (SIZE + GAP))
        if QuesterDB.windowCollapsed then button:Hide() else button:Show() end
    end
    for index = #targets + 1, #buttons do
        buttons[index]:SetAttribute("macrotext1", nil)
        buttons[index]:Hide()
    end
    for index, item in ipairs(latestItems) do
        local button = itemButtons[index] or NewItemButton(index)
        itemButtons[index] = button
        button.item = item
        button:SetAttribute("item1", "item:" .. item.id)
        button:SetNormalTexture(item.texture or 134400)
        button.charges:SetText(type(item.charges) == "number" and item.charges > 1 and item.charges or "")
        local slot = #targets + index - 1
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", PADDING + GRIP + GAP + (slot % COLUMNS) * (SIZE + GAP),
            -PADDING - math.floor(slot / COLUMNS) * (SIZE + GAP))
        if QuesterDB.windowCollapsed then button:Hide() else button:Show() end
    end
    for index = #latestItems + 1, #itemButtons do
        itemButtons[index]:SetAttribute("item1", nil)
        itemButtons[index].item = nil
        itemButtons[index]:Hide()
    end
    local visibleCount = QuesterDB.windowCollapsed and 0 or (#targets + #latestItems)
    local columns = math.min(visibleCount, COLUMNS)
    window:SetSize(PADDING * 2 + GRIP + columns * (SIZE + GAP),
        PADDING * 2 + math.max(1, math.ceil(visibleCount / COLUMNS)) * (SIZE + GAP) - GAP)
    if QuesterDB.windowHidden then window:Hide() else window:Show() end
end
