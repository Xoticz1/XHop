local XS = ... or (getgenv and getgenv().XHOP_XS)
if not XS or XS.API ~= 1 then error("XHop piece bosses doesn't match this XHop version -- upload both") end
if not LPH_OBFUSCATED then LPH_NO_VIRTUALIZE = function(f) return f end end
local I = XS.imp
local RunService = I.RunService
local ReplicatedStorage = I.ReplicatedStorage
local require = I.require
local local_player = I.local_player
local CONFIG = I.CONFIG
local SPROUT = I.SPROUT
local alive = I.alive
local track = I.track
local get_char = I.get_char
local set_status = I.set_status
local move_speed = I.move_speed
local flat_dist = I.flat_dist
local tween_to_position = I.tween_to_position
local find_own_hive = I.find_own_hive
local claim_hive = I.claim_hive
local tp_targets = I.tp_targets
local TP_INSIDE_RADIUS = I.TP_INSIDE_RADIUS
local ground_and_collect = I.ground_and_collect
local in_lair = I.in_lair
local leave_gummy_lair = I.leave_gummy_lair

;(function()
    local cur, waited, fight_started, dead_pos, next_check = nil, nil, nil, nil, 0
    local retry_at, killed_at = {}, {}
    local born, loot_seen, dead_clock = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" }), nil
    task.spawn(function()
        local col = workspace:WaitForChild("Collectibles", 60)
        if not col or not alive() then return end
        track(col.ChildAdded:Connect(function(t)
            if cur and t:IsA("BasePart") then born[t] = os.clock() end
        end))
    end)
    local function finish(retry)
        if cur and retry then retry_at[cur.name] = os.clock() + retry end
        if cur and cur.farm_center and SPROUT.stop_field_fight then pcall(SPROUT.stop_field_fight) end
        if SPROUT.boss_platform then pcall(function() SPROUT.boss_platform:Destroy() end) SPROUT.boss_platform = nil end
        SPROUT.boss_hive_tried = nil
        SPROUT.boss_sprinkled = nil
        SPROUT.boss_looting = nil
        SPROUT.boss_pre = nil
        cur, waited, fight_started, dead_pos, dead_clock = nil, nil, nil, nil, nil
        table.clear(loot_seen)
        XS.engaging = false
        SPROUT.swing = false
    end
    local function parts_for(b)
        local sps = workspace:FindFirstChild("MonsterSpawners")
        local sp = sps and sps:FindFirstChild(b.spawner)
        local tv = sp and sp:FindFirstChild("Territory")
        return sp, tv and tv.Value
    end
    local function in_part(part, p, pad)
        local lp = part.CFrame:PointToObjectSpace(p)
        return math.abs(lp.X) <= part.Size.X / 2 + pad and math.abs(lp.Z) <= part.Size.Z / 2 + pad
            and math.abs(lp.Y) <= part.Size.Y / 2 + pad
    end
    local function live_boss(b, terr)
        local monsters = workspace:FindFirstChild("Monsters")
        for _, m in ipairs(monsters and monsters:GetChildren() or {}) do
            if m.Name:find(b.name, 1, true) then
                local hum = m:FindFirstChildOfClass("Humanoid")
                local root = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
                local tv = m:FindFirstChild("Target")
                local mine = not tv or (tv.Value ~= nil and tv.Value.Name == local_player.Name)
                if root and mine and (not hum or hum.Health > 0) and in_part(terr, root.Position, 20) then return m, root, hum end
            end
        end
    end
    local function ensure_platform(b)
        if SPROUT.boss_platform and SPROUT.boss_platform.Parent then return end
        local p = Instance.new("Part")
        p.Name = "XBossPlatform"
        p.Anchored, p.CanCollide, p.Transparency = true, true, 1
        p.Size = Vector3.new(40, 1, 40)
        p.Position = b.platform
        p.Parent = workspace
        SPROUT.boss_platform = p
    end
    local function use_platform(b) return b.platform ~= nil and CONFIG.crab_tween end
    local CRAB = { HOLD = 0.18, BACK = 0.45, LAND = 2.8, CLEAR = 0.9, LANE = 34, BODY = 42, FRONT = 14, DEPTH = 22, EDGE = 12 }
    local function crab_field()
        local zones = workspace:FindFirstChild("FlowerZones")
        return zones and zones:FindFirstChild("Coconut Field")
    end
    local function crab_stand(z)
        return Vector3.new(z.Position.X, z.Position.Y + 3, z.Position.Z - z.Size.Z / 2 + CRAB.FRONT + 4)
    end
    local function guard_edges()
        if CRAB.guard then return end
        CRAB.guard = RunService.Heartbeat:Connect(LPH_NO_VIRTUALIZE(function()
            local z = crab_field()
            if not z or os.clock() > (CRAB.until_t or 0) or not alive() then return end
            local _, r = get_char()
            if not r then return end
            local pos, v = r.Position, r.AssemblyLinearVelocity
            local x0, x1 = z.Position.X - z.Size.X / 2 + 7, z.Position.X + z.Size.X / 2 - 7
            local z0, z1 = z.Position.Z - z.Size.Z / 2 + CRAB.EDGE, z.Position.Z + z.Size.Z / 2 - 6
            local vx, vz = v.X, v.Z
            local ax, az = pos.X + vx * 0.08, pos.Z + vz * 0.08
            if ax < x0 then vx = math.max(vx, 0) end
            if ax > x1 then vx = math.min(vx, 0) end
            if az < z0 then vz = math.max(vz, 0) end
            if az > z1 then vz = math.min(vz, 0) end
            if pos.X < x0 - 1 then vx = 30 elseif pos.X > x1 + 1 then vx = -30 end
            if pos.Z < z0 - 1 then vz = 30 elseif pos.Z > z1 + 1 then vz = -30 end
            if vx ~= v.X or vz ~= v.Z then r.AssemblyLinearVelocity = Vector3.new(vx, v.Y, vz) end
        end))
        track(CRAB.guard)
    end

    local function steady(dir, danger, why)
        local st, now = CRAB.state, os.clock()
        local kept = st.walk_dir
        if kept and not danger(kept) then
            local turn = dir:Dot(kept)
            if (now - st.walk_at < CRAB.HOLD and turn < 0.94) or (turn < 0 and now - st.walk_at < CRAB.BACK) then dir = kept end
        end
        if not kept or dir:Dot(kept) < 0.94 then st.walk_at = now end
        st.walk_dir = dir
        return dir
    end

    local function walk(z, r, h, dir, why)
        local pos = r.Position
        local st = CRAB.state
        if st then
            local now = os.clock()
            if not st.moved_pos or (pos - st.moved_pos).Magnitude > 3 or now - (st.walked or 0) > 0.2 then
                st.moved_pos, st.moved_at = pos, now
            elseif now - st.moved_at > 0.35 then
                h.Jump = true
                st.walk_dir, st.moved_at = nil, now
                dir = Vector3.new(-dir.Z, 0, dir.X)
            end
            st.walked = now
        end
        if st and st.danger and not st.on_target then dir = steady(dir, st.danger, why or "?") end
        local hx, hz = z.Size.X / 2 - 6, z.Size.Z / 2 - 5
        local dx, dz = pos.X - z.Position.X, pos.Z - z.Position.Z
        if math.abs(dx) > hx + 3 or math.abs(dz) > hz + 3 then
            local back = Vector3.new(z.Position.X + math.clamp(dx, -hx + 6, hx - 6) - pos.X, 0,
                z.Position.Z + math.clamp(dz, -hz + 6, hz - 6) - pos.Z)
            dir = back.Magnitude > 0.5 and back.Unit or dir
        else
            local ahead = math.max(move_speed(h), 16) * 0.15
            local x, zz = dir.X, dir.Z
            if math.abs(dx + x * ahead) > hx and (dx + x * ahead) * x > 0 then x = 0 end
            if math.abs(dz + zz * ahead) > hz and (dz + zz * ahead) * zz > 0 then zz = 0 end
            local held = Vector3.new(x, 0, zz)
            if held.Magnitude < 0.2 then held = Vector3.new(-dx, 0, -dz) end
            dir = held.Magnitude > 0.01 and held.Unit or dir
        end
        SPROUT.drive(r, h, dir, 4)
    end

    local function crab_step(m, root)
        local z = crab_field()
        local _, r, h = get_char()
        if not z or not r or not h or not SPROUT.drive then return end
        local now, pos, boss = os.clock(), r.Position, root.Position
        guard_edges()
        CRAB.until_t = now + 0.5
        local west, east = z.Position.X - z.Size.X / 2 + 5, z.Position.X + z.Size.X / 2 - 5
        local front = z.Position.Z - z.Size.Z / 2
        local back = front + CRAB.FRONT + CRAB.DEPTH
        local speed = math.max(move_speed(h), 16)
        local st = CRAB.state
        if not st or st.model ~= m then
            st = { model = m, passes = setmetatable({}, { __mode = "k" }), last = boss, at = now, vx = 0, lane_since = nil }
            CRAB.state = st
        end
        if not st.sprinkled and SPROUT.drop_sprinkler and h.FloorMaterial ~= Enum.Material.Air then
            st.sprinkled = true
            task.spawn(function()
                if setthreadidentity then pcall(setthreadidentity, 8) end
                local count = 1
                pcall(function()
                    local name = require(ReplicatedStorage.ClientStatCache):Get().EquippedSprinkler
                    local def = name and require(ReplicatedStorage.Sprinklers).Get(name)
                    if def then count = def.Count or 1 end
                end)
                for i = 1, count do
                    if not alive() or not XS.script_enabled then break end
                    pcall(SPROUT.drop_sprinkler)
                    task.wait(1)
                end
            end)
        end
        if now - st.at >= 0.15 then
            st.vx = (boss.X - st.last.X) / (now - st.at)
            if math.abs(st.vx) > 80 then st.vx = 0 end
            st.last, st.at = boss, now
        end
        local ahead_x = boss.X + st.vx * 0.5
        st.trail = st.trail or {}
        table.insert(st.trail, { now, boss })
        while #st.trail > 1 and now - st.trail[1][1] > 0.6 do table.remove(st.trail, 1) end
        local phase = "walking"
        if now - st.trail[1][1] >= 0.35 then
            local moved, low, high = 0, boss.Y, boss.Y
            for _, e in ipairs(st.trail) do
                moved = math.max(moved, math.sqrt((e[2].X - boss.X) ^ 2 + (e[2].Z - boss.Z) ^ 2))
                low, high = math.min(low, e[2].Y), math.max(high, e[2].Y)
            end
            if high - low > 1.5 and moved < 4 then
                phase = "coconuts"
            elseif moved < 1.5 then
                phase = "swinging"
            end
        end
        if phase ~= st.phase_seen then st.phase_seen, st.phase_since = phase, now end
        if not st.phase or now - st.phase_since >= 0.2 then st.phase = phase end
        phase = st.phase
        local swinging, open = phase == "swinging", phase == "coconuts"
        if swinging or open then ahead_x = boss.X end
        local function flat_to(a, bx, bz) return math.sqrt((a.X - bx) ^ 2 + (a.Z - bz) ^ 2) end

        local disks = {}
        st.disk_born = st.disk_born or {}
        local particles = workspace:FindFirstChild("Particles")
        local present = {}
        local function gather(folder)
            for _, d in ipairs(folder and folder:GetChildren() or {}) do
                if d.Name == "WarningDisk" and d:IsA("BasePart") then
                    present[d] = true
                    st.disk_born[d] = st.disk_born[d] or now
                    table.insert(disks, { d.Position, math.max(d.Size.X, d.Size.Z) / 2, CRAB.LAND - (now - st.disk_born[d]) })
                end
            end
        end
        gather(particles)
        gather(particles and particles:FindFirstChild("WTs"))
        for d, born in pairs(st.disk_born) do
            if not present[d] then
                st.disk_born[d] = nil
                local lasted = now - born
                if lasted > 1.2 and lasted < 8 then
                    CRAB.land_seen = math.min(CRAB.land_seen or lasted, lasted)
                    CRAB.LAND = CRAB.land_seen
                end
            end
        end
        local function in_disk(x, zz)
            local worst = 0
            local eta = math.sqrt((x - pos.X) ^ 2 + (zz - pos.Z) ^ 2) / speed
            for _, d in ipairs(disks) do
                if d[3] - eta < CRAB.CLEAR then
                    worst = math.max(worst, d[2] + 2 - flat_to(d[1], x, zz))
                end
            end
            return worst
        end

        local in_lane = math.abs(pos.X - ahead_x) < CRAB.LANE
        st.danger = function(dir)
            local x, zz = pos.X + dir.X * speed * 0.2, pos.Z + dir.Z * speed * 0.2
            return in_disk(x, zz) > 0 or flat_to(boss, x, zz) < CRAB.BODY
                or (swinging and math.abs(x - ahead_x) < CRAB.LANE and math.abs(x - ahead_x) < math.abs(pos.X - ahead_x))
                or x < west - 2 or x > east + 2 or zz < front + 3 or zz > z.Position.Z + 24
        end
        if in_lane then st.lane_since = st.lane_since or now else st.lane_since = nil end

        local function room(sd) return sd > 0 and east - (ahead_x + CRAB.LANE) or (ahead_x - CRAB.LANE) - west end
        if not st.side then st.side = pos.X >= ahead_x and 1 or -1 end
        if swinging then
            local here = pos.X >= ahead_x and 1 or -1
            if room(here) >= -8 then st.side = here end
        elseif open then
            if room(-st.side) > room(st.side) + 12 then st.side = -st.side end
        elseif room(st.side) < 3 and room(-st.side) > room(st.side) + 6 then
            st.side = -st.side
        end
        do
            local here = pos.X >= ahead_x and 1 or -1
            if here ~= st.side and math.abs(pos.X - ahead_x) >= CRAB.LANE - 6 and room(here) >= 0 then st.side = here end
        end
        local side = st.side
        local wanted_x = math.clamp(ahead_x + side * (CRAB.LANE + 6), west, east)
        local crossing = (pos.X - ahead_x) * side < 0
        local function at_cave(x, zz) return x > east - 22 and zz > boss.Z - 32 end

        local function reachable(point)
            return point.X >= west - 2 and point.X <= east + 2 and point.Z >= front + 2 and point.Z <= z.Position.Z + 10
                and flat_to(boss, point.X, point.Z) >= CRAB.BODY + 2 and in_disk(point.X, point.Z) <= 0
                and (open or (point.X - ahead_x) * side >= CRAB.LANE) and not at_cave(point.X, point.Z)
        end

        local goal
        st.on_target = false
        do
            local needs = SPROUT.precision_needs_work and SPROUT.precision_needs_work()
            local function target_ok(point)
                if point.X < west - 2 or point.X > east + 2 or point.Z < front + 2 or point.Z > z.Position.Z + z.Size.Z / 2 - 4 then return false, "edge" end
                if at_cave(point.X, point.Z) then return false, "cave" end
                if flat_to(boss, point.X, point.Z) < CRAB.BODY then return false, "body" end
                if in_disk(point.X, point.Z) > 0 then return false, "coconut" end
                if open then return true end
                if swinging then
                    if (point.X - ahead_x) * side >= CRAB.LANE then return true end
                    return false, "swing lane"
                end
                if math.abs(point.X - ahead_x) >= CRAB.LANE or h.Health >= h.MaxHealth * 0.4 then return true end
                return false, "lane, low health"
            end
            local tp_first = false
            if CONFIG.walk_targets and not SPROUT.blue() then
                for _, t in pairs(tp_targets) do
                    if not t.touched and now <= t.expires and target_ok(t.pos)
                        and flat_to(t.pos, pos.X, pos.Z) <= speed * (t.expires - now) + 3 then tp_first = true break end
                end
            end
            if not tp_first then
                local col = workspace:FindFirstChild("Collectibles")
                for _, t in ipairs(col and col:GetChildren() or {}) do
                    if t:IsA("BasePart") and SPROUT.wanted_token(t) == "Token Link" and not (SPROUT.tok and SPROUT.tok.taken(t))
                        and not (SPROUT.tok and SPROUT.tok.skip(st.passes, t)) and target_ok(t.Position) then
                        goal, st.on_target = t.Position, true
                        if flat_to(t.Position, pos.X, pos.Z) <= 3.5 then st.passes[t] = { n = 1, at = now } end
                        break
                    end
                end
            end
            if not goal and (CONFIG.walk_targets and not SPROUT.blue()) then
                local marks_only = SPROUT.tp_mark_mode and SPROUT.tp_mark_mode()
                local best_t, best_d = nil, math.huge
                local held = st.held
                if held and not held.touched and now <= held.expires and target_ok(held.pos)
                    and flat_to(held.pos, pos.X, pos.Z) > TP_INSIDE_RADIUS then
                    best_t, best_d = held, flat_to(held.pos, pos.X, pos.Z) * 0.6
                end
                for _, t in pairs(tp_targets) do
                    if not t.touched and now <= t.expires and (not marks_only or t.mark) and target_ok(t.pos) then
                        local d = flat_to(t.pos, pos.X, pos.Z)
                        if d <= TP_INSIDE_RADIUS then
                            t.touched = true
                        elseif d < best_d and d <= speed * (t.expires - now) + 3 then
                            best_t, best_d = t, d
                        end
                    end
                end
                st.held = best_t
                if best_t then goal, st.on_target = best_t.pos, true end
            end
            if not goal and SPROUT.tok and (open or (not crossing and not in_lane)) then
                local folder, nearest = workspace:FindFirstChild("Collectibles"), math.huge
                local kept = st.token
                if kept and kept.Parent and not SPROUT.tok.skip(st.passes, kept) and not SPROUT.tok.taken(kept) and reachable(kept.Position) then
                    goal, nearest = kept.Position, flat_to(kept.Position, pos.X, pos.Z)
                else
                    st.token = nil
                end
                for _, t in ipairs((not st.token and folder) and folder:GetChildren() or {}) do
                    local kind = t:IsA("BasePart") and (SPROUT.wanted_token(t) or (needs and SPROUT.field_token(t) == "Precision"
                        and "Precision")) or nil
                    if kind and not SPROUT.tok.skip(st.passes, t) and not SPROUT.tok.taken(t) and reachable(t.Position) then
                        local d = flat_to(t.Position, pos.X, pos.Z)
                        if needs and (kind == "Precision" or kind == "Target Practice") then d -= 40 end
                        if d < nearest then goal, nearest, st.picked = t.Position, d, t end
                    end
                end
                if not st.token and goal then st.token = st.picked end
                if goal and nearest <= 3.5 then
                    st.token = nil
                    for _, t in ipairs(folder:GetChildren()) do
                        if t:IsA("BasePart") and flat_to(t.Position, pos.X, pos.Z) <= 4 then st.passes[t] = { n = 1, at = now } end
                    end
                end
            end
        end
        if not goal then
            if not st.leg or flat_to(st.leg, pos.X, pos.Z) < 6 or math.abs(st.leg.X - wanted_x) > 10 then
                st.near = not st.near
                st.leg = Vector3.new(wanted_x + math.random(-5, 5), pos.Y, front + CRAB.FRONT + (st.near and 0 or CRAB.DEPTH - 6))
            end
            goal = st.leg
        end

        if not (in_lane and swinging) then
            local line = Vector3.new(goal.X - pos.X, 0, goal.Z - pos.Z)
            local dist = line.Magnitude
            local clear = dist > 1.5
            for step = 3, math.floor(dist) + 3, 4 do
                if not clear then break end
                local along = math.min(step, dist)
                local x, zz = pos.X + line.Unit.X * along, pos.Z + line.Unit.Z * along
                if in_disk(x, zz) > 0 or flat_to(boss, x, zz) < CRAB.BODY or x < west - 2 or x > east + 2 or zz < front + 2
                    or at_cave(x, zz) or (swinging and math.abs(x - ahead_x) < CRAB.LANE)
                    or (not st.on_target and not open and not swinging and not crossing and math.abs(x - ahead_x) < CRAB.LANE) then
                    clear = false
                end
            end
            if clear and in_disk(pos.X, pos.Z) <= 0 and (st.on_target or open or not (in_lane or crossing)) then
                st.dir = line.Unit
                walk(z, r, h, st.dir, "straight")
                return
            end
        end

        st.info = string.format("land %.1f disks %d pos %.0f,%.0f crab %.0f %s side %d%s%s goal %.0f,%.0f%s", CRAB.LAND, #disks, pos.X, pos.Z, boss.X, phase, side,
            in_lane and " lane" or "", crossing and " crossing" or "", goal.X, goal.Z, st.on_target and " TARGET" or (st.token and " token" or ""))
        local to_goal = Vector3.new(goal.X - pos.X, 0, goal.Z - pos.Z)
        to_goal = to_goal.Magnitude > 0.5 and to_goal.Unit or Vector3.new(side, 0, 0)
        local best, best_score = to_goal, -math.huge
        for i = 0, 23 do
            local a = i / 24 * math.pi * 2
            local dir = Vector3.new(math.cos(a), 0, math.sin(a))
            local score = dir:Dot(to_goal) * 30 + (st.dir and dir:Dot(st.dir) * 8 or 0)
            for _, step in ipairs({ 0.15, 0.35 }) do
                local x, zz = pos.X + dir.X * speed * step, pos.Z + dir.Z * speed * step
                score -= in_disk(x, zz) * 12
                score -= math.max(0, CRAB.BODY - flat_to(boss, x, zz)) * 20
                score -= (math.max(0, west - x) + math.max(0, x - east) + math.max(0, front + 3 - zz)) * 15
                score -= math.max(0, zz - back) * 0.8
                if not open and not (st.on_target and not swinging) and (swinging or not crossing) and math.abs(x - ahead_x) < CRAB.LANE and zz < boss.Z then
                    score -= (CRAB.LANE - math.abs(x - ahead_x)) * (swinging and 7 or 4)
                end
                if at_cave(x, zz) then score -= 60 end
            end
            if not open and not (st.on_target and not swinging) and (crossing or in_lane) then score += dir.X * side * (swinging and 110 or 70) end
            if score > best_score then best, best_score = dir, score end
        end
        if in_disk(pos.X, pos.Z) > 0 then
            local shortest = math.huge
            for i = 0, 31 do
                local a = i / 32 * math.pi * 2
                local dir = Vector3.new(math.cos(a), 0, math.sin(a))
                for dist = 3, 60, 3 do
                    local x, zz = pos.X + dir.X * dist, pos.Z + dir.Z * dist
                    if x < west - 2 or x > east + 2 or zz < front + 2 or zz > z.Position.Z + 30
                        or flat_to(boss, x, zz) < CRAB.BODY then break end
                    if in_disk(x, zz) <= 0 then
                        local cost = dist + ((swinging and math.abs(x - ahead_x) < CRAB.LANE) and 18 or 0) + (at_cave(x, zz) and 25 or 0)
                        if cost < shortest then best, shortest = dir, cost end
                        break
                    end
                end
            end
            st.dir, st.leg = best, nil
            walk(z, r, h, best, "coconut")
            return
        end

        if swinging then st.swung_at, st.bait_until = now, nil end
        local at_end = (boss.X > z.Position.X + 22 and -1) or (boss.X < z.Position.X - 24 and 1) or nil
        if phase == "walking" and at_end and h.Health >= h.MaxHealth * 0.85 and not st.bait_until
            and now - (st.swung_at or 0) > 10 and now - (st.baited_at or 0) > 10 and #disks == 0
            and (pos.X - boss.X) * at_end > 0 then
            st.bait_until, st.baited_at, st.bait_side = now + 1.2, now, at_end
        end
        if st.bait_until and (now > st.bait_until or phase ~= "walking") then st.bait_until = nil end
        if st.bait_until then
            local spot = Vector3.new(boss.X + st.bait_side * 10, pos.Y, front + CRAB.FRONT + 6)
            local to = Vector3.new(spot.X - pos.X, 0, spot.Z - pos.Z)
            if to.Magnitude > 2 and flat_to(boss, pos.X, pos.Z) > CRAB.BODY + 4 then
                st.side, st.dir = st.bait_side, to.Unit
                walk(z, r, h, to.Unit, "bait")
                return
            end
        end

        local urgent = (in_lane and swinging) or in_disk(pos.X, pos.Z) > 0 or flat_to(boss, pos.X, pos.Z) < CRAB.BODY + 4
        if st.dir and not urgent then
            local mixed = st.dir:Lerp(best, 0.35)
            if mixed.Magnitude > 0.2 then best = mixed.Unit end
        end
        st.dir = best
        walk(z, r, h, best, "weighed")
    end

    local function stand_point(b, sp, terr)
        if use_platform(b) then return b.platform + Vector3.new(0, 4, 0) end
        if b.name == "Coconut Crab" and crab_field() then return crab_stand(crab_field()) end
        if b.stand then return b.stand end
        local sp_pos = sp.Position
        local dir = Vector3.new(terr.Position.X - sp_pos.X, 0, terr.Position.Z - sp_pos.Z)
        dir = dir.Magnitude > 1 and dir.Unit or Vector3.new(1, 0, 0)
        local p = sp_pos + dir * (b.reach + 14)
        local lp = terr.CFrame:PointToObjectSpace(p)
        local hx, hz = math.max(0, terr.Size.X / 2 - 6), math.max(0, terr.Size.Z / 2 - 6)
        p = terr.CFrame:PointToWorldSpace(Vector3.new(math.clamp(lp.X, -hx, hx), lp.Y, math.clamp(lp.Z, -hz, hz)))
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        local skip = { workspace.MonsterSpawners, workspace.Territories }
        if local_player.Character then table.insert(skip, local_player.Character) end
        if workspace:FindFirstChild("Monsters") then table.insert(skip, workspace.Monsters) end
        params.FilterDescendantsInstances = skip
        local hit = workspace:Raycast(Vector3.new(p.X, sp_pos.Y + 2, p.Z), Vector3.new(0, -200, 0), params)
        return Vector3.new(p.X, (hit and hit.Position.Y or sp_pos.Y) + 3, p.Z)
    end
    local function kill_time(b)
        local ok, t = pcall(function()
            local st = require(ReplicatedStorage.ClientStatCache):Get()
            return st.MonsterTimes and st.MonsterTimes[b.spawner]
        end)
        return ok and tonumber(t) or nil
    end
    SPROUT.boss_due = function()
        if cur then return true end
        if not XS.script_enabled or os.clock() < next_check then return false end
        next_check = os.clock() + 2
        for _, b in ipairs(SPROUT.BOSSES) do
            local kt = CONFIG.bosses[b.name] and not killed_at[b.name] and kill_time(b)
            if kt and os.time() - kt >= 0 and os.time() - kt < 120 then
                killed_at[b.name] = kt
                local sp, terr = parts_for(b)
                if sp and terr then
                    cur = b
                    pcall(SPROUT.stop_field_fight)
                    SPROUT.boss_pre = setmetatable({}, { __mode = "k" })
                    dead_pos = terr.Position
                    dead_clock = os.clock() - (os.time() - kt)
                    return true
                end
            end
        end
        for _, b in ipairs(SPROUT.BOSSES) do
            if CONFIG.bosses[b.name] and (retry_at[b.name] or 0) <= os.clock()
                and not (killed_at[b.name] and os.time() - killed_at[b.name] < b.cd) then
                local w = SPROUT.boss_wait(b)
                if w == 0 then
                    if CONFIG.hop_mode == "rbc" then
                        local ok, ac = pcall(function()
                            local st = require(ReplicatedStorage.ClientStatCache):Get()
                            return st.RoboChallenges and st.RoboChallenges.ActiveChallenge
                        end)
                        if ok and ac and ac.RoundState ~= "Complete" and ac.RoundState ~= "Lost" then return false end
                    end
                    cur = b
                    pcall(SPROUT.stop_field_fight)
                    return true
                end
            end
        end
        return false
    end
    SPROUT.boss_run = function()
        local b = cur
        if not b then return end
        if not CONFIG.bosses[b.name] or not XS.script_enabled then finish() return end
        local sp, terr = parts_for(b)
        if not sp or not terr then finish(900) return end
        local _, r = get_char()
        if not r then task.wait(0.5) return end
        XS.engaging = true
        if not dead_pos and not find_own_hive() and not SPROUT.boss_hive_tried then
            SPROUT.boss_hive_tried = true
            set_status(b.name .. ": claiming a hive")
            if in_lair() then pcall(leave_gummy_lair) end
            pcall(claim_hive)
            return
        end

        if dead_pos then
            if b.farm_center then pcall(SPROUT.stop_field_fight) end
            if SPROUT.sweep_planter_drops and dead_clock then
                local pre = SPROUT.boss_pre
                local col = workspace:FindFirstChild("Collectibles")
                for _, t in ipairs(col and col:GetChildren() or {}) do
                    if t:IsA("BasePart") and not loot_seen[t] then
                        local at = born[t]
                        local fresh = pre and not pre[t] or (not pre and at and at >= dead_clock - 2)
                        if fresh then
                            local ok, item = pcall(SPROUT.is_item_token, t)
                            if ok and item and in_part(terr, t.Position, b.name == "Coconut Crab" and 30 or 10) then
                                loot_seen[t] = math.max(at or 0, os.clock() - 1)
                            end
                        end
                    end
                end
                local left, newest = {}, dead_clock
                for t, at in pairs(loot_seen) do
                    newest = math.max(newest, at)
                    if t.Parent then left[t] = true end
                end
                local crab = b.name == "Coconut Crab"
                if (next(left) or os.clock() - newest < (crab and 25 or 8)) and os.clock() - dead_clock < (crab and 240 or 90) then
                    set_status(b.name .. ": collecting the loot")
                    SPROUT.boss_looting = true
                    local link
                    local col = workspace:FindFirstChild("Collectibles")
                    for _, t in ipairs(col and col:GetChildren() or {}) do
                        if t:IsA("BasePart") and SPROUT.wanted_token and SPROUT.wanted_token(t) == "Token Link"
                            and in_part(terr, t.Position, 30) and not (SPROUT.tok and SPROUT.tok.taken(t)) then
                            link = t
                            break
                        end
                    end
                    if link then
                        XS.engaging = false
                        pcall(SPROUT.sweep_planter_drops, { [link] = true }, os.clock() + 2, 0.1)
                        XS.engaging = true
                        return
                    end
                    if next(left) then
                        XS.engaging = false
                        pcall(SPROUT.sweep_planter_drops, left, os.clock() + 3, 0.25)
                        XS.engaging = true
                    else
                        task.wait(0.25)
                    end
                    return
                end
            end
            finish()
            return
        end

        local m, root, hum = live_boss(b, terr)
        if m then
            if not fight_started then
                SPROUT.boss_pre = setmetatable({}, { __mode = "k" })
                local col = workspace:FindFirstChild("Collectibles")
                for _, t in ipairs(col and col:GetChildren() or {}) do SPROUT.boss_pre[t] = true end
            end
            fight_started = fight_started or os.clock()
            if b.limit and os.clock() - fight_started > b.limit then finish(900) return end
            set_status(b.name .. ": fighting")
            local before = kill_time(b)
            local function hiding()
                local e = b.shell_exit and m:FindFirstChild("Emote")
                return e ~= nil and e.Value == "Hide"
            end
            if hiding() then
                set_status(b.name .. ": in its shell, stepping out")
                SPROUT.swing = false
                tween_to_position(b.shell_exit, true)
                local t1 = os.clock()
                while alive() and m.Parent and os.clock() - t1 < 4 do task.wait(0.1) end
                set_status(b.name .. ": going back in")
                tween_to_position(stand_point(b, sp, terr), true)
                waited = os.clock()
                return
            end
            if b.farm_center then
                local zones = workspace:FindFirstChild("FlowerZones")
                local z = zones and b.field and zones:FindFirstChild(b.field)
                if z then
                    SPROUT.field_fight(z, function()
                        return cur == b and XS.script_enabled and live_boss(b, terr) ~= nil
                    end, { center = b.farm_center, keep = 14, disc = b.disc })
                end
                task.wait(0.25)
            elseif use_platform(b) then
                ensure_platform(b)
                if math.abs(r.Position.Y - (b.platform.Y + 3)) > 6 or flat_dist(r.Position, b.platform) > 18 then
                    tween_to_position(b.platform + Vector3.new(0, 4, 0), true)
                end
                task.wait(0.25)
            elseif b.name == "Coconut Crab" then
                SPROUT.swing = true
                crab_step(m, root)
            else
                SPROUT.swing = true
                local avoid = b.avoid or (b.reach + 8)
                local zones = workspace:FindFirstChild("FlowerZones")
                local bounds = (b.field and zones and zones:FindFirstChild(b.field)) or terr
                pcall(ground_and_collect, { model = m, root = root, hum = hum or { Health = 1, MaxHealth = 1 },
                    level = 0, gifted = false, avoid = avoid, keep = avoid + 12, bounds = bounds,
                    stop_when = b.shell_exit and hiding or nil })
            end
            if not live_boss(b, terr) and XS.script_enabled then
                if b.name == "Coconut Crab" and not use_platform(b) and kill_time(b) == before then
                    local monsters = workspace:FindFirstChild("Monsters")
                    for _, c in ipairs(monsters and monsters:GetChildren() or {}) do
                        if c.Name:find("Coconut Crab", 1, true) then return end
                    end
                end
                do
                    local _, r2, h2 = get_char()
                    if r2 and h2 and SPROUT.drive then SPROUT.drive(r2, h2, nil) end
                end
                local last_pos = root.Position
                local t0 = os.clock()
                local after = kill_time(b)
                while alive() and os.clock() - t0 < 5 and (after == before) do
                    if live_boss(b, terr) then return end
                    task.wait(0.25)
                    after = kill_time(b)
                end
                if SPROUT.boss_platform then SPROUT.boss_platform:Destroy() SPROUT.boss_platform = nil end
                if after and after ~= before then
                    killed_at[b.name] = os.time()
                    if SPROUT.webhook_boss then pcall(SPROUT.webhook_boss, b.name) end
                    dead_pos = last_pos
                    dead_clock = t0
                else
                    finish(600)
                end
            end
            return
        end

        local stand = stand_point(b, sp, terr)
        local ground_crab = b.name == "Coconut Crab" and not use_platform(b)
        if ground_crab then
            local z = crab_field()
            local lp = z and z.CFrame:PointToObjectSpace(r.Position)
            if lp and math.abs(lp.X) <= z.Size.X / 2 and math.abs(lp.Z) <= z.Size.Z / 2 then
                local monsters = workspace:FindFirstChild("Monsters")
                for _, c in ipairs(monsters and monsters:GetChildren() or {}) do
                    local croot = c.Name:find("Coconut Crab", 1, true) and (c:FindFirstChild("HumanoidRootPart") or c.PrimaryPart)
                    if croot then
                        waited = waited or os.clock()
                        set_status(b.name .. ": fighting")
                        SPROUT.swing = true
                        crab_step(c, croot)
                        return
                    end
                end
            end
        end
        if not ground_crab and not waited and not SPROUT.boss_sprinkled and SPROUT.drop_sprinkler then
            SPROUT.boss_sprinkled = true
            local zones = workspace:FindFirstChild("FlowerZones")
            local field = b.field and zones and zones:FindFirstChild(b.field)
            for _, z in ipairs((not field and zones) and zones:GetChildren() or {}) do
                if z:IsA("BasePart") then
                    local lp = z.CFrame:PointToObjectSpace(sp.Position)
                    if math.abs(lp.X) <= z.Size.X / 2 and math.abs(lp.Z) <= z.Size.Z / 2 then field = z break end
                end
            end
            if field then
                local count, radius = 1, 8
                pcall(function()
                    local name = require(ReplicatedStorage.ClientStatCache):Get().EquippedSprinkler
                    local def = name and require(ReplicatedStorage.Sprinklers).Get(name)
                    if def then count, radius = def.Count or 1, def.Radius or 8 end
                end)
                set_status(b.name .. ": placing " .. (count > 1 and "sprinklers" or "a sprinkler"))
                for i = 1, count do
                    local spot = field.Position + Vector3.new(0, 3, 0)
                    if b.name == "Coconut Crab" and not use_platform(b) then spot = crab_stand(field) + Vector3.new(0, 0, 6) end
                    if count > 1 then
                        local a = (i / count) * math.pi * 2
                        spot += Vector3.new(math.cos(a), 0, math.sin(a)) * math.min(radius, 10)
                    end
                    if not tween_to_position(spot, true) or not alive() or not XS.script_enabled then break end
                    pcall(SPROUT.drop_sprinkler)
                end
            end
        end
        if use_platform(b) then ensure_platform(b) end
        if not waited then
            set_status(b.name .. ": going there")
            if (r.Position - stand).Magnitude > 8 then tween_to_position(stand, true) end
            waited = os.clock()
            return
        end
        if b.name == "Coconut Crab" and not use_platform(b) then
            local monsters = workspace:FindFirstChild("Monsters")
            for _, c in ipairs(monsters and monsters:GetChildren() or {}) do
                local croot = c.Name:find("Coconut Crab", 1, true) and (c:FindFirstChild("HumanoidRootPart") or c.PrimaryPart)
                if croot then
                    set_status(b.name .. ": fighting")
                    SPROUT.swing = true
                    crab_step(c, croot)
                    return
                end
            end
        end
        if os.clock() - waited > 15 then finish(600) return end
        set_status(b.name .. ": waiting for it to spawn")
        task.wait(0.25)
    end
end)()
