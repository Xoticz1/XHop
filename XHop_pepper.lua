local XS = ... or (getgenv and getgenv().XHOP_XS)
if not XS or XS.API ~= 1 then error("XHop piece pepper doesn't match this XHop version -- upload both") end
if not LPH_OBFUSCATED then LPH_NO_VIRTUALIZE = function(f) return f end end
local I = XS.imp
local TeleportService = I.TeleportService
local ReplicatedStorage = I.ReplicatedStorage
local require = I.require
local local_player = I.local_player
local place_id = I.place_id
local user_id = I.user_id
local CONFIG = I.CONFIG
local SPROUT = I.SPROUT
local alive = I.alive
local track = I.track
local read_json = I.read_json
local write_json = I.write_json
local get_char = I.get_char
local set_status = I.set_status
local flat = I.flat
local flat_dist = I.flat_dist
local tween_to_position = I.tween_to_position
local find_own_hive = I.find_own_hive
local hive_circle = I.hive_circle
local claim_hive = I.claim_hive
local roster = I.roster
local cloud = I.cloud
local wait_min_server_time = I.wait_min_server_time
local in_lair = I.in_lair
local leave_gummy_lair = I.leave_gummy_lair

;(function()
local PEPPER_FIELD_ZONE = { ["Pine Tree"] = "Pine Tree Forest", Pineapple = "Pineapple Patch", Pumpkin = "Pumpkin Patch",
    Pepper = "Pepper Patch" }
local WANDER_RADIUS = 14

local last_follow = 0
local wander, wander_until = nil, 0
local sprinkled = nil
track(local_player.CharacterAdded:Connect(function() sprinkled = nil end))
SPROUT.forget_pepper_sprinkler = function() sprinkled = nil end
local win, win_next = nil, 0

local function field_zone()
    local short = CONFIG.pepper.field or "Pepper"
    local zones = workspace:FindFirstChild("FlowerZones")
    return zones and zones:FindFirstChild(PEPPER_FIELD_ZONE[short] or (short .. " Field"))
end

local function in_field(z, p, margin)
    local rel = z.CFrame:PointToObjectSpace(p)
    return math.abs(rel.X) <= z.Size.X / 2 - margin and math.abs(rel.Z) <= z.Size.Z / 2 - margin
end

local function clamp_field(z, p, margin)
    local rel = z.CFrame:PointToObjectSpace(p)
    local hx, hz = math.max(0, z.Size.X / 2 - margin), math.max(0, z.Size.Z / 2 - margin)
    local w = z.CFrame:PointToWorldSpace(Vector3.new(math.clamp(rel.X, -hx, hx), 0, math.clamp(rel.Z, -hz, hz)))
    return Vector3.new(w.X, z.Position.Y + 3, w.Z)
end

local function owned(item_key)
    local ok, n = pcall(function() return require(ReplicatedStorage.ClientStatCache):Get().Eggs[item_key] end)
    return (ok and tonumber(n)) or 0
end

local function use_item(display_name)
    pcall(function() ReplicatedStorage.Events.PlayerActivesCommand:FireServer({ Name = display_name }) end)
end

local p_used, p_star_was, p_boost_wait, p_pend, p_after, p_used_os, p_toy_retry = {}, nil, 0, nil, nil, {}, {}
SPROUT.pepper_boost_info = function(z)
    local fn, fl, fstart = 0, 0, 0
    pcall(function()
        local BT = require(ReplicatedStorage.Gui.TileDisplay.BuffTile)
        local fb = z.Name .. " Boost"
        local start, c = BT.GetBuffInfo(fb)
        local tile = BT.GetBuffTile(fb)
        if start and tile and tile.TimerDur then
            fl = tile.TimerDur - (require(ReplicatedStorage.OsTime)() - start)
            if fl > 0 then fn, fstart = tonumber(c) or 1, tonumber(start) or 0 else fl = 0 end
        end
    end)
    return fn, fl, fstart
end
SPROUT.pepper_boost_hold = function(z)
    local P = CONFIG.pepper
    local gl = P.boosts and P.boosts.Glitter
    if not (z and P.auto_boosts and not P.practice and type(gl) == "table" and gl.use) then return false end
    local fn, fl = SPROUT.pepper_boost_info(z)
    return fn > 0 and fl < 150
end
SPROUT.pepper_items = function(z)
    local P = CONFIG.pepper
    if not (P.auto_materials or P.auto_boosts) or not z then return end
    local ok_s, s = pcall(function() return require(ReplicatedStorage.ClientStatCache):Get() end)
    if not ok_s or type(s) ~= "table" then return end
    local now = os.clock()
    local function have(name)
        local n = tonumber(s.Eggs and s.Eggs[(name:gsub(" ", ""))])
        return n == nil or n > 0
    end
    local OsNow = require(ReplicatedStorage.OsTime)()
    local function cd_left(name)
        local ok, left = pcall(function()
            local ET = require(ReplicatedStorage.EggTypes)
            local def = (ET.Get and ET.Get(name)) or ET[name]
            local cd = tonumber(def and def.UseCooldown) or 0
            local last = tonumber(s.PlayerActiveTimes and s.PlayerActiveTimes[name]) or 0
            last = math.max(last, p_used_os[name] or 0)
            return cd - (OsNow - last)
        end)
        return ok and tonumber(left) or 0
    end
    local function fire(name, why)
        p_used[name] = now
        if not P.practice then p_used_os[name] = OsNow end
        if P.practice then
            set_status("Practice: would use " .. name)
        else
            use_item(name)
        end
    end
    local function seen_buff(name)
        if p_used[name] then return end
        local left = SPROUT.buff_left(name)
        if left > 0 then
            local dur = left
            pcall(function() dur = require(ReplicatedStorage.Gui.TileDisplay.BuffTile).GetBuffTile(name).TimerDur or left end)
            p_used[name] = now - math.max(0, dur - left)
        end
    end
    local fb = z.Name .. " Boost"
    local fn, fl, fstart = 0, 0, 0
    if P.auto_boosts then
        fn, fl, fstart = SPROUT.pepper_boost_info(z)
        if p_pend then
            if fn > p_pend.n or fstart > (p_pend.start or 0) + 0.5 then
                if p_pend.src then
                    SPROUT.pep_last_src = p_pend.src
                    pcall(writefile, "vbhgr_pepper_lastsrc_" .. user_id .. ".txt", p_pend.src)
                end
                p_boost_wait = now
                p_pend = nil
            elseif now - p_pend.at >= (p_pend.wait or 5) then
                p_boost_wait = now
                p_pend = nil
            end
        end
    end
    if P.auto_boosts and not p_after and not SPROUT.pep_after_checked then
        SPROUT.pep_after_checked = true
        local saved = read_json("vbhgr_pepper_after_" .. user_id .. ".json")
        if type(saved) == "table" and tonumber(saved.wall) and os.time() - saved.wall < 600 then
            p_after = { at = now - (os.time() - saved.wall), goal = tonumber(saved.goal) or 4, base = tonumber(saved.base),
                need = tonumber(saved.need), rolls = tonumber(saved.rolls) or 0 }
        else
            local gt
            pcall(function() gt = tonumber(require(ReplicatedStorage.ClientStatCache):Get().PlayerActiveTimes.Glitter) end)
            local ok_l, l = pcall(readfile, "vbhgr_pepper_lastsrc_" .. user_id .. ".txt")
            local was_dice = ok_l and type(l) == "string" and l:find("Dice", 1, true) ~= nil
            if gt and os.time() - gt < 600 and fn > 0 and fn < 4 and not was_dice then
                p_after = { at = now - (os.time() - gt), goal = math.min(4, fn + 1) }
            end
        end
    end
    if SPROUT.pep_x4 == nil then
        local ok_x, x = pcall(readfile, "vbhgr_pepper_x4_" .. user_id .. ".txt")
        SPROUT.pep_x4 = ok_x and x == "1"
    end
    if P.auto_boosts and fn >= 4 and not SPROUT.pep_x4 then
        SPROUT.pep_x4 = true
        pcall(writefile, "vbhgr_pepper_x4_" .. user_id .. ".txt", "1")
    elseif P.auto_boosts and fn <= 2 and SPROUT.pep_x4 then
        SPROUT.pep_x4 = false
        pcall(writefile, "vbhgr_pepper_x4_" .. user_id .. ".txt", "0")
    end
    if fn >= 4 then SPROUT.pep_rebuild_rolls = 0 end
    local stacks_now = tonumber(s.Totals and s.Totals[z.Name .. " Boost BuffStacks"])
    if p_after and p_after.base and stacks_now and stacks_now - p_after.base >= (p_after.need or 2) then
        p_after = nil
        pcall(delfile, "vbhgr_pepper_after_" .. user_id .. ".json")
    end
    if p_after and (p_after.rolls or 0) >= 40 then
        p_after = nil
        pcall(delfile, "vbhgr_pepper_after_" .. user_id .. ".json")
    end
    if p_after and fn >= p_after.goal then p_after = nil pcall(delfile, "vbhgr_pepper_after_" .. user_id .. ".json") end
    if p_after and now - p_after.at > 600 then p_after = nil pcall(delfile, "vbhgr_pepper_after_" .. user_id .. ".json") end
    local function machine_ready(m)
        local name, c, kind = m[1], P.boosts[m[1]], m[4]
        if not (P.auto_boosts and (kind == "toy" or kind == "sticker" or kind == "shrine") and type(c) == "table" and c.use
            and now >= (p_toy_retry[name] or 0)) then return nil end
        local every = (tonumber(c.every) or m[2]) * 60
        local toys = workspace:FindFirstChild("Toys")
        if kind == "toy" then
            local toy = toys and toys:FindFirstChild(name)
            local cdv = toy and toy:FindFirstChild("Cooldown")
            local last = tonumber(s.ToyTimes and s.ToyTimes[name]) or 0
            local plat = toy and toy:FindFirstChild("Platform")
            if c.after_interval and plat and cdv and os.time() - last >= cdv.Value and now - (p_used[name] or -1e9) >= every then
                return plat, "off cooldown", last
            end
        elseif kind == "sticker" then
            local toy = toys and toys:FindFirstChild("Sticker Stack")
            local plat = toy and toy:FindFirstChild("Platform")
            local tickets = tonumber(s.Eggs and s.Eggs.Ticket) or 0
            local off = false
            pcall(function() off = require(ReplicatedStorage.StickerStack).IsOffCooldown(s) end)
            if plat and off and tickets >= 25 and SPROUT.buff_left("Sticker Stack") <= 0 and now - (p_used[name] or -1e9) > 30 then
                return plat, "its boost is off, " .. tickets .. " Tickets"
            end
        else
            local npc = workspace:FindFirstChild("NPCs") and workspace.NPCs:FindFirstChild("Wind Shrine")
            local plat = npc and npc:FindFirstChild("Platform")
            local item = c.item or "Purple Potion"
            local n = tonumber(s.Eggs and s.Eggs[(item:gsub(" ", ""))]) or 0
            local saved_last = SPROUT.shrine_last
            if saved_last == nil then
                local ok, t = pcall(readfile, "vbhgr_shrine_" .. user_id .. ".txt")
                saved_last = ok and tonumber(t) or 0
                SPROUT.shrine_last = saved_last
            end
            pcall(function()
                local g = tonumber(require(ReplicatedStorage.StatTools).GetLastCooldownTime(s, "WindShrine"))
                if g and g > saved_last then saved_last = g end
            end)
            local shrine_cd = tonumber(ReplicatedStorage:FindFirstChild("WindShrineCooldown") and ReplicatedStorage.WindShrineCooldown.Value) or 3600
            if c.after_interval and plat and (n >= (tonumber(c.amount) or 1) or P.practice) and now - (p_used[name] or -1e9) >= every
                and (P.practice or OsNow - saved_last >= shrine_cd) then
                return plat, "donating " .. (tonumber(c.amount) or 1) .. " " .. item
            end
        end
        return nil
    end
    local mdefs = {}
    for _, m in ipairs(SPROUT.PEPPER_BOOSTS) do mdefs[m[1]] = m end
    local function due(name)
        local m = mdefs[name]
        if m and m[4] then
            if SPROUT.precision_soon(15) then return nil end
            local plat, why, last = machine_ready(m)
            if plat then return { plat = plat, why = why, last = last, m = m } end
            return nil
        end
        if name == "Glitter" then
            local c = P.boosts.Glitter
            local every = (tonumber(c and c.every) or 15) * 60
            if P.auto_boosts and type(c) == "table" and c.use and c.after_interval and (have(name) or P.practice)
                and cd_left(name) <= 0 and now - (p_used[name] or -1e9) >= every then
                local bn, bl = SPROUT.pepper_boost_info(z)
                local tmod = os.time() % 3600
                local away = CONFIG.mondo_chick and tmod >= 3480 and tmod < 3540 and (3540 - tmod) + 300 or 0
                if bn >= 4 then
                    if bl <= 60 or bl < away then return {} end
                    return nil
                end
                return {}
            end
            return nil
        end
        if name == "Super Smoothie" then
            local c = P.materials["Super Smoothie"]
            local every = (tonumber(c and c.every) or 20) * 60
            if P.auto_materials and type(c) == "table" and c.use and c.after_interval and (have(name) or P.practice)
                and now - (p_used[name] or -1e9) >= every then return {} end
            return nil
        end
        return nil
    end
    SPROUT.pepper_first_due = function()
        for _, n in ipairs(SPROUT.PEPPER_ORDER) do
            if due(n) then return n end
        end
        return nil
    end
    local function trip(name, d)
        local c, kind, plat, why, last = P.boosts[name], d.m[4], d.plat, d.why, d.last
        p_used[name] = now
        set_status((P.practice and "Practice: going to " or "Using ") .. name)
        XS.planter_busy = true
        local done = false
        pcall(function()
            local half_up = math.abs(plat.CFrame.RightVector.Y) * plat.Size.X / 2 + math.abs(plat.CFrame.UpVector.Y) * plat.Size.Y / 2
                + math.abs(plat.CFrame.LookVector.Y) * plat.Size.Z / 2
            local stand = Vector3.new(plat.Position.X, plat.Position.Y + half_up + 3, plat.Position.Z)
            local arrived = tween_to_position(stand)
            if P.practice then
                local _, rr = get_char()
                local dd = rr and (rr.Position - stand).Magnitude or -1
                fire(name, (arrived and string.format("trip OK, %.0f studs from the spot, not used -- ", dd) or "trip FAILED, did not reach it -- ") .. why)
                if kind == "sticker" then p_used[name] = now + 600 end
                task.wait(0.5)
                done = true
                return
            end
            if not arrived then return end
            if kind == "toy" then
                local t0, fired = os.clock(), 0
                while os.clock() - t0 < 4 and XS.script_enabled do
                    local st2 = require(ReplicatedStorage.ClientStatCache):Get()
                    local now_last = tonumber(st2 and st2.ToyTimes and st2.ToyTimes[name])
                    if now_last and now_last ~= last then done = true return end
                    if os.clock() - fired >= 0.4 then
                        fired = os.clock()
                        ReplicatedStorage.Events.ToyEvent:FireServer(name)
                    end
                    task.wait(0.1)
                end
            elseif kind == "sticker" then
                local t_before = tonumber(s.Eggs and s.Eggs.Ticket) or 0
                task.spawn(function()
                    pcall(function() require(ReplicatedStorage.Events).ClientCall("StickerStackActivate", "Tickets") end)
                end)
                task.spawn(function()
                    task.wait(2)
                    local st2 = require(ReplicatedStorage.ClientStatCache):Get()
                    local t_after = tonumber(st2 and st2.Eggs and st2.Eggs.Ticket) or t_before
                    local took = t_before - t_after >= 25
                    if not took then
                        p_used[name] = nil
                        p_toy_retry[name] = os.clock() + 5
                    end
                end)
                task.wait(0.2)
                done = true
            else
                local item = c.item or "Purple Potion"
                local key = item:gsub(" ", "")
                local before = tonumber(s.Eggs and s.Eggs[key]) or 0
                local function game_last()
                    local ok, g = pcall(function()
                        return require(ReplicatedStorage.StatTools).GetLastCooldownTime(require(ReplicatedStorage.ClientStatCache):Get(), "WindShrine")
                    end)
                    return ok and tonumber(g) or 0
                end
                local last_before = game_last()
                local reply
                pcall(function() reply = require(ReplicatedStorage.Events).ClientCall("WindShrineDonation", key, tonumber(c.amount) or 1) end)
                task.wait(0.5)
                pcall(function() require(ReplicatedStorage.Events).ClientCall("WindShrineTrigger") end)
                task.wait(1)
                local st2 = require(ReplicatedStorage.ClientStatCache):Get()
                local after = tonumber(st2 and st2.Eggs and st2.Eggs[key]) or before
                done = game_last() > last_before + 0.5 or after < before
                if done then
                    SPROUT.shrine_last = math.max(os.time(), game_last())
                    pcall(writefile, "vbhgr_shrine_" .. user_id .. ".txt", tostring(SPROUT.shrine_last))
                end
                local txt = type(reply) == "table" and table.concat(reply, " ") or tostring(reply)
                local got = 0
                if done then
                    set_status("Collecting the Wind Shrine's tokens")
                    local tried = {}
                    local t0, quiet_since = os.clock(), os.clock()
                    local cur, cur_since, moved_pos, moved_at = nil, 0, nil, os.clock()
                    local _, r0, h0 = get_char()
                    if h0 and h0.PlatformStand then h0.PlatformStand = false end
                    while os.clock() - t0 < 20 and XS.script_enabled and alive() do
                        local _, rr, hh = get_char()
                        if not (rr and hh) then break end
                        local pos = rr.Position
                        if cur and (not cur.Parent or flat_dist(cur.Position, pos) <= 3 or os.clock() - cur_since > 3) then
                            if cur.Parent and flat_dist(cur.Position, pos) <= 3 then got += 1 end
                            tried[cur] = true
                            cur = nil
                        end
                        if not cur then
                            local hv = flat(rr.AssemblyLinearVelocity)
                            local head = hv.Magnitude > 3 and hv.Unit or nil
                            local col = workspace:FindFirstChild("Collectibles")
                            local best, bs = nil, math.huge
                            for _, t in ipairs(col and col:GetChildren() or {}) do
                                if t:IsA("BasePart") and not tried[t] and not SPROUT.ignore_token(t) and (t.Position - plat.Position).Magnitude <= 50 then
                                    local off = flat(t.Position - pos)
                                    local d = off.Magnitude
                                    local score = d
                                    if head and d > 0.5 then score = d * (1.6 - 0.6 * off.Unit:Dot(head)) end
                                    if score < bs then best, bs = t, score end
                                end
                            end
                            cur, cur_since = best, os.clock()
                        end
                        if cur then
                            quiet_since = os.clock()
                            if pos.Y < plat.Position.Y - 15 then
                                tween_to_position(cur.Position + Vector3.new(0, 1, 0))
                                local _, r2, h2 = get_char()
                                if h2 and h2.PlatformStand then h2.PlatformStand = false end
                            else
                                local dir = flat(cur.Position - pos)
                                if dir.Magnitude > 0.1 then SPROUT.drive(rr, hh, dir.Unit) end
                                if not moved_pos or (pos - moved_pos).Magnitude > 2 then
                                    moved_pos, moved_at = pos, os.clock()
                                elseif os.clock() - moved_at > 0.5 then
                                    hh.Jump = true
                                    moved_at = os.clock()
                                end
                            end
                        else
                            SPROUT.drive(rr, hh, nil)
                            if os.clock() - quiet_since > 4 then break end
                        end
                        task.wait()
                    end
                    local _, re, he = get_char()
                    if re and he then SPROUT.drive(re, he, nil) end
                end
            end
        end)
        XS.planter_busy = false
        if not done then
            p_used[name] = nil
            p_toy_retry[name] = os.clock() + (kind == "shrine" and 600 or 20)
        end
    end
    local tripped = false
    if not XS.planter_busy then
        for _ = 1, #SPROUT.PEPPER_ORDER do
            local first = SPROUT.pepper_first_due()
            local d = first and due(first)
            if not (d and d.plat) then break end
            trip(first, d)
            tripped = true
        end
    end
    if tripped then return end
    if P.auto_boosts and not p_pend then
        for _, m in ipairs(SPROUT.PEPPER_BOOSTS) do
            local name, c = m[1], P.boosts[m[1]]
            if not m[4] and type(c) == "table" and c.use and (have(name) or P.practice) and cd_left(name) <= 0 then
                seen_buff(name)
                local every = (tonumber(c.every) or m[2]) * (m[3] == "mins" and 60 or 1)
                local keep, refresh = 0, 0
                local why
                local gl = P.boosts.Glitter
                local after_due = name ~= "Glitter" and type(gl) == "table" and gl.use and p_after and cd_left("Glitter") < 885
                local glitter_in_time = type(gl) == "table" and gl.use and gl.after_interval and have("Glitter")
                    and cd_left("Glitter") < fl - 5
                local tmod = os.time() % 3600
                local away = CONFIG.mondo_chick and tmod >= 3480 and tmod < 3540 and (3540 - tmod) + 300 or 0
                if SPROUT.pep_last_src == nil then
                    local ok_l, l = pcall(readfile, "vbhgr_pepper_lastsrc_" .. user_id .. ".txt")
                    SPROUT.pep_last_src = ok_l and type(l) == "string" and l or ""
                end
                local last_dice = tostring(SPROUT.pep_last_src):find("Dice", 1, true) ~= nil
                local expiring = name ~= "Glitter" and type(gl) == "table" and gl.use and fn > 0 and not last_dice
                    and ((fl <= 60 and not glitter_in_time) or fl < away)
                if after_due and last_dice then
                    after_due = false
                    p_after = nil
                    pcall(delfile, "vbhgr_pepper_after_" .. user_id .. ".json")
                end
                if after_due then why = "after Glitter, rolling for x" .. p_after.goal
                elseif expiring then why = string.format("boost x%d runs out in %.0fs, refreshing", fn, fl)
                elseif now < p_boost_wait then why = nil
                elseif keep > 0 and fn < keep then why = "field boost x" .. fn .. ", keeping x" .. keep
                elseif refresh > 0 and fn > 0 and fl < refresh then why = string.format("field boost has %.0fs left", fl)
                elseif c.after_interval and now - (p_used[name] or -1e9) >= every
                    and (name ~= "Glitter" or SPROUT.pepper_first_due() == "Glitter") then why = "interval" end
                if why and last_dice and name:find("Dice", 1, true) then why = nil end
                if why then
                    fire(name, why)
                    p_pend = { src = name, at = now, n = fn, start = fstart, wait = (expiring and not after_due) and 1.5 or 5 }
                    if name == "Glitter" then
                        p_after = { at = now, goal = math.min(4, fn + 2), base = stacks_now, need = math.min(4, fn + 2) - fn, rolls = 0 }
                        write_json("vbhgr_pepper_after_" .. user_id .. ".json", { wall = os.time(), goal = p_after.goal,
                            base = p_after.base, need = p_after.need, rolls = 0 })
                    elseif after_due and p_after then
                        p_after.rolls = (p_after.rolls or 0) + 1
                        write_json("vbhgr_pepper_after_" .. user_id .. ".json", { wall = os.time() - (now - p_after.at), goal = p_after.goal,
                            base = p_after.base, need = p_after.need, rolls = p_after.rolls })
                    elseif P.practice and p_after and why:find("after Glitter", 1, true) then p_after = nil end
                    break
                end
            end
        end
    end
    if P.auto_materials then
        local parts = workspace:FindFirstChild("Particles")
        local f = parts and parts:FindFirstChild("ScorchingStars")
        local star = f ~= nil and #f:GetChildren() > 0
        local started = p_star_was == false and star
        if p_star_was == nil then started = false end
        p_star_was = star
        for _, m in ipairs(SPROUT.RBC_MATERIALS) do
            local name, c = m[1], P.materials[m[1]]
            if type(c) == "table" and c.use then
                seen_buff(name)
                local every = (tonumber(c.every) or m[2]) * (m[3] == "mins" and 60 or 1)
                local due = c.after_interval and now - (p_used[name] or -1e9) >= every
                local covered = ({ Oil = true, Glue = true, Enzymes = true, ["Red Extract"] = true, ["Blue Extract"] = true,
                    ["Tropical Drink"] = true, ["Purple Potion"] = true })[name] and SPROUT.buff_left("Super Smoothie") > 1
                if due and name == "Super Smoothie" and SPROUT.pepper_first_due and SPROUT.pepper_first_due() ~= "Super Smoothie" then due = false end
                if (due or (c.scorch and started)) and not covered and (have(name) or P.practice) then
                    fire(name, started and c.scorch and "Scorching Star started" or "interval")
                end
                if name == "Stinger" and c.star_saw and now - (p_used.star_saw or -1e9) >= 30 and (have(name) or P.practice) then
                    p_used.star_saw = now
                    if P.practice then fire("Stinger", "Auto Star Saw x3") else task.spawn(function() for _ = 1, 3 do use_item("Stinger") task.wait(0.35) end end) end
                end
            end
        end
    end
end

local function my_angle()
    return math.rad((tonumber(user_id) or 0) % 360)
end

local function place_sprinklers(z)
    local count, radius = 1, 8
    pcall(function()
        local name = require(ReplicatedStorage.ClientStatCache):Get().EquippedSprinkler
        local def = name and require(ReplicatedStorage.Sprinklers).Get(name)
        if def then count, radius = def.Count or 1, def.Radius or 8 end
    end)
    set_status(count > 1 and "Placing Sprinklers" or "Placing Sprinkler")
    local center, base = z.Position, my_angle()
    for i = 1, count do
        local a = base + (i - 1) / count * math.pi * 2
        local dist = count > 1 and math.min(radius, 9) or 6
        local spot = clamp_field(z, center + Vector3.new(math.cos(a), 0, math.sin(a)) * dist, 4)
        if not tween_to_position(spot) or not alive() or not XS.script_enabled then return end
        for _ = 1, 2 do
            local _, rr = get_char()
            if not rr or flat_dist(rr.Position, spot) <= 5 then break end
            if not tween_to_position(spot) or not alive() or not XS.script_enabled then return end
        end
        if not SPROUT.drop_sprinkler() then return false end
    end
    pcall(writefile, "vbhgr_pepper_sprinkled_" .. user_id .. ".txt", game.JobId .. "|" .. z.Name)
    return true
end
SPROUT.field_has_sprinkler = function(z)
    local ok, name = pcall(function() return require(ReplicatedStorage.ClientStatCache):Get().EquippedSprinkler end)
    local g = workspace:FindFirstChild("Gadgets")
    if not ok or not name or not g then return false end
    for _, d in ipairs(g:GetChildren()) do
        if d.Name == name then
            local okp, pv = pcall(function() return d:GetPivot().Position end)
            if okp and in_field(z, pv, -2) then return true end
        end
    end
    return false
end
SPROUT.place_field_sprinklers = place_sprinklers

local function convert_honey()
    local hive = find_own_hive()
    local circle = hive and hive_circle(hive)
    if not circle then return end
    set_status("Converting Honey")
    SPROUT.hive_convert(circle, function() return CONFIG.hop_mode == "pepper" end)
end

local function main_server()
    for name, info in pairs(roster) do
        if name ~= local_player.Name and info.role == "main" and type(info.jobId) == "string" and info.jobId ~= "" then
            return name, info.jobId
        end
    end
    return nil
end

SPROUT.pepper_run = function()
    local P = CONFIG.pepper
    if P.follow_main then
        local main_name, job = main_server()
        if job and job ~= game.JobId then
            if os.clock() - last_follow >= 30 then
                last_follow = os.clock()
                set_status("Joining " .. main_name)
                if not wait_min_server_time() then return end
                XS.teleport_failed = false
                XS.teleporting_until = os.clock() + 25
                cloud.pause()
                SPROUT.quiet(20)
                SPROUT.note_teleport()
                pcall(TeleportService.TeleportToPlaceInstance, TeleportService, place_id, job, local_player)
                local t0 = os.clock()
                while alive() and not XS.teleport_failed and os.clock() - t0 < 20 do task.wait(0.25) end
                cloud.resume()
                XS.teleporting_until = 0
            else
                set_status("Waiting to join " .. main_name)
            end
        end
    end

    local z = field_zone()
    local _, r, h = get_char()
    if not z or not r then task.wait(0.5) return end
    XS.engaging = true
    do
        local any_disp = false
        for _, on in pairs(CONFIG.dispensers) do if on then any_disp = true break end end
        if CONFIG.planters.auto or any_disp then
            local now = os.clock()
            local hold = not win and SPROUT.pepper_boost_hold(z)
            if not win and now >= win_next and (XS.planter_busy
                or (not hold and CONFIG.planters.auto and (not SPROUT.planters_due_now or SPROUT.planters_due_now()))
                or (not hold and any_disp and (not SPROUT.dispensers_due_now or SPROUT.dispensers_due_now()))) then
                win = now
            end
            if win then
                local el = now - win
                if (el > 3 and not XS.planter_busy and not XS.planters_pending and not XS.dispensers_pending) or el > 120 then
                    win, win_next = nil, now + 30
                else
                    XS.engaging = false
                    SPROUT.swing = false
                    if not XS.planter_busy then set_status("Planters / dispensers") end
                    task.wait(0.3)
                    return
                end
            end
        end
    end
    if in_lair() then leave_gummy_lair() end
    if CONFIG.claim_hive_each_target and not find_own_hive() then
        set_status("Claiming Hive")
        claim_hive()
    end

    if not in_field(z, r.Position, -15) then
        set_status("Going to " .. (P.field or "Pepper"))
        tween_to_position(clamp_field(z, r.Position, 6))
        return
    end
    if not in_field(z, r.Position, -1) and h then
        local to = flat(clamp_field(z, r.Position, 4) - r.Position)
        SPROUT.drive(r, h, to.Magnitude > 0.5 and to.Unit or nil)
        return
    end
    local cs = local_player:FindFirstChild("CoreStats")
    local p, cap = cs and cs:FindFirstChild("Pollen"), cs and cs:FindFirstChild("Capacity")
    if SPROUT.blue() and p and cap and cap.Value > 0 and p.Value >= cap.Value * 0.98 then
        SPROUT.swing = false
        convert_honey()
        return
    end

    if sprinkled ~= z then
        local ok_s, was = pcall(readfile, "vbhgr_pepper_sprinkled_" .. user_id .. ".txt")
        if ok_s and was == game.JobId .. "|" .. z.Name and SPROUT.field_has_sprinkler(z) then
            sprinkled = z
        else
            SPROUT.swing = false
            SPROUT.pep_sprinkle_tries = (SPROUT.pep_sprinkle_z == z and SPROUT.pep_sprinkle_tries or 0) + 1
            SPROUT.pep_sprinkle_z = z
            if place_sprinklers(z) or SPROUT.pep_sprinkle_tries >= 3 then sprinkled = z end
            return
        end
    end
    pcall(SPROUT.pepper_items, z)
    set_status("Farming " .. (P.field or "Pepper"))
    SPROUT.swing = true
    SPROUT.pepper_st = SPROUT.pepper_st or {}
    if SPROUT.pepper_st.zone ~= z then SPROUT.pepper_st = { zone = z } end
    SPROUT.farm_tick(z, z.Position, SPROUT.pepper_st, { avoid_mobs = true, steer_mobs = true, steer_mondo = true,
        radius = WANDER_RADIUS, lap = true, lap_min = 25 })
end

SPROUT.pepper_stop = function()
    SPROUT.swing = false
    XS.engaging = false
end
end)()
