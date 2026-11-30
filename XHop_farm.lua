local XS = ... or (getgenv and getgenv().XHOP_XS)
if not XS or XS.API ~= 1 then error("XHop piece farm doesn't match this XHop version -- upload both") end
if not LPH_OBFUSCATED then LPH_NO_VIRTUALIZE = function(f) return f end end
local I = XS.imp
local Players = I.Players
local RunService = I.RunService
local ReplicatedStorage = I.ReplicatedStorage
local require = I.require
local local_player = I.local_player
local place_id = I.place_id
local joined_at = I.joined_at
local CONFIG = I.CONFIG
local SPROUT_RARES_OPTIONS = I.SPROUT_RARES_OPTIONS
local SPROUT = I.SPROUT
local BASE_DIVISOR = I.BASE_DIVISOR
local gui = I.gui
local alive = I.alive
local track = I.track
local ALLTIME_FILE = I.ALLTIME_FILE
local write_json = I.write_json
local save_settings_now = I.save_settings_now
local get_char = I.get_char
local set_status = I.set_status
local move_speed = I.move_speed
local flat = I.flat
local flat_dist = I.flat_dist
local tween_to_position = I.tween_to_position
local find_own_hive = I.find_own_hive
local hive_circle = I.hive_circle
local claim_hive = I.claim_hive
local penetration_at = I.penetration_at
local find_flame = I.find_flame
local tp_targets = I.tp_targets
local TP_INSIDE_RADIUS = I.TP_INSIDE_RADIUS
local next_tp_target = I.next_tp_target
local ground_and_collect = I.ground_and_collect
local roster = I.roster
local relay_topic = I.relay_topic
local cloud = I.cloud
local cloud_url = I.cloud_url
local ws_lib = I.ws_lib
local cloud_send = I.cloud_send
local hop_server = I.hop_server
local busy_elsewhere = I.busy_elsewhere
local coconut_gate_open = I.coconut_gate_open
local in_lair = I.in_lair
local leave_gummy_lair = I.leave_gummy_lair
local preclaim_hive = I.preclaim_hive

