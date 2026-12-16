-- Wayfarer: learned walking paths, pathfinding, and the minimap trail.
--
-- An addon cannot see terrain, walls or roads; the game exposes none of it.
-- What it can know is where a player has actually walked. So Wayfarer keeps
-- a graph of walked ground (a node every few yards, linked in the order
-- they were walked) and finds the shortest known route across it. Where
-- nothing is known yet it falls back to a straight line and keeps learning.
local _, WF = ...
local try = WF.try
local floor, sqrt, huge, min, max = math.floor, math.sqrt, math.huge, math.min, math.max

local Nav = {}
WF.Nav = Nav

local CELL = 6 -- yards per graph cell

local function key(n, w)
    return floor(n / CELL) .. ":" .. floor(w / CELL)
end

local function round1(v)
    return floor(v * 10 + 0.5) / 10
end

-- Graph for one continent: pos[key] = { north, west }, link[key] = { [key2] = 1 }.
function Nav:Graph(c, create)
    local db = WF.db
    if not db or not c then return nil end
    db.nav = db.nav or {}
    local g = db.nav[c]
    if not g and create then
        g = { pos = {}, link = {} }
        db.nav[c] = g
    end
    return g
end

function Nav:Count(c)
    local g = self:Graph(c)
    local n = 0
    if g then for _ in pairs(g.pos) do n = n + 1 end end
    return n
end

---------------------------------------------------------------------------
-- Learning: sample your position and link consecutive samples.
---------------------------------------------------------------------------

local prevKey, prevN, prevW, prevC
C_Timer.NewTicker(0.4, WF.safe(function()
    local db = WF.db
    if not (db and db.record) then return end
    if UnitOnTaxi("player") or (IsFlying and IsFlying()) then
        prevKey = nil
        return
    end
    local c, n, w = WF:PlayerWorld()
    if not c then
        prevKey = nil
        return
    end
    local k = key(n, w)
    if k == prevKey and c == prevC then return end
    local g = Nav:Graph(c, true)
    if not g.pos[k] then
        g.pos[k] = { round1(n), round1(w) }
        Nav.version = (Nav.version or 0) + 1
    end
    -- Link only real walking: same continent and no teleport-sized jump.
    if prevKey and prevC == c and prevKey ~= k and ((n - prevN) ^ 2 + (w - prevW) ^ 2) < 900 then
        g.link[prevKey] = g.link[prevKey] or {}
        g.link[k] = g.link[k] or {}
        if not g.link[k][prevKey] then
            g.link[k][prevKey] = 1
            g.link[prevKey][k] = 1
            Nav.version = (Nav.version or 0) + 1
        end
    end
    prevKey, prevN, prevW, prevC = k, n, w, c
end))

---------------------------------------------------------------------------
-- Pathfinding (A* over the walked graph)
---------------------------------------------------------------------------

local function nearest(g, n, w, cells)
    local cn, cw = floor(n / CELL), floor(w / CELL)
    local best, bestD
    for dn = -cells, cells do
        for dw = -cells, cells do
            local k = (cn + dn) .. ":" .. (cw + dw)
            local p = g.pos[k]
            if p then
                local d = (p[1] - n) ^ 2 + (p[2] - w) ^ 2
                if not bestD or d < bestD then best, bestD = k, d end
            end
        end
    end
    return best, bestD and sqrt(bestD)
end

local function heapPush(h, f, k)
    local i = #h + 1
    h[i] = { f, k }
    while i > 1 do
        local parent = floor(i / 2)
        if h[parent][1] <= h[i][1] then break end
        h[parent], h[i] = h[i], h[parent]
        i = parent
    end
end

local function heapPop(h)
    local top = h[1]
    local n = #h
    h[1] = h[n]
    h[n] = nil
    n = n - 1
    local i = 1
    while true do
        local l, r, s = i * 2, i * 2 + 1, i
        if l <= n and h[l][1] < h[s][1] then s = l end
        if r <= n and h[r][1] < h[s][1] then s = r end
        if s == i then break end
        h[s], h[i] = h[i], h[s]
        i = s
    end
    return top[2]
end

