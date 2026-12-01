const fengari = require('fengari'); const {lua, lauxlib, lualib, to_luastring} = fengari; const fs = require('fs');
const L = lauxlib.luaL_newstate(); lualib.luaL_openlibs(L);
const W = '/home/claude/Wayfarer/';
['Core.lua','Dungeon.lua','Dungeons/Maraudon.lua'].forEach((f,i)=>{ lua.lua_pushstring(L,to_luastring(fs.readFileSync(W+f,'utf8'))); lua.lua_setglobal(L,to_luastring('SRC'+i)); });
const src = `
unpack = unpack or table.unpack; loadstring = loadstring or load
local dummy = setmetatable({}, { __index = function() return function() end end })
function CreateFrame() return dummy end
SlashCmdList = {}; C_Timer = { After = function(_, f) f() end }
function GetTime() return 0 end
function date() return "00:00:00" end
function time() return 1000 end
local sub, inst = "", true
function IsInInstance() return inst, inst and "party" or "none" end
function GetInstanceInfo() return "Maraudon" end
function GetRealZoneText() return "Maraudon" end
function GetSubZoneText() return sub end
function IsShiftKeyDown() return SHIFT end
function UnitName(u) return TARGET end
function UnitClassification() return "elite" end
function UnitLevel() return 47 end
function UnitIsDead() return DEAD end
C_QuestLog = { GetLogIndexForQuestID = function(id) return (id == 7044 or id == 7065) and 1 or nil end }
local WF = {}
for i = 0, 2 do local c, e = loadstring(_G["SRC" .. i], "f" .. i); if not c then error(e) end; c("Wayfarer", WF) end
WF.safe = function(fn) return fn end
WF.db = {}; WF.char = {}; function WF:Print(m) print("PRINT " .. m) end
local shown = {}
local function fs(k) return { SetText = function(_, t) shown[k] = t end } end
local btn = { Hide = function() end, Show = function() end }
WF.frame = { title = fs("title"), sub = fs("sub"), chapter = fs("chapter"), skip = btn, run = btn, back = btn, fwd = btn }
function WF:UpdateText() if self.dng then self:DungeonText() end end
local function show(tag) print("== " .. tag .. " | " .. tostring(shown.chapter) .. " | " .. tostring(shown.title)) end
WF:CheckDungeon(); show("enter")
C_EncounterJournal = { GetEncountersOnMap = function(m) return { {encounterID=3, mapX=0.6, mapY=0.2}, {encounterID=1, mapX=0.3, mapY=0.5}, {encounterID=2, mapX=0.4, mapY=0.7} } end }
C_Map = { GetMapInfo = function() return { name = "Caverns of Maraudon" } end }
function EJ_GetEncounterInfo(id) return ({ "Noxxion", "Razorlash", "Lord Vyletongue" })[id] end
local pins = WF:DungeonPins(280)
for _, p in ipairs(pins) do print("PIN", p.order, p.name, p.x, p.y, p.tips and #p.tips) end
print("no data map:", WF:DungeonPins(999) and "pins" or "nil ok")
print(shown.sub)
sub = "The Wicked Grotto"; WF:CheckDungeon(); show("walked into purple")
TARGET = "Lord Vyletongue"; WF:DungeonMove(1); show("next")
print(shown.sub)
WF:DungeonBossDead("Lord Vyletongue"); show("vyletongue dead")
sub = "Poison Falls"; WF:CheckDungeon(); show("poison falls")
WF:DungeonBossDead("Celebras the Cursed"); show("celebras dead")
SHIFT = true; WF:DungeonMove(-1); show("shift back a section"); SHIFT = false
sub = "Earth Song Falls"; WF:CheckDungeon(); show("earth song")
WF:DungeonBossDead("Princess Theradras"); show("princess dead (skipped landslide)")
inst = false; WF:CheckDungeon(); print("left, dng=" .. tostring(WF.dng), "saved", WF.char.dng.i)
inst = true; sub = ""; WF:CheckDungeon(); show("re-entered")
print(#WF.db.dlog, table.concat(WF.db.dlog, " ; "))
`;
if (lauxlib.luaL_dostring(L, to_luastring(src)) !== 0) { console.log("ERR", lua.lua_tojsstring(L, -1)); process.exit(1); }
