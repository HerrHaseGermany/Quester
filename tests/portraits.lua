-- Exercise portrait learning and actual bar rendering together, without a game database.
local frames, models, handlers, timers = {}, {}, {}, {}
local combat, delayed, rejected, restricted = false, false, false, false
local name, npcID, displayID, locale = 'Wolf', 100, 200, 'enUS'
local refreshes = 0
local methods = {}
local function Object()
    return setmetatable({scripts = {}, attributes = {}}, {__index = methods})
end
for _, method in ipairs({'SetPoint', 'ClearAllPoints', 'SetSize', 'SetFrameStrata',
    'SetClampedToScreen', 'SetMovable', 'RegisterForDrag', 'RegisterForClicks',
    'SetBackdrop', 'SetBackdropColor', 'SetBackdropBorderColor', 'SetHighlightTexture',
    'SetColorTexture'}) do
    methods[method] = function(self) assert(not combat or self.model, method .. ' in combat') end
end
function methods:SetScript(event, callback)
    self.scripts[event] = callback
    if event == 'OnEvent' then handlers[#handlers + 1] = callback end
end
methods.HookScript = methods.SetScript
function methods:RegisterEvent() end
function methods:CreateTexture() return Object() end
function methods:CreateFontString() return Object() end
function methods:SetText(text) self.text = text end
function methods:Show() assert(not combat or self.model); self.shown = true end
function methods:Hide() assert(not combat or self.model); self.shown = false end
function methods:SetAttribute(key, value) assert(not combat); self.attributes[key] = value end
function methods:SetNormalTexture(value)
    assert(not combat)
    self.normal = self.normal or {}
    self.normal.file, self.normal.displayID = value, nil
end
function methods:GetNormalTexture() return self.normal end
function methods:ClearModel() self.displayID = nil end
function methods:SetUnit(unit)
    assert(self.model and (unit == 'target' or unit == 'mouseover'))
    if restricted then error('restricted model') end
    if rejected then return false end
    if not delayed then self.displayID = displayID end
    return true
end
function methods:GetDisplayInfo() return self.displayID end
function CreateFrame(kind, frameName)
    local frame = Object()
    if frameName then frames[frameName] = frame end
    if kind == 'PlayerModel' then frame.model = true; models[#models + 1] = frame end
    return frame
end
function InCombatLockdown() return combat end
function UnitExists() return true end
function UnitIsPlayer() return false end
function UnitCanAttack() return true end
function UnitName() return name end
function UnitGUID() return 'Creature-0-0-0-0-' .. npcID .. '-1' end
function GetLocale() return locale end
function GetBuildInfo() return '1.60.1', '69913', '', 16001 end
function SetPortraitTextureFromCreatureDisplayID(texture, id) texture.displayID = id end
C_Timer = {After = function(_, callback) timers[#timers + 1] = callback end}
UIParent, QuesterDB, GameTooltip = Object(), {}, {Hide = function() end}
local NS = {Refresh = function() refreshes = refreshes + 1 end}
assert(loadfile('learning.lua'))('Quester', NS)
assert(loadfile('window.lua'))('Quester', NS)
NS.InitLearning()
local rows = {{name = 'Wolf', title = 'Hunt'}, {name = 'Bear', title = 'Hunt'}}
NS.lastRows = rows
NS.Render(rows, 'Initial')
local first, second = frames.QuesterTargetButton1, frames.QuesterTargetButton2
assert(first.normal.file == 132212 and not first.normal.displayID)
-- A normal quest-text target also learns without the modern tooltip API.
assert(NS.LearnUnit('target') and refreshes == 1)
assert(not NS.LearnUnit('target') and refreshes == 1, 'unchanged portraits must not queue refreshes')
NS.Render(rows, 'Learned')
assert(first.normal.displayID == 200 and not second.normal.displayID)
name, npcID, displayID = 'Bear', 101, 201
assert(NS.LearnUnit('mouseover'))
NS.Render(rows, 'Both learned')
assert(second.normal.displayID == 201)
NS.Render({rows[2], rows[1]}, 'Reordered')
assert(first.normal.displayID == 201 and second.normal.displayID == 200)
NS.Render({{name = 'Unknown', title = 'Hunt'}}, 'Reused')
assert(first.normal.file == 132212 and not first.normal.displayID, 'unknown enemies must not inherit stale portraits')
assert(first.attributes.type1 == 'macro' and first.attributes.macrotext1:find('Unknown'))
-- Data can be learned in combat, while protected icon/layout changes wait.
combat = true
name, npcID, displayID = 'Wolf', 100, 202
assert(NS.LearnUnit('target'))
NS.Render(rows, 'Combat')
assert(not first.normal.displayID)
combat = false
NS.Render(rows, 'After combat')
assert(first.normal.displayID == 202)
-- Delayed model loading is accepted only while the unit identity still matches.
delayed = true
name, npcID, displayID = 'Bear', 101, 203
assert(not NS.LearnUnit('mouseover'))
local model = models[2]
model.displayID = 203
model.scripts.OnModelLoaded(model)
NS.Render(rows, 'Delayed')
assert(second.normal.displayID == 203)
NS.LearnUnit('mouseover')
npcID = 999
model.displayID = 999
model.scripts.OnModelLoaded(model)
NS.Render(rows, 'Stale callback')
assert(second.normal.displayID == 203, 'unit replacement must not contaminate the saved portrait')
delayed, npcID, rejected = false, 101, true
assert(not NS.LearnUnit('mouseover'))
rejected, restricted = false, true
assert(not NS.LearnUnit('mouseover'))
restricted = false
name = 'Unrelated'
assert(not NS.LearnUnit('target'), 'only recognized quest enemies are saved')
-- Saved model IDs work without a live unit after reload; locale buckets remain separate.
local reloaded = {Refresh = NS.Refresh}
assert(loadfile('learning.lua'))('Quester', reloaded)
reloaded.InitLearning()
first:SetNormalTexture(132212)
reloaded.ApplyTargetPortrait(first, 'Wolf')
assert(first.normal.displayID == 202)
locale = 'deDE'; reloaded.InitLearning()
first:SetNormalTexture(132212); reloaded.ApplyTargetPortrait(first, 'Wolf')
assert(not first.normal.displayID)
locale = 'enUS'; reloaded.InitLearning()
local renderPortrait = SetPortraitTextureFromCreatureDisplayID
SetPortraitTextureFromCreatureDisplayID = nil
reloaded.ApplyTargetPortrait(first, 'Wolf')
assert(not first.normal.displayID, 'missing APIs preserve the default icon')
SetPortraitTextureFromCreatureDisplayID = function() error('restricted texture') end
reloaded.ApplyTargetPortrait(first, 'Wolf')
assert(first.normal.file == 132212 and not first.normal.displayID)
SetPortraitTextureFromCreatureDisplayID = renderPortrait
print('PASS: observed portraits, persistence, no-tooltip clients, unknown/reused icons, reordering, combat, delayed/stale models, rejected/restricted APIs and locale isolation')