;(function()
local SPROUT_TYPES = { "Basic", "Rare", "Epic", "Legendary", "Moon", "Gummy", "Supreme" }
local SPROUT_RANK = { Basic = 1, Rare = 2, Unknown = 3, Epic = 3, Legendary = 4, Moon = 5, Gummy = 5, Supreme = 6 }
SPROUT.RANK = SPROUT_RANK
local HONEY_ICON = "1472135114"
local STICKER_COLOR = Color3.fromRGB(229, 255, 0)
local HONEY_COLOR = Color3.fromRGB(223, 187, 27)
local DROP_WINDOW_MIN, DROP_QUIET, DROP_WINDOW_MAX = 6, 3, 20
local WANDER_RADIUS = 16

local function sprout_type(part)
    if part:FindFirstChild("RainbowTag") then return "Supreme" end
    local h, sat = part.Color:ToHSV()
    if part.Material == Enum.Material.Plastic and sat < 0.2 then return "Basic" end
    if sat < 0.15 then return "Rare" end
    if part.Material == Enum.Material.Neon then
        if h >= 0.2 and h < 0.45 then return "Supreme" end
        if h >= 0.45 and h < 0.75 then return "Moon" end
    end
    if h >= 0.07 and h < 0.2 then return "Epic" end
    if h >= 0.4 and h < 0.6 then return "Legendary" end
    if h >= 0.6 and h < 0.72 then return "Moon" end
    if h >= 0.72 or h < 0.03 then return "Gummy" end
    return "Unknown"
end

local function wants_type(map, t)
    if t == "Unknown" then return map.Epic or map.Legendary or map.Moon or map.Gummy or map.Supreme end
    return map[t] == true
end

SPROUT.filter = function()
    local out = {}
    for _, t in ipairs(SPROUT_TYPES) do out[t] = CONFIG.sprout.types[t] == true end
    out.Unknown = wants_type(CONFIG.sprout.types, "Unknown") and true or false
    return out
end

local function sprout_pollen(part)
    local gp = part:FindFirstChild("GuiPos")
    local lbl = gp and gp:FindFirstChildWhichIsA("TextLabel", true)
    return lbl and tonumber((lbl.Text:gsub("[^%d]", ""))) or nil
end

local function zone_at(pos)
    local zones = workspace:FindFirstChild("FlowerZones")
    if not zones then return nil end
    for _, z in ipairs(zones:GetChildren()) do
        if z:IsA("BasePart") then
            local rel = z.CFrame:PointToObjectSpace(pos)
            if math.abs(rel.X) <= z.Size.X / 2 + 2 and math.abs(rel.Z) <= z.Size.Z / 2 + 2 then return z end
        end
    end
    return nil
end

local function short_field_name(zone)
    return (zone:gsub(" Field$", ""):gsub(" Patch$", ""):gsub(" Forest$", ""))
end

local in_zone; in_zone = LPH_NO_VIRTUALIZE(function(z, p, margin)
    local rel = z.CFrame:PointToObjectSpace(p)
    return math.abs(rel.X) <= z.Size.X / 2 - margin and math.abs(rel.Z) <= z.Size.Z / 2 - margin
end)

local clamp_zone; clamp_zone = LPH_NO_VIRTUALIZE(function(z, p, margin)
    local rel = z.CFrame:PointToObjectSpace(p)
    local hx, hz = math.max(0, z.Size.X / 2 - margin), math.max(0, z.Size.Z / 2 - margin)
    local w = z.CFrame:PointToWorldSpace(Vector3.new(math.clamp(rel.X, -hx, hx), 0, math.clamp(rel.Z, -hz, hz)))
    return Vector3.new(w.X, z.Position.Y + 3, w.Z)
end)

local coconut_crab_alive

SPROUT.scan = function()
    local out = {}
    local folder = workspace:FindFirstChild("Sprouts")
    if not folder then return out end
    local relay_map = CONFIG.relay_role == "alt" and CONFIG.relay_sprout_filter or nil
    for _, p in ipairs(folder:GetChildren()) do
        if p.Name == "Sprout" and p:IsA("BasePart") then
            local t = sprout_type(p)
            local want
            if relay_map then want = relay_map[t] == true else want = wants_type(CONFIG.sprout.types, t) end
            local z = want and zone_at(p.Position)
            if z and CONFIG.sprout.fields[short_field_name(z.Name)]
                and not (z.Name == "Coconut Field" and (coconut_crab_alive() or not coconut_gate_open())) then
                table.insert(out, { part = p, type = t, rank = SPROUT_RANK[t] or 3, zone = z })
            end
        end
    end
    table.sort(out, function(a, b) return a.rank > b.rank end)
    return out
end

local icon_items
local function item_for(id)
    if not icon_items then
        icon_items = {}
        pcall(function()
            for key, e in pairs(require(ReplicatedStorage.EggTypes).GetTypes()) do
                if type(e) == "table" and type(e.Icon) == "string" then
                    local iid = e.Icon:match("(%d+)%s*$")
                    if iid then
                        local name = e.DisplayName or tostring(key)
                        local pref = name == "Royal Jelly" or table.find(SPROUT_RARES_OPTIONS, name) ~= nil
                        local cur = icon_items[iid]
                        if not cur or (pref and not cur.pref) then
                            icon_items[iid] = { name = name, treat = e.TreatValue ~= nil, pref = pref }
                        end
                    end
                end
            end
        end)
    end
    return icon_items[id]
end

local function token_class(t)
    local id = SPROUT.icon_id(t)
    local S = CONFIG.sprout
    local c = t.Color
    local honey = id == HONEY_ICON or (math.abs(c.R - HONEY_COLOR.R) < 0.03 and math.abs(c.G - HONEY_COLOR.G) < 0.03
        and math.abs(c.B - HONEY_COLOR.B) < 0.03)
    if honey then return S.skip_honey and "skip" or "normal" end
    if S.rares.Sticker and math.abs(c.R - STICKER_COLOR.R) < 0.03 and math.abs(c.G - STICKER_COLOR.G) < 0.03
        and math.abs(c.B - STICKER_COLOR.B) < 0.03 then
        return "rare"
    end
    local item = id and item_for(id)
    if item then
        if S.rares[item.name] then return "rare" end
        if item.name == "Magic Bean" then return "bean" end
        if item.name == "Treat" and S.skip_treats then return "skip" end
    end
    return "normal"
end

local item_colors
local function is_item_token(t)
    local id = SPROUT.icon_id(t)
    if id and (id == HONEY_ICON or item_for(id)) then return true end
    if not item_colors then
        item_colors = { Color3.fromRGB(110, 244, 240), Color3.fromRGB(84, 255, 175), STICKER_COLOR, HONEY_COLOR }
        pcall(function()
            for _, e in pairs(require(ReplicatedStorage.EggTypes).GetTypes()) do
                if type(e) == "table" and typeof(e.TokenColor) == "Color3" then table.insert(item_colors, e.TokenColor) end
            end
        end)
    end
    local c = t.Color
    for _, ic in ipairs(item_colors) do
        if math.abs(c.R - ic.R) < 0.03 and math.abs(c.G - ic.G) < 0.03 and math.abs(c.B - ic.B) < 0.03 then return true end
    end
    return false
end
SPROUT.is_item_token = is_item_token

local BOSS_REACH = { ["Stump Snail"] = 32, ["Coconut Crab"] = 34, ["King Beetle"] = 26, ["Tunnel Bear"] = 26,
    ["Commando Chick"] = 26, ["Stick Bug"] = 26, ["Windy Bee"] = 26, ["Snowbear"] = 26,
    ["Vicious Bee"] = 26 }
local function boss_reach(name)
    if name:find("Mondo Chick", 1, true) then return CONFIG.mondo_avoid_radius end
    for boss, reach in pairs(BOSS_REACH) do
        if name:find(boss, 1, true) then return reach end
    end
    return nil
end

local function is_rbc_mob(name)
    return name:find("Cogmower", 1, true) or name:find("Cogturret", 1, true) or name:find("Mechsquito", 1, true)
        or name:find("Robo-Hopper", 1, true)
end

local function live_monsters()
    local out = {}
    local monsters = workspace:FindFirstChild("Monsters")
    for _, m in ipairs(monsters and monsters:GetChildren() or {}) do
        local hum = m:FindFirstChildOfClass("Humanoid")
        local r = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart or m:FindFirstChild("Torso")
        if r and (not hum or hum.Health > 0) and not is_rbc_mob(m.Name) then table.insert(out, { name = m.Name, pos = r.Position }) end
    end
    return out
end

local mob_engaged_at = 0
local mob_near; mob_near = LPH_NO_VIRTUALIZE(function(pos)
    local best, bd, boss = nil, math.huge, false
    local extra = os.clock() - mob_engaged_at < 0.5 and 8 or 0
    for _, m in ipairs(live_monsters()) do
        local d = flat_dist(m.pos, pos)
        local br = boss_reach(m.name)
        local reach = (br or 20) + extra
        if d < reach and d < bd then best, bd, boss = m.pos, d, br ~= nil end
    end
    if best then mob_engaged_at = os.clock() end
    return best, boss
end)

local BOSS_SAFE_MARGIN = 10
local boss_cache, boss_cache_at = {}, -1
local function bosses_now()
    if os.clock() - boss_cache_at > 0.1 then
        boss_cache_at = os.clock()
        boss_cache = {}
        for _, m in ipairs(live_monsters()) do
            local br = boss_reach(m.name)
            if br then table.insert(boss_cache, { pos = m.pos, r = br }) end
        end
    end
    return boss_cache
end
local clear_of_bosses; clear_of_bosses = LPH_NO_VIRTUALIZE(function(p)
    for _, b in ipairs(bosses_now()) do
        if flat_dist(b.pos, p) < b.r + BOSS_SAFE_MARGIN then return false end
    end
    return true
end)
local escape_goal, escape_until = nil, 0
local function boss_escape_goal(z, pos)
    if escape_goal and os.clock() < escape_until and clear_of_bosses(escape_goal) then return escape_goal end
    local best, best_score = nil, -math.huge
    for i = 1, 24 do
        local cand = clamp_zone(z, z.Position + Vector3.new((math.random() - 0.5) * z.Size.X, 0, (math.random() - 0.5) * z.Size.Z), 5)
        local nearest = math.huge
        for _, b in ipairs(bosses_now()) do nearest = math.min(nearest, flat_dist(b.pos, cand) - b.r) end
        local score = nearest >= BOSS_SAFE_MARGIN and (1000 - flat_dist(cand, pos)) or nearest
        if score > best_score then best, best_score = cand, score end
    end
    escape_goal, escape_until = best, os.clock() + 3
    return best
end
SPROUT.boss_in_field = function(z)
    local half = math.max(z.Size.X, z.Size.Z) / 2
    for _, b in ipairs(bosses_now()) do
        if flat_dist(b.pos, z.Position) < half + b.r + BOSS_SAFE_MARGIN then return true end
    end
    return false
end

SPROUT.mondo_here = function()
    for _, m in ipairs(live_monsters()) do
        if m.name:find("Mondo Chick", 1, true) then return true end
    end
    return false
end

coconut_crab_alive = function()
    for _, m in ipairs(live_monsters()) do
        if m.name:find("Coconut Crab", 1, true) then return true end
    end
    return false
end

local function pollen_state()
    local cs = local_player:FindFirstChild("CoreStats")
    local p, c = cs and cs:FindFirstChild("Pollen"), cs and cs:FindFirstChild("Capacity")
    return p and p.Value or 0, c and c.Value or 0
end

SPROUT.hive_convert = function(circle, keep)
    local spot = circle.Position + Vector3.new(0, 3, 0)
    if not tween_to_position(spot) then return end
    task.wait(0.3)
    local function off_circle()
        local _, r = get_char()
        return not r or (r.Position - spot).Magnitude > 12
    end
    if off_circle() then return end
    local function toggle()
        pcall(function() ReplicatedStorage.Events.PlayerHiveCommand:FireServer("ToggleHoneyMaking") end)
    end
    toggle()
    local t0, last_p, last_drop = os.clock(), pollen_state(), os.clock()
    local bal = SPROUT.blue() and SPROUT.balloon_tracker(circle, 25) or nil
    while alive() and XS.script_enabled and keep() and os.clock() - t0 < 120 do
        local p = pollen_state()
        if off_circle() then break end
        if p <= 0 then
            if not bal or not bal() then break end
            last_drop = os.clock()
        end
        if p < last_p then last_p, last_drop = p, os.clock() end
        if os.clock() - last_drop > 4 then
            last_drop = os.clock()
            toggle()
        end
        task.wait(0.25)
    end
end

local function convert_honey(sprout_part)
    local hive = find_own_hive()
    local circle = hive and hive_circle(hive)
    if not circle then return end
    set_status("Converting Honey")
    SPROUT.hive_convert(circle, function() return sprout_part.Parent ~= nil end)
end

SPROUT.reset_empty = function()
    set_status("Resetting (Bag Full)")
    local c, _, h = get_char()
    if not c then return end
    if h then h.Health = 0 end
    pcall(function() c:BreakJoints() end)
    local t0 = os.clock()
    while alive() and XS.script_enabled and os.clock() - t0 < 15 do
        local nc = local_player.Character
        if nc and nc ~= c and get_char() then break end
        task.wait(0.2)
    end
    task.wait(0.5)
end

local function place_sprinklers(z, center)
    local count, radius = 1, 8
    pcall(function()
        local name = require(ReplicatedStorage.ClientStatCache):Get().EquippedSprinkler
        local def = name and require(ReplicatedStorage.Sprinklers).Get(name)
        if def then count, radius = def.Count or 1, def.Radius or 8 end
    end)
    set_status(count > 1 and "Placing Sprinklers" or "Placing Sprinkler")
    for i = 1, count do
        local spot = center
        if count > 1 then
            local a = (i / count) * math.pi * 2
            spot = center + Vector3.new(math.cos(a), 0, math.sin(a)) * math.min(radius, 10)
        end
        spot = clamp_zone(z, spot, 4)
        if not tween_to_position(spot) or not alive() or not XS.script_enabled then return end
        SPROUT.drop_sprinkler()
    end
end

local drive_steer = nil
do
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.RespectCanCollide = true
    local side, side_at = 1, 0
    local function wall(origin, d, len)
        local ok, hit = pcall(workspace.Raycast, workspace, origin, d * len, params)
        return ok and hit and hit.Normal.Y < 0.6 and hit or nil
    end
    SPROUT.wall_steered_at = 0
    SPROUT.wall_steer = function(r, h, dir, reach)
        if not dir or h.Sit then return dir end
        params.FilterDescendantsInstances = { r.Parent }
        params.CollisionGroup = r.CollisionGroup
        local len = math.clamp(move_speed(h) * 0.12, 3, 9)
        if reach then len = math.min(len, math.max(reach - 1, 0.5)) end
        local hi = r.Position
        local lo = hi - Vector3.new(0, math.max(h.HipHeight + r.Size.Y / 2 - 1, 0.5), 0)
        local hit_hi, hit_lo = wall(hi, dir, len), wall(lo, dir, len)
        if not hit_hi and not hit_lo then return dir end
        SPROUT.wall_steered_at = os.clock()
        if hit_lo and not hit_hi then
            if h.FloorMaterial ~= Enum.Material.Air then h:ChangeState(Enum.HumanoidStateType.Jumping) end
            return dir
        end
        if os.clock() - side_at > 0.6 then side = -side end
        for _, a in ipairs({ 30, 55, 80, 105, 130 }) do
            for _, s in ipairs({ side, -side }) do
                local cand = CFrame.Angles(0, math.rad(a * s), 0):VectorToWorldSpace(dir)
                if not wall(hi, cand, len) and not wall(lo, cand, len) then
                    side, side_at = s, os.clock()
                    return cand
                end
            end
        end
        return dir
    end
end
SPROUT.limit_turn = function(r, dir, rate)
    local now = os.clock()
    local dt = math.clamp(now - (SPROUT.turn_t or now), 1 / 240, 0.1)
    SPROUT.turn_t = now
    local v = r.AssemblyLinearVelocity
    local cur = Vector3.new(v.X, 0, v.Z)
    local want = Vector3.new(dir.X, 0, dir.Z)
    if cur.Magnitude < 5 or want.Magnitude < 0.01 then return dir end
    cur, want = cur.Unit, want.Unit
    local ang = math.acos(math.clamp(cur:Dot(want), -1, 1))
    local max = rate * dt
    if ang <= max then return want end
    local a = max * ((cur.X * want.Z - cur.Z * want.X) >= 0 and 1 or -1)
    local c, s = math.cos(a), math.sin(a)
    return Vector3.new(cur.X * c - cur.Z * s, 0, cur.X * s + cur.Z * c)
end
local drive; drive = LPH_NO_VIRTUALIZE(function(r, h, dir, reach)
    if h.PlatformStand then h.PlatformStand = false end
    if drive_steer then dir = drive_steer(r, dir) end
    dir = SPROUT.tp_steer(r, dir)
    local heading_out = false
    if SPROUT.turn_zone then
        local v = r.AssemblyLinearVelocity
        heading_out = not in_zone(SPROUT.turn_zone, r.Position + Vector3.new(v.X, 0, v.Z) * 0.12, 3)
    end
    if SPROUT.turn_rate and dir and (not reach or reach > 5) and not heading_out then dir = SPROUT.limit_turn(r, dir, SPROUT.turn_rate) end
    dir = SPROUT.wall_steer(r, h, dir, reach)
    SPROUT.note_move(dir)
    local vy = r.AssemblyLinearVelocity.Y
    if dir then
        local speed = move_speed(h)
        h:Move(dir, false)
        r.AssemblyLinearVelocity = Vector3.new(dir.X * speed, vy, dir.Z * speed)
    else
        h:Move(Vector3.zero, false)
        r.AssemblyLinearVelocity = Vector3.new(0, vy, 0)
    end
end)
SPROUT.drive = drive

local last_jump, landed_at = 0, nil
local function hop_once(h)
    local st = h:GetState()
    if h.FloorMaterial == Enum.Material.Air or st == Enum.HumanoidStateType.Jumping
        or st == Enum.HumanoidStateType.Freefall then
        landed_at = nil
        return
    end
    landed_at = landed_at or os.clock()
    if os.clock() - last_jump < 0.3 then return end
    if last_jump > 0 and os.clock() - landed_at < 1.5 and os.clock() - last_jump < 5 then return end
    last_jump = os.clock()
    landed_at = nil
    h:ChangeState(Enum.HumanoidStateType.Jumping)
end

local token_spot = setmetatable({}, { __mode = "k" })
local function taken(t)
    if not t.Parent or SPROUT.ignore_token(t) then return true end
    local p0 = token_spot[t]
    if not p0 then token_spot[t] = t.Position return false end
    return t.Position.Y > p0.Y + 0.4
end

local PASS_RANGE, PASS_RECHECK, PASS_TRIES = 3.5, 1.2, 3
local TOKEN_EDGE = 1.5
local function skip_token(passes, t)
    if SPROUT.ignore_token(t) then return true end
    if SPROUT.skip_boost_until and os.clock() < SPROUT.skip_boost_until and SPROUT.is_boost_token and SPROUT.is_boost_token(t) then return true end
    local p = passes[t]
    return p ~= nil and (p.n >= PASS_TRIES or os.clock() - p.at < PASS_RECHECK)
end
SPROUT.tok = { spot = token_spot, taken = taken, skip = skip_token, in_zone = in_zone, clear = clear_of_bosses }

local COG_ICON = "11804999942"
SPROUT.is_cog_token = function(t)
    local id = SPROUT.icon_id(t)
    return id == COG_ICON
end
local function rbc_skips(t)
    local R = CONFIG.rbc
    local id = SPROUT.icon_id(t)
    if R.skip_honey ~= false then
        if id == HONEY_ICON then return true end
        local c = t.Color
        if math.abs(c.R - HONEY_COLOR.R) < 0.03 and math.abs(c.G - HONEY_COLOR.G) < 0.03 and math.abs(c.B - HONEY_COLOR.B) < 0.03 then
            return true
        end
    end
    if R.skip_tickets ~= false then
        local item = id and item_for(id)
        if item ~= nil and item.name == "Ticket" then return true end
    end
    return false
end

SPROUT.back_on_field = function(z, r, h)
    if r.Position.Y > z.Position.Y - 4 then return false end
    drive(r, h, nil)
    tween_to_position(clamp_zone(z, r.Position, 5))
    return true
end

SPROUT.drop_born = setmetatable({}, { __mode = "k" })
SPROUT.drop_settled = setmetatable({}, { __mode = "k" })
SPROUT.drop_lasty = setmetatable({}, { __mode = "k" })
SPROUT.drop_expire = setmetatable({}, { __mode = "k" })
local pick_token; pick_token = LPH_NO_VIRTUALIZE(function(z, pos, reach, given_up, only, plain, keep, head)
    local folder = workspace:FindFirstChild("Collectibles")
    local rare, rd, normal, nd, bean, bd = nil, math.huge, nil, math.huge, nil, math.huge
    local function turn_cost(p, d)
        if not head or d < 1 then return 0 end
        return (1 - head:Dot(flat(p - pos).Unit)) * 9
    end
    for _, t in ipairs(only and {} or (folder and folder:GetChildren() or {})) do
        if t:IsA("BasePart") and not skip_token(given_up, t) and not taken(t) and in_zone(z, t.Position, TOKEN_EDGE)
            and not (SPROUT.is_smiley and SPROUT.is_smiley(t))
            and (clear_of_bosses(t.Position) or (not plain and not CONFIG.sprout.avoid_mobs)) then
            local cls = plain and (SPROUT.is_cog_token(t) and "rare" or rbc_skips(t) and "skip" or "normal") or token_class(t)
            local d = flat_dist(t.Position, pos)
            local e = d + turn_cost(t.Position, d)
            if cls == "rare" and d < rd then rare, rd = t, d
            elseif cls == "bean" and e < bd and (not reach or d <= reach) and (not keep or keep(t.Position, 2)) then bean, bd = t, e
            elseif cls == "normal" and e < nd and (not reach or d <= reach) and (not keep or keep(t.Position, 2)) then normal, nd = t, e end
        end
    end
    local smart = only and not SPROUT.route_off
    local now_s = smart and workspace:GetServerTimeNow() or 0
    local spd = math.max(CONFIG.walkspeed_enabled and CONFIG.walk_speed or 16, 16)
    if only then
        for t in pairs(only) do
            local now = os.clock()
            local born = SPROUT.drop_born[t]
            if not born then born = now SPROUT.drop_born[t] = now end
            local settling = now - born < 0.8
            if settling and now - born >= 0.15 and t.Parent and t:IsA("BasePart") then
                local ref = SPROUT.drop_lasty[t]
                if not ref then
                    SPROUT.drop_lasty[t] = { y = t.Position.Y, at = now }
                elseif now - ref.at >= 0.08 then
                    if math.abs(t.Position.Y - ref.y) < 0.025 then settling = false end
                    ref.y, ref.at = t.Position.Y, now
                end
            end
            if not settling and t.Parent and t:IsA("BasePart") and not SPROUT.drop_settled[t] then
                SPROUT.drop_settled[t] = true
                token_spot[t] = t.Position
            end
            local cls = not settling and t.Parent and t:IsA("BasePart") and token_class(t)
            if cls and not skip_token(given_up, t) and not taken(t) and t.Position.Y > z.Position.Y - 4
                and in_zone(z, t.Position, (cls == "rare" or cls == "bean") and -6 or TOKEN_EDGE)
                and (not CONFIG.sprout.avoid_mobs or clear_of_bosses(t.Position)) and is_item_token(t) then
                local d = flat_dist(t.Position, pos)
                local eff = d
                local ex = smart and SPROUT.drop_expire[t]
                local doomed = false
                if ex then
                    local spare = (ex - now_s) - (d / spd)
                    if spare < 0.15 then doomed = true elseif spare < 1.5 then eff = d * 0.7 end
                end
                if not doomed then
                    if cls == "rare" and d < rd then rare, rd = t, d
                    elseif cls == "bean" and d < bd and (not reach or d <= reach) then bean, bd = t, d
                    elseif cls == "normal" and eff < nd and (not reach or d <= reach) then normal, nd = t, eff end
                end
            end
        end
    end
    return rare or bean or normal, rare ~= nil
end)

SPROUT.chase_seen = setmetatable({}, { __mode = "k" })
local chase_token; chase_token = LPH_NO_VIRTUALIZE(function(r, h, t, is_rare, passes, state)
    local d = flat_dist(t.Position, r.Position)
    if d > 12 and is_rare and CONFIG.sprout.fast_tween_rares and not SPROUT.no_dash then
        SPROUT.chase_seen[t] = "fast tweened"
        drive(r, h, nil)
        if tween_to_position(t.Position) then
            state.dir = nil
            local t0 = os.clock()
            while alive() and t.Parent and not taken(t) and os.clock() - t0 < 0.2 do
                drive(r, h, nil)
                if flat_dist(t.Position, r.Position) > 1.5 then
                    r.CFrame = CFrame.new(t.Position.X, r.Position.Y, t.Position.Z) * r.CFrame.Rotation
                end
                task.wait()
            end
            if not t.Parent or taken(t) then
                state.target = nil
                return
            end
        end
    end
    if flat_dist(t.Position, r.Position) <= PASS_RANGE then
        local p = passes[t] or { n = 0 }
        p.n += 1
        p.at = os.clock()
        passes[t] = p
        if state.dir then drive(r, h, state.dir) end
        return
    end
    local now = os.clock()
    if state.target ~= t then
        state.target, state.best_d, state.best_at = t, d, now
    elseif d < state.best_d - 0.75 then
        state.best_d, state.best_at = d, now
    elseif now - state.best_at > (now - SPROUT.wall_steered_at < 0.3 and 1.5 or 0.6) then
        passes[t] = { n = PASS_TRIES, at = now }
        state.target = nil
        hop_once(h)
        drive(r, h, flat(r.Position - t.Position).Unit)
        return
    end
    state.dir = flat(t.Position - r.Position).Unit
    drive(r, h, state.dir, d)
end)

SPROUT.sp_collect_step = function(z, rares, fast, passes, state, rares_only)
    local _, r, h = get_char()
    if not r or not z then return false end
    local pos = r.Position
    if pos.Y < z.Position.Y - 4 then
        drive(r, h, nil)
        state.leg, state.target = nil, nil
        tween_to_position(clamp_zone(z, pos, 10), true)
        return true
    end
    local folder = workspace:FindFirstChild("Collectibles")
    local rare, rd, normal, nd = nil, math.huge, nil, math.huge
    for _, t in ipairs(folder and folder:GetChildren() or {}) do
        if t:IsA("BasePart") and not skip_token(passes, t) and not taken(t) and in_zone(z, t.Position, TOKEN_EDGE)
            and t.Position.Y > z.Position.Y - 4 and not (SPROUT.is_smiley and SPROUT.is_smiley(t)) then
            local is_rare = false
            local c = t.Color
            if rares.Sticker and math.abs(c.R - STICKER_COLOR.R) < 0.03 and math.abs(c.G - STICKER_COLOR.G) < 0.03
                and math.abs(c.B - STICKER_COLOR.B) < 0.03 then
                is_rare = true
            else
                local id = SPROUT.icon_id(t)
                local item = id and item_for(id)
                is_rare = item ~= nil and rares[item.name] == true
            end
            local dist = flat_dist(t.Position, r.Position)
            if is_rare then
                if dist < rd then rare, rd = t, dist end
            elseif dist < nd and not rares_only then
                normal, nd = t, dist
            end
        end
    end
    local t = rare or normal
    if not t then
        if rares_only then
            drive(r, h, nil)
            return false
        end
        state.target = nil
        local leg = state.leg
        local now = os.clock()
        local stuck = leg and state.leg_best and now - state.leg_best_at > 1.2
        if not leg or flat_dist(leg, r.Position) < 4 or stuck or not in_zone(z, leg, 0) then
            local best, bd = nil, -1
            for _ = 1, 12 do
                local p = (z.CFrame * CFrame.new((math.random() - 0.5) * math.max(4, z.Size.X - 16), 0,
                    (math.random() - 0.5) * math.max(4, z.Size.Z - 16))).Position
                local d = flat_dist(p, r.Position)
                if d >= 25 then best = p break end
                if d > bd then best, bd = p, d end
            end
            leg = Vector3.new(best.X, r.Position.Y, best.Z)
            state.leg, state.leg_best, state.leg_best_at = leg, math.huge, now
        end
        local d = flat_dist(leg, r.Position)
        if d < state.leg_best - 0.75 then state.leg_best, state.leg_best_at = d, now end
        drive(r, h, flat(leg - r.Position).Unit, d)
        return true
    end
    state.leg = nil
    if rare and fast and rd > 12 then
        drive(r, h, nil)
        if tween_to_position(t.Position, true) then
            local t0 = os.clock()
            while alive() and t.Parent and not taken(t) and os.clock() - t0 < 0.2 do
                drive(r, h, nil)
                task.wait()
            end
        end
        state.target = nil
        return true
    end
    chase_token(r, h, t, false, passes, state)
    return true
end

SPROUT.sp_token_name = function(icon, color)
    local id = tostring(icon or ""):match("(%d+)%s*$")
    if id == HONEY_ICON then return "Honey" end
    local item = id and item_for(id)
    if item then return item.name end
    if typeof(color) == "Color3" and math.abs(color.R - STICKER_COLOR.R) < 0.03 and math.abs(color.G - STICKER_COLOR.G) < 0.03
        and math.abs(color.B - STICKER_COLOR.B) < 0.03 then return "Sticker" end
    return nil
end

local flame_face = { gyro = nil, until_t = 0, on = false }
local function face_flame(r, h, target)
    local g = flame_face.gyro
    if not g or g.Parent ~= r then
        g = Instance.new("BodyGyro")
        g.Name = "VBHFlameFace"
        g.P, g.D = 30000, 500
        g.MaxTorque = Vector3.zero
        g.Parent = r
        flame_face.gyro = g
    end
    local look = flat(target - r.Position)
    if look.Magnitude > 0.1 then g.CFrame = CFrame.lookAt(r.Position, r.Position + look) end
    g.MaxTorque = Vector3.new(0, math.huge, 0)
    h.AutoRotate = false
    flame_face.on, flame_face.until_t = true, os.clock() + 0.4
    if flame_face.watch then flame_face.watch() end
end
local function stop_facing_flame()
    if not flame_face.on then return end
    flame_face.on = false
    if flame_face.gyro then flame_face.gyro.MaxTorque = Vector3.zero end
    local _, _, h = get_char()
    if h then h.AutoRotate = true end
end
flame_face.watch = function()
    if flame_face.watching then return end
    flame_face.watching = true
    task.spawn(function()
        while alive() and flame_face.on do
            task.wait(0.2)
            if flame_face.on and os.clock() > flame_face.until_t then stop_facing_flame() end
        end
        flame_face.watching = false
    end)
end
gui.Destroying:Connect(function() if flame_face.gyro then pcall(function() flame_face.gyro:Destroy() end) end end)

;(function()
    local landings = {}
    track(workspace.DescendantAdded:Connect(function(d)
        if d.Name ~= "GuiAttach" then return end
        task.defer(function()
            local label = d:FindFirstChildWhichIsA("TextLabel", true)
            if not label or not tostring(label.Text):find("🥥", 1, true) then return end
            local disk = d.Parent
            if not disk or not disk:IsA("BasePart") then return end
            local sz = disk.Size
            local l = { pos = disk.Position, r = math.max(sz.X, sz.Y, sz.Z) / 2 / 1.1, t = os.clock(),
                n = tonumber(tostring(label.Text):match("x(%d+)")) or 0 }
            landings[disk] = l
            if SPROUT.pep_mode() and CONFIG.combo.farm and CONFIG.combo.fast_tween and XS.script_enabled
                and not (CONFIG.combo.alt and CONFIG.relay_role == "alt") and not SPROUT.in_scorch() then
                local _, rr = get_char()
                local zn = local_player:GetAttribute("CurrentZone")
                local fz = zn and workspace:FindFirstChild("FlowerZones") and workspace.FlowerZones:FindFirstChild(zn)
                if rr and fz and in_zone(fz, l.pos, 0) and SPROUT.combo_spot then
                    local spot = SPROUT.combo_spot(l, rr.Position, not (SPROUT.coco_helper_here and SPROUT.coco_helper_here()))
                    rr.CFrame = CFrame.new(spot) * rr.CFrame.Rotation
                    rr.AssemblyLinearVelocity = Vector3.zero
                end
            end
            disk.AncestryChanged:Connect(function(_, parent)
                if parent then return end
                local fell = os.clock() - l.t
                if fell > 1 and fell < 10 then SPROUT.combo_fall = math.min(SPROUT.combo_fall or 2.4, fell) end
                if fell > 0.3 and fell < 10 then SPROUT.combo_last_fall = fell end
            end)
        end)
    end))
    SPROUT.combo_landings_now = function() return landings end
    LAND_HOLD = 0.6
    SPROUT.combo_remote_tag = function()
        local _, r = get_char()
        if not r then return nil end
        local my_zone
        local zones = workspace:FindFirstChild("FlowerZones")
        for _, fz in ipairs(zones and zones:GetChildren() or {}) do
            if fz:IsA("BasePart") then
                local lp = fz.CFrame:PointToObjectSpace(r.Position)
                if math.abs(lp.X) <= fz.Size.X / 2 and math.abs(lp.Z) <= fz.Size.Z / 2 then my_zone = fz break end
            end
        end
        local function in_my_field(pos)
            if not my_zone then return false end
            local lp = my_zone.CFrame:PointToObjectSpace(pos)
            return math.abs(lp.X) <= my_zone.Size.X / 2 + 4 and math.abs(lp.Z) <= my_zone.Size.Z / 2 + 4
        end
        for disk, l in pairs(landings) do
            if typeof(disk) == "Instance" and disk.Parent and os.clock() - l.t < 4 and flat_dist(l.pos, r.Position) > l.r + 6
                and not in_my_field(l.pos) then
                return ("COMBO@%d,%d \u{00B7} "):format(math.floor(l.pos.X + 0.5), math.floor(l.pos.Z + 0.5))
            end
        end
        return nil
    end
    local remote = { key = nil, disk = nil }
    SPROUT.combo_remote_sync = function()
        if CONFIG.relay_role ~= "alt" or not (CONFIG.combo.farm and CONFIG.combo.alt) then return end
        local main = (cloud.report_to or "") ~= "" and roster[cloud.report_to] or nil
        if not main then
            for _, info in pairs(roster) do if info.role == "main" then main = info break end end
        end
        local x, zz
        if main and type(main.status) == "string" then x, zz = main.status:match("^COMBO@(%-?%d+),(%-?%d+)") end
        local key = x and (x .. "," .. zz) or nil
        if key ~= remote.key then
            if remote.disk then
                remote.disk.Parent = nil
            end
            remote.key, remote.disk = key, nil
            if key then
                local _, r = get_char()
                local disk = { Parent = true }
                landings[disk] = { pos = Vector3.new(tonumber(x), r and r.Position.Y - 3 or 0, tonumber(zz)), r = 10, t = os.clock() - 0.8 }
                remote.disk = disk
            end
        end
        local l = remote.disk and landings[remote.disk]
        if remote.disk and (not l or os.clock() - l.t > 4) then remote.disk.Parent = nil end
    end
    SPROUT.combo_landing = function(pos)
        pcall(SPROUT.combo_remote_sync)
        local best, bd = nil, math.huge
        for disk, l in pairs(landings) do
            if not disk.Parent and typeof(disk) == "Instance" and not l.gone then l.gone = os.clock() end
            if (not disk.Parent and (not l.gone or os.clock() - l.gone > LAND_HOLD)) or os.clock() - l.t > 15 then
                landings[disk] = nil
            else
                local d = flat_dist(l.pos, pos)
                if d < bd then best, bd = l, d end
            end
        end
        return best
    end
    SPROUT.coco_helper_here = function()
        for name, info in pairs(roster) do
            if name ~= local_player.Name and info.jobId == game.JobId and type(info.status) == "string"
                and (info.status:find("\u{1F965}", 1, true) or info.status:find("Coconut Helper", 1, true)) then return true end
        end
        return false
    end
    SPROUT.combo_spot = function(l, pos, keep)
        local away = flat(pos - l.pos)
        away = away.Magnitude > 0.5 and away.Unit or Vector3.new(1, 0, 0)
        return Vector3.new(l.pos.X, l.pos.Y + 3, l.pos.Z) + away * (l.r * (keep and 0.15 or 0.6))
    end
    local COMBO_MARGIN = 1.2
    SPROUT.combo_step = function(r, h, pos, z)
        if not CONFIG.combo.farm then return false end
        if SPROUT.pep_mode() and SPROUT.in_scorch() then return false end
        local l = SPROUT.combo_landing(pos)
        if not l then return false end
        local helper = CONFIG.combo.alt and (CONFIG.relay_role == "alt" or not XS.script_enabled)
        if not helper and (not z or not in_zone(z, l.pos, 0)) then return false end
        if helper and CONFIG.relay_role == "alt" and SPROUT.main_combo_field then
            local mz = SPROUT.main_combo_field()
            if mz and mz.Parent then
                local lp = mz.CFrame:PointToObjectSpace(l.pos)
                if math.abs(lp.X) <= mz.Size.X / 2 + 4 and math.abs(lp.Z) <= mz.Size.Z / 2 + 4 then return false end
            end
        end
        local spot = SPROUT.combo_spot(l, pos, not helper and not SPROUT.coco_helper_here())
        local d = flat_dist(spot, pos)
        if not SPROUT.pep_mode() then
            local dash0 = d > 25 and CONFIG.combo.fast_tween
            local speed0 = dash0 and CONFIG.tween_speed * BASE_DIVISOR or math.max(move_speed(h), 16)
            local left0 = l.t + (SPROUT.combo_fall or 2.4) - os.clock()
            if d > 1.5 and left0 > d / speed0 + COMBO_MARGIN then return false end
            if dash0 then
                drive(r, h, nil)
                tween_to_position(spot)
                return true
            end
            local to0 = flat(spot - pos)
            drive(r, h, to0.Magnitude > 1.5 and to0.Unit or nil)
            return true
        end
        local fall = math.min(SPROUT.combo_fall or 2.4, SPROUT.combo_last_fall or 2.4)
        if SPROUT.combo_last_fall then fall = math.min(fall, SPROUT.combo_last_fall - 0.15) end
        local left = l.t + fall - os.clock()
        local run_speed = math.max(move_speed(h), 16)
        local tw_speed = CONFIG.tween_speed * BASE_DIVISOR
        local dash = CONFIG.combo.fast_tween and (d > 25 or (d > 6 and left < d / run_speed + 0.5))
        local speed = dash and tw_speed or run_speed
        dash = CONFIG.combo.fast_tween and d > 6
        if dash then
            drive(r, h, nil)
            if left < d / tw_speed + 0.6 then
                r.CFrame = CFrame.new(spot) * r.CFrame.Rotation
                r.AssemblyLinearVelocity = Vector3.zero
                return true
            end
            tween_to_position(spot)
            return true
        end
        local to = flat(spot - pos)
        drive(r, h, to.Magnitude > 1.5 and to.Unit or nil)
        return true
    end
    local COMBO_LIVE = 10
    local last_coco_t, foreign_pos = 0, nil
    task.spawn(function()
        local parts = workspace:WaitForChild("Particles", 60)
        if not parts or not alive() then return end
        track(parts.ChildAdded:Connect(function(c)
            if c.Name ~= "ComboCoconut" or not c:IsA("BasePart") then return end
            local p = c.Position
            if os.clock() - last_coco_t > COMBO_LIVE then foreign_pos = nil end
            last_coco_t = os.clock()
            local mine = false
            for _, l in pairs(SPROUT.combo_landings_now and SPROUT.combo_landings_now() or {}) do
                if flat_dist(l.pos, p) < l.r + 2 then mine = true end
            end
            if not mine then foreign_pos = p end
            if not mine and CONFIG.combo.farm and CONFIG.combo.alt and CONFIG.relay_role == "alt" then
                local _, r = get_char()
                local az = SPROUT.combo_alt_zone
                local in_az = false
                if az and az.Parent then
                    local lp = az.CFrame:PointToObjectSpace(p)
                    in_az = math.abs(lp.X) <= az.Size.X / 2 + 4 and math.abs(lp.Z) <= az.Size.Z / 2 + 4
                end
                if r and in_az and flat_dist(p, r.Position) < 60 then
                    local fake = { Parent = true }
                    landings[fake] = { pos = Vector3.new(p.X, r.Position.Y - 3, p.Z), r = 10, t = os.clock() - 2 }
                    task.delay(1.2, function() fake.Parent = nil end)
                end
            end
        end))
    end)
    local COMBO_STAY, last_main_combo, helper_on = 15, 0, false
    SPROUT.combo_live = function()
        for _, l in pairs(landings) do
            if os.clock() - l.t < COMBO_LIVE then last_coco_t = math.max(last_coco_t, l.t) end
        end
        if CONFIG.relay_role ~= "alt" then return os.clock() - last_coco_t < COMBO_LIVE end
        if SPROUT.main_combo_field() ~= nil then last_main_combo = os.clock() end
        local on = os.clock() - math.max(last_coco_t, last_main_combo) < COMBO_STAY
        if on ~= helper_on then
            helper_on = on
        end
        return on
    end
    SPROUT.main_farming = function()
        local main = (cloud.report_to or "") ~= "" and roster[cloud.report_to] or nil
        if not main then
            for _, info in pairs(roster) do if info.role == "main" then main = info break end end
        end
        if main and main.mode == nil and main.on == nil then return true end
        return main ~= nil and main.on == true and (main.mode == "pepper" or main.mode == "rbc")
    end
    SPROUT.main_combo_field = function()
        local main = (cloud.report_to or "") ~= "" and roster[cloud.report_to] or nil
        if not main then
            for _, info in pairs(roster) do if info.role == "main" then main = info break end end
        end
        if not main or type(main.status) ~= "string" or main.status:sub(1, 5) ~= "COMBO" then return nil end
        local zones = workspace:FindFirstChild("FlowerZones")
        local name = (main.field ~= nil and main.field ~= "" and main.field) or (main.status:match("@ ([%w%s]+Field)") or main.status:match("@ ([%w%s]+Patch)")
            or main.status:match("@ ([%w%s]+Forest)"))
        return name and zones and zones:FindFirstChild(name) or nil
    end
    local alt_st, alt_zone, alt_zone_for = {}, nil, nil
    SPROUT.combo_alt_run = function()
        if XS.current_status_text ~= "Coconut Helper" then set_status("Coconut Helper") end
        local _, r, h = get_char()
        if not r then task.wait(0.5) return end
        if SPROUT.combo_step(r, h, r.Position) then return end
        local main_zone = SPROUT.main_combo_field()
        local anchor = main_zone or (foreign_pos and "coconut") or nil
        if main_zone then foreign_pos = main_zone.Position end
        if not alt_zone or not alt_zone.Parent or (main_zone and alt_zone_for ~= main_zone) or (not alt_zone_for and anchor) then
            alt_zone_for = main_zone or anchor
            local zones = workspace:FindFirstChild("FlowerZones")
            local best, bd = nil, math.huge
            for _, fz in ipairs(zones and zones:GetChildren() or {}) do
                if fz:IsA("BasePart") and not (foreign_pos and in_zone(fz, foreign_pos, 0)) then
                    local d = flat_dist(fz.Position, foreign_pos or r.Position)
                    if d < bd then best, bd = fz, d end
                end
            end
            alt_zone = best
        end
        SPROUT.combo_alt_zone = alt_zone
        if not alt_zone then task.wait(0.5) return end
        if not in_zone(alt_zone, r.Position, -3) then
            tween_to_position(Vector3.new(alt_zone.Position.X, alt_zone.Position.Y + 3, alt_zone.Position.Z))
            return
        end
        SPROUT.swing = true
        SPROUT.farm_tick(alt_zone, alt_zone.Position, alt_st, { radius = 12, plain = true, avoid_mobs = true })
    end
end)()

;(function()
    local petals = {}
    task.spawn(function()
        local parts = workspace:WaitForChild("Particles", 60)
        if not parts or not alive() then return end
        track(parts.ChildAdded:Connect(function(c)
            if c.Name == "PetalPart" and c:IsA("BasePart") then petals[c] = true end
        end))
    end)
    local PETAL_PASS, PETAL_RECHECK, PETAL_TRIES, PETAL_TURN = 6, 0.5, 3, 14
    local passes = setmetatable({}, { __mode = "k" })
    local last_y = setmetatable({}, { __mode = "k" })
    local falling = setmetatable({}, { __mode = "k" })
    SPROUT.petal_target = function(z, pos, lock, heading, weigh)
        local now = os.clock()
        local best, bc = nil, math.huge
        local lock_ok = false
        for part in pairs(petals) do
            if not part.Parent then
                petals[part] = nil
            else
                local p = part.Position
                if last_y[part] and p.Y < last_y[part] - 0.05 then falling[part] = true end
                last_y[part] = p.Y
                local d = flat_dist(p, pos)
                local ps = passes[part]
                if d <= PETAL_PASS and not (ps and now - ps.at < PETAL_RECHECK) then
                    ps = ps or { n = 0 }
                    ps.n, ps.at = ps.n + 1, now
                    passes[part] = ps
                end
                local skip = ps and (ps.n >= PETAL_TRIES or now - ps.at < PETAL_RECHECK)
                if not skip and falling[part] and (in_zone(z, p, 0) or d < 30) then
                    if part == lock then lock_ok = true end
                    local cost = weigh and d * weigh(part) or d
                    if heading and d > 0.5 then
                        cost += (1 - heading:Dot(flat(p - pos).Unit)) * PETAL_TURN
                    end
                    if cost < bc then best, bc = part, cost end
                end
            end
        end
        if lock_ok then return lock end
        return best
    end
    SPROUT.petal_name = function(c)
        if not SPROUT.petal_types then
            local ok, pt = pcall(require, ReplicatedStorage.PetalTypes)
            SPROUT.petal_types = ok and pt or {}
        end
        local best, bd = nil, 0.06
        for name, v in pairs(SPROUT.petal_types) do
            local pc = v.Color
            local d = math.abs(pc.R - c.R) + math.abs(pc.G - c.G) + math.abs(pc.B - c.B)
            if d < bd then best, bd = name, d end
        end
        return best
    end
    SPROUT.petal_stack = function(name)
        SPROUT.petal_cache = SPROUT.petal_cache or {}
        local c = SPROUT.petal_cache[name]
        if c and os.clock() - c.at < 0.25 then return c.n, c.left end
        local n, left = 0, 0
        pcall(function()
            local BT = require(ReplicatedStorage.Gui.TileDisplay.BuffTile)
            local start, cnt = BT.GetBuffInfo(name .. " Petal")
            local tile = BT.GetBuffTile(name .. " Petal")
            if start and tile and tile.TimerDur then
                n = tonumber(cnt) or 0
                left = math.max(0, tile.TimerDur - (require(ReplicatedStorage.OsTime)() - start))
                if left <= 0 then n = 0 end
            end
        end)
        SPROUT.petal_cache[name] = { at = os.clock(), n = n, left = left }
        return n, left
    end
    SPROUT.petal_weight = function(name)
        if not name then return 1 end
        local n, left = SPROUT.petal_stack(name)
        if name == "Red" then return (n < 100 or left < 4) and 0.75 or 0.9 end
        return 1
    end
    SPROUT.bloom_color = function(m)
        for _, c in ipairs(m:GetChildren()) do
            if c.Name == "Petal" and c:IsA("BasePart") then return SPROUT.petal_name(c.Color) end
        end
        return nil
    end
    SPROUT.best_bloom = function(z, pos)
        local h = workspace:FindFirstChild("Happenings")
        local folder = h and h:FindFirstChild("PoppablePlants")
        local best, bs, bcol = nil, math.huge, nil
        for _, m in ipairs(folder and folder:GetChildren() or {}) do
            local core = m:FindFirstChild("CorePart") or (m:IsA("Model") and m.PrimaryPart)
            local col = core and in_zone(z, core.Position, 0) and SPROUT.bloom_color(m)
            if col == "Red" then
                local sc = flat_dist(core.Position, pos)
                if sc < bs then best, bs, bcol = core.Position, sc, col end
            end
        end
        return best, bcol
    end
    SPROUT.pink_airborne = function(pos, within)
        for part in pairs(petals) do
            if part.Parent and falling[part] and flat_dist(part.Position, pos) <= within and SPROUT.petal_name(part.Color) == "Pink" then
                return true
            end
        end
        return false
    end
    SPROUT.bloom_in = function(z)
        local h = workspace:FindFirstChild("Happenings")
        local folder = h and h:FindFirstChild("PoppablePlants")
        if not folder then return nil end
        for _, m in ipairs(folder:GetChildren()) do
            local core = m:FindFirstChild("CorePart") or (m:IsA("Model") and m.PrimaryPart)
            if core and in_zone(z, core.Position, 0) then return core.Position end
        end
        return nil
    end
end)()

local SCYTHE_REACH, DARK_FLAME_RANGE, DARK_FLAME_STAND = 25, 30, 1.5
SPROUT.red_flames = function(z, haz)
    local out = {}
    local folder = workspace:FindFirstChild("PlayerFlames")
    for _, f in ipairs(folder and folder:GetChildren() or {}) do
        local pe = f:FindFirstChild("PF")
        if f:IsA("BasePart") and pe and pe:IsA("ParticleEmitter") then
            local c = pe.Color.Keypoints[1].Value
            local red = c.R > 0.95 and c.G < 0.05 and c.B < 0.05
            local shared = math.abs(c.R - 76 / 255) < 0.03 and math.abs(c.G - 22 / 255) < 0.03 and math.abs(c.B - 18 / 255) < 0.03
            if (red or shared) and in_zone(z, f.Position, 1) and (not haz or penetration_at(f.Position, haz, 1) == 0) then
                local mine = red
                if shared then
                    mine = true
                    for _, pl in ipairs(Players:GetPlayers()) do
                        local hrp = pl ~= local_player and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
                        if hrp and flat_dist(hrp.Position, f.Position) < 40 then mine = false break end
                    end
                end
                if mine then table.insert(out, f.Position) end
            end
        end
    end
    return out
end
local FLAME_PASS_FORGET = 2.5
SPROUT.flame_run_dir = function(z, pos, st, haz, reach, boss_ok, head, turnw)
    st.flame_passed = st.flame_passed or {}
    local now = os.clock()
    for k, t in pairs(st.flame_passed) do if now - t > FLAME_PASS_FORGET then st.flame_passed[k] = nil end end
    local best, bd = nil, math.huge
    for _, fp in ipairs(SPROUT.red_flames(z, haz)) do
        local key = math.floor(fp.X) .. "," .. math.floor(fp.Z)
        local d = flat_dist(fp, pos)
        if d <= 2.5 then st.flame_passed[key] = now end
        local e = d
        if head and d > 1 then e = d + (1 - head:Dot(flat(fp - pos).Unit)) * (turnw or 12) end
        if not st.flame_passed[key] and d <= reach and (not boss_ok or boss_ok(fp)) and e < bd then best, bd = fp, e end
    end
    if not best then return nil end
    local to = flat(best - pos)
    return to.Magnitude > 0.1 and to.Unit or nil
end
local REFRESH_LEFT = 5
SPROUT.refresh_token = LPH_NO_VIRTUALIZE(function(z, pos, given_up, reach)
    local c = workspace:FindFirstChild("Collectibles")
    local best, bd = nil, reach or math.huge
    for _, t in ipairs(c and c:GetChildren() or {}) do
        local id = t:IsA("BasePart") and SPROUT.icon_id(t)
        local buff = id and ((id == "2000457501" and "Inspire") or (SPROUT.BEAR_ICONS and SPROUT.BEAR_ICONS[id])
            or (type(DUPE_KIND[id]) == "string" and DUPE_KIND[id] ~= "tp" and DUPE_KIND[id] ~= "link" and DUPE_KIND[id] ~= "inspire" and DUPE_KIND[id]))
        if buff and not SPROUT.ignore_token(t) and not (given_up and given_up[t]) and in_zone(z, t.Position, 2) and clear_of_bosses(t.Position)
            and not (SPROUT.skip_boost_until and os.clock() < SPROUT.skip_boost_until and SPROUT.is_boost_token(t)) then
            local left = SPROUT.buff_left(buff)
            if left > 0 and left < REFRESH_LEFT then
                local dist = flat_dist(t.Position, pos)
                if dist < bd then best, bd = t, dist end
            end
        end
    end
    return best
end)
local SCORCH_GOAL = 200
SPROUT.scorch_stacks = function()
    local ok, n = pcall(function()
        local BT = require(ReplicatedStorage.Gui.TileDisplay.BuffTile)
        local start, c = BT.GetBuffInfo("Scorching Star Aura")
        if start and tonumber(c) then return tonumber(c) end
        SPROUT.aura_icon = SPROUT.aura_icon or (function()
            local i = ReplicatedStorage:FindFirstChild("Buffs") and ReplicatedStorage.Buffs:FindFirstChild("Scorching Star Aura Icon")
            return i and tostring(i.Texture):match("%d+") or "5101329167"
        end)()
        local lbl = SPROUT.aura_label
        if not (lbl and lbl.Parent) and os.clock() - (SPROUT.aura_scan or 0) > 1 then
            SPROUT.aura_scan, lbl = os.clock(), nil
            local sg = local_player.PlayerGui:FindFirstChild("ScreenGui")
            for _, d in ipairs(sg and sg:GetDescendants() or {}) do
                if d:IsA("ImageLabel") and tostring(d.Image):find(SPROUT.aura_icon, 1, true) then
                    for _, x in ipairs(d.Parent:GetDescendants()) do
                        if x:IsA("TextLabel") and tostring(x.Text):match("^x?%d+$") then lbl = x break end
                    end
                end
                if lbl then break end
            end
            SPROUT.aura_label = lbl
        end
        local num = lbl and lbl.Parent and tostring(lbl.Text):match("^x?(%d+)$")
        return num and tonumber(num) or 0
    end)
    return ok and tonumber(n) or 0
end
local DUPE_STAND, DUPE_REACH, DUPE_GIVE_UP = 1.8, 40, 6
local DUPE_REFRESH = 5
DUPE_KIND = {
    ["8173559749"] = "tp", ["1629547638"] = "link", ["2000457501"] = "inspire",
    ["1472256444"] = "Baby Love", ["1874692303"] = "Blue Bomb Sync", ["1442863423"] = "Blue Boost",
    ["4528208186"] = "Flame Fuel", ["1629649299"] = "Focus", ["65867881"] = "Haste", ["253828517"] = "Melody",
    ["1442700745"] = "Rage", ["1874704640"] = "Red Bomb Sync", ["1442859163"] = "Red Boost",
    ["1753904608"] = "Tabby Love", ["3877732821"] = "White Boost",
}
SPROUT.in_scorch = function()
    if SPROUT.pep_mode() then
        local tr = SPROUT.trig and SPROUT.trig.star
        if tr and tr.part then return tr.part.Parent ~= nil end
    end
    local folder = workspace:FindFirstChild("Particles")
    folder = folder and folder:FindFirstChild("ScorchingStars")
    local _, r = get_char()
    if not folder or not r then return false end
    for _, d in ipairs(folder:GetChildren()) do
        local ok, pv = pcall(function() return d:IsA("BasePart") and d.Position or d:GetPivot().Position end)
        if ok and (pv - r.Position).Magnitude < 20 then return true end
    end
    return false
end
local star_checked, star_has = 0, false
SPROUT.has_scorching_star = function()
    if os.clock() - star_checked < 60 then return star_has end
    star_checked = os.clock()
    star_has = false
    pcall(function()
        local BT = require(ReplicatedStorage.Gui.TileDisplay.BuffTile)
        for _, n in ipairs({ "Supreme Star Amulet", "Diamond Star Amulet", "Gold Star Amulet", "Silver Star Amulet", "Bronze Star Amulet" }) do
            if BT.GetBuffTile(n) then star_has = true return end
        end
    end)
    return star_has
end
local function buff_left(name)
    local ok, left = pcall(function()
        local BT = require(ReplicatedStorage.Gui.TileDisplay.BuffTile)
        local start = BT.GetBuffInfo(name)
        local tile = BT.GetBuffTile(name)
        if not start or not tile or not tile.TimerDur then return 0 end
        return tile.TimerDur - (require(ReplicatedStorage.OsTime)() - start)
    end)
    return ok and tonumber(left) or 0
end
SPROUT.buff_left = buff_left
SPROUT.dupe_worth_it = function(p, scorch, star)
    local id = tostring(p.FrontDecal.Texture):match("%d+") or ""
    local kind = DUPE_KIND[id]
    if SPROUT.IGNORE_TOKEN_ICONS[id] then return false end
    if kind == "tp" then return false end
    if SPROUT.pep_mode() and id == "5877939956" then return false end
    if kind == "link" then return true end
    local bear = SPROUT.BEAR_ICONS and SPROUT.BEAR_ICONS[id]
    if bear then
        if SPROUT.hold_bear_dupe and SPROUT.hold_bear_dupe(p) then return false end
        local left = buff_left(bear)
        return left <= 1 or math.clamp(p.Transparency / 0.75, 0, 1) > 0.7
    end
    if kind == "inspire" then return true end
    if SPROUT.blue() and SPROUT.BLUE_TOKENS then
        local info = SPROUT.BLUE_TOKENS[id]
        if info and SPROUT.blue_token_value(info) >= 7 then return true end
    end
    if scorch then return true end
    if type(kind) == "string" and kind ~= "inspire" then
        local left = buff_left(kind)
        if left > 0 and left < DUPE_REFRESH then return true end
    end
    local fade = math.clamp(p.Transparency / 0.75, 0, 1)
    return fade > 0.7 and not SPROUT.smiley_any()
end
local SMILEY_ICON = "5877939956"
local smiley_seen = setmetatable({}, { __mode = "k" })
local function smiley_list()
    local out = {}
    local c = workspace:FindFirstChild("Collectibles")
    for _, p in ipairs(c and c:GetChildren() or {}) do
        if SPROUT.icon_id(p) == SMILEY_ICON and p:IsA("BasePart")
            and p.Color.R > 0.9 and p.Color.G > 0.9 and p.Color.B > 0.9 then
            smiley_seen[p] = smiley_seen[p] or os.clock()
            table.insert(out, p)
        end
    end
    return out
end
SPROUT.smiley_any = function() return #smiley_list() > 0 end
local BEAR_ICONS = { ["1472491940"] = "Black Bear Morph", ["1472425802"] = "Brown Bear Morph",
    ["1472580249"] = "Panda Bear Morph", ["1472532912"] = "Polar Bear Morph",
    ["2032949183"] = "Mother Bear Morph", ["1489734171"] = "Science Bear Morph" }
local BUFF_TOKEN_ICONS = { ["2000457501"] = true, ["8173559749"] = true }
for id in pairs(BEAR_ICONS) do BUFF_TOKEN_ICONS[id] = true end
SPROUT.BEAR_ICONS = BEAR_ICONS
SPROUT.new_bear_token = function(id)
    local bear = BEAR_ICONS[id]
    return bear ~= nil and SPROUT.buff_left(bear) <= 0
end
SPROUT.buff_token = function(z, pos, given_up, reach)
    local c = workspace:FindFirstChild("Collectibles")
    local best, bd = nil, reach or math.huge
    for _, t in ipairs(c and c:GetChildren() or {}) do
        local id = t:IsA("BasePart") and SPROUT.icon_id(t)
        if id and (BUFF_TOKEN_ICONS[id] or (type(DUPE_KIND[id]) == "string" and DUPE_KIND[id] ~= "link"))
            and not SPROUT.IGNORE_TOKEN_ICONS[id] and not (given_up and given_up[t]) and in_zone(z, t.Position, 2) and clear_of_bosses(t.Position)
            and not (SPROUT.skip_boost_until and os.clock() < SPROUT.skip_boost_until and SPROUT.is_boost_token(t)) then
            local dist = flat_dist(t.Position, pos) - (SPROUT.new_bear_token(id) and 60 or 0)
            if dist < bd then best, bd = t, dist end
        end
    end
    return best
end
do
    local foreign = setmetatable({}, { __mode = "k" })
    local function has_cloud_buff()
        local ok, t = pcall(function()
            local BT = require(ReplicatedStorage.Gui.TileDisplay.BuffTile)
            return BT.GetBuffTile("Cloud Boost") or BT.GetBuffTile("Cloud Boost+")
        end)
        return ok and t ~= nil
    end
    SPROUT.cloud_area = function(z, pos, st)
        local folder = workspace:FindFirstChild("Clouds")
        if not z or not folder then return nil end
        local best, bd = nil, math.huge
        for _, c in ipairs(folder:GetChildren()) do
            if not foreign[c] then
                local cpos, size
                if c:IsA("Model") then
                    local ok, cf, sz = pcall(c.GetBoundingBox, c)
                    if ok then cpos, size = cf.Position, sz end
                elseif c:IsA("BasePart") then
                    cpos, size = c.Position, c.Size
                else
                    local root, plane = c:FindFirstChild("Root"), c:FindFirstChild("Plane")
                    local at = (root and root:IsA("BasePart") and root) or (plane and plane:IsA("BasePart") and plane)
                    if at then cpos, size = at.Position, (plane and plane:IsA("BasePart")) and plane.Size or Vector3.new(20, 1, 20) end
                end
                if cpos and in_zone(z, cpos, 4) then
                    local d = flat_dist(cpos, pos)
                    if d < bd then
                        best, bd = { c = c, pos = cpos, r = math.clamp(math.min(size.X, size.Z) * 0.5, 6, 30) }, d
                    end
                end
            end
        end
        if not best then st.cloud_in = nil return nil end
        local now = os.clock()
        if bd <= best.r then
            st.cloud_in = st.cloud_in or now
            if now - st.cloud_in > 3 and not has_cloud_buff() then
                foreign[best.c] = true
                st.cloud_in = nil
                return nil
            end
        else
            st.cloud_in = nil
        end
        best.inside = function(q, slack) return flat_dist(best.pos, q) <= best.r + (slack or 0) end
        return best
    end
end
SPROUT.is_smiley = function(p)
    local d = p:FindFirstChild("FrontDecal")
    return d ~= nil and tostring(d.Texture):match("%d+") == SMILEY_ICON and p.Color.R > 0.9 and p.Color.G > 0.9 and p.Color.B > 0.9
end
do
    local MARK_ICONS = { ["2499514197"] = "Honey Mark", ["2499540966"] = "Pollen Mark", ["8173559749"] = "Precise Mark",
        ["6077288982"] = "Festive Mark" }
    local MARK_WORTH = { ["Precise Mark"] = 10, ["Festive Mark"] = 3, ["Pollen Mark"] = 2, ["Honey Mark"] = 1 }
    local LINK_R, STAND_R = 14, 10
    local foreign = setmetatable({}, { __mode = "k" })
    local cache, cache_t = nil, 0
    local function has_buff(n)
        local ok, t = pcall(function() return require(ReplicatedStorage.Gui.TileDisplay.BuffTile).GetBuffTile(n) end)
        return ok and t ~= nil
    end
    local function signs(z)
        local out = {}
        local stations = workspace:FindFirstChild("Stations")
        for _, m in ipairs(stations and stations:GetChildren() or {}) do
            if m.Name == "SignStation" and not foreign[m] then
                local sign, pole = m:FindFirstChild("Sign"), m:FindFirstChild("Pole")
                local d = sign and sign:FindFirstChild("FrontDecal")
                local kind = d and MARK_ICONS[tostring(d.Texture):match("%d+") or ""]
                if kind and pole and in_zone(z, pole.Position, 2) then
                    table.insert(out, { m = m, kind = kind, pos = pole.Position })
                end
            end
        end
        return out
    end
    SPROUT.mark_area = function(z, pos, st)
        if not z then return nil end
        local now = os.clock()
        local list
        if cache and cache.z == z and now - cache_t < 0.25 then list = cache.list
        else list = signs(z) cache, cache_t = { z = z, list = list }, now end
        if #list == 0 then st.mark_in, st.mark_home = nil, nil return nil end
        local group, n = {}, 0
        for i = 1, #list do
            if not group[i] then
                n += 1
                group[i] = n
                local stack = { i }
                while #stack > 0 do
                    local a = table.remove(stack)
                    for j = 1, #list do
                        if not group[j] and flat_dist(list[a].pos, list[j].pos) < LINK_R * 2 then
                            group[j] = n
                            table.insert(stack, j)
                        end
                    end
                end
            end
        end
        local best, bs = nil, -math.huge
        for g = 1, n do
            local kinds, members, near = {}, {}, math.huge
            for i, m in ipairs(list) do
                if group[i] == g then
                    table.insert(members, m)
                    kinds[m.kind] = true
                    near = math.min(near, flat_dist(m.pos, pos))
                end
            end
            local score = #members * 0.5 - near / 40
            for k in pairs(kinds) do score += MARK_WORTH[k] or 1 end
            for _, m in ipairs(members) do
                if st.mark_home and m.m == st.mark_home.m then score += 2 break end
            end
            if score > bs then best, bs = { members = members, kinds = kinds }, score end
        end
        local members = best.members
        local function inside(q, slack)
            for _, m in ipairs(members) do
                if m.m.Parent and flat_dist(m.pos, q) <= STAND_R + (slack or 0) then return true end
            end
            return false
        end
        local nearest, nd = nil, math.huge
        for _, m in ipairs(members) do
            local d = flat_dist(m.pos, pos)
            if d < nd then nearest, nd = m, d end
        end
        local function mid_d(m) return flat_dist(m.pos, z.Position) end
        local home, central
        for _, m in ipairs(members) do
            if st.mark_home and m.m == st.mark_home.m then home = m end
            if not central or mid_d(m) < mid_d(central) then central = m end
        end
        if not home or mid_d(central) < mid_d(home) - 4 then home = central end
        st.mark_home = home
        if inside(pos) then
            st.mark_in = st.mark_in or now
            if now - st.mark_in > 2 then
                local any = false
                for k in pairs(best.kinds) do if has_buff(k) then any = true break end end
                if not any then
                    for _, m in ipairs(members) do foreign[m.m] = true end
                    cache, st.mark_in = nil, nil
                    return nil
                end
            end
        else
            st.mark_in = nil
        end
        return { inside = inside, nearest = nearest, members = members, home = home }
    end
end
local function token_life()
    local ok, m = pcall(function()
        local v = require(ReplicatedStorage.ClientStatCache):Get().ModifierCaches.Value.AbilityTokenLifespan
        return type(v) == "table" and tonumber(v._) or nil
    end)
    return 4 * ((ok and m and m > 0) and m or 1)
end
SPROUT.smiley_target = LPH_NO_VIRTUALIZE(function(z, pos, h)
    local list = smiley_list()
    if #list == 0 then return nil end
    local folder = workspace.CurrentCamera and workspace.CurrentCamera:FindFirstChild("DupedTokens")
    local dupes = 0
    for _, p in ipairs(folder and folder:GetChildren() or {}) do
        if p:IsA("BasePart") and p.Size.X >= 0.8 and in_zone(z, p.Position, 4) then dupes += 1 end
    end
    if dupes == 0 then return nil end
    local speed = math.max(move_speed(h), 16)
    local best, bd, bleft = nil, math.huge, 0
    for _, p in ipairs(list) do
        if in_zone(z, p.Position, 2) then
            local d = flat_dist(p.Position, pos)
            local left = 1.0 - (os.clock() - smiley_seen[p])
            if left > 0 and d / speed <= left + 0.15 and d < bd then best, bd, bleft = p, d, left end
        end
    end
    return best, bleft
end)
SPROUT.dupes_out = function(z)
    local folder = workspace.CurrentCamera and workspace.CurrentCamera:FindFirstChild("DupedTokens")
    for _, p in ipairs(folder and folder:GetChildren() or {}) do
        if p:IsA("BasePart") and p.Size.X >= 0.8 and in_zone(z, p.Position, 4) then return true end
    end
    return false
end
SPROUT.new_bear_target = function(z, pos, given_up, boss_ok, haz)
    local best, bd, is_dupe = nil, math.huge, false
    local c = workspace:FindFirstChild("Collectibles")
    for _, t in ipairs(c and c:GetChildren() or {}) do
        local id = t:IsA("BasePart") and SPROUT.icon_id(t)
        if id and SPROUT.new_bear_token(id) and not (given_up and given_up[t]) and in_zone(z, t.Position, 2)
            and (not boss_ok or boss_ok(t.Position)) then
            local dist = flat_dist(t.Position, pos)
            if dist < bd then best, bd, is_dupe = t, dist, false end
        end
    end
    local folder = workspace.CurrentCamera and workspace.CurrentCamera:FindFirstChild("DupedTokens")
    for _, p in ipairs(folder and folder:GetChildren() or {}) do
        local d = p:IsA("BasePart") and p:FindFirstChild("FrontDecal")
        local id = d and tostring(d.Texture):match("%d+")
        if id and p.Size.X >= 0.8 and SPROUT.new_bear_token(id) and in_zone(z, p.Position, 4) and not SPROUT.hold_bear_dupe(p)
            and (not boss_ok or boss_ok(p.Position)) and (not haz or penetration_at(p.Position, haz, 1) == 0) then
            local dist = flat_dist(p.Position, pos)
            if dist < bd then best, bd, is_dupe = p, dist, true end
        end
    end
    return best, is_dupe
end
SPROUT.inspire_dupe = function(z, pos, boss_ok, haz)
    local folder = workspace.CurrentCamera and workspace.CurrentCamera:FindFirstChild("DupedTokens")
    local best, bd = nil, math.huge
    for _, p in ipairs(folder and folder:GetChildren() or {}) do
        local d = p:IsA("BasePart") and p:FindFirstChild("FrontDecal")
        if d and tostring(d.Texture):match("%d+") == "2000457501" and p.Size.X >= 0.8 and in_zone(z, p.Position, 4)
            and (not boss_ok or boss_ok(p.Position)) and (not haz or penetration_at(p.Position, haz, 1) == 0) then
            local dist = flat_dist(p.Position, pos)
            if dist < bd then best, bd = p, dist end
        end
    end
    return best
end
SPROUT.dupe_target = function(z, pos, st, boss_ok, haz)
    local folder = workspace.CurrentCamera and workspace.CurrentCamera:FindFirstChild("DupedTokens")
    if not folder then st.dupe = nil return nil end
    st.dupe_skip = st.dupe_skip or setmetatable({}, { __mode = "k" })
    local now = os.clock()
    local function ok(p)
        if not p.Parent or st.dupe_skip[p] or p.Size.X < 0.8 then return false end
        local pp = p.Position
        if not in_zone(z, pp, 2) or flat_dist(pp, pos) > DUPE_REACH then return false end
        if boss_ok and not boss_ok(pp) then return false end
        if haz and penetration_at(pp, haz, 1) > 0 then return false end
        return true
    end
    local cur = st.dupe
    if cur and ok(cur.part) then
        if now - cur.since > DUPE_GIVE_UP then st.dupe_skip[cur.part] = true st.dupe = nil else return cur.part end
    end
    st.dupe = nil
    local best, bs = nil, math.huge
    local scorch, star = SPROUT.in_scorch(), SPROUT.has_scorching_star()
    local spd = math.max(CONFIG.walkspeed_enabled and CONFIG.walk_speed or 16, 16)
    st.dupe_seen = st.dupe_seen or setmetatable({}, { __mode = "k" })
    local cands = {}
    for _, p in ipairs(folder:GetChildren()) do
        if p:IsA("BasePart") and ok(p) and SPROUT.dupe_worth_it(p, scorch, star) then
            local d = flat_dist(p.Position, pos)
            local fade = math.clamp(p.Transparency / 0.75, 0, 1)
            local seen = st.dupe_seen[p]
            if not seen then seen = { t = now, tr = p.Transparency } st.dupe_seen[p] = seen end
            local el, rise = now - seen.t, p.Transparency - seen.tr
            local left = (1 - fade) * 12
            if el >= 0.5 and rise > 0.001 then left = (0.75 - p.Transparency) / (rise / el) end
            if d / spd + DUPE_STAND / spd + 1.1 <= left then table.insert(cands, { p = p, d = d, fade = fade }) end
        end
    end
    for _, c in ipairs(cands) do
        local p, d, fade = c.p, c.d, c.fade
        local id = tostring(p.FrontDecal.Texture):match("%d+") or ""
        local kind = DUPE_KIND[id]
        local sc = d - fade * 20 - ((type(kind) == "string" and kind ~= "tp" and kind ~= "link") and 25 or 0)
        if SPROUT.new_bear_token(id) then sc -= 40 end
        for _, o in ipairs(cands) do
            if o ~= c and flat_dist(o.p.Position, p.Position) <= 10 then sc -= 6 end
        end
        if sc < bs then best, bs = p, sc end
    end
    if best then st.dupe = { part = best, since = now + flat_dist(best.Position, pos) / 60 } end
    return best
end
SPROUT.smiley_dupe = function(z, pos, st)
    local folder = workspace.CurrentCamera and workspace.CurrentCamera:FindFirstChild("DupedTokens")
    st.sm_seen = st.sm_seen or setmetatable({}, { __mode = "k" })
    local now = os.clock()
    local best, bd, bleft = nil, math.huge, 0
    for _, p in ipairs(folder and folder:GetChildren() or {}) do
        local d = p:IsA("BasePart") and p.Size.X >= 0.8 and p:FindFirstChild("FrontDecal")
        if d and tostring(d.Texture):match("%d+") == SMILEY_ICON and in_zone(z, p.Position, 4) then
            local seen = st.sm_seen[p]
            if not seen then seen = { t = now, tr = p.Transparency } st.sm_seen[p] = seen end
            local fade = math.clamp(p.Transparency / 0.75, 0, 1)
            local left = (1 - fade) * 12
            local el, rise = now - seen.t, p.Transparency - seen.tr
            if el >= 0.5 and rise > 0.001 then left = (0.75 - p.Transparency) / (rise / el) end
            local dist = flat_dist(p.Position, pos)
            if dist < bd then best, bd, bleft = p, dist, left end
        end
    end
    return best, bleft
end
SPROUT.trig = SPROUT.trig or {}
SPROUT.total_now = function(key)
    local ok, v = pcall(function() return require(ReplicatedStorage.ClientStatCache):Get().Totals.Collectibles[key] end)
    return ok and tonumber(v) or nil
end
task.spawn(function()
    local parts = workspace:WaitForChild("Particles", 60)
    local stars = parts and parts:WaitForChild("ScorchingStars", 60)
    if stars and alive() then
        track(stars.ChildAdded:Connect(function(d)
            task.wait()
            local _, r = get_char()
            local ok, pv = pcall(function() return d:IsA("BasePart") and d.Position or d:GetPivot().Position end)
            if r and ok and (pv - r.Position).Magnitude < 30 then
                SPROUT.trig.star = { base = SPROUT.total_now("Boost"), at = os.clock(), part = d }
            end
        end))
    end
    local flames = workspace:WaitForChild("PlayerFlames", 60)
    if flames and alive() then
        local burst = {}
        track(flames.ChildAdded:Connect(function(f)
            local _, r = get_char()
            if not r or not f:IsA("BasePart") or flat_dist(f.Position, r.Position) > 40 then return end
            local now = os.clock()
            table.insert(burst, now)
            while burst[1] and now - burst[1] > 0.6 do table.remove(burst, 1) end
            if #burst >= 15 and now - ((SPROUT.trig.xf and SPROUT.trig.xf.at) or 0) > 15 then
                SPROUT.trig.xf = { base = SPROUT.total_now("Battle"), at = now }
            end
        end))
    end
end)
SPROUT.star_info = function()
    local now = os.clock()
    local c = SPROUT.star_cache
    if c and now - c.at < 0.5 then return c.n, c.cd end
    local n, cd = 0, false
    local tr = SPROUT.trig.star
    local total = SPROUT.total_now("Boost")
    if tr and tr.base and total then
        cd = now - tr.at < 60
        if cd then
            n = 0
        else
            tr.base2 = tr.base2 or total
            n = math.clamp(total - tr.base2, 0, 30)
        end
    else
        pcall(function()
            local a = require(ReplicatedStorage.ClientStatCache):Get().Abilities["Scorching Star"]
            local tv = a and a.TriggerValues and a.TriggerValues[1]
            if tonumber(tv) and total then
                n = total - tv
                if n > 35 or n < 0 then n = 0 end
            end
        end)
    end
    SPROUT.star_cache = { at = now, n = n, cd = cd }
    return n, cd
end
SPROUT.xflame_info = function()
    local now = os.clock()
    local c = SPROUT.xf_cache
    if c and now - c.at < 0.3 then return c.n, c.cd end
    local n, cd = 0, false
    local tr = SPROUT.trig.xf
    local total = SPROUT.total_now("Battle")
    if tr and tr.base and total then
        cd = now - tr.at < 20
        if cd then
            n = 0
        else
            tr.base2 = tr.base2 or total
            n = math.clamp(total - tr.base2, 0, 25)
        end
    else
        pcall(function()
            local a = require(ReplicatedStorage.ClientStatCache):Get().Abilities["X-Flame"]
            local tv = a and a.TriggerValues and a.TriggerValues[1]
            if tonumber(tv) and total then
                n = total - tv
                if n > 30 or n < 0 then n = 0 end
            end
        end)
    end
    SPROUT.xf_cache = { at = now, n = n, cd = cd }
    return n, cd
end
SPROUT.BOOST_ICONS = { ["1442859163"] = true, ["1442863423"] = true, ["3877732821"] = true }
SPROUT.is_boost_token = function(t)
    return t:IsA("BasePart") and SPROUT.BOOST_ICONS[SPROUT.icon_id(t) or ""] == true
end
SPROUT.xflame_soon = function()
    if SPROUT.blue() then return false end
    local n, cd = SPROUT.xflame_info()
    local tr = SPROUT.trig.xf
    if n >= 25 and (not tr or os.clock() - tr.at > 120) then return false end
    if not tr then return false end
    local since_cd = os.clock() - tr.at - 20
    return n >= 22 and since_cd > -1.5 and (since_cd < 8 or n < 25)
end
SPROUT.scorch_soon = function()
    if SPROUT.blue() or not SPROUT.has_scorching_star() or SPROUT.in_scorch() then return false end
    local n, cd = SPROUT.star_info()
    local tr = SPROUT.trig.star
    if n >= 30 and (not tr or os.clock() - tr.at > 150) then return false end
    return n >= 26 and not cd
end
SPROUT.scorch_tp = function(z, pos, boss_ok)
    local now, live = os.clock(), {}
    for _, t in pairs(tp_targets) do
        if not t.touched and now <= t.expires and in_zone(z, t.pos, 2) and (not boss_ok or boss_ok(t.pos)) then
            table.insert(live, t)
        end
    end
    if SPROUT.precision_needs_work and SPROUT.precision_needs_work() and #live > 0 then
        local best, bd = nil, math.huge
        for _, t in ipairs(live) do
            local d = flat_dist(t.pos, pos)
            if d < bd then best, bd = t, d end
        end
        return best
    end
    if SPROUT.tp_mark_mode() then
        for _, t in ipairs(live) do if t.mark then return t end end
        return nil
    end
    if #live < 2 then return nil end
    local best, bd = nil, math.huge
    for _, t in ipairs(live) do
        local d = flat_dist(t.pos, pos)
        if d < bd then best, bd = t, d end
    end
    return best
end
SPROUT.hold_bear_dupe = function(p)
    if SPROUT.ignore_bear_hold then return false end
    if not SPROUT.pep_mode() or SPROUT.blue() or not SPROUT.has_scorching_star() or SPROUT.in_scorch() then return false end
    return math.clamp(p.Transparency / 0.75, 0, 1) <= 0.7
end
SPROUT.scorch_hold = function()
    local now = os.clock()
    if not SPROUT.pep_mode() or now - (SPROUT.farm_tick_at or 0) > 0.5 then return false end
    if now - (SPROUT.scorch_swing_at or 0) < 0.35 or now - (SPROUT.lineup_at or 0) < 0.6 then return false end
    if now - (SPROUT.sh_at or 0) > 0.25 then
        SPROUT.sh_at = now
        SPROUT.sh_val = not SPROUT.blue() and SPROUT.in_scorch()
    end
    return SPROUT.sh_val == true
end
SPROUT.BLUE_TOKENS = {
    ["1874692303"] = { n = "Blue Bomb Sync", v = 10, buff = "Blue Bomb Sync" },
    ["8083436978"] = { n = "Inflate Balloons", v = 9 },
    ["1442863423"] = { n = "Blue Boost", v = 8, buff = "Blue Boost", max = 10 },
    ["2000457501"] = { n = "Inspire", v = 8 },
    ["1874564120"] = { n = "Blue Pulse", v = 7 },
    ["1629547638"] = { n = "Token Link", v = 7 },
    ["1629649299"] = { n = "Focus", v = 5, buff = "Focus", max = 10 },
    ["253828517"] = { n = "Melody", v = 5, buff = "Melody" },
    ["4889470194"] = { n = "Pollen Haze", v = 5 },
    ["1442764904"] = { n = "Blue Bomb+", v = 4 },
    ["1442725244"] = { n = "Blue Bomb", v = 3 },
    ["3877732821"] = { n = "White Boost", v = 5, buff = "White Boost", max = 10 },
    ["1442859163"] = { n = "Red Boost", v = 4, buff = "Red Boost", max = 10 },
}
SPROUT.blue_stacks = {}
SPROUT.blue_token_value = function(info)
    if not info.buff then return info.v end
    local c = SPROUT.blue_stacks[info.buff]
    if not c or os.clock() - c.at > 0.5 then
        local n, left, dur = 0, 0, 0
        pcall(function()
            local BT = require(ReplicatedStorage.Gui.TileDisplay.BuffTile)
            local start, cnt = BT.GetBuffInfo(info.buff)
            local tile = BT.GetBuffTile(info.buff)
            if start and tile and tile.TimerDur then
                n = tonumber(cnt) or 0
                dur = tile.TimerDur
                left = dur - (require(ReplicatedStorage.OsTime)() - start)
            end
        end)
        c = { at = os.clock(), n = n, left = math.max(left, 0), dur = dur }
        SPROUT.blue_stacks[info.buff] = c
    end
    if c.left > 0 and c.dur > 0 and c.left / c.dur < 0.3 then return info.v + 4 end
    if info.max and c.n >= info.max and c.left > 6 then return 2 end
    return info.v
end
SPROUT.own_field_balloons = function(z)
    local f = workspace:FindFirstChild("Balloons")
    f = f and f:FindFirstChild("FieldBalloons")
    local out = {}
    for _, b in ipairs(f and f:GetChildren() or {}) do
        local pn = b:FindFirstChild("PlayerName")
        local body = b:FindFirstChild("BalloonBody")
        if pn and pn.Value == local_player.Name and body and in_zone(z, body.Position, -20) then table.insert(out, body) end
    end
    return out
end
SPROUT.own_field_balloon = function(z, pos)
    local best, bd = nil, math.huge
    for _, b in ipairs(SPROUT.own_field_balloons(z)) do
        local d = flat_dist(b.Position, pos)
        if d < bd then best, bd = b, d end
    end
    return best
end
SPROUT.is_gold_balloon = function(body)
    return body.BrickColor.Name == "Gold"
end
SPROUT.is_gold_bubble = function(b)
    return b.BrickColor.Name == "Fire Yellow" or b:FindFirstChild("Sparkles") ~= nil
end
SPROUT.tide_checked, SPROUT.tide_has = 0, false
SPROUT.has_tide_popper = function()
    if os.clock() - SPROUT.tide_checked < 5 then return SPROUT.tide_has end
    SPROUT.tide_checked = os.clock()
    local ok, v = pcall(function() return require(ReplicatedStorage.ClientStatCache):Get().EquippedCollector end)
    SPROUT.tide_has = ok and v == "Tide Popper"
    return SPROUT.tide_has
end
SPROUT.tide_geom = function(z, st, pos)
    local g = st.tide_g
    if g and g.z == z then return g end
    local cf, sz = z.CFrame, z.Size
    local long_x = sz.X >= sz.Z
    local ax = flat(long_x and cf.RightVector or cf.LookVector)
    ax = ax.Magnitude > 0 and ax.Unit or Vector3.new(1, 0, 0)
    local half = (long_x and sz.X or sz.Z) / 2
    local side = flat(pos - z.Position):Dot(ax) >= 0 and 1 or -1
    g = { z = z, ax = ax * side, half = half, c = Vector3.new(z.Position.X, 0, z.Position.Z) }
    g.u = function(p) return flat(p - g.c):Dot(g.ax) / g.half end
    g.face = -g.ax
    st.tide_g = g
    return g
end
SPROUT.BALLOON_STAY = 16
SPROUT.hive_balloon_pollen = function(circle)
    local f = workspace:FindFirstChild("Balloons")
    f = f and f:FindFirstChild("HiveBalloons")
    local best, bd = nil, 60
    for _, b in ipairs(f and f:GetChildren() or {}) do
        local root = b:FindFirstChild("BalloonRoot") or b:FindFirstChild("BalloonBody")
        if root and circle then
            local d = flat_dist(root.Position, circle.Position)
            if d < bd then best, bd = b, d end
        end
    end
    if not best then return 0 end
    local ok, n = pcall(function() return tonumber((best.BalloonBody.GuiAttach.Gui.Bar.TextLabel.Text:gsub("%D", ""))) end)
    return ok and n or 0
end
SPROUT.balloon_tracker = function(circle, cap)
    local t0, v0
    return function()
        local v = SPROUT.hive_balloon_pollen(circle)
        if v <= 0 then return false end
        local now = os.clock()
        if not t0 then t0, v0 = now, v return true end
        local el = now - t0
        if el > cap then return false end
        if el > 5 and v >= v0 then return false end
        if el > 3 then
            local rate = (v0 - v) / el
            if rate <= 0 or v / rate > cap - el then return false end
        end
        return true
    end
end

local farm_tick_body; farm_tick_body = LPH_NO_VIRTUALIZE(function(z, center, st, opts, rbc_haz)
    local _, r, h = get_char()
    if not r then return end
    st.given_up = st.given_up or {}
    st.chase = st.chase or {}
    if SPROUT.back_on_field(z, r, h) then return end
    local pos = r.Position
    local radius = opts.radius or WANDER_RADIUS
    SPROUT.farm_tick_at = os.clock()
    if CONFIG.walk_targets and SPROUT.precision_soon() then
        local pep_m = SPROUT.pep_mode()
        local t = next_tp_target(pos, {})
        while t and flat_dist(t.pos, pos) <= TP_INSIDE_RADIUS do
            t.touched = true
            t = next_tp_target(pos, {})
        end
        if t and in_zone(z, t.pos, pep_m and -4 or 2) and not (opts.avoid_mobs and not clear_of_bosses(t.pos)) then
            local to = flat(t.pos - pos)
            drive(r, h, to.Magnitude > 0.1 and to.Unit or nil)
            return
        end
    end
    local pep = SPROUT.pep_mode()
    SPROUT.no_dash = pep
    local scorching = pep and not SPROUT.blue() and SPROUT.in_scorch()
    local head = nil
    if pep then
        local hv = flat(r.AssemblyLinearVelocity)
        if hv.Magnitude > 3 then head = hv.Unit end
    end
    local dark_flame, facing_flame = nil, false
    if (CONFIG.stand_in_flames and not SPROUT.blue()) then
        local orange, dark = find_flame(pos, pos, rbc_haz or {}, function(p, m) return in_zone(z, p, m) end,
            { orange = 1000, dark = DARK_FLAME_RANGE })
        dark_flame = dark
        if (CONFIG.save_orange_flames and not SPROUT.blue()) and SPROUT.flame_slots() then
            orange = SPROUT.orange_due(pos, 1000, function(p, m) return in_zone(z, p, m) end)
        end
        if orange then
            face_flame(r, h, orange)
            facing_flame = true
            if flat_dist(orange, pos) <= SCYTHE_REACH then SPROUT.swing = true SPROUT.scorch_swing_at = os.clock() end
        end
    end
    if scorching and CONFIG.hop_mode ~= "sprout" then
        local bl = SPROUT.best_bloom(z, pos)
        if bl and flat_dist(bl, pos) <= 14 then SPROUT.scorch_swing_at = os.clock() end
    end
    local marks = not SPROUT.blue() and SPROUT.mark_area and SPROUT.mark_area(z, pos, st) or nil
    local cloud = SPROUT.cloud_area and SPROUT.cloud_area(z, pos, st) or nil
    if not facing_flame then
        if marks and marks.inside(pos) then face_flame(r, h, z.Position) else stop_facing_flame() end
    end
    local rbc_danger = rbc_haz ~= nil and penetration_at(pos, rbc_haz, 2) > 0
    local mob, is_boss = nil, false
    if opts.avoid_mobs and not rbc_danger then mob, is_boss = mob_near(pos) end
    if mob and is_boss and rbc_haz then mob = nil end
    if mob and not is_boss and opts.steer_mobs then mob = nil end
    local tp_first = mob and not is_boss and (CONFIG.walk_targets and not SPROUT.blue()) and next_tp_target(pos, {}) or nil
    if tp_first and (not in_zone(z, tp_first.pos, 2) or (opts.avoid_mobs and not clear_of_bosses(tp_first.pos))) then tp_first = nil end
    if tp_first then
        hop_once(h)
        mob = nil
    end
    if not (mob and is_boss) and SPROUT.combo_step(r, h, pos, z) then
        if mob then hop_once(h) end
        return
    end
    if mob and not is_boss then
        drive(r, h, nil)
        hop_once(h)
        return
    elseif mob then
        local to = flat(boss_escape_goal(z, pos) - pos)
        drive(r, h, to.Magnitude > 1 and to.Unit or nil)
        return
    end
    if SPROUT.combo_step(r, h, pos, z) then return end
    local smiley, smiley_left
    if not SPROUT.blue() then smiley, smiley_left = SPROUT.smiley_target(z, pos, h) end
    if pep and not SPROUT.blue() then
        local sm, sm_left = SPROUT.smiley_dupe(z, pos, st)
        if sm then
            local spd = math.max(move_speed(h), 16)
            local d = flat_dist(sm.Position, pos)
            local trip = d / spd + 1.2
            local pn, pl = SPROUT.petal_stack("Pink")
            local other_left = math.huge
            local folder = workspace.CurrentCamera and workspace.CurrentCamera:FindFirstChild("DupedTokens")
            for _, p in ipairs(folder and folder:GetChildren() or {}) do
                if p ~= sm and p:IsA("BasePart") and p.Size.X >= 0.8 and in_zone(z, p.Position, 4) then
                    other_left = math.min(other_left, (1 - math.clamp(p.Transparency / 0.75, 0, 1)) * 12)
                end
            end
            if (pn > 0 and pl > trip) or scorching or sm_left <= trip + 1.5 or other_left <= trip + 1.5 then
                SPROUT.ignore_bear_hold = true
                local ok_b, bear, is_dupe = pcall(SPROUT.new_bear_target, z, pos, st.given_up, opts.avoid_mobs and clear_of_bosses or nil, rbc_haz)
                SPROUT.ignore_bear_hold = nil
                if not ok_b then bear = nil end
                if bear then
                    local bd = flat_dist(bear.Position, pos)
                    local after = (bd + flat_dist(bear.Position, sm.Position)) / spd + (is_dupe and 1.2 or 0) + 1.2
                    if after < sm_left - 0.3 then
                        if is_dupe then
                            local to = flat(bear.Position - pos)
                            drive(r, h, to.Magnitude > DUPE_STAND and to.Unit or nil)
                        else
                            chase_token(r, h, bear, false, st.given_up, st.chase)
                        end
                        return
                    end
                end
                local insp = SPROUT.inspire_dupe(z, pos, opts.avoid_mobs and clear_of_bosses or nil, rbc_haz)
                if insp then
                    local idist = flat_dist(insp.Position, pos)
                    local after = (idist + flat_dist(insp.Position, sm.Position)) / spd + 1.2 + 1.2
                    if after < sm_left - 0.3 then
                        local to = flat(insp.Position - pos)
                        drive(r, h, to.Magnitude > DUPE_STAND and to.Unit or nil)
                        return
                    end
                end
                SPROUT.lineup_at = os.clock()
                local to = flat(sm.Position - pos)
                drive(r, h, to.Magnitude > DUPE_STAND and to.Unit or nil)
                return
            end
        end
    end
    if pep then
        SPROUT.dupes_up = SPROUT.dupes_out(z)
        if smiley and SPROUT.petal_stack("Pink") <= 0 and SPROUT.pink_airborne(pos, 25) then
            local folder = workspace.CurrentCamera and workspace.CurrentCamera:FindFirstChild("DupedTokens")
            local min_left = math.huge
            for _, p in ipairs(folder and folder:GetChildren() or {}) do
                if p:IsA("BasePart") and p.Size.X >= 0.8 and in_zone(z, p.Position, 4) then
                    min_left = math.min(min_left, (1 - math.clamp(p.Transparency / 0.75, 0, 1)) * 12)
                end
            end
            if min_left > 3 then smiley = nil end
        end
        if smiley then SPROUT.lineup_at = os.clock() end
    else
        SPROUT.dupes_up = nil
    end
    if smiley then
        local bt = SPROUT.buff_token(z, pos, st.given_up)
        local spd = math.max(move_speed(h), 16)
        if bt and (flat_dist(bt.Position, pos) + flat_dist(bt.Position, smiley.Position)) / spd <= (smiley_left or 0) - 0.1 then
            chase_token(r, h, bt, not opts.plain, st.given_up, st.chase)
            return
        end
        local to = flat(smiley.Position - pos)
        drive(r, h, to.Magnitude > 0.1 and to.Unit or nil)
        return
    end
    local buff_first = (CONFIG.walk_targets and not SPROUT.blue()) and not scorching and SPROUT.precision_needs_work() and next_tp_target(pos, {}) or nil
    if buff_first and in_zone(z, buff_first.pos, pep and -4 or 2) and not (opts.avoid_mobs and not clear_of_bosses(buff_first.pos)) then
        if flat_dist(buff_first.pos, pos) <= TP_INSIDE_RADIUS then buff_first.touched = true end
        local to = flat(buff_first.pos - pos)
        drive(r, h, to.Magnitude > 0.1 and to.Unit or nil)
        return
    end
    if pep and not SPROUT.blue() then
        local rt = SPROUT.refresh_token(z, pos, st.given_up, 35)
        if rt then
            chase_token(r, h, rt, false, st.given_up, st.chase)
            return
        end
        local pt = SPROUT.petal_target(z, pos, st.petal_lock, st.petal_dir,
            function(p) return SPROUT.petal_weight(SPROUT.petal_name(p.Color)) end)
        if pt then
            st.petal_lock = pt
            local to = flat(pt.Position - pos)
            local want = to.Magnitude > 0.5 and to.Unit or st.petal_dir
            if want then
                local blended = st.petal_dir and st.petal_dir:Lerp(want, 0.35) or want
                st.petal_dir = blended.Magnitude > 0.05 and blended.Unit or want
            end
            drive(r, h, st.petal_dir)
            return
        end
    end
    if scorching and CONFIG.walk_targets then
        local boss_ok = opts.avoid_mobs and clear_of_bosses or nil
        local t = SPROUT.scorch_tp(z, pos, boss_ok)
        while t and flat_dist(t.pos, pos) <= TP_INSIDE_RADIUS do
            t.touched = true
            t = SPROUT.scorch_tp(z, pos, boss_ok)
        end
        if t then
            local to = flat(t.pos - pos)
            drive(r, h, to.Magnitude > 0.1 and to.Unit or nil)
            return
        end
    end
    local star_soon = pep and not scorching and SPROUT.scorch_soon()
    if pep and not scorching and not SPROUT.petal_target(z, pos, st.petal_lock, st.petal_dir) then
        local rn, rl = SPROUT.petal_stack("Red")
        if rn > 0 and rl < 5 then
            local bp = SPROUT.best_bloom(z, pos)
            if bp then
                local spot = st.bloom_spot
                if not spot or flat_dist(spot, pos) < 3 or flat_dist(spot, bp) > 10 then
                    for _ = 1, 8 do
                        local a = math.random() * math.pi * 2
                        spot = clamp_zone(z, Vector3.new(bp.X + math.cos(a) * 7, pos.Y, bp.Z + math.sin(a) * 7), 4)
                        if flat_dist(spot, pos) >= 8 then break end
                    end
                    st.bloom_spot = spot
                end
                local to = flat(spot - pos)
                drive(r, h, to.Magnitude > 0.5 and to.Unit or nil, to.Magnitude)
                return
            end
        end
    end
    SPROUT.skip_boost_until = nil
    if pep and not scorching and SPROUT.has_scorching_star() then
        local now = os.clock()
        local sn, scd = SPROUT.star_info()
        local s_tr = SPROUT.trig and SPROUT.trig.star
        local s_left = s_tr and (60 - (now - s_tr.at)) or 0
        local xtr = SPROUT.trig and SPROUT.trig.xf
        if sn >= 26 and (not scd or s_left < 3) and xtr then
            local xn, xcd = SPROUT.xflame_info()
            if (xn >= 22 and not xcd) or now - xtr.at < 3 then
                local c = workspace:FindFirstChild("Collectibles")
                local best, bd = nil, 45
                for _, t in ipairs(c and c:GetChildren() or {}) do
                    if SPROUT.is_boost_token(t) and not skip_token(st.given_up, t) and not taken(t) and in_zone(z, t.Position, 2) then
                        local d = flat_dist(t.Position, pos)
                        if d < bd then best, bd = t, d end
                    end
                end
                if best then
                    chase_token(r, h, best, false, st.given_up, st.chase)
                    return
                end
            elseif sn >= 28 then
                st.sync_since = st.sync_since or now
                if now - st.sync_since < 20 then SPROUT.skip_boost_until = now + 0.3 end
            end
        elseif sn < 26 then
            st.sync_since = nil
        end
    end
    if pep and (star_soon or (not scorching and SPROUT.xflame_soon())) then
        if star_soon and CONFIG.walk_targets then
            local t = next_tp_target(pos, {})
            while t and flat_dist(t.pos, pos) <= TP_INSIDE_RADIUS do
                t.touched = true
                t = next_tp_target(pos, {})
            end
            if t and in_zone(z, t.pos, 2) and not (opts.avoid_mobs and not clear_of_bosses(t.pos)) then
                local to = flat(t.pos - pos)
                drive(r, h, to.Magnitude > 0.1 and to.Unit or nil)
                return
            end
        end
        local mid = (CONFIG.hop_mode == "sprout" and center) or z.Position
        st.soon_mid = mid
        local d = flat_dist(mid, pos)
        local rel = z.CFrame:PointToObjectSpace(pos)
        local edge = math.min(z.Size.X / 2 - math.abs(rel.X), z.Size.Z / 2 - math.abs(rel.Z))
        if edge < 8 then st.to_mid = true end
        if st.to_mid and edge < 15 and (not opts.avoid_mobs or clear_of_bosses(mid)) then
            local to = flat(mid - pos)
            drive(r, h, to.Magnitude > 0.1 and to.Unit or nil)
            return
        end
        st.to_mid = nil
    else
        st.to_mid, st.soon_mid = nil, nil
    end
    if (CONFIG.stand_in_flames and not SPROUT.blue()) and (scorching or (not pep and SPROUT.in_scorch())) and SPROUT.scorch_stacks() < SCORCH_GOAL then
        local rt = SPROUT.refresh_token(z, pos, st.given_up, pep and 35 or nil)
        if rt then
            chase_token(r, h, rt, not opts.plain, st.given_up, st.chase)
            return
        end
        local dir = SPROUT.flame_run_dir(z, pos, st, rbc_haz, pep and 35 or 1000, opts.avoid_mobs and clear_of_bosses or nil, head, pep and 24 or nil)
        if dir then
            if pep then
                local b = st.sc_dir and st.sc_dir:Lerp(dir, 0.3) or dir
                st.sc_dir = b.Magnitude > 0.05 and b.Unit or dir
                dir = st.sc_dir
            end
            drive(r, h, dir)
            return
        end
        st.sc_dir = nil
    end
    local insp = SPROUT.inspire_dupe(z, pos, opts.avoid_mobs and clear_of_bosses or nil, rbc_haz)
    if insp then
        local to = flat(insp.Position - pos)
        drive(r, h, to.Magnitude > DUPE_STAND and to.Unit or nil)
        return
    end
    do
        local bear, is_dupe = SPROUT.new_bear_target(z, pos, st.given_up, opts.avoid_mobs and clear_of_bosses or nil, rbc_haz)
        if bear and is_dupe then
            local to = flat(bear.Position - pos)
            drive(r, h, to.Magnitude > DUPE_STAND and to.Unit or nil)
            return
        elseif bear then
            chase_token(r, h, bear, not opts.plain, st.given_up, st.chase)
            return
        end
    end
    local petal = CONFIG.hop_mode ~= "sprout" and not SPROUT.blue() and SPROUT.petal_target(z, pos, st.petal_lock, st.petal_dir,
        pep and function(p) return SPROUT.petal_weight(SPROUT.petal_name(p.Color)) end or nil) or nil
    if petal then
        st.petal_lock = petal
        local to = flat(petal.Position - pos)
        local want = to.Magnitude > 0.5 and to.Unit or st.petal_dir
        if want then
            local blended = st.petal_dir and st.petal_dir:Lerp(want, 0.35) or want
            st.petal_dir = blended.Magnitude > 0.05 and blended.Unit or want
        end
        drive(r, h, st.petal_dir)
        return
    end
    st.petal_lock, st.petal_dir = nil, nil
    if opts.rbc and SPROUT.convert_on_target and (CONFIG.walk_targets and not SPROUT.blue()) then
        local now = os.clock()
        if st.stand and now > st.stand.expires + 0.8 then st.stand = nil end
        if not st.stand then
            local best, score = nil, -math.huge
            for _, t in pairs(tp_targets) do
                if now < t.expires - 0.3 and in_zone(z, t.pos, 2) then
                    local sc = (t.mark and 1000 or 0) + flat_dist(t.pos, pos)
                    if sc > score then best, score = t, sc end
                end
            end
            st.stand = best
        end
        if st.stand then
            local other, od = nil, math.huge
            if not SPROUT.tp_mark_mode() then
                for _, t in pairs(tp_targets) do
                    if t ~= st.stand and not t.touched and now <= t.expires and in_zone(z, t.pos, 2) then
                        local d = flat_dist(t.pos, pos)
                        if d > TP_INSIDE_RADIUS and d < od then other, od = t, d end
                    end
                end
            end
            local back = other and flat_dist(other.pos, st.stand.pos) / math.max(move_speed(h), 16) or 0
            if other and now + od / math.max(move_speed(h), 16) + back < st.stand.expires - 0.2 then
                local to = flat(other.pos - pos)
                drive(r, h, to.Magnitude > 0.1 and to.Unit or nil)
                return
            end
            local to = flat(st.stand.pos - pos)
            drive(r, h, to.Magnitude > 1.2 and to.Unit or nil)
            return
        end
    end
    local tp = (CONFIG.walk_targets and not SPROUT.blue()) and not scorching and next_tp_target(pos, {}) or nil
    while tp and flat_dist(tp.pos, pos) <= TP_INSIDE_RADIUS do
        tp.touched = true
        tp = next_tp_target(pos, {})
    end
    if tp and not in_zone(z, tp.pos, pep and -4 or 2) then tp = nil end
    if tp and opts.avoid_mobs and not clear_of_bosses(tp.pos) then tp = nil end
    if tp then
        local to = flat(tp.pos - pos)
        drive(r, h, to.Magnitude > 0.1 and to.Unit or nil)
        return
    end
    do
        local c = workspace:FindFirstChild("Collectibles")
        local best, bd = nil, math.huge
        for _, t in ipairs(c and c:GetChildren() or {}) do
            local id = t:IsA("BasePart") and SPROUT.icon_id(t)
            if id and SPROUT.new_bear_token(id) and not st.given_up[t] and in_zone(z, t.Position, 2) and clear_of_bosses(t.Position) then
                local dist = flat_dist(t.Position, pos)
                if dist < bd then best, bd = t, dist end
            end
        end
        if best then
            chase_token(r, h, best, not opts.plain, st.given_up, st.chase)
            return
        end
    end
    do
        local ad = SPROUT.aphid_drop and SPROUT.aphid_drop(z, pos, st.given_up)
        if ad then
            chase_token(r, h, ad, not opts.plain, st.given_up, st.chase)
            return
        end
    end
    if SPROUT.smiley_any() or SPROUT.dupes_out(z) then
        local bt
        if pep then
            local lk = st.bt_lock
            bt = lk and lk.part.Parent and os.clock() < lk.until_t and not skip_token(st.given_up, lk.part) and not taken(lk.part)
                and lk.part or SPROUT.buff_token(z, pos, st.given_up, 30)
            if not (lk and lk.part == bt) then st.bt_lock = bt and { part = bt, until_t = os.clock() + 2.5 } or nil end
        else
            bt = SPROUT.buff_token(z, pos, st.given_up)
        end
        if bt then
            chase_token(r, h, bt, not opts.plain, st.given_up, st.chase)
            return
        end
    end
    local dupe = SPROUT.dupe_target(z, pos, st, opts.avoid_mobs and clear_of_bosses or nil, rbc_haz)
    if dupe then
        local to = flat(dupe.Position - pos)
        drive(r, h, to.Magnitude > DUPE_STAND and to.Unit or nil)
        return
    end
    st.blue_keep = nil
    if SPROUT.blue() then
        st.popped = st.popped or setmetatable({}, { __mode = "k" })
        local function ok_spot(p) return in_zone(z, p, 2) and (not opts.avoid_mobs or clear_of_bosses(p))
            and (not rbc_haz or penetration_at(p, rbc_haz, 2) == 0) end
        local tide = SPROUT.has_tide_popper()
        local g = tide and SPROUT.tide_geom(z, st, pos) or nil
        local function home(p) return not g or g.u(p) >= 0.3 end
        local popstar = SPROUT.buff_left("Pop Star Aura") > 0
        local surge = tide and SPROUT.buff_left("Tidal Surge") > 0
        local balloons = SPROUT.own_field_balloons(z)
        if g then
            SPROUT.swing = true
            local aim, ascore = nil, 0
            local cos50 = math.cos(math.rad(50))
            local function in_cone(p)
                if g.u(p) >= 0.3 then return false end
                local to = flat(p - pos)
                return to.Magnitude > 4 and to.Unit:Dot(g.face) >= cos50
            end
            local particles = workspace:FindFirstChild("Particles")
            for _, c in ipairs(particles and particles:GetChildren() or {}) do
                if c.Name == "Bubble" and c:IsA("BasePart") and in_zone(z, c.Position, 0) and in_cone(c.Position) then
                    local sc = ((surge and SPROUT.is_gold_bubble(c)) and 100 or 1) + flat_dist(c.Position, pos) * 0.001
                    if sc > ascore then aim, ascore = c.Position, sc end
                end
            end
            if surge then
                for _, b in ipairs(balloons) do
                    if in_cone(b.Position) then
                        local sc = (SPROUT.is_gold_balloon(b) and 100 or 1) + flat_dist(b.Position, pos) * 0.001
                        if sc > ascore then aim, ascore = b.Position, sc end
                    end
                end
            end
            face_flame(r, h, aim or (pos + g.face * 40))
            if not home(pos) then
                local back = clamp_zone(z, pos + g.ax * ((0.65 - g.u(pos)) * g.half), 4)
                local to = flat(back - pos)
                if to.Magnitude > 1 then
                    drive(r, h, to.Unit, to.Magnitude)
                    return
                end
            end
        end
        local rt, rare_now = pick_token(z, pos, 25, st.given_up, nil, opts.plain, nil)
        if not (rt and rare_now) then
            local bpos
            if g then
                local bd = math.huge
                for _, b in ipairs(balloons) do
                    local d = flat_dist(b.Position, pos)
                    if g.u(b.Position) >= 0.3 and d < bd then bpos, bd = b.Position, d end
                end
            else
                local balloon = SPROUT.own_field_balloon(z, pos)
                bpos = balloon and balloon.Position
            end
            local stay = SPROUT.BALLOON_STAY
            local function allowed(p) return home(p) end
            local function under(p)
                for _, b in ipairs(balloons) do
                    if flat_dist(p, b.Position) <= stay then return 1.35 end
                end
                return 1
            end
            local best, bs, binfo = nil, 0, nil
            local col = workspace:FindFirstChild("Collectibles")
            for _, c in ipairs(col and col:GetChildren() or {}) do
                local info = c:IsA("BasePart") and SPROUT.BLUE_TOKENS[SPROUT.icon_id(c) or ""]
                if info and not skip_token(st.given_up, c) and not taken(c) and ok_spot(c.Position) then
                    local d = flat_dist(c.Position, pos)
                    local v = SPROUT.blue_token_value(info)
                    if d <= 45 and allowed(c.Position) then
                        local sc = v / (d + 10) * under(c.Position)
                        if sc > bs then best, bs, binfo = c, sc, info end
                    end
                end
            end
            st.bub_born = st.bub_born or setmetatable({}, { __mode = "k" })
            local spd = math.max(CONFIG.walkspeed_enabled and CONFIG.walk_speed or 16, 16)
            local now = os.clock()
            local particles = workspace:FindFirstChild("Particles")
            local bubbles = {}
            for _, c in ipairs(particles and particles:GetChildren() or {}) do
                if c.Name == "Bubble" and c:IsA("BasePart") and not st.popped[c] and ok_spot(c.Position) then
                    local born = st.bub_born[c]
                    if not born then born = now st.bub_born[c] = now end
                    local d = flat_dist(c.Position, pos)
                    local spare = (5 - (now - born)) - d / spd
                    if d <= 5 then
                        st.popped[c] = true
                    elseif spare > 0.15 and allowed(c.Position) then
                        table.insert(bubbles, { part = c, d = spare < 1.5 and d * 0.7 or d })
                    end
                end
            end
            local boosted = SPROUT.buff_left("Blue Boost") > 0 or SPROUT.buff_left("Blue Bomb Sync") > 0
            local unit = popstar and (boosted and 4.5 or 3) or 0.6
            local function bw(c) return (popstar and SPROUT.is_gold_bubble(c)) and 1.5 or 1 end
            local bub, us = nil, 0
            for i, b in ipairs(bubbles) do
                local cp = b.part.Position
                local n = bw(b.part)
                for j, o in ipairs(bubbles) do
                    if j ~= i and flat_dist(o.part.Position, cp) <= 7 then n += bw(o.part) end
                end
                local sc = unit * math.min(n, 6) / (b.d + 6) * under(cp)
                if sc > us then bub, us = b.part, sc end
            end
            if best and bs >= us then
                if st.boost ~= best then
                    st.boost = best
                end
                chase_token(r, h, best, false, st.given_up, st.chase)
                return
            end
            if bub then
                local to = flat(bub.Position - pos)
                drive(r, h, to.Magnitude > 0.5 and to.Unit or nil, to.Magnitude)
                return
            end
            if g then
                st.blue_keep = function(p) return g.u(p) >= 0.3 end
                local t2 = pick_token(z, pos, 25, st.given_up, nil, opts.plain, st.blue_keep)
                if not t2 and bpos and in_zone(z, bpos, 2) then
                    local spot = st.tide_spot
                    if not spot or flat_dist(spot, pos) < 3 or flat_dist(spot, bpos) > 16 then
                        for _ = 1, 10 do
                            local a = math.random() * math.pi * 2
                            spot = clamp_zone(z, bpos + Vector3.new(math.cos(a), 0, math.sin(a)) * (6 + math.random() * 8), 5)
                            if flat_dist(spot, pos) >= 10 and g.u(spot) >= 0.3 then break end
                        end
                        st.tide_spot = Vector3.new(spot.X, pos.Y, spot.Z)
                    end
                    local to = flat(st.tide_spot - pos)
                    drive(r, h, to.Magnitude > 0.5 and to.Unit or nil, to.Magnitude)
                    return
                end
                if not t2 then
                    local spot = st.tide_spot
                    if not spot or flat_dist(spot, pos) < 4 then
                        local lat = Vector3.new(-g.ax.Z, 0, g.ax.X)
                        local sz = z.Size
                        local width = math.min(sz.X, sz.Z) / 2
                        spot = clamp_zone(z, g.c + g.ax * (g.half * (0.4 + math.random() * 0.45))
                            + lat * ((math.random() * 2 - 1) * width * 0.8), 5)
                        spot = Vector3.new(spot.X, pos.Y, spot.Z)
                        st.tide_spot = spot
                    end
                    local to = flat(spot - pos)
                    drive(r, h, to.Magnitude > 0.5 and to.Unit or nil, to.Magnitude)
                    return
                end
            elseif bpos and not pick_token(z, pos, 25, st.given_up, nil, opts.plain, nil) then
                local to = flat(bpos - pos)
                if to.Magnitude > 8 and in_zone(z, bpos, 2) then
                    drive(r, h, to.Unit, to.Magnitude)
                    return
                end
            end
        end
    end
    local t, is_rare = pick_token(z, pos, pep and 45 or 25, st.given_up, nil, opts.plain, (not pep and marks and marks.inside) or st.blue_keep or nil, head)
    if t then
        chase_token(r, h, t, is_rare and not opts.plain, st.given_up, st.chase)
        return
    end
    if dark_flame and not SPROUT.precision_needs_work() then
        local dir = SPROUT.flame_run_dir(z, pos, st, rbc_haz, DARK_FLAME_RANGE, opts.avoid_mobs and clear_of_bosses or nil, head)
        if dir then
            drive(r, h, dir)
            return
        end
    end
    if marks and not opts.rbc and not pep then
        local c = marks.home.pos
        local off = flat(pos - c)
        local goal
        if off.Magnitude > 9 then
            goal = Vector3.new(c.X, pos.Y, c.Z)
        else
            if not st.mark_goal or flat_dist(st.mark_goal, pos) < 2 or os.clock() > (st.mark_goal_until or 0) then
                local a = (off.Magnitude > 0.5 and math.atan2(off.Z, off.X) or math.random() * 6.28) + math.pi + (math.random() - 0.5) * 1.2
                st.mark_goal = Vector3.new(c.X + math.cos(a) * 7, pos.Y, c.Z + math.sin(a) * 7)
                st.mark_goal_until = os.clock() + 2
            end
            goal = st.mark_goal
        end
        local safe = (not opts.avoid_mobs or clear_of_bosses(goal)) and (not rbc_haz or penetration_at(goal, rbc_haz, 2) == 0)
        if safe then
            local to = flat(goal - pos)
            drive(r, h, to.Magnitude > 0.5 and to.Unit or nil, to.Magnitude)
            return
        end
    end
    local blocked = rbc_haz and st.wander and penetration_at(st.wander, rbc_haz, 2) > 0
    local bloom, bloom_col = nil, nil
    if pep then bloom, bloom_col = SPROUT.best_bloom(z, pos) elseif CONFIG.hop_mode ~= "sprout" then bloom = SPROUT.bloom_in(z) end
    local red_bloom = false
    if pep and bloom_col == "Red" then
        local rn, rl = SPROUT.petal_stack("Red")
        red_bloom = rn < 100 or rl < 4
    end
    if bloom then
        local far_t, far_rare = pick_token(z, pos, nil, st.given_up, nil, opts.plain, nil, head)
        if far_t then
            chase_token(r, h, far_t, far_rare and not opts.plain, st.given_up, st.chase)
            return
        end
    end
    if opts.lap ~= false then
        local hx, hz = math.max(4, z.Size.X / 2 * 0.7), math.max(4, z.Size.Z / 2 * 0.7)
        local min_len = opts.lap_min or 12
        if not st.wander or flat_dist(st.wander, pos) < 3 or os.clock() > (st.wander_until or 0) or (blocked and not st.wander_forced) then
            local best, best_bad = nil, math.huge
            local via = bloom and not SPROUT.precision_needs_work() and (st.cloud_run or red_bloom)
            for _ = 1, 20 do
                local w = z.CFrame:PointToWorldSpace(Vector3.new((math.random() * 2 - 1) * hx, 0, (math.random() * 2 - 1) * hz))
                local thru = false
                local function past(c, d) return c + flat(c - pos).Unit * math.max(8, 25 - flat_dist(c, pos)) * (1 + math.random() * 0.4) end
                if pep and st.soon_mid and flat_dist(st.soon_mid, pos) >= 12 then
                    local m = Vector3.new(st.soon_mid.X, z.Position.Y, st.soon_mid.Z)
                    local u = flat(m - pos).Unit
                    w = clamp_zone(z, past(m) + Vector3.new(-u.Z, 0, u.X) * ((math.random() - 0.5) * 10), 5)
                    thru = true
                elseif cloud and st.cloud_run then
                    local a, d = math.random() * math.pi * 2, math.random() * math.max(2, cloud.r - 2)
                    w = clamp_zone(z, Vector3.new(cloud.pos.X + math.cos(a) * d, z.Position.Y, cloud.pos.Z + math.sin(a) * d), 5)
                elseif pep and red_bloom then
                    local a, d = math.random() * math.pi * 2, 4 + math.random() * 12
                    w = clamp_zone(z, Vector3.new(bloom.X + math.cos(a) * d, z.Position.Y, bloom.Z + math.sin(a) * d), 5)
                elseif via and pep then
                elseif via then
                    local through = flat(bloom - pos)
                    local u = through.Magnitude > 1 and through.Unit or Vector3.new(1, 0, 0)
                    w = clamp_zone(z, Vector3.new(bloom.X, z.Position.Y, bloom.Z) + u * (8 + math.random() * 6)
                        + Vector3.new(-u.Z, 0, u.X) * ((math.random() - 0.5) * 6), 5)
                end
                local spot = Vector3.new(w.X, z.Position.Y + 3, w.Z)
                local bad = math.max(0, min_len - flat_dist(spot, pos)) * 0.01
                if (cloud and st.cloud_run) or (via and not pep) or (thru and flat_dist(spot, pos) >= 10) then bad = 0 end
                if opts.avoid_mobs then
                    for _, b in ipairs(bosses_now()) do bad = math.max(bad, b.r + BOSS_SAFE_MARGIN - flat_dist(b.pos, spot)) end
                end
                if rbc_haz then bad += penetration_at(spot, rbc_haz, 2) * 10 end
                local turn = 0
                if pep and head and not thru and flat_dist(spot, pos) > 1 then
                    turn = (1 - head:Dot(flat(spot - pos).Unit)) * 0.3 + math.max(0, min_len - flat_dist(spot, pos)) * 0.02
                end
                if bad + turn < best_bad then best, best_bad = spot, bad + turn end
                if bad <= 0 and (not pep or thru or not head) then break end
            end
            st.cloud_run = not st.cloud_run
            st.wander = best
            st.wander_forced = best_bad >= 1
            st.wander_until = os.clock() + 5
        end
        local to = flat(st.wander - pos)
        drive(r, h, to.Magnitude > 0.5 and to.Unit or nil, to.Magnitude)
        return
    end
    if not st.wander or os.clock() > (st.wander_until or 0) or flat_dist(st.wander, pos) < 2 or (blocked and not st.wander_forced) then
        local best, best_bad = nil, math.huge
        for _ = 1, 12 do
            local a, d = math.random() * math.pi * 2, 4 + math.random() * math.max(1, radius - 4)
            local cand = clamp_zone(z, center + Vector3.new(math.cos(a), 0, math.sin(a)) * d, 4)
            local bad = 0
            if opts.avoid_mobs then
                for _, b in ipairs(bosses_now()) do bad = math.max(bad, b.r + BOSS_SAFE_MARGIN - flat_dist(b.pos, cand)) end
            end
            if rbc_haz then bad += penetration_at(cand, rbc_haz, 2) * 10 end
            if bad < best_bad then best, best_bad = cand, bad end
            if bad <= 0 then break end
        end
        st.wander = best
        st.wander_forced = best_bad > 0
        st.wander_until = os.clock() + 3
    end
    local to = flat(st.wander - pos)
    drive(r, h, to.Magnitude > 0.5 and to.Unit or nil, to.Magnitude)
end)

SPROUT.farm_tick = LPH_NO_VIRTUALIZE(function(z, center, st, opts)
    local mondo = not opts.rbc and opts.avoid_mobs and opts.steer_mondo and (SPROUT.mondo_here() or SPROUT.boss_in_field(z))
    local field_mobs = {}
    if opts.steer_mobs and opts.avoid_mobs then
        for _, m in ipairs(live_monsters()) do
            if not boss_reach(m.name) and in_zone(z, m.pos, -12) then table.insert(field_mobs, { pos = m.pos, r = 13, w = 2 }) end
        end
    end
    if not opts.rbc and not mondo and #field_mobs == 0 then
        st.steer_dir = nil
        farm_tick_body(z, center, st, opts, nil)
        return
    end
    local _, r0 = get_char()
    local haz = (opts.rbc and r0) and SPROUT.rbc_ground_hazards(r0.Position) or {}
    if opts.avoid_mobs then
        for _, b in ipairs(bosses_now()) do table.insert(haz, { pos = b.pos, r = b.r, w = 3 }) end
    end
    for _, m in ipairs(field_mobs) do table.insert(haz, m) end
    local inside = function(p, m) return in_zone(z, p, m) end
    drive_steer = function(r, dir)
        local v = r.AssemblyLinearVelocity
        local cur = Vector3.new(v.X, 0, v.Z)
        cur = cur.Magnitude > 3 and cur.Unit or nil
        local out = SPROUT.steer_around(r.Position, dir, haz, cur, inside)
        if not opts.rbc then
            local prev = st.steer_dir
            if out and prev then
                local b = prev:Lerp(out, 0.3)
                if b.Magnitude > 0.2 then out = b.Unit end
            end
            st.steer_dir = out
        end
        return out
    end
    local ok = pcall(farm_tick_body, z, center, st, opts, haz)
    drive_steer = nil
    if not ok then
        local _, r, h = get_char()
        if r then drive(r, h, nil) end
    end
end)

SPROUT.drop_tracker = function(z, sprout_pos, stype)
    local tr = { parts = {}, open = true }
    local seen, order, gone, ids = {}, {}, {}, {}
    local popped_at, last_take = nil, nil
    local folder = workspace:FindFirstChild("Collectibles")
    local events = ReplicatedStorage:FindFirstChild("Events")
    local ev = events and events:FindFirstChild("CollectibleEvent")
    local conn
    local function remember(id, info)
        if seen[id] then return end
        seen[id] = info
        table.insert(order, id)
        if #order > 400 then
            local old = table.remove(order, 1)
            if not ids[old] then seen[old] = nil end
        end
    end
    local function part_for(info)
        if info.part and info.part.Parent then return info.part end
        if not folder then return nil end
        for _, c in ipairs(folder:GetChildren()) do
            if c:IsA("BasePart") and (c.Position - info.pos).Magnitude < 0.25 then
                local d = c:FindFirstChild("FrontDecal")
                if d and d.Texture == info.icon then info.part = c return c end
            end
        end
        return nil
    end
    if ev then
        conn = ev.OnClientEvent:Connect(function(kind, data)
            if kind == "Spawn" and type(data) == "table" and data.ID ~= nil and typeof(data.Pos) == "Vector3" then
                local keys = {}
                for k in pairs(data) do keys[#keys + 1] = tostring(k) end
                table.sort(keys)
                remember(data.ID, { pos = data.Pos, icon = tostring(data.Icon), color = data.Color, at = os.clock(), keys = table.concat(keys, ","),
                    dur = tonumber(data.Dur), spawn = tonumber(data.SpawnTime) })
            elseif kind == "Collect" and type(data) == "table" and data.ID ~= nil then
                gone[data.ID] = "collected"
            elseif kind == "Destroy" and data ~= nil then
                gone[data] = "expired"
            end
        end)
    elseif folder then
        conn = folder.ChildAdded:Connect(function(t)
            if not t:IsA("BasePart") then return end
            local d = t:FindFirstChild("FrontDecal")
            remember(t, { pos = t.Position, icon = d and d.Texture or "", color = t.Color, at = os.clock(), part = t, keys = "no event" })
        end)
    end
    local function sweep()
        for id, info in pairs(seen) do
            if not info.judged and info.at >= popped_at - 1 then
                local p = part_for(info)
                if p then
                    info.judged = true
                    if not in_zone(z, info.pos, -6) then info.why = "outside field"
                    elseif not is_item_token(p) then info.why = "not a drop"
                    else
                        info.why = "drop"
                        ids[id] = info
                        tr.parts[p] = true
                        if info.dur and info.spawn then SPROUT.drop_expire[p] = info.spawn + info.dur end
                        if token_class(p) ~= "skip" then last_take = info.at end
                    end
                elseif gone[id] or os.clock() - info.at > 1 then
                    info.judged, info.why = true, gone[id] and "gone before seen" or "no part"
                end
            end
        end
        for id, info in pairs(ids) do
            if not info.result and (gone[id] or not (info.part and info.part.Parent)) then
                if info.part then tr.parts[info.part] = nil end
                info.result = gone[id] or "removed"
            end
        end
    end
    tr.popped = function()
        popped_at = os.clock()
        local max_window = (SPROUT_RANK[stype] or 3) >= 4 and DROP_WINDOW_MAX or 13
        if stype == "Rare" then
            max_window = 9
            tr.hard = 11.5
        end
        task.spawn(function()
            while alive() and conn do
                sweep()
                local closes = math.min(popped_at + max_window,
                    math.max(popped_at + DROP_WINDOW_MIN, (last_take or popped_at) + DROP_QUIET))
                if not tr.open or os.clock() > closes then break end
                task.wait(0.05)
            end
            tr.open = false
            while alive() and conn do sweep() task.wait(0.1) end
        end)
    end
    tr.collected = function()
        local out = {}
        for id, info in pairs(ids) do
            if (gone[id] or info.result) == "collected" then
                local icon = info.icon:match("(%d+)%s*$")
                local item = icon and item_for(icon)
                local c = info.color
                local name = icon == HONEY_ICON and "Honey" or (item and item.name)
                    or (typeof(c) == "Color3" and math.abs(c.R - STICKER_COLOR.R) < 0.03 and math.abs(c.G - STICKER_COLOR.G) < 0.03
                        and math.abs(c.B - STICKER_COLOR.B) < 0.03 and "Sticker") or "Other token"
                out[name] = (out[name] or 0) + 1
            end
        end
        return out
    end
    tr.stop = function()
        tr.open = false
        if conn then conn:Disconnect() conn = nil end
    end
    tr.finish = function()
        tr.stop()
    end
    return tr
end

SPROUT.boss_steer = function(z)
    local haz = {}
    for _, b in ipairs(bosses_now()) do table.insert(haz, { pos = b.pos, r = b.r, w = 3 }) end
    local inside = function(p, m) return in_zone(z, p, m) end
    return function(r, dir)
        local v = r.AssemblyLinearVelocity
        local cur = Vector3.new(v.X, 0, v.Z)
        cur = cur.Magnitude > 3 and cur.Unit or nil
        return SPROUT.steer_around(r.Position, dir, haz, cur, inside)
    end
end

local function collect_drops(z, drops, win)
    set_status("Collecting Sprout Drops")
    SPROUT.turn_rate, SPROUT.turn_t = 14, nil
    SPROUT.turn_zone = z
    SPROUT.route_off = false
    local given_up, state = {}, {}
    local t0, idle_since = os.clock(), nil
    while alive() and XS.script_enabled and os.clock() - t0 < (win and win.hard or 45) do
        local _, r, h = get_char()
        if not r then break end
        if SPROUT.back_on_field(z, r, h) then state.target = nil end
        if not in_zone(z, r.Position, -8) then
            local to = flat(clamp_zone(z, r.Position, 6) - r.Position)
            drive(r, h, to.Magnitude > 0.5 and to.Unit or nil, to.Magnitude)
            state.target, state.commit, idle_since = nil, nil, nil
            task.wait()
            continue
        end
        local mob, is_boss = nil, false
        if CONFIG.sprout.avoid_mobs then mob, is_boss = mob_near(r.Position) end
        drive_steer = CONFIG.sprout.avoid_mobs and (SPROUT.mondo_here() or SPROUT.boss_in_field(z)) and SPROUT.boss_steer(z) or nil
        if drive_steer and is_boss then mob, is_boss = nil, false end
        local t, is_rare = nil, false
        if mob and not is_boss then
            local haz = {}
            for _, m in ipairs(live_monsters()) do
                if not boss_reach(m.name) and in_zone(z, m.pos, -12) then table.insert(haz, { pos = m.pos, r = 13, w = 2 }) end
            end
            for _, b in ipairs(bosses_now()) do table.insert(haz, { pos = b.pos, r = b.r, w = 3 }) end
            local inside = function(p, m) return in_zone(z, p, m) end
            drive_steer = function(root, dir)
                local v = root.AssemblyLinearVelocity
                local cur = Vector3.new(v.X, 0, v.Z)
                return SPROUT.steer_around(root.Position, dir, haz, cur.Magnitude > 3 and cur.Unit or nil, inside)
            end
            mob = nil
        end
        do
            t, is_rare = pick_token(z, r.Position, nil, given_up, drops)
            local c = state.commit
            local c_ex = c and not SPROUT.route_off and SPROUT.drop_expire[c]
            local c_doomed = c_ex and (c_ex - workspace:GetServerTimeNow())
                - flat_dist(c.Position, r.Position) / math.max(CONFIG.walkspeed_enabled and CONFIG.walk_speed or 16, 16) < 0.15
            if t and not is_rare and c and c ~= t and c.Parent and drops[c] and not taken(c) and not skip_token(given_up, c)
                and not c_doomed and flat_dist(t.Position, r.Position) >= flat_dist(c.Position, r.Position) * 0.6 then
                t = c
            end
            state.commit = t
        end
        if mob and is_boss then
            local to = flat(boss_escape_goal(z, r.Position) - r.Position)
            drive(r, h, to.Magnitude > 1 and to.Unit or nil)
            idle_since = nil
        elseif t then
            idle_since = nil
            SPROUT.chase_seen[t] = SPROUT.chase_seen[t] or (is_rare and "chased as rare" or "chased")
            chase_token(r, h, t, is_rare, given_up, state)
        else
            local landing, ld = nil, math.huge
            local now = os.clock()
            for d in pairs(drops) do
                local born = SPROUT.drop_born[d]
                if born and now - born < 0.8 and d.Parent and d:IsA("BasePart") and in_zone(z, d.Position, 0) then
                    local dd = flat_dist(d.Position, r.Position)
                    if dd < ld then landing, ld = d, dd end
                end
            end
            if landing and ld > 4 then
                drive(r, h, flat(landing.Position - r.Position).Unit, ld)
                idle_since = nil
            else
                local sx, sz, n = 0, 0, 0
                for d in pairs(drops) do
                    if d.Parent and d:IsA("BasePart") then sx, sz, n = sx + d.Position.X, sz + d.Position.Z, n + 1 end
                end
                local dir
                if n > 0 then
                    local mid = Vector3.new(sx / n, r.Position.Y, sz / n)
                    local off = flat(r.Position - mid)
                    if off.Magnitude < 0.5 then off = Vector3.new(1, 0, 0) end
                    local u = off.Unit
                    local tang = Vector3.new(-u.Z, 0, u.X) * (state.roam_side or 1)
                    dir = (tang + u * math.clamp((10 - off.Magnitude) / 6, -1, 1)).Unit
                else
                    dir = state.roam_dir or flat(r.AssemblyLinearVelocity)
                    dir = dir.Magnitude > 0.05 and dir.Unit or Vector3.new(1, 0, 0)
                end
                if not in_zone(z, r.Position + dir * 15, 8) then
                    local back = flat(z.Position - r.Position)
                    if back.Magnitude > 0.5 then dir = back.Unit end
                    if os.clock() - (state.roam_flip or 0) > 1 then
                        state.roam_side, state.roam_flip = -(state.roam_side or 1), os.clock()
                    end
                end
                state.roam_dir = dir
                drive(r, h, dir, 6)
                idle_since = idle_since or os.clock()
            end
            if idle_since and os.clock() - idle_since > 0.3 and not (win and win.open) then break end
        end
        task.wait()
    end
    drive_steer = nil
    SPROUT.turn_rate, SPROUT.turn_zone = nil, nil
    local _, r, h = get_char()
    if r then drive(r, h, nil) end
end

SPROUT.sweep_planter_drops = function(drops, deadline, settle)
    settle = settle or 0.8
    local passes, state, born, settled = {}, {}, {}, {}
    while alive() and os.clock() < deadline and not busy_elsewhere() do
        local _, r, h = get_char()
        if not r then break end
        local best, bd, pending = nil, math.huge, false
        local now = os.clock()
        for t in pairs(drops) do
            local settling = false
            if t.Parent and t:IsA("BasePart") then
                if not born[t] then born[t] = now end
                if now - born[t] < settle then
                    settling, pending = true, true
                elseif not settled[t] then
                    settled[t] = true
                    token_spot[t] = t.Position
                end
            end
            if not settling and t.Parent and t:IsA("BasePart") and not taken(t) then
                local p = passes[t]
                if not p or p.n < PASS_TRIES then pending = true end
                if not skip_token(passes, t) then
                    local d = flat_dist(t.Position, r.Position)
                    if d < bd then best, bd = t, d end
                end
            end
        end
        if best then
            chase_token(r, h, best, false, passes, state)
        else
            drive(r, h, nil)
            if not pending then break end
        end
        task.wait()
    end
    local _, r, h = get_char()
    if r then drive(r, h, nil) end
end

local function farm_sprout(s)
    local part, z = s.part, s.zone
    local T = { start = os.clock(), join = os.clock() - joined_at, convert = 0 }
    while XS.preclaim_running and alive() and XS.script_enabled do task.wait() end
    if in_lair() then leave_gummy_lair() end
    if CONFIG.claim_hive_each_target and not find_own_hive() then
        set_status("Claiming Hive")
        claim_hive()
    end
    if not part.Parent or not alive() or not XS.script_enabled then return false end
    T.claimed = os.clock()

    local center = clamp_zone(z, part.Position, 5)
    set_status("Going to " .. s.type .. " Sprout")
    if not tween_to_position(center) then return false end
    T.arrived = os.clock()
    if CONFIG.sprout.place_sprinkler or SPROUT.blue() then place_sprinklers(z, center) end

    set_status("Farming " .. s.type .. " Sprout")
    SPROUT.swing = true
    local track = SPROUT.drop_tracker(z, part.Position, s.type)
    local st = {}
    drive_steer = nil
    local opts = { avoid_mobs = CONFIG.sprout.avoid_mobs, radius = WANDER_RADIUS, steer_mondo = true, lap = true, lap_min = 25,
        steer_mobs = true }
    local t0 = os.clock()
    while alive() and XS.script_enabled and part.Parent and not (XS.relay_hopping and XS.relay_committed) and os.clock() - t0 < (15 * 60) do
        local _, r, h = get_char()
        if not r then break end
        local p, cap = pollen_state()
        if cap > 0 and p >= cap * 0.98 then
            drive(r, h, nil)
            SPROUT.swing = false
            local converting = os.clock()
            if CONFIG.sprout.reset_convert then SPROUT.reset_empty() else convert_honey(part) end
            SPROUT.swing = true
            if not part.Parent then break end
            set_status("Farming " .. s.type .. " Sprout")
            tween_to_position(center)
            T.convert += os.clock() - converting
        else
            if z.Name == "Coconut Field" and coconut_crab_alive() then break end
            opts.avoid_mobs = CONFIG.sprout.avoid_mobs
            opts.steer_mobs = true
            SPROUT.farm_tick(z, center, st, opts)
        end
        task.wait()
    end
    SPROUT.swing = false
    local _, r, h = get_char()
    if part.Parent or not alive() or not XS.script_enabled then
        if r then drive(r, h, nil) end
        track.stop()
        return false
    end
    SPROUT.farm_rank = nil
    track.popped()
    T.popped = os.clock()
    collect_drops(z, track.parts, track)
    T.done = os.clock()
    track.finish()
    SPROUT.last_drops = track.collected()
    return true
end

local function report_sprout(s)
    local job = game.JobId
    local report = { kind = "report", jobId = job, placeId = place_id, level = s.rank, gifted = false,
        mode = "sprout", stype = s.type, from = local_player.Name }
    set_status("Reporting " .. s.type .. " Sprout")
    local t0 = os.clock()
    while alive() and cloud_url() and ws_lib() and not cloud.connected and os.clock() - t0 < 6 do task.wait(0.1) end
    if cloud.connected then
        for _ = 1, 4 do
            if not cloud_send(report) then break end
            local t1 = os.clock()
            while alive() and not cloud.report_ok[job] and cloud.connected and os.clock() - t1 < 1 do task.wait(0.05) end
            if cloud.report_ok[job] then
                set_status("Reported " .. s.type .. " Sprout")
                return
            end
        end
    end
    set_status("Couldn't report " .. s.type .. " Sprout (relay offline)")
end

SPROUT.run = function()
    set_status("Scanning Sprouts")
    local list = SPROUT.scan()
    pcall(SPROUT.friend_report_here)
    local done_here = SPROUT.hop_after_drops
    SPROUT.hop_after_drops = false
    if #list == 0 and done_here and alive() and XS.script_enabled then
        hop_server()
        return
    end
    if #list == 0 then
        set_status("Waiting")
        local deadline = os.clock() + CONFIG.hop_delay
        while alive() and XS.script_enabled and os.clock() < deadline do
            task.wait(0.1)
            list = SPROUT.scan()
            if #list > 0 then break end
        end
        if not alive() or not XS.script_enabled or CONFIG.hop_mode ~= "sprout" then return end
        if #list == 0 then
            pcall(SPROUT.friend_report_here)
            hop_server()
            return
        end
    end

    if CONFIG.relay_role == "alt" and relay_topic() then
        report_sprout(list[1])
        if alive() and XS.script_enabled then
            set_status("Hopping (scout)")
            hop_server()
        end
        return
    end
    if XS.relay_hopping then return end

    XS.engaging = true
    if not find_own_hive() then preclaim_hive() end
    local _, root = get_char()
    while alive() and XS.script_enabled and not root do task.wait(0.05) _, root = get_char() end
    local s = list[1]
    local shared = CONFIG.relay_role == "main" and CONFIG.multi_main and cloud.connected
        and cloud_send({ kind = "report", jobId = game.JobId, placeId = game.PlaceId, level = s.rank, gifted = false,
            mode = "sprout", stype = s.type })
    SPROUT.farm_rank = s.rank
    local ok, popped = pcall(farm_sprout, s)
    SPROUT.farm_rank = nil
    SPROUT.turn_rate, SPROUT.turn_zone = nil, nil
    if not ok and SPROUT.log_error then SPROUT.log_error("farm_sprout: " .. tostring(popped)) end
    SPROUT.swing = false
    if shared then cloud_send({ kind = "report_done", jobId = game.JobId }) end
    if ok and popped then
        SPROUT.hop_after_drops = true
        SPROUT.farmed += 1
        if SPROUT.farmed_label then SPROUT.farmed_label(SPROUT.farmed) end
        for _, n in pairs(SPROUT.last_drops or {}) do SPROUT.tokens += n end
        SPROUT.alltime += 1
        write_json(ALLTIME_FILE, { alltime_kills = XS.alltime_kills, alltime_sprouts = SPROUT.alltime })
        if SPROUT.alltime_label then SPROUT.alltime_label(SPROUT.alltime) end
        if SPROUT.webhook_sprout then SPROUT.webhook_sprout(s.type, s.zone and s.zone.Name, SPROUT.last_drops) end
        save_settings_now()
    end
    XS.engaging = false
    if alive() then set_status(XS.script_enabled and "Idle" or "Off") end
end
end)()

SPROUT.drop_sprinkler = function()
    local _, r, h = get_char()
    if not h then return false end
    local t0 = os.clock()
    while h.Parent and h.FloorMaterial == Enum.Material.Air and os.clock() - t0 < 3 do task.wait(0.05) end
    task.wait(0.15)
    local gadgets = workspace:FindFirstChild("Gadgets")
    for _ = 1, 2 do
        local placed = false
        local conn = gadgets and gadgets.ChildAdded:Connect(function() placed = true end)
        pcall(function() ReplicatedStorage.Events.PlayerActivesCommand:FireServer({ Name = "Sprinkler Builder" }) end)
        local t1 = os.clock()
        while not placed and os.clock() - t1 < 1.5 do task.wait(0.05) end
        if conn then conn:Disconnect() end
        if placed or not gadgets then return true end
        task.wait(0.5)
    end
    return false
end

do
    local ff = { anchor = nil, zone = nil, running = false }
    SPROUT.stop_field_fight = function()
        if ff.anchor then ff.anchor:Destroy() ff.anchor = nil end
        ff.zone = nil
        local t0 = os.clock()
        while ff.running and os.clock() - t0 < 5 do task.wait(0.05) end
        return not ff.running
    end
    SPROUT.STUMP_DISC = { center = Vector3.new(427, 93, -175), r = 63.5 }
    track(RunService.Heartbeat:Connect(LPH_NO_VIRTUALIZE(function()
        if os.clock() - (SPROUT.farm_tick_at or 0) > 0.5 or not alive() then return end
        local _, r = get_char()
        if not r then return end
        local dc, dr = SPROUT.STUMP_DISC.center, SPROUT.STUMP_DISC.r
        local pos, v = r.Position, r.AssemblyLinearVelocity
        if pos.Y < dc.Y - 3 or pos.Y > dc.Y + 25 then return end
        local off = Vector3.new(pos.X - dc.X, 0, pos.Z - dc.Z)
        local d = off.Magnitude
        if d < dr - 12 or d > dr + 8 or d < 0.01 then return end
        local out = off / d
        local vout = v.X * out.X + v.Z * out.Z
        local nv = v
        if vout > 0 then nv = nv - Vector3.new(out.X, 0, out.Z) * vout end
        if d > dr - 6 then nv = nv - Vector3.new(out.X, 0, out.Z) * 30 end
        if nv ~= v then r.AssemblyLinearVelocity = nv end
        if d > dr - 5 then r.CFrame = r.CFrame - Vector3.new(out.X, 0, out.Z) * (d - (dr - 5)) end
    end)))
    SPROUT.field_fight = function(z, keep_going, opts)
        opts = opts or {}
        local c = opts.center or z.Position
        if ff.running and ff.zone == z and ff.center == opts.center and ff.anchor and ff.anchor.Parent then return true end
        if not SPROUT.stop_field_fight() then return false end
        local a = Instance.new("Part")
        a.Name = "VBHFieldAnchor"
        a.Anchored, a.CanCollide, a.CanQuery, a.CanTouch = true, false, false, false
        a.Transparency = 1
        a.Size = Vector3.new(1, 1, 1)
        a.Position = Vector3.new(c.X, z.Position.Y + 3, c.Z)
        a.Parent = workspace
        ff.anchor, ff.zone, ff.center, ff.running = a, z, opts.center, true
        local guard
        if opts.disc then
            local dc, dr, EDGE, back_at = opts.disc.center, opts.disc.r, 12, 0
            guard = RunService.Heartbeat:Connect(LPH_NO_VIRTUALIZE(function()
                if ff.anchor ~= a or not alive() then return end
                local _, r = get_char()
                if not r then return end
                local pos, v = r.Position, r.AssemblyLinearVelocity
                if pos.Y < dc.Y - 6 then
                    if os.clock() - back_at > 3 then
                        back_at = os.clock()
                        task.spawn(function() pcall(tween_to_position, Vector3.new(c.X, dc.Y + 4, c.Z), true) end)
                    end
                    return
                end
                local off = Vector3.new(pos.X - dc.X, 0, pos.Z - dc.Z)
                local d = off.Magnitude
                if d < dr - EDGE or d < 0.01 then return end
                local out = off / d
                local vout = v.X * out.X + v.Z * out.Z
                local nv = v
                if vout > 0 then nv = nv - Vector3.new(out.X, 0, out.Z) * vout end
                if d > dr - 6 then nv = nv - Vector3.new(out.X, 0, out.Z) * 30 end
                if nv ~= v then r.AssemblyLinearVelocity = nv end
                if d > dr - 5 then r.CFrame = r.CFrame - Vector3.new(out.X, 0, out.Z) * (d - (dr - 5)) end
            end))
            track(guard)
        end
        task.spawn(function()
            while ff.anchor == a and a.Parent and alive() and keep_going() do
                SPROUT.swing = true
                pcall(ground_and_collect, {
                    model = a, root = a, hum = { Health = 1, MaxHealth = 1 }, level = 0, gifted = false,
                    keep = opts.keep or 14,
                    collect_tokens = true,
                    roam = true,
                    avoid_mobs = true,
                    field_farm = true,
                    keep_precision = SPROUT.rbc_keep_precision and SPROUT.rbc_keep_precision() or false,
                })
                task.wait(0.1)
            end
            a:Destroy()
            if guard then guard:Disconnect() end
            if ff.anchor == a then ff.anchor = nil ff.zone = nil end
            ff.running = false
        end)
        return true
    end
end

;(function()
    local token_spot, taken, skip_token, in_zone, clear_of_bosses =
        SPROUT.tok.spot, SPROUT.tok.taken, SPROUT.tok.skip, SPROUT.tok.in_zone, SPROUT.tok.clear
    local APHID_RADIUS = 35
    local deaths, born, settled, drops = {}, setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
    local chased = setmetatable({}, { __mode = "k" })
    local function claim(t)
        local b = born[t]
        if not b or not t.Parent or not t:IsA("BasePart") then return end
        for _, d in ipairs(deaths) do
            if not d.near[t] and b >= d.at - 1 and b <= d.at + 4 and flat_dist(t.Position, d.pos) <= APHID_RADIUS then
                d.near[t] = true
                if d.killed then drops[t] = true end
            end
        end
    end
    local function died(m, seen)
        if seen.done or not alive() then return end
        seen.done = true
        local ok, p = pcall(function()
            local root = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart or m:FindFirstChild("Torso")
            return root and root.Position or m:GetPivot().Position
        end)
        if not ok or not p then return end
        local now = os.clock()
        for i = #deaths, 1, -1 do
            if now - deaths[i].at > 10 then table.remove(deaths, i) end
        end
        local hum = m:FindFirstChildOfClass("Humanoid")
        local me = local_player.Character and local_player.Character:FindFirstChild("HumanoidRootPart")
        local d = { pos = p, at = now, killed = not hum or hum.Health <= 0, near = {}, name = m.Name,
            away = me and math.floor(flat_dist(me.Position, p)) or -1 }
        table.insert(deaths, d)
        for t in pairs(born) do claim(t) end
    end
    local function watch(m)
        if not m:IsA("Model") or not m.Name:find("Aphid", 1, true) then return end
        local seen = {}
        m.AncestryChanged:Connect(function(_, parent)
            if not parent then died(m, seen) end
        end)
        task.spawn(function()
            local hum = m:FindFirstChildOfClass("Humanoid") or m:WaitForChild("Humanoid", 10)
            if hum and hum:IsA("Humanoid") then
                if hum.Health <= 0 then died(m, seen) return end
                hum.Died:Connect(function() died(m, seen) end)
            end
        end)
    end
    task.spawn(function()
        local col = workspace:WaitForChild("Collectibles", 60)
        if not col or not alive() then return end
        track(col.ChildAdded:Connect(function(t)
            if not CONFIG.aphid_loot then return end
            born[t] = os.clock()
            claim(t)
        end))
    end)
    task.spawn(function()
        local mons = workspace:WaitForChild("Monsters", 60)
        if not mons or not alive() then return end
        for _, m in ipairs(mons:GetChildren()) do watch(m) end
        track(mons.ChildAdded:Connect(watch))
    end)
    SPROUT.aphid_drop = function(z, pos, given_up)
        if not CONFIG.aphid_loot or not next(drops) then return nil end
        local now, best, bd = os.clock(), nil, math.huge
        for t in pairs(drops) do
            if not t.Parent then
                drops[t] = nil
            elseif now - (born[t] or 0) >= 0.8 then
                if not settled[t] then
                    settled[t] = true
                    token_spot[t] = t.Position
                end
                if not skip_token(given_up, t) and not taken(t) and in_zone(z, t.Position, 2) and clear_of_bosses(t.Position) then
                    local d = flat_dist(t.Position, pos)
                    if d < bd then best, bd = t, d end
                end
            end
        end
        if best then chased[best] = true end
        return best
    end
end)()
