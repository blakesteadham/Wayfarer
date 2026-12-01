const {lua, lauxlib, lualib, to_luastring} = require('fengari'); const fs = require('fs');
const L = lauxlib.luaL_newstate(); lualib.luaL_openlibs(L);
const W = process.argv[2] + '/';
const files = ['Core.lua', 'Data/Quests.lua', 'Guides/Gen_Alliance.lua', 'Guides/Gen_Horde.lua', 'Guides/Tuning.lua'];
files.forEach((f, i) => { lua.lua_pushstring(L, to_luastring(fs.readFileSync(W + f, 'utf8'))); lua.lua_setglobal(L, to_luastring('SRC' + i)); });
const src = `
unpack = unpack or table.unpack; loadstring = loadstring or load
local dummy = setmetatable({}, { __index = function() return function() end end })
function CreateFrame() return dummy end ; SlashCmdList = {} ; function GetTime() return 0 end
C_Timer = { After = function() end } ; C_Map = setmetatable({}, { __index = function() return function() end end })
C_QuestLog = setmetatable({}, { __index = function() return function() end end })
local WF = {}
local before = {}
for i = 0, 4 do
  if i == 4 then for _, g in ipairs(WF.guides) do before[g.key] = #g.steps end end
  local c = assert(loadstring(_G["SRC" .. i])) ; c("Wayfarer", WF)
end
print("tweaks that found no chapter:", WF.tuningMissing or 0)
local Q = WF.Q or WF.quests
local n = 0 ; for _ in pairs(Q or {}) do n = n + 1 end ; print("quest facts:", n)
local seen = {}
for _, side in ipairs({ "Alliance", "Horde" }) do
  local list = {}
  for _, g in ipairs(WF.guides) do if g.faction == side then list[#list + 1] = g end end
  for _, g in ipairs(list) do
    if seen[g.key] then print("DUPLICATE KEY", g.key) end ; seen[g.key] = true
    local cutN, missing, acc, tin = 0, {}, {}, {}
    for i, st in ipairs(g.steps) do
      if st.cut then cutN = cutN + 1 end
      if st.q and Q and not Q[st.q] then missing[st.q] = true end
      if not st.cut and st.q then if st.t == "accept" then acc[st.q] = i elseif st.t == "turnin" then tin[st.q] = i end end
    end
    local changed = (before[g.key] ~= #g.steps) or cutN > 0 or g.key:find("~21")
    if changed then
      local m = {} ; for q in pairs(missing) do m[#m + 1] = q end
      local noHand = {} ; for q in pairs(acc) do if not tin[q] then noHand[#noHand + 1] = q end end
      local noAcc = {} ; for q in pairs(tin) do if not acc[q] then noAcc[#noAcc + 1] = q end end
      table.sort(noHand) table.sort(noAcc)
      print(string.format("%-26s steps %3d (was %s) cut %2d | no quest fact: %s | picked up, no hand-in here: %s | hand-in, no pick-up here: %s", g.key, #g.steps, tostring(before[g.key]), cutN,
        table.concat(m, ","), table.concat(noHand, ","), table.concat(noAcc, ",")))
    end
  end
  for _, home in ipairs({ "EK", "K" }) do
    table.sort(list, function(a, b) return (a.ord and a.ord[home] or 0) < (b.ord and b.ord[home] or 0) end)
    local out, started = {}, false
    for _, g in ipairs(list) do
      if (g.levels and g.levels[1] >= 33) or started then started = true
        out[#out + 1] = string.format("%s[%s]", (g.titles and g.titles[home] or g.title):gsub("Dungeon: ", "D:"):gsub(": run it around level ", "@"):gsub(": level ", " "), tostring(g.ord[home])) end
    end
    if home == "EK" then print("\\n" .. side .. " order from the mid-30s:\\n  " .. table.concat(out, " > ")) end
  end
end
`;
if (lauxlib.luaL_dostring(L, to_luastring(src))) console.log('ERR', lua.lua_tojsstring(L, -1));