-- Mark the points where the path really changes direction (Douglas-Peucker).
local function markCorners(pts, a, b, tol)
    if b - a < 2 then return end
    local pa, pb = pts[a], pts[b]
    local dn, dw = pb[1] - pa[1], pb[2] - pa[2]
    local len = sqrt(dn * dn + dw * dw)
    local worst, wi = 0, nil
    for i = a + 1, b - 1 do
        local p = pts[i]
        local d
        if len < 0.01 then
            d = sqrt((p[1] - pa[1]) ^ 2 + (p[2] - pa[2]) ^ 2)
        else
            d = math.abs(dn * (pa[2] - p[2]) - (pa[1] - p[1]) * dw) / len
        end
        if d > worst then worst, wi = d, i end
    end
    if wi and worst > tol then
        pts[wi].corner = true
        markCorners(pts, a, wi, tol)
        markCorners(pts, wi, b, tol)
    end
end

local function finish(pts)
    pts[#pts].corner = true
    markCorners(pts, 1, #pts, 5)
    -- Distance from each point to the end, for "yards left along the path".
    local left = 0
    pts[#pts].left = 0
    for i = #pts - 1, 1, -1 do
        left = left + sqrt((pts[i][1] - pts[i + 1][1]) ^ 2 + (pts[i][2] - pts[i + 1][2]) ^ 2)
        pts[i].left = left
    end
    return pts
end

-- Unknown ground is assumed walkable but costs UNKNOWN times its length,
-- so a known path wins unless it is a big detour, and a wall you have
-- already walked around is respected. The result may be a known path for
-- part of the way with a straight leg at the end.
local UNKNOWN = 2.5

function Nav:Find(c, sn, sw, gn, gw)
    local g = self:Graph(c)
    if not g then return nil, "no data here yet" end
    local straight = sqrt((gn - sn) ^ 2 + (gw - sw) ^ 2)
    if straight < 15 then return nil, "close enough to go straight" end
    local sk, sd = nearest(g, sn, sw, 5)
    if not sk then return nil, "no walked ground near you" end

    local baseline = straight * UNKNOWN
    local open, score, came, closed = {}, { [sk] = sd * UNKNOWN }, {}, {}
    heapPush(open, score[sk], sk)
    local bestKey, bestTotal, iter = nil, baseline, 0
    while #open > 0 do
        iter = iter + 1
        if iter > 30000 then break end
        local cur = heapPop(open)
        if not closed[cur] then
            closed[cur] = true
            local cp, cs = g.pos[cur], score[cur]
            if cs >= bestTotal then break end -- nothing cheaper is left
            local total = cs + sqrt((cp[1] - gn) ^ 2 + (cp[2] - gw) ^ 2) * UNKNOWN
            if total < bestTotal then bestKey, bestTotal = cur, total end
            local links = g.link[cur]
            if links then
                for nk in pairs(links) do
                    local np = g.pos[nk]
                    if np and not closed[nk] then
                        local t = cs + sqrt((cp[1] - np[1]) ^ 2 + (cp[2] - np[2]) ^ 2)
                        if not score[nk] or t < score[nk] then
                            score[nk] = t
                            came[nk] = cur
                            heapPush(open, t, nk)
                        end
                    end
                end
            end
        end
    end
    -- Only worth following if it clearly beats walking straight there.
    if not bestKey or bestTotal > baseline * 0.9 or bestKey == sk then
        return nil, "no known path beats going straight"
    end

    local rev, k = {}, bestKey
    while k do
        rev[#rev + 1] = k
        k = came[k]
    end
    local pts = {}
    for i = #rev, 1, -1 do
        local p = g.pos[rev[i]]
        pts[#pts + 1] = { p[1], p[2] }
    end
    pts[#pts + 1] = { gn, gw }
    return finish(pts)
end

-- Cached path to the current goal, advanced as you walk along it and
-- recomputed if you stray or when new ground has been learned.
local cur, miss
function Nav:Path(c, pn, pw, gn, gw)
    local now = GetTime()
    if cur and cur.c == c and cur.gn == gn and cur.gw == gw then
        -- Progress along the path: the nearest point just ahead, or any
        -- later point you are practically standing on (a shortcut).
        local best, bi = huge, cur.i
        for i = cur.i, #cur do
            local p = cur[i]
            local d = (p[1] - pn) ^ 2 + (p[2] - pw) ^ 2
            if (i <= cur.i + 14 and d < best) or (i > cur.i + 14 and d < 64 and d < best) then
                best, bi = d, i
            end
        end
        cur.i = bi
        local stale = cur.ver ~= Nav.version and now - cur.t > 5 -- new ground learned
        local strayed = best > 35 * 35 and now - cur.t > 2
        if not stale and not strayed then return cur end
        cur = nil
    end
    if miss and miss.c == c and miss.gn == gn and miss.gw == gw and now - miss.t < 3 then
        return nil
    end
    local pts, why = self:Find(c, pn, pw, gn, gw)
    self.lastResult = pts and ("path with " .. #pts .. " points") or why
    if not pts then
        miss = { c = c, gn = gn, gw = gw, t = now }
        cur = nil
        return nil
    end
    pts.c, pts.gn, pts.gw, pts.i, pts.t, pts.ver = c, gn, gw, 1, now, Nav.version
    cur = pts
    return cur
end

-- Where the arrow should aim: the next real turn ahead of you.
function Nav:Aim(path, pn, pw)
    for i = path.i + 1, #path do
        local p = path[i]
        if p.corner and ((p[1] - pn) ^ 2 + (p[2] - pw) ^ 2) > 64 then
            return p[1], p[2]
        end
    end
    local p = path[#path]
    return p[1], p[2]
end

function Nav:Remaining(path, pn, pw)
    local p = path[path.i]
    return sqrt((p[1] - pn) ^ 2 + (p[2] - pw) ^ 2) + (p.left or 0)
end

-- Fallback when no walked path is known: a dotted straight line through
-- any checkpoints to the target, so the minimap still shows a trail.
local straight = { t = 0 }
function Nav:Straight(route, c, pn, pw)
    local now = GetTime()
    if straight.pts and straight.route == route and now - straight.t < 0.3 then return straight.pts end
    local pts = { { pn, pw } }
    local total = 0
    for _, r in ipairs(route) do
        local rc, rn, rw = WF:ToWorld(r[1], r[2], r[3])
        if rc ~= c then break end
        local a = pts[#pts]
        local d = sqrt((rn - a[1]) ^ 2 + (rw - a[2]) ^ 2)
        local steps = max(1, floor(d / 8))
        for sidx = 1, steps do
            local f = sidx / steps
            pts[#pts + 1] = { a[1] + (rn - a[1]) * f, a[2] + (rw - a[2]) * f }
            total = total + d / steps
            if total > 320 then break end
        end
        if total > 320 then break end
        pts[#pts].corner = true
    end
    pts.i = 1
    straight.pts, straight.route, straight.t = pts, route, now
    return pts
end

---------------------------------------------------------------------------
-- Chains: hand-placed checkpoints through a building, cave or tunnel.
-- A chain is an ordered line of nodes starting at its mouth (the door or
-- cave entrance). It is followed inward to reach a target inside, and
-- outward to leave. Where you are on it is worked out from your position
-- each time, so nothing can get stuck.
---------------------------------------------------------------------------

-- Nearest segment of the chain: its index, how far along it (0-1), and
-- your distance from it in yards. w = { { north, west }, ... }.
function Nav:Locate(w, pn, pw)
    if #w == 1 then return 1, 0, sqrt((w[1][1] - pn) ^ 2 + (w[1][2] - pw) ^ 2) end
    local bi, bt, bd = 1, 0, huge
    for i = 1, #w - 1 do
        local a, b = w[i], w[i + 1]
        local dn, dw = b[1] - a[1], b[2] - a[2]
        local len2 = dn * dn + dw * dw
        local t = len2 > 0 and ((pn - a[1]) * dn + (pw - a[2]) * dw) / len2 or 0
        if t < 0 then t = 0 elseif t > 1 then t = 1 end
        local d = sqrt((a[1] + dn * t - pn) ^ 2 + (a[2] + dw * t - pw) ^ 2)
        if d < bd then bi, bt, bd = i, t, d end
    end
    return bi, bt, bd
end

-- Which chain nodes to walk through, in order, as { index, label } pairs.
--   ch       the chain (nodes, labels)
--   w        its nodes in world yards
--   toInside true if the target is inside this chain; at = node nearest it
--   inBox    true if you are inside the chain's outline (buildings)
function Nav:ChainSteps(ch, w, pn, pw, toInside, at, inBox)
    local n = #w
    local seg, t, d = self:Locate(w, pn, pw)
    -- A building has an outline, and only that decides whether you are in
    -- it; standing outside near its door must not count. A cave has none,
    -- so being on its line, past the mouth, is what counts.
    local inside
    if ch.boxes then
        inside = inBox
    else
        inside = n > 1 and d < 12 and (seg > 1 or t > 0.2)
    end
    local out = {}
    local function add(i, label)
        local r = ch.nodes[i].r or 10
        if sqrt((w[i][1] - pn) ^ 2 + (w[i][2] - pw) ^ 2) > r then
            out[#out + 1] = { i, label }
        end
    end
    if toInside then
        at = min(at or n, n)
        if not inside then
            for i = 1, at do add(i, i == 1 and ch.enter or ch.follow) end
        elseif n > 1 and seg + 1 <= at then
            -- Already part-way in: carry on inward from where you are.
            for i = seg + 1, at do add(i, ch.follow) end
        elseif n > 1 then
            -- Deeper in than the target: come back along the line to it.
            for i = seg, at + 1, -1 do add(i, ch.follow) end
        end
    elseif inside then
        for i = (n == 1) and 1 or seg, 1, -1 do add(i, i == 1 and ch.leave or ch.out) end
    end
    return out
end

---------------------------------------------------------------------------
-- Minimap trail: small dots along the path, larger ones at turns, and a
-- marker at the destination.
---------------------------------------------------------------------------

local BALL = "Interface\\AddOns\\Wayfarer\\Media\\ball.tga"
local ZOOM_RADIUS = { 233.3, 200, 166.7, 133.3, 100, 66.7 }
local dots = {}
local holder

local function viewRadius()
    local r = C_Minimap and try(C_Minimap.GetViewRadius)
    if r and r > 0 then return r end
    return ZOOM_RADIUS[(Minimap:GetZoom() or 0) + 1] or 150
end

local function dot(i)
    local d = dots[i]
    if not d then
        d = holder:CreateTexture(nil, "OVERLAY")
        d:SetTexture(BALL)
        d:SetTexCoord(0, 0.5, 0, 1)
        dots[i] = d
    end
    return d
end

function Nav:BuildMinimap()
    if holder or not Minimap then return end
    holder = CreateFrame("Frame", nil, Minimap)
    holder:SetAllPoints(Minimap)
    holder:SetFrameLevel(Minimap:GetFrameLevel() + 5)
    local t = 0
    holder:SetScript("OnUpdate", WF.safe(function(_, elapsed)
        t = t + elapsed
        if t < 0.05 then return end
        t = 0
        local used = 0
        local path = WF.draw
        local c, pn, pw = WF:PlayerWorld()
        if path and c and WF.db.miniLine ~= false then
            local radius = viewRadius()
            local half = Minimap:GetWidth() / 2
            local scale = half / radius
            local facing = GetCVar("rotateMinimap") == "1" and GetPlayerFacing() or nil
            local sinF, cosF = facing and math.sin(facing) or 0, facing and math.cos(facing) or 1
            local limit = (radius * 0.92) ^ 2
            if path.loop then
                -- A gathering loop: the whole line wherever it is in view, a
                -- dot every 3 pixels or so. Gold for the stretch ahead of you
                -- (so you can see which way it goes), blue for the rest.
                local li = WF.loopInfo
                local at = li and li.key == path.key and li.at
                local stride = max(1, math.ceil(3 / (6 * scale)))
                for i = 1, #path, stride do
                    local p = path[i]
                    local dn, dw = p[1] - pn, p[2] - pw
                    if dn * dn + dw * dw < limit then
                        local x, y = -dw, dn
                        if facing then x, y = x * cosF + y * sinF, -x * sinF + y * cosF end
                        used = used + 1
                        local d = dot(used)
                        if at and (p.s - at) % path.total < 150 then
                            d:SetSize(5, 5)
                            d:SetVertexColor(1, 0.82, 0, 1)
                        else
                            d:SetSize(4, 4)
                            d:SetVertexColor(0.45, 0.8, 1, 0.9)
                        end
                        d:ClearAllPoints()
                        d:SetPoint("CENTER", Minimap, "CENTER", x * scale, y * scale)
                        d:Show()
                        if used >= 400 then break end
                    end
                end
            end
            for i = path.loop and (#path + 1) or (path.i or 1), #path do
                local p = path[i]
                local dn, dw = p[1] - pn, p[2] - pw
                if dn * dn + dw * dw < limit then
                    -- East is right on the minimap; world "west" grows to the left.
                    local x, y = -dw, dn
                    if facing then x, y = x * cosF + y * sinF, -x * sinF + y * cosF end
                    used = used + 1
                    local d = dot(used)
                    local size = (i == #path) and 11 or (p.corner and 7 or 3.5)
                    d:SetSize(size, size)
                    if i == #path then
                        d:SetVertexColor(0.3, 1, 0.3, 1)
                    else
                        d:SetVertexColor(1, 0.82, 0, p.corner and 1 or 0.85)
                    end
                    d:ClearAllPoints()
                    d:SetPoint("CENTER", Minimap, "CENTER", x * scale, y * scale)
                    d:Show()
                    if used >= 120 then break end
                end
            end
        end
        for i = used + 1, #dots do dots[i]:Hide() end
    end))
end
