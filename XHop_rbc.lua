local XS = ... or (getgenv and getgenv().XHOP_XS)
if not XS or XS.API ~= 1 then error("XHop piece rbc doesn't match this XHop version -- upload both") end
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
local flat_dist = I.flat_dist
local tween_to_position = I.tween_to_position
local find_own_hive = I.find_own_hive
local hive_circle = I.hive_circle
local claim_hive = I.claim_hive
local ground_and_collect = I.ground_and_collect
local roster = I.roster
local cloud = I.cloud
local wait_min_server_time = I.wait_min_server_time
local dispenser_retry_at = I.dispenser_retry_at
local dispenser_ready = I.dispenser_ready

;(function()
local Events = ReplicatedStorage:WaitForChild("Events")
local R = CONFIG.rbc

local UPGRADE_TIER = {}
for tier, names in pairs({
    [4] = { "Botnet", "Credit", "Homepage", "Multithread", "Nullify", "Outsource", "Router", "SSD: Red", "Bandwidth",
        "Demarcate", "Virtual Pet", "Bruteforce", "Corrupt", "Pseudo-RNG", "The Cloud" },
    [3] = { "Blue Screen", "Crypto", "Subscribe", "FOV", "Network", "NFT", "Torrent", "Refactor", "Bluetooth", "Codec",
        "Fluid Simulation", "Optimize", "Overclock", "Reboot", "Stack Overflow" },
    [2] = { "Defragment", "Overfit: White", "Sharpen", "Expansion", "GPU", "RAM", "F5", "Furnace" },
    [1] = { "Iterate", "Overfit: Blue", "Overfit: Red", "Equalize", "SSD: White", "VPN", "Proxy" },
}) do
    for _, n in ipairs(names) do UPGRADE_TIER[n] = tier end
end
local function upgrade_ok_now(name, round, owned_lvl)
    if name == "FOV" and round >= 20 then return false end
    if (name == "NFT" or name == "Stack Overflow") and round > 15 then return false end
    if (name == "GPU" or name == "F5" or name == "Furnace") and round < 20 then return false end
    if name == "RAM" and round >= 12 then return false end
    if name == "Defragment" and (round <= 11 or owned_lvl >= 2) then return false end
    if name == "Sharpen" and owned_lvl >= 5 then return false end
    if name == "Overfit: Red" and owned_lvl >= 3 then return false end
    if name == "Overfit: Blue" and owned_lvl >= 2 then return false end
    if name == "SSD: White" and owned_lvl >= 1 then return false end
    return true
end

local BEE_PRIORITY = { "Digital", "Hasty", "Precise", "Spicy", "Vicious", "Tabby", "Bear", "Basic", "Vector", "Tadpole", "Windy" }
local BEE_MIN_ROUND = { Spicy = 8, Vector = 10, Tadpole = 15, Windy = 15 }

local RED_ZONES = { ["Rose Field"] = true, ["Strawberry Field"] = true, ["Mushroom Field"] = true, ["Pepper Patch"] = true }
local ZONE_RANK = { ["Sunflower Field"] = 3, ["Dandelion Field"] = 4, ["Spider Field"] = 7, ["Cactus Field"] = 8,
    ["Pumpkin Patch"] = 9, ["Mountain Top Field"] = 10, ["Clover Field"] = 11, ["Blue Flower Field"] = 12,
    ["Pineapple Patch"] = 15, ["Pine Tree Forest"] = 16, ["Bamboo Field"] = 17 }

local function stats()
    local ok, s = pcall(function() return require(ReplicatedStorage.ClientStatCache):Get() end)
    return ok and s or nil
end
local function challenge()
    local s = stats()
    return s and s.RoboChallenges and s.RoboChallenges.ActiveChallenge, s
end
local function round_running(s)
    local ok, r = pcall(function() return require(ReplicatedStorage.StatTools).CheckIfRoboBearChallengeRoundIsRunning(s) end)
    return ok and r == true
end
local function owned_levels(ac)
    local out = {}
    for _, u in ipairs(ac and ac.ActiveUpgrades or {}) do out[u[1]] = u[2] end
    return out
end
local function fire(name, ...)
    local r = Events:FindFirstChild(name)
    if r then pcall(r.FireServer, r, ...) end
end
local function rbc_on() return XS.script_enabled and CONFIG.hop_mode == "rbc" and alive() end

local cog_cache = {}
local function is_cog_upgrade(name)
    if cog_cache[name] ~= nil then return cog_cache[name] end
    local yes = false
    pcall(function()
        for _, k in ipairs(require(ReplicatedStorage.Buffs).GetModDescArray(name, 1)) do
            if type(k[1]) == "string" and k[1]:lower():find("cog") and not k[2] then yes = true end
        end
    end)
    cog_cache[name] = yes
    return yes
end
SPROUT.rbc_is_cog_upgrade = is_cog_upgrade

local UPGRADE_WEIGHTS = {
    Red = {
        ["Critical Chance"] = 20, ["Super-Crit Chance"] = 18, ["Critical Power"] = 4, ["Super-Crit Power"] = 4,
        ["Red Pollen"] = 2, ["Pollen"] = 2, ["Red Bee Attack"] = 1.5, ["Bee Attack"] = 1.5, ["Ungifted Bee Attack"] = 0.8,
        ["Flame Pollen"] = 1.2, ["Flame Damage"] = 0.6, ["Flame Duration"] = 0.6, ["Mark Ability Pollen"] = 0.8,
        ["Mark Duration"] = 0.6, ["Bee Ability Pollen"] = 1, ["Duped Ability Pollen"] = 0.6, ["Ability Duplication Chance"] = 15,
        ["Bee Ability Rate"] = 4, ["Bee Gather Pollen"] = 1.2, ["Capacity"] = 0.8, ["Red Field Capacity"] = 0.6,
        ["Convert Rate"] = 0.7, ["Convert Rate At Hive"] = 0.5, ["Red Bee Convert Rate"] = 0.6, ["Instant Conversion"] = 1.5,
        ["Instant Red Conversion"] = 1.2, ["Tool Pollen"] = 0.6, ["White Pollen"] = 0.3, ["Blue Pollen"] = 0.05,
        ["Blue Bee Attack"] = 0.1, ["Colorless Bee Attack"] = 0.3, ["Player Movespeed"] = 0.4, ["Bee Movespeed"] = 0.4,
        ["Dodge Chance"] = 0.5,
    },
    Blue = {
        ["Blue Pollen"] = 2, ["Pollen"] = 2, ["Blue Bee Attack"] = 1.5, ["Bee Attack"] = 1.5, ["Critical Chance"] = 5,
        ["Super-Crit Chance"] = 4, ["Critical Power"] = 1.5, ["Super-Crit Power"] = 1.5, ["Bubble Pollen"] = 1.2,
        ["Bubble Lifespan"] = 0.6, ["Bee Ability Pollen"] = 1, ["Ability Duplication Chance"] = 15, ["Bee Ability Rate"] = 4,
        ["Bee Gather Pollen"] = 1.2, ["Capacity"] = 0.8, ["Blue Field Capacity"] = 0.6, ["Convert Rate"] = 0.7,
        ["Convert Rate At Hive"] = 0.5, ["Blue Bee Convert Rate"] = 0.6, ["Instant Conversion"] = 1.5, ["Tool Pollen"] = 0.6,
        ["White Pollen"] = 0.3, ["Red Pollen"] = 0.05, ["Red Bee Attack"] = 0.1, ["Colorless Bee Attack"] = 0.3,
        ["Player Movespeed"] = 0.4, ["Bee Movespeed"] = 0.4, ["Dodge Chance"] = 0.5, ["Duped Ability Pollen"] = 0.6,
    },
    White = {
        ["White Pollen"] = 2, ["Pollen"] = 2, ["Colorless Bee Attack"] = 1.5, ["Bee Attack"] = 1.5, ["Goo"] = 1.5,
        ["Critical Chance"] = 5, ["Super-Crit Chance"] = 4, ["Critical Power"] = 1.5, ["Super-Crit Power"] = 1.5,
        ["Bee Ability Pollen"] = 1, ["Ability Duplication Chance"] = 15, ["Bee Ability Rate"] = 4, ["Bee Gather Pollen"] = 1.2,
        ["Capacity"] = 0.8, ["White Field Capacity"] = 0.6, ["Convert Rate"] = 0.8, ["Convert Rate At Hive"] = 0.5,
        ["Colorless Bee Convert Rate"] = 0.6, ["Instant Conversion"] = 1.5, ["Instant White Conversion"] = 1.2,
        ["Buzz Bomb Pollen"] = 0.8, ["Tool Pollen"] = 0.6, ["Red Pollen"] = 0.2, ["Blue Pollen"] = 0.2,
        ["Player Movespeed"] = 0.4, ["Bee Movespeed"] = 0.4, ["Dodge Chance"] = 0.5, ["Duped Ability Pollen"] = 0.6,
    },
}
local PRESET_FIELDS = {
    Red = { ["Pepper Patch"] = 0.8, ["Rose Field"] = 0.6, ["Strawberry Field"] = 0.6, ["Mushroom Field"] = 0.6 },
    Blue = { ["Pine Tree Forest"] = 0.8, ["Blue Flower Field"] = 0.6, ["Bamboo Field"] = 0.6 },
    White = { ["Coconut Field"] = 0.8, ["Pineapple Patch"] = 0.6, ["Spider Field"] = 0.6, ["Sunflower Field"] = 0.5 },
}
local FLAT_SCALE = { ["Bee Attack"] = 0.1, ["Red Bee Attack"] = 0.1, ["Blue Bee Attack"] = 0.1,
    ["Colorless Bee Attack"] = 0.1, ["Capacity"] = 0.05 / 75000 }
local PASSIVE_POINTS = {
    Demarcate = { Red = 1.5, Blue = 0.5, White = 0.5 },
    APM = { Red = 0.2, Blue = 0.2, White = 0.2 }, Proxy = { Red = 0.2, Blue = 0.2, White = 0.2 },
    ["Blue Screen"] = { Red = 0.1, Blue = 0.8, White = 0.2 },
    Multithread = { Red = 0.5, Blue = 0.5, White = 0.5 }, Synchronize = { Red = 0.3, Blue = 0.3, White = 0.3 },
    Invert = { Red = 0.3, Blue = 0.3, White = 0.1 },
}
local OPTION_POINTS = { ["Option When Choosing Upgrades"] = 0.6, ["Option When Choosing Bees"] = 0.4, ["Quest Reroll"] = 0.2 }
local locked_since = {}

local mod_cache = {}
local function upgrade_stats(name, lvl)
    if lvl <= 0 then return {} end
    local key = name .. "#" .. lvl
    if mod_cache[key] then return mod_cache[key] end
    local out = {}
    pcall(function()
        for _, d in ipairs(require(ReplicatedStorage.Buffs).GetModDescArray(name, lvl)) do
            local text = tostring(d[1])
            local m, stat = text:match("^x([%d%.]+)%s+(.+)$")
            if m then
                out[stat] = (out[stat] or 0) + (tonumber(m) - 1)
            else
                local p, st2 = text:match("^([%+%-]?[%d%.]+)%%%s+(.+)$")
                if p then
                    out[st2] = (out[st2] or 0) + tonumber(p) / 100
                else
                    local f, st3 = text:match("^([%+%-]?[%d,%.]+)%s+(.+)$")
                    if f then
                        local k = st3 .. "#flat"
                        out[k] = (out[k] or 0) + (tonumber((f:gsub(",", ""))) or 0)
                    end
                end
            end
        end
    end)
    mod_cache[key] = out
    return out
end

local function stat_points(stats, preset, rounds_left)
    local w = UPGRADE_WEIGHTS[preset] or UPGRADE_WEIGHTS.Red
    local fields = PRESET_FIELDS[preset] or PRESET_FIELDS.Red
    local pts = 0
    for key, v in pairs(stats) do
        local stat = key:gsub("#flat$", "")
        local flat = stat ~= key
        if stat == "Cogs Per Round" then
            pts += v * rounds_left * 0.02
        elseif OPTION_POINTS[stat] then
            pts += v * OPTION_POINTS[stat] * math.min(1, rounds_left / 10)
        elseif flat then
            local scale = FLAT_SCALE[stat]
            if scale and w[stat] then pts += v * scale * w[stat] end
        else
            local field = stat:match("^(.+) Pollen$")
            if field and (field:find("Field", 1, true) or field:find("Patch", 1, true) or field:find("Forest", 1, true)) then
                pts += v * (fields[field] or 0.15)
            elseif w[stat] then
                pts += v * w[stat]
            end
        end
    end
    return pts
end

local function upgrade_value(name, round, lvl)
    local preset = R.preset or "Red"
    local rounds_left = math.max(0, 25 - round)
    local now, nxt = upgrade_stats(name, lvl), upgrade_stats(name, lvl + 1)
    local v = stat_points(nxt, preset, rounds_left) - stat_points(now, preset, rounds_left)
    local passive = PASSIVE_POINTS[name]
    if passive and lvl == 0 then v += passive[preset] or 0 end
    return v
end
SPROUT.rbc_upgrade_value = upgrade_value

local function blue_upgrade_tier(name, round, lvl, lv)
    local function has(n) return (lv[n] or 0) > 0 end
    if name == "Multithread" or name == "Homepage" then return 10 end
    if name == "Fluid Simulation" or name == "Optimize" or name == "Overclock" or name == "Reboot" then return 9 end
    if name == "The Cloud" then return not (has("SSD: Blue") or has("HDD")) and 9 or nil end
    if name == "Blue Screen" or name == "Commit" or name == "Equalize" or name == "Nullify" or name == "Saturate"
        or name == "SSD: Blue" or name == "Inject" or name == "RGB" or name == "Virtual Pet" or name == "HDD"
        or name == "Refactor" then return 8 end
    if name == "F5" then return round > 10 and 8 or nil end
    if name == "Bluetooth" then return 7 end
    if name == "FOV" then return round <= 15 and 7 or nil end
    if name == "Stack Overflow" then return round <= 13 and 7 or nil end
    if name == "Botnet" then return round <= 14 and 7 or nil end
    if name == "Credit" then return round <= 15 and 7 or nil end
    if name == "RAM" then return round <= 5 and 7 or nil end
    if name == "Subscribe" then return round <= 15 and 6 or nil end
    if name == "Pop-Up" then return round > 5 and 6 or nil end
    if name == "Malware" then return 6 end
    if name == "GPU" then return round >= 16 and 6 or nil end
    if name == "Overfit: Blue" then return lvl < 5 and 6 or nil end
    if name == "Overfit: White" then return 6 end
    if name == "Sharpen" then return lvl < 5 and 6 or nil end
    if name == "Respec: Red" then return round >= 19 and 6 or nil end
    if name == "Respec: White" then return round >= 20 and 5 or nil end
    if name == "Defragment" then
        return (round >= 13 and not has("HDD") and not has("The Cloud") and not has("SSD: Blue")) and 5 or nil
    end
    if name == "Iterate" or name == "Bruteforce" or name == "Pseudo-RNG" or name == "Router" then return 4 end
    return nil
end
local blue_lv = {}

local function upgrade_score(name, round, lvl, cost)
    local custom = R.custom_upgrades and R.custom[name]
    if R.custom_upgrades then
        if not custom or not custom.buy then return nil end
        if lvl >= (tonumber(custom.max) or 99) then return nil end
        if custom.rounds and next(custom.rounds) and not custom.rounds[tostring(round)] then return nil end
        return 100 + (UPGRADE_TIER[name] or 0)
    end
    if not R.auto_upgrades then return nil end
    if R.cog_upgrades then
        return is_cog_upgrade(name) and (10 + (UPGRADE_TIER[name] or 0)) or nil
    end
    if SPROUT.is_blue_hive() then
        local tier = blue_upgrade_tier(name, round, lvl, blue_lv)
        return tier and (tier - (tonumber(cost) or 0) * 0.005) or nil
    end
    if not upgrade_ok_now(name, round, lvl) then return nil end
    local v = upgrade_value(name, round, lvl)
    if v < 0.15 then return nil end
    return v - (tonumber(cost) or 0) * 0.005
end

local rerolls_this_round, rerolled_round = 0, -1
local last_upgrade_event = 0
local UPGRADE_SCREEN_WAIT = 6
local buy_drives
local drives_bought_for = nil

local function choosing(ac)
    return ac ~= nil and type(ac.RoundState) == "string" and ac.RoundState:sub(1, 8) == "Choosing"
end
local function choice_round(ac)
    if not ac then return 1 end
    return choosing(ac) and (ac.Round or 1) or ((ac.Round or 0) + 1)
end

local PICK_DELAY, PICK_RETRY = 0.05, 0.6
local function start_round(round)
    if drives_bought_for ~= round and buy_drives then
        drives_bought_for = round
        buy_drives()
    end
    set_status("Starting round " .. round)
    fire("RoboBearRoundStart")
end

local function on_upgrade_options(options)
    last_upgrade_event = os.clock()
    if not rbc_on() then return end
    task.wait(PICK_DELAY)
    local ac, s = challenge()
    if not ac then return end
    local round = choice_round(ac)
    if SPROUT.rbc_shopping then return end
    if drives_bought_for ~= round and buy_drives then
        drives_bought_for = round
        SPROUT.rbc_shopping = true
        pcall(buy_drives)
        SPROUT.rbc_shopping = false
        last_upgrade_event = os.clock()
        ac, s = challenge()
        if not ac or not rbc_on() then return end
    end
    if not (R.auto_upgrades or R.custom_upgrades) then start_round(round) return end
    if rerolled_round ~= round then rerolled_round, rerolls_this_round = round, 0 end
    local cogs = (s.Eggs and s.Eggs.Cog) or 0
    local lv = owned_levels(ac)
    blue_lv = lv
    local blue = SPROUT.is_blue_hive()
    local best, best_i, best_score = nil, nil, -1
    for i, o in ipairs(options or {}) do
        if type(o) == "table" then
            local name, cost = o[1], tonumber(o[2]) or math.huge
            local sc = upgrade_score(name, round, lv[name] or 0, cost)
            if R.auto_homepage and name == "Homepage" and (lv[name] or 0) < (R.homepage_level or 1) then sc = 1e9 end
            if sc then
                if cost <= cogs and sc > best_score then best, best_i, best_score = name, i, sc end
                local c = R.custom_upgrades and R.custom[name]
                if c and c.lock and cost > cogs and not o[3] then fire("RoboBearUpgradeLock", i, true) end
            end
        end
    end
    if R.auto_upgrades and not R.custom_upgrades and not R.cog_upgrades and R.auto_lock ~= false then
        local always_lock = { Homepage = true, Crypto = true, Outsource = true }
        if blue then always_lock = { Homepage = true, Multithread = true } end
        local save_for, save_score, save_i, save_locked = nil, -1, nil, false
        for i, o in ipairs(options or {}) do
            if type(o) == "table" then
                local name, cost = o[1], tonumber(o[2]) or math.huge
                local lvl = lv[name] or 0
                if cost > cogs and (blue or upgrade_ok_now(name, round, lvl)) then
                    local v
                    if blue then
                        v = blue_upgrade_tier(name, round, lvl, lv) or 0
                        if name == "Iterate" then v = 0 end
                    else
                        v = upgrade_value(name, round, lvl)
                    end
                    if (blue and v >= 6) or (not blue and v >= 0.6) or always_lock[name] then
                        if not locked_since[name] or locked_since[name] > round then locked_since[name] = round end
                        if round - locked_since[name] < 3 then
                            if o[3] ~= true then fire("RoboBearUpgradeLock", i, true) end
                            if v > save_score then save_for, save_score, save_i, save_locked = name, v, i, true end
                        elseif o[3] == true then
                            fire("RoboBearUpgradeLock", i, false)
                        end
                    end
                end
            end
        end
        if save_for then
            if not locked_since[save_for] or locked_since[save_for] > round then locked_since[save_for] = round end
            if round - locked_since[save_for] >= 3 then
                if save_locked then fire("RoboBearUpgradeLock", save_i, false) end
                locked_since[save_for] = nil
            else
                if not save_locked then
                    set_status("Locking " .. save_for)
                    fire("RoboBearUpgradeLock", save_i, true)
                end
                if best_i and best_score < save_score then best_i = nil end
            end
        end
    end
    if best_i then
        locked_since[best] = nil
        set_status("Buying " .. best)
        fire("RoboBearUpgradeSelect", best_i)
        return
    end
    if (R.reroll_after_buying and rerolls_this_round < (R.max_rerolls or 0)) or (blue and rerolls_this_round < 5) then
        local ok, cost = pcall(function()
            return require(ReplicatedStorage.RoboBearChallengeConstants).GetUpgradeRerollCost(ac.RoundUpgradeRerolls or 0, ac.Round or 1)
        end)
        local enough = ok and cost and cogs >= cost
        if enough and blue and not (R.reroll_after_buying and rerolls_this_round < (R.max_rerolls or 0)) then
            enough = cogs - cost >= 12
        end
        if enough then
            rerolls_this_round += 1
            set_status("Rerolling upgrades")
            fire("RoboBearReroll")
            return
        end
    end
    start_round(round)
end

local digital_rerolls = 0
local function on_bee_options(options)
    if not rbc_on() then return end
    task.wait(PICK_DELAY)
    local ac, s = challenge()
    local round = choice_round(ac)
    if R.reroll_digital then
        local has_digital = false
        for _, o in ipairs(options or {}) do
            local ok, file = pcall(function() return require(ReplicatedStorage.StatTools).GetBeeFile(s, o[1], o[2]) end)
            if ok and file and file.Type == "Digital" then has_digital = true end
        end
        if has_digital then
            digital_rerolls = 0
        elseif digital_rerolls < (R.digital_rerolls or 0) then
            local ok, cost = pcall(function()
                return require(ReplicatedStorage.RoboBearChallengeConstants).GetBeeRerollCost(ac.RoundBeeRerolls or 0, ac.Round or 1)
            end)
            if ok and cost and ((s.Eggs and s.Eggs.Cog) or 0) >= cost then
                digital_rerolls += 1
                set_status("Rerolling bees for Digital")
                fire("RoboBearReroll")
                return
            end
        end
    end
    digital_rerolls = 0
    local best_i, best_rank = 1, math.huge
    local blue_picks
    if SPROUT.is_blue_hive() then
        SPROUT.rbc_blue_picks = SPROUT.rbc_blue_picks or {}
        local key = tostring(ac and ac.Seed or "")
        if SPROUT.rbc_blue_picks.key ~= key then SPROUT.rbc_blue_picks = { key = key, n = {} } end
        blue_picks = SPROUT.rbc_blue_picks.n
    end
    local FOCUS_BEES = { Commander = true, Looker = true, Music = true }
    local BLUE_ORDER = { "Tadpole", "Bubble", "Shocked", "Commander", "Looker", "Music", "Fuzzy", "Vicious", "Shy", "Lion",
        "Diamond", "Festive", "Buoyant" }
    local function blue_rank(btype)
        if not btype then return 90 end
        local focus = (blue_picks.Commander or 0) + (blue_picks.Looker or 0) + (blue_picks.Music or 0)
        if btype == "Vicious" and (round <= 10 or round >= 16) then return 1 end
        if FOCUS_BEES[btype] and focus < 4 then return 2 end
        if btype == "Bubble" and (blue_picks.Tadpole or 0) >= 3 then return 2.5 end
        if btype == "Puppy" then return 95 end
        if btype == "Gummy" then return 99 end
        for r, n in ipairs(BLUE_ORDER) do if n == btype then return 2 + r end end
        return 60
    end
    local best_type
    for i, o in ipairs(options or {}) do
        local ok, file = pcall(function() return require(ReplicatedStorage.StatTools).GetBeeFile(s, o[1], o[2]) end)
        local btype = ok and file and file.Type
        if blue_picks then
            local r = blue_rank(btype)
            if r < best_rank then best_i, best_rank, best_type = i, r, btype end
        else
            for rank, want in ipairs(BEE_PRIORITY) do
                if btype == want and round >= (BEE_MIN_ROUND[want] or 0) and rank < best_rank then best_i, best_rank = i, rank end
            end
        end
    end
    if blue_picks and best_type then blue_picks[best_type] = (blue_picks[best_type] or 0) + 1 end
    set_status("Picking a bee")
    fire("RoboBearBeeSelect", best_i)
end

local function task_rank(t)
    local ty = t.Type
    if ty == "Collect Pollen" then
        if t.Zone then
            if RED_ZONES[t.Zone] then return 1 end
            return ZONE_RANK[t.Zone] or 12
        end
        local pre = R.preset or "Red"
        if t.Color == pre or (not t.Color and true) then return 1 end
        if t.Color == "White" then return 5 end
        if t.Color == "Blue" then return 19 end
        return pre == "Blue" and 12 or 5
    end
    if ty == "Make Honey" then return 1 end
    if ty == "Collect Goo" then return 2 end
    if ty == "Convert Pollen" then return 23 end
    if ty == "Defeat Monsters" then return 0 end
    return 8
end
local BLUE_ZONE_RANK = { ["Blue Flower Field"] = 2, ["Pine Tree Forest"] = 2, ["Bamboo Field"] = 2,
    ["Cactus Field"] = 4, ["Mountain Top Field"] = 4, ["Sunflower Field"] = 7, ["Dandelion Field"] = 7,
    ["Coconut Field"] = 10, ["Pumpkin Patch"] = 12, ["Pineapple Patch"] = 13, ["Spider Field"] = 14, ["Mushroom Field"] = 16,
    ["Rose Field"] = 17, ["Strawberry Field"] = 17, ["Stump Field"] = 12, ["Pepper Patch"] = 18 }
local function blue_quest_rank(q, round, lv)
    local tasks = q.Tasks or {}
    local red, white = false, false
    for _, t in ipairs(tasks) do
        if t.Type == "Collect Pollen" then
            if t.Color == "Red" or (t.Zone and RED_ZONES[t.Zone]) then red = true end
            if t.Color == "White" then white = true end
        end
    end
    local worst = 0
    for _, t in ipairs(tasks) do
        local r = 8
        local ty = t.Type
        if ty == "Defeat Monsters" then r = 0
        elseif ty == "Collect Goo" then r = (round <= 14 and not red and not white) and 1 or 6
        elseif ty == "Convert Pollen" then
            r = red and 19 or white and 15 or (round >= 16 and 5 or 8)
        elseif ty == "Collect Pollen" then
            if t.Zone then
                if t.Zone == "Clover Field" then r = (lv["Pseudo-RNG"] or 0) > 0 and 3 or 11
                else r = BLUE_ZONE_RANK[t.Zone] or 12 end
            elseif t.Color == "White" then r = 9
            elseif t.Color == "Red" then r = 18
            else r = 2 end
        end
        worst = math.max(worst, r)
    end
    return worst
end

local task_color
local color_rerolled = -1
local function on_quest_options(options, rerolls_left)
    if not rbc_on() then return end
    SPROUT.last_quest_event = os.clock()
    if tonumber(rerolls_left) then SPROUT.quest_reroll_total = tonumber(rerolls_left) end
    task.wait(PICK_DELAY)
    local ac = challenge()
    local round = choice_round(ac)
    local function has(q, ty)
        for _, t in ipairs(q.Tasks or {}) do if t.Type == ty then return true end end
        return false
    end
    SPROUT.reroll_mark = SPROUT.reroll_mark or {}
    local used = tonumber(ac and ac.QuestRerolls) or 0
    local mark_key = tostring(ac and ac.Seed or "") .. ":" .. round
    local function can_reroll()
        local mark = SPROUT.reroll_mark[mark_key]
        if mark and used <= mark then return false end
        if rerolls_left == true then return true end
        local total = tonumber(rerolls_left)
        if not total then return rerolls_left == nil end
        return total - used >= 1
    end
    local function mark_reroll() SPROUT.reroll_mark[mark_key] = used end
    local blue = SPROUT.is_blue_hive()
    local lv = owned_levels(ac)
    if blue and round >= 16 and #(options or {}) > 0 and can_reroll() then
        local best = math.huge
        for _, q in ipairs(options or {}) do best = math.min(best, blue_quest_rank(q, round, lv)) end
        if (round >= 20 and best > 2) or (round < 20 and best >= 16) then
            mark_reroll()
            set_status("Rerolling quests (blue guide)")
            fire("RoboBearReroll")
            return
        end
    end
    if not blue and R.reroll_color and round >= (R.reroll_color_round or 1) and color_rerolled ~= round
        and can_reroll() then
        local pre, any_ok = R.preset or "Red", false
        for _, q in ipairs(options or {}) do
            local ok = true
            for _, t in ipairs(q.Tasks or {}) do
                if t.Type == "Collect Pollen" and task_color(t) ~= pre and (t.Color or t.Zone) then ok = false end
            end
            if ok then any_ok = true end
        end
        if not any_ok then
            color_rerolled = round
            mark_reroll()
            set_status("Rerolling quests (hive colour)")
            fire("RoboBearReroll")
            return
        end
    end
    local clean = {}
    for i, q in ipairs(options or {}) do if R.allow_convert or not has(q, "Convert Pollen") then clean[i] = true end end
    if not next(clean) and #(options or {}) > 0 then
        SPROUT.convert_rerolls = SPROUT.convert_rerolls or {}
        local n = SPROUT.convert_rerolls[round] or 0
        if n < 5 and can_reroll() and not (blue and round < 16) then
            SPROUT.convert_rerolls[round] = n + 1
            mark_reroll()
            set_status("Rerolling quests (both are Convert Pollen)")
            fire("RoboBearReroll")
            return
        end
    end
    local any_clean = next(clean) ~= nil
    if (R.highest_cog_quest and round <= (R.cog_quest_max_round or 25)) or (blue and round <= 9) then
        local hi, hi_reward = nil, -1
        for i, q in ipairs(options or {}) do
            local reward = tonumber(q.Reward) or 0
            if (clean[i] or not any_clean) and reward > hi_reward then hi, hi_reward = i, reward end
        end
        if hi then
            set_status("Picking the highest cog quest")
            fire("RoboBearQuestSelect", hi)
            return
        end
    end
    local best_i, best_rank, best_reward = 1, math.huge, -1
    for i, q in ipairs(options or {}) do
        local worst = 0
        if blue then worst = blue_quest_rank(q, round, lv)
        else for _, t in ipairs(q.Tasks or {}) do worst = math.max(worst, task_rank(t)) end end
        local reward = tonumber(q.Reward) or 0
        if any_clean and not clean[i] then worst = math.huge end
        if worst < best_rank or (worst == best_rank and reward > best_reward) then
            best_i, best_rank, best_reward = i, worst, reward
        end
    end
    set_status("Picking a quest")
    fire("RoboBearQuestSelect", best_i)
end

for name, handler in pairs({ RoboBearUpgradeSelect = on_upgrade_options, RoboBearBeeSelect = on_bee_options,
    RoboBearQuestSelect = on_quest_options }) do
    local r = Events:FindFirstChild(name)
    if r and r:IsA("RemoteEvent") then
        track(r.OnClientEvent:Connect(function(a1, a2)
            SPROUT.pick_seq = (SPROUT.pick_seq or 0) + 1
            local seq = SPROUT.pick_seq
            task.spawn(function()
                for _ = 1, 4 do
                    local ac0 = challenge()
                    local screen = ac0 and ac0.RoundState
                    handler(a1, a2)
                    task.wait(PICK_RETRY)
                    local ac1 = challenge()
                    if SPROUT.pick_seq ~= seq or not rbc_on() or not ac1 or ac1.RoundState ~= screen
                        or not choosing(ac1) then return end
                end
            end)
        end))
    end
end
do
    local r = Events:FindFirstChild("RoboBearChallengeEnd")
    if r and r:IsA("RemoteEvent") then
        track(r.OnClientEvent:Connect(function()
            if rbc_on() then
                task.wait(2)
                local t0 = os.clock()
                while SPROUT.drive_shopping and os.clock() - t0 < 30 do task.wait(0.2) end
                set_status("Claiming rewards")
                fire("RoboBearClaimRewards")
            end
        end))
    end
end

local function field(zone_name)
    local zones = workspace:FindFirstChild("FlowerZones")
    return zones and zones:FindFirstChild(zone_name)
end
local COLOR_FIELDS = {
    Red = { "Pepper Patch", "Rose Field", "Strawberry Field", "Mushroom Field" },
    White = { "Spider Field", "Pineapple Patch", "Sunflower Field", "Coconut Field" },
    Blue = { "Blue Flower Field", "Pine Tree Forest", "Bamboo Field" },
}
local function best_field_for(color)
    local zones = workspace:FindFirstChild("FlowerZones")
    local chosen = R.best_field and R.best_field[color]
    if chosen and zones and zones:FindFirstChild(chosen) then return zones[chosen] end
    for _, name in ipairs(COLOR_FIELDS[color] or {}) do
        local z = zones and zones:FindFirstChild(name)
        if z then return z end
    end
    local best, best_share = nil, -1
    for _, z in ipairs(zones and zones:GetChildren() or {}) do
        if z:IsA("BasePart") then
            local function v(n) local x = z:FindFirstChild(n) return x and tonumber(x.Value) or 0 end
            local red, white = v("Red"), v("White")
            local share = color == "Red" and red or color == "White" and white or math.max(0, 1 - red - white)
            if z.Name ~= "Ant Field" and z.Name ~= "Hub Field" and share > best_share + 0.01 or (math.abs(share - best_share) <= 0.01 and best and z.Size.Magnitude > best.Size.Magnitude) then
                best, best_share = z, share
            end
        end
    end
    return best
end

local function inside(z, p, m)
    local rel = z.CFrame:PointToObjectSpace(p)
    return math.abs(rel.X) <= z.Size.X / 2 - m and math.abs(rel.Z) <= z.Size.Z / 2 - m
end
local rbc_farm = { zone = nil, st = {} }
local next_gum = 0
local sprinkled_zone = nil
track(local_player.CharacterAdded:Connect(function() sprinkled_zone = nil end))
SPROUT.forget_rbc_sprinkler = function() sprinkled_zone = nil end
local sprinkled_round = nil

local function place_sprinklers(z)
    local count, radius = 1, 8
    pcall(function()
        local name = require(ReplicatedStorage.ClientStatCache):Get().EquippedSprinkler
        local def = name and require(ReplicatedStorage.Sprinklers).Get(name)
        if def then count, radius = def.Count or 1, def.Radius or 8 end
    end)
    for i = 1, count do
        local spot = z.Position
        if count > 1 then
            local a = (i / count) * math.pi * 2
            spot = z.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * math.min(radius, 9)
        end
        if not tween_to_position(Vector3.new(spot.X, z.Position.Y + 3, spot.Z)) or not rbc_on() then return end
        SPROUT.drop_sprinkler()
    end
end

local function farm_step(z, use_gumdrops)
    local _, r, h = get_char()
    if not r or not z then return end
    local red_now = (CONFIG.rbc.preset or "Red") == "Red" and not SPROUT.blue()
    if red_now and h and inside(z, r.Position, -15) and not inside(z, r.Position, -1) then
        local zc = z.CFrame:PointToObjectSpace(r.Position)
        local hx, hz = math.max(0, z.Size.X / 2 - 4), math.max(0, z.Size.Z / 2 - 4)
        local w = z.CFrame:PointToWorldSpace(Vector3.new(math.clamp(zc.X, -hx, hx), 0, math.clamp(zc.Z, -hz, hz)))
        local to = Vector3.new(w.X - r.Position.X, 0, w.Z - r.Position.Z)
        SPROUT.drive(r, h, to.Magnitude > 0.5 and to.Unit or nil)
        return
    end
    if not inside(z, r.Position, red_now and -15 or -3) then
        tween_to_position(Vector3.new(z.Position.X, z.Position.Y + 3, z.Position.Z))
        return
    end
    local ac_now = challenge()
    local round_now = ac_now and ac_now.Round
    if sprinkled_zone ~= z or sprinkled_round ~= round_now then
        if not SPROUT.stop_field_fight() then return end
        sprinkled_zone = z
        sprinkled_round = round_now
        set_status("Placing sprinkler in " .. z.Name)
        place_sprinklers(z)
        return
    end
    SPROUT.swing = true
    if use_gumdrops and os.clock() >= next_gum then
        next_gum = os.clock() + 2.2
        pcall(function() Events.PlayerActivesCommand:FireServer({ Name = "Gumdrops" }) end)
    end
    if rbc_farm.zone ~= z then rbc_farm.zone, rbc_farm.st = z, {} end
    local red = (CONFIG.rbc.preset or "Red") == "Red" and not SPROUT.blue()
    if red then
        SPROUT.red_farm_at = os.clock()
        SPROUT.farm_tick(z, z.Position, rbc_farm.st, { avoid_mobs = true, steer_mobs = true, steer_mondo = true,
            radius = 14, lap = true, lap_min = 25, rbc = true })
        return
    end
    SPROUT.farm_tick(z, z.Position, rbc_farm.st, { radius = 14, plain = true, avoid_mobs = true, rbc = true, lap = true, lap_min = 25 })
end

local function bag_full()
    local cs = local_player:FindFirstChild("CoreStats")
    local p, c = cs and cs:FindFirstChild("Pollen"), cs and cs:FindFirstChild("Capacity")
    return p and c and c.Value > 0 and p.Value >= c.Value * 0.98, p and p.Value or 0, c and c.Value or 0
end
local function convert_at_hive(until_empty)
    if not SPROUT.stop_field_fight() then return end
    local hive = find_own_hive()
    local circle = hive and hive_circle(hive)
    if not circle then return end
    SPROUT.swing = false
    local cf = SPROUT.convert_fail or { n = 0, until_t = 0 }
    SPROUT.convert_fail = cf
    if os.clock() < cf.until_t then return end
    set_status("Converting Honey")
    local spot = circle.Position + Vector3.new(0, 3, 0)
    local function off_circle()
        local _, r = get_char()
        return not r or (r.Position - spot).Magnitude > 12
    end
    if not tween_to_position(spot) then return end
    task.wait(0.3)
    if off_circle() then
        cf.n += 1
        if cf.n >= 3 then cf.n, cf.until_t = 0, os.clock() + 30 end
        return
    end
    fire("PlayerHiveCommand", "ToggleHoneyMaking")
    local t0 = os.clock()
    local _, last_p = bag_full()
    local last_drop, converted = os.clock(), false
    local bal = SPROUT.blue() and SPROUT.balloon_tracker(circle, 30) or nil
    while rbc_on() and os.clock() - t0 < (until_empty and 60 or 20) + (bal and 30 or 0) do
        local _, p = bag_full()
        if p <= 0 then
            if not bal or not bal() then break end
            last_drop = os.clock()
        end
        if p < last_p then last_p, last_drop, converted = p, os.clock(), true end
        if off_circle() then break end
        if os.clock() - last_drop > 4 then
            last_drop = os.clock()
            fire("PlayerHiveCommand", "ToggleHoneyMaking")
        end
        task.wait(0.25)
    end
    if converted then cf.n = 0 else
        cf.n += 1
        if cf.n >= 3 then cf.n, cf.until_t = 0, os.clock() + 30 end
    end
end

SPROUT.goo_owed = function(ac, s)
    local tasks = ac and ac.ActiveQuest and ac.ActiveQuest.Tasks
    if type(tasks) ~= "table" then return false end
    local ok, prog = pcall(function() return require(ReplicatedStorage.Quests):GetProgression(tasks, s) end)
    for i, t in ipairs(tasks) do
        if type(t) == "table" and t.Type == "Collect Goo" then
            local done = ok and type(prog) == "table" and prog[i] and (tonumber(prog[i][1]) or 0) >= 1
            if not done then return true end
        end
    end
    return false
end
local function current_task(ac, s)
    local tasks = ac.ActiveQuest and ac.ActiveQuest.Tasks
    if not tasks then return nil end
    local ok, prog = pcall(function() return require(ReplicatedStorage.Quests):GetProgression(tasks, s) end)
    if not ok or type(prog) ~= "table" then return tasks[1] end
    local first, honey, goo
    for i, t in ipairs(tasks) do
        if not prog[i] or (tonumber(prog[i][1]) or 0) < 1 then
            local kind = t.MonsterType or t.Monster
            if t.Type == "Defeat Monsters" and type(kind) == "string" and kind:find("Cogmower", 1, true)
                and SPROUT.rbc_monster_target and SPROUT.rbc_monster_target(kind) then
                return t
            end
            if t.Type == "Make Honey" then
                honey = honey or t
            elseif t.Type == "Collect Goo" then
                goo = goo or t
            else
                first = first or t
            end
        end
    end
    return first or goo or honey
end

local function monster_pos(kind)
    local _, r = get_char()
    local best, bd = nil, math.huge
    local list = {}
    for _, fname in ipairs({ "Monsters", "FEMonsters" }) do
        local f = workspace:FindFirstChild(fname)
        for _, m in ipairs(f and f:GetChildren() or {}) do table.insert(list, m) end
    end
    for _, m in ipairs(list) do
        if not kind or m.Name:find(kind, 1, true) then
            local hum = m:FindFirstChildOfClass("Humanoid")
            local mr = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
            if mr and (not hum or hum.Health > 0) and r then
                local d = (mr.Position - r.Position).Magnitude
                if d < bd then best, bd = mr.Position, d end
            end
        end
    end
    return best
end

local function monster_target(kind)
    local _, r = get_char()
    if not r then return nil end
    local best, bd
    local function consider(m)
        if not m:IsA("Model") or (kind and not m.Name:find(kind, 1, true)) then return end
        local root = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart")
        local hum = m:FindFirstChildOfClass("Humanoid")
        if not root or (hum and hum.Health <= 0) then return end
        local d = (root.Position - r.Position).Magnitude
        if not bd or d < bd then best, bd = { model = m, root = root, hum = hum }, d end
    end
    for _, fname in ipairs({ "FEMonsters", "Monsters" }) do
        local f = workspace:FindFirstChild(fname)
        for _, m in ipairs(f and f:GetChildren() or {}) do
            if m:FindFirstChildOfClass("Humanoid") then consider(m) end
        end
    end
    if not best then
        for _, m in ipairs(workspace:GetChildren()) do consider(m) end
    end
    if not best then return nil end
    best.hum = best.hum or { Health = 1, MaxHealth = 1 }
    best.level, best.gifted = 0, false
    local name = best.model.Name
    best.avoid = name:find("Cogmower", 1, true) and 13 or name:find("Robo-Hopper", 1, true) and 18 or 6
    best.keep = best.avoid + 13
    best.roam = true
    best.collect_tokens = true
    best.avoid_mobs = true
    best.field_farm = true
    best.rbc_ground = true
    return best
end
SPROUT.rbc_monster_target = monster_target
pcall(function()
    local popup = require(ReplicatedStorage.Gui.RewardsPopUp)
    local Amulets = require(ReplicatedStorage.Amulets)
    local show = popup.__vbh_show or popup.Show
    popup.__vbh_show = show
    popup.Show = function(rewards, ...)
        local res = table.pack(pcall(show, rewards, ...))
        local function settings_for(ty)
            ty = tostring(ty)
            if ty:find("Cog Amulet", 1, true) then return R, ty:match("^(%a+) Cog Amulet") end
            if ty:find("King Beetle Amulet", 1, true) then return CONFIG.amulets.kb, ty end
            if ty:find("Shell Amulet", 1, true) then return CONFIG.amulets.snail, ty end
            return nil
        end
        if XS.script_enabled then
            task.spawn(function()
                for _, v in ipairs(type(rewards) == "table" and rewards or {}) do
                    local S, tier = nil, nil
                    if v.Category == "Amulet" then S, tier = settings_for(v.Type) end
                    if S and (S.auto_amulet or S.keep_old_amulet) then
                        local R = S
                        task.wait(1)
                        local group = Amulets.GetGroup(v.Type)
                        local old = (require(ReplicatedStorage.ClientStatCache):Get("Amulets") or {})[group]
                        local function sum(a, ty)
                            local n = 0
                            for _, m in ipairs(a and a.Mods or {}) do if m.Type == ty then n += tonumber(m.Value) or 0 end end
                            return n
                        end
                        local score = 0
                        local function by_key(a, key)
                            local n = 0
                            local floor = (a == v and tier) and tonumber(R.amulet_min[tier .. "|" .. key]) or nil
                            for _, m in ipairs(a and a.Mods or {}) do
                                local val = tonumber(m.Value) or 0
                                if SPROUT.amulet_mod_key(m) == key and (not floor or val + 1e-6 >= floor) then n += val end
                            end
                            return n
                        end
                        local wanted, missing_req, old_missing_req = {}, false, false
                        for id, on in pairs(R.amulet_want or {}) do
                            local t, key = id:match("^(.-)|(.+)$")
                            if on and t == tier then wanted[key] = true end
                        end
                        for id, on in pairs(R.amulet_req or {}) do
                            local t, key = id:match("^(.-)|(.+)$")
                            if on and t == tier then
                                wanted[key] = true
                                if by_key(v, key) <= 0 then missing_req = true end
                                if by_key(old, key) <= 0 then old_missing_req = true end
                            end
                        end
                        if next(wanted) then
                            for key in pairs(wanted) do
                                local a, b = by_key(old, key), by_key(v, key)
                                local m = math.max(a, b)
                                if m > 0 then score += (b - a) / m end
                            end
                        else
                            for name, on in pairs(R.amulet_stats or {}) do
                                local ty = on and SPROUT.AMULET_STATS[name]
                                if ty then
                                    local a, b = sum(old, ty), sum(v, ty)
                                    local m = math.max(a, b)
                                    if m > 0 then score += (b - a) / m end
                                end
                            end
                        end
                        local keep_new
                        if R.keep_old_amulet and not R.auto_amulet then keep_new = false
                        elseif R.keep_old_amulet then keep_new = next(wanted) ~= nil and not missing_req and score > 0
                        elseif not next(wanted) then keep_new = false
                        elseif not old then keep_new = true
                        elseif missing_req then keep_new = false
                        elseif old_missing_req then keep_new = true
                        else keep_new = score > 0 end
                        if keep_new then
                            fire("ClientAcceptAmulet", group, v.Type, Amulets.ModsDescription(v))
                        else
                            fire("ClientRejectAmulet", group, v.Type)
                        end
                        pcall(popup.Close)
                        break
                    end
                end
            end)
        end
        return table.unpack(res, 2, res.n)
    end
end)
SPROUT.rbc_keep_precision = function()
    if SPROUT.blue() then return false end
    if not R.maintain_precision then return false end
    local ac = challenge()
    return ac ~= nil and (ac.Round or 0) >= (R.precision_round or 1)
end

task_color = function(t)
    if t and t.Color then return t.Color end
    if t and t.Zone then
        for col, list in pairs(COLOR_FIELDS) do if table.find(list, t.Zone) then return col end end
        for col, name in pairs(R.best_field or {}) do if name == t.Zone then return col end end
    end
    return R.preset or "Red"
end
local next_gear, used_material, stars_up = 0, {}, {}
local used_boost, boost_stars = {}, {}
local function rbc_boosts(ac, s, now_up)
    if not R.auto_boosts then return end
    local round = ac.Round or 0
    if not boost_stars.seen then
        boost_stars.seen = true
        for k, v in pairs(now_up) do boost_stars[k] = v end
    end
    local started = {}
    for k, v in pairs(now_up) do started[k] = v and not boost_stars[k] boost_stars[k] = v end
    for _, m in ipairs(SPROUT.RBC_BOOSTS) do
        local name, kind, c = m[1], m[4], R.boosts[m[1]]
        if type(c) == "table" and c.use and round >= (tonumber(c.from_round) or 1) then
            local every = (tonumber(c.every) or m[2]) * (m[3] == "mins" and 60 or 1)
            local due = (c.after_interval and os.clock() - (used_boost[name] or -1e9) >= every)
                or (c.pop and started.pop) or (c.scorch and started.scorch) or (c.gummy and started.gummy)
            if due and kind == "item" then
                do
                    local _, r = get_char()
                    local z = rbc_farm.zone
                    local have = tonumber(s.Eggs and s.Eggs[name:gsub(" ", "")]) or 0
                    if r and z and inside(z, r.Position, 0) and have > 0 then
                        used_boost[name] = os.clock()
                        pcall(function() Events.PlayerActivesCommand:FireServer({ Name = name }) end)
                    end
                end
            end
        end
    end
end
SPROUT.boosts_before_round = function(next_round)
    if not R.auto_boosts then return false end
    local s = stats()
    if not s then return false end
    for _, m in ipairs(SPROUT.RBC_BOOSTS) do
        local name, kind, c = m[1], m[4], R.boosts[m[1]]
        if (kind == "toy" or kind == "sticker") and type(c) == "table" and c.use
            and next_round >= (tonumber(c.from_round) or 1) then
            local every = (tonumber(c.every) or m[2]) * (m[3] == "mins" and 60 or 1)
            local interval_ok = not c.after_interval or os.clock() - (used_boost[name] or -1e9) >= every
            if interval_ok and kind == "toy" then
                local toy, last = dispenser_ready(name)
                if toy and XS.planter_busy and os.clock() - (SPROUT.boost_wait_since or os.clock()) < 10 then
                    SPROUT.boost_wait_since = SPROUT.boost_wait_since or os.clock()
                    set_status("Waiting to use " .. name)
                    task.wait(0.3)
                    return true
                end
                SPROUT.boost_wait_since = nil
                if toy and SPROUT.stop_field_fight() then
                    set_status("Using " .. name .. " before round " .. next_round)
                    XS.planter_busy = true
                    local done = false
                    pcall(function()
                        local plat = toy.Platform
                        local half_up = math.abs(plat.CFrame.RightVector.Y) * plat.Size.X / 2 + math.abs(plat.CFrame.UpVector.Y) * plat.Size.Y / 2
                            + math.abs(plat.CFrame.LookVector.Y) * plat.Size.Z / 2
                        local stand = Vector3.new(plat.Position.X, plat.Position.Y + half_up + 3, plat.Position.Z)
                        local _, r = get_char()
                        if r and r.Position.Y > stand.Y + 1 and not tween_to_position(Vector3.new(stand.X, r.Position.Y, stand.Z)) then return end
                        if not tween_to_position(stand) then return end
                        local t0, fired = os.clock(), 0
                        while os.clock() - t0 < 4 and rbc_on() do
                            local now_last = tonumber(stats() and stats().ToyTimes and stats().ToyTimes[name])
                            if now_last and now_last ~= last then done = true return end
                            if os.clock() - fired >= 0.4 then
                                fired = os.clock()
                                ReplicatedStorage.Events.ToyEvent:FireServer(name)
                            end
                            task.wait(0.1)
                        end
                    end)
                    XS.planter_busy = false
                    if done then used_boost[name] = os.clock() else dispenser_retry_at[name] = os.clock() + 20 end
                    return true
                end
            elseif kind == "sticker" and SPROUT.buff_left("Sticker Stack") <= 0
                and os.clock() - (SPROUT.sticker_used_at or -1e9) > 20 then
                local ok_cd, off = pcall(function() return require(ReplicatedStorage.StickerStack).IsOffCooldown(s) end)
                if ok_cd and off then
                    pcall(function()
                        local d = require(ReplicatedStorage.StickerStack).GetStackData(s)
                        local at = type(d) == "table" and tonumber(d.LastActivateTime)
                        if at and require(ReplicatedStorage.OsTime)() - at < 20 then off = false end
                    end)
                end
                local toy = workspace:FindFirstChild("Toys") and workspace.Toys:FindFirstChild("Sticker Stack")
                local tickets = tonumber(s.Eggs and s.Eggs.Ticket) or 0
                if ok_cd and off and toy and toy:FindFirstChild("Platform") and tickets >= 25
                    and os.clock() >= (SPROUT.sticker_retry_at or 0) and SPROUT.stop_field_fight() then
                    used_boost[name] = os.clock()
                    set_status("Using the Sticker Stack (25 Tickets) before round " .. next_round)
                    local plat = toy.Platform
                    local cf, sz = plat.CFrame, plat.Size
                    local half_up = math.abs(cf.RightVector.Y) * sz.X / 2 + math.abs(cf.UpVector.Y) * sz.Y / 2 + math.abs(cf.LookVector.Y) * sz.Z / 2
                    local SS = require(ReplicatedStorage.StickerStack)
                    local function last_act()
                        local ok, d = pcall(SS.GetStackData, stats())
                        return ok and type(d) == "table" and d.LastActivateTime or nil
                    end
                    local _ = last_act
                    local done = false
                    if tween_to_position(Vector3.new(plat.Position.X, plat.Position.Y + half_up + 3, plat.Position.Z)) then
                        local t_before = tonumber(s.Eggs and s.Eggs.Ticket) or 0
                        task.spawn(function()
                            pcall(function() require(ReplicatedStorage.Events).ClientCall("StickerStackActivate", "Tickets") end)
                        end)
                        task.spawn(function()
                            task.wait(2)
                            local st2 = stats()
                            local t_after = tonumber(st2 and st2.Eggs and st2.Eggs.Ticket) or t_before
                            if t_before - t_after < 25 then
                                SPROUT.sticker_used_at = nil
                                SPROUT.sticker_retry_at = os.clock() + 5
                            end
                        end)
                        task.wait(0.2)
                        done = true
                    end
                    if done then SPROUT.sticker_used_at = os.clock() + 10 else SPROUT.sticker_retry_at = os.clock() + 20 end
                    return true
                end
            end
        end
    end
    return false
end
local function rbc_gear(ac, s, t)
    local round = ac.Round or 0
    if os.clock() >= next_gear then
        next_gear = os.clock() + 4
        local col = task_color(t)
        local function equip(want, now, category)
            if want and want ~= now then
                pcall(function() Events.ItemPackageEvent:InvokeServer("Equip", { Mute = true, Type = want, Category = category }) end)
            end
        end
        if R.auto_mask and round >= (R.mask_round or 1) then
            equip(R.mask[col], s.EquippedAccessories and s.EquippedAccessories.Hat, "Accessory")
        end
        if R.auto_tool and round >= (R.tool_round or 1) then
            equip(R.tool[col], s.EquippedCollector, "Collector")
        end
    end
    if R.auto_boosts then
        local parts = workspace:FindFirstChild("Particles")
        local function up(n) local f = parts and parts:FindFirstChild(n) return f ~= nil and #f:GetChildren() > 0 end
        local pop = false
        pcall(function() pop = require(ReplicatedStorage.LocalPopStarManager).CharToStar(local_player.Character) ~= nil end)
        pcall(rbc_boosts, ac, s, { pop = pop, scorch = up("ScorchingStars"), gummy = up("GummyStars") })
    end
    if R.auto_materials then
        local parts = workspace:FindFirstChild("Particles")
        local function folder_up(n) local f = parts and parts:FindFirstChild(n) return f ~= nil and #f:GetChildren() > 0 end
        local pop = false
        pcall(function() pop = require(ReplicatedStorage.LocalPopStarManager).CharToStar(local_player.Character) ~= nil end)
        local now_up = { pop = pop, scorch = folder_up("ScorchingStars"), gummy = folder_up("GummyStars") }
        if not stars_up.seen then
            stars_up.seen = true
            for k, v in pairs(now_up) do stars_up[k] = v end
        end
        local started = {}
        for k, v in pairs(now_up) do started[k] = v and not stars_up[k] stars_up[k] = v end
        local function use(name) pcall(function() Events.PlayerActivesCommand:FireServer({ Name = name }) end) end
        for _, m in ipairs(SPROUT.RBC_MATERIALS) do
            local name, c = m[1], R.materials[m[1]]
            if type(c) == "table" and c.use and round >= (tonumber(c.from_round) or 1) then
                local every = (tonumber(c.every) or m[2]) * (m[3] == "mins" and 60 or 1)
                if not used_material[name] then
                    local left = SPROUT.buff_left(name)
                    if left > 0 then
                        local dur = left
                        pcall(function() dur = require(ReplicatedStorage.Gui.TileDisplay.BuffTile).GetBuffTile(name).TimerDur or left end)
                        used_material[name] = os.clock() - math.max(0, dur - left)
                    end
                end
                local due = os.clock() - (used_material[name] or -1e9) >= every
                if (c.after_interval and due) or (c.pop and started.pop) or (c.scorch and started.scorch) or (c.gummy and started.gummy) then
                    local covered = ({ Oil = true, Glue = true, Enzymes = true, ["Red Extract"] = true, ["Blue Extract"] = true,
                        ["Tropical Drink"] = true, ["Purple Potion"] = true })[name]
                    local key = name:gsub(" ", "")
                    local before = tonumber(s.Eggs and s.Eggs[key])
                    if covered and SPROUT.buff_left("Super Smoothie") > 1 then
                        before = 0
                    end
                    if before == nil or before > 0 then
                        used_material[name] = os.clock()
                        use(name)
                        if before then
                            local wait_every = every
                            task.delay(1.5, function()
                                local st = stats()
                                local now_n = st and tonumber(st.Eggs and st.Eggs[key])
                                if now_n and now_n >= before then used_material[name] = os.clock() - wait_every + 15 end
                            end)
                        end
                    end
                end
                if name == "Stinger" and c.star_saw and os.clock() - (used_material.star_saw or -1e9) >= 30 then
                    used_material.star_saw = os.clock()
                    task.spawn(function() for _ = 1, 3 do use("Stinger") task.wait(0.35) end end)
                end
            end
        end
    end
end

local DRIVE_MIN_ROUND, GLITCHED_MIN_ROUND = 5, 15
local next_drive_use, drive_refused = 0, {}
local function digital_in_hive(ac, s)
    local ok, found = pcall(function()
        local ST = require(ReplicatedStorage.StatTools)
        for xk, col in pairs(ac.ActiveBees or {}) do
            local x = tonumber(tostring(xk):match("%d+"))
            for yk in pairs(type(col) == "table" and col or {}) do
                local y = tonumber(tostring(yk):match("%d+"))
                local file = x and y and ST.GetBeeFile(s, x, y)
                if file and file.Type == "Digital" then return true end
            end
        end
        return false
    end)
    return ok and found == true
end
local function quest_colours(ac, s)
    local out = {}
    local tasks = ac.ActiveQuest and ac.ActiveQuest.Tasks
    if type(tasks) ~= "table" then return out end
    local ok, prog = pcall(function() return require(ReplicatedStorage.Quests):GetProgression(tasks, s) end)
    for i, t in ipairs(tasks) do
        local done = ok and type(prog) == "table" and prog[i] and (tonumber(prog[i][1]) or 0) >= 1
        if not done and type(t) == "table" then
            if type(t.Color) == "string" then out[t.Color] = true end
            if t.Zone then
                for col, list in pairs(COLOR_FIELDS) do if table.find(list, t.Zone) then out[col] = true end end
            end
        end
    end
    return out
end
local function blue_r20_drive(ac, s)
    if not SPROUT.is_blue_hive() or (ac.Round or 0) < 20 or os.clock() < next_drive_use then return false end
    if not digital_in_hive(ac, s) then return false end
    local have = tonumber(s.Eggs and s.Eggs.BlueDrive) or 0
    if have <= 0 or drive_refused.Blue == ac.Round or SPROUT.buff_left("Blue Drive") > 0 then return false end
    next_drive_use = os.clock() + 1
    local name = "Blue Drive"
    pcall(function() name = require(ReplicatedStorage.EggTypes).Get("BlueDrive").DisplayName or name end)
    set_status("Using a Blue Drive (round " .. tostring(ac.Round) .. ")")
    fire("PlayerActivesCommand", { Name = name })
    task.delay(0.8, function()
        local now = stats()
        local left = now and now.Eggs and tonumber(now.Eggs.BlueDrive) or have
        if left >= have then drive_refused.Blue = ac.Round end
    end)
    return true
end
local function use_drives(ac, s)
    if blue_r20_drive(ac, s) then return end
    if type(R.drives_use) ~= "table" or not next(R.drives_use) or os.clock() < next_drive_use then return end
    next_drive_use = os.clock() + 1
    local round = ac.Round or 0
    local min_round = tonumber(R.drive_round) or DRIVE_MIN_ROUND
    if round < math.min(min_round, GLITCHED_MIN_ROUND) then return end
    if not digital_in_hive(ac, s) then return end
    local colours = quest_colours(ac, s)
    for _, col in ipairs({ "White", "Red", "Blue", "Glitched" }) do
        local key = col .. "Drive"
        local have = tonumber(s.Eggs and s.Eggs[key]) or 0
        local wanted = (col == "Glitched" and round >= GLITCHED_MIN_ROUND) or (col ~= "Glitched" and round >= min_round and colours[col] == true)
        if col == "Blue" and SPROUT.is_blue_hive() and round < 20 and have <= 1 then wanted = false end
        if R.drives_use[col] and wanted and have > 0 and drive_refused[col] ~= ac.Round then
            local name = col .. " Drive"
            pcall(function() name = require(ReplicatedStorage.EggTypes).Get(key).DisplayName or name end)
            local reset_now = R.reset_drives and (not R.reset_full or ((type(R.drives) == "table" and R.drives[col]) and have >= 5))
            if reset_now then
                SPROUT.stop_field_fight()
                SPROUT.swing = false
                local used = 0
                while rbc_on() and have > 0 and used < 10 do
                    if SPROUT.buff_left(col .. " Drive") > 0 then
                        local c, _, h = get_char()
                        if not (c and h) then break end
                        set_status(string.format("Resetting to use another %s (%d left)", name, have))
                        h.Health = 0
                        pcall(function() c:BreakJoints() end)
                        local t0 = os.clock()
                        while alive() and rbc_on() and os.clock() - t0 < 15 do
                            local nc = local_player.Character
                            if nc and nc ~= c and get_char() then break end
                            task.wait(0.2)
                        end
                        task.wait(0.8)
                        if not rbc_on() then break end
                    end
                    set_status(string.format("Using %s (%d left)", name, have))
                    local before = have
                    fire("PlayerActivesCommand", { Name = name })
                    local t1, dropped = os.clock(), false
                    while os.clock() - t1 < 3 do
                        task.wait(0.2)
                        local s3 = stats()
                        local now_have = tonumber(s3 and s3.Eggs and s3.Eggs[key]) or before
                        if now_have < before then have, dropped = now_have, true break end
                    end
                    if not dropped then drive_refused[col] = ac.Round break end
                    used += 1
                    if col == "Blue" and SPROUT.is_blue_hive() and round < 20 and have <= 1 then break end
                end
                SPROUT.swing = true
                return
            end
            fire("PlayerActivesCommand", { Name = name })
            task.delay(0.8, function()
                local now = stats()
                local left = now and now.Eggs and tonumber(now.Eggs[key]) or have
                if left >= have then drive_refused[col] = ac.Round end
            end)
            return
        end
    end
end

local DROP_RADIUS, DROP_WAIT, DROP_MAX, COG_RADIUS = 45, 5, 12, 80
local function fight_and_collect(target, collect_drops)
    local landed = {}
    local folder = collect_drops and workspace:FindFirstChild("Collectibles")
    local watch = folder and folder.ChildAdded:Connect(function(t)
        if t:IsA("BasePart") then landed[t] = true end
    end)
    local ok, killed = pcall(ground_and_collect, target)
    if collect_drops and ok and (killed or not target.model.Parent) then
        set_status("Collecting the drops")
        local died_at = target.root.Position
        local drops = {}
        local t0 = os.clock()
        local function wanted(t)
            if not t.Parent or not t:IsA("BasePart") then return false end
            local d = flat_dist(t.Position, died_at)
            return d <= DROP_RADIUS or (d <= COG_RADIUS and SPROUT.is_cog_token(t))
        end
        while rbc_on() and os.clock() - t0 < DROP_WAIT do
            for t in pairs(landed) do if wanted(t) then drops[t] = true end end
            local col = workspace:FindFirstChild("Collectibles")
            for _, t in ipairs(col and col:GetChildren() or {}) do
                if SPROUT.is_cog_token(t) and wanted(t) then drops[t] = true end
            end
            if next(drops) then break end
            task.wait(0.1)
        end
        if next(drops) and rbc_on() then
            local join = folder.ChildAdded:Connect(function(t)
                task.defer(function() if wanted(t) then drops[t] = true end end)
            end)
            local was = XS.engaging
            XS.engaging = false
            SPROUT.cog_tried = SPROUT.cog_tried or setmetatable({}, { __mode = "k" })
            for tk in pairs(drops) do SPROUT.cog_tried[tk] = true end
            pcall(SPROUT.sweep_planter_drops, drops, os.clock() + DROP_MAX, 0.25)
            for tk in pairs(drops) do SPROUT.cog_tried[tk] = true end
            XS.engaging = was
            join:Disconnect()
        end
    end
    if watch then watch:Disconnect() end
end

local PRECISION_URGENT = 12
local function hold_precision(ac, urgent_only)
    if not R.maintain_precision then return false end
    if not urgent_only and (ac and ac.Round or 1) < (R.precision_round or 1) then return false end
    local combo, left = 0, 0
    if SPROUT.precision_info then combo, left = SPROUT.precision_info() end
    if combo <= 0 then return false end
    if urgent_only and (left or 0) > PRECISION_URGENT then return false end
    local z = ((not ac or ac.RoundState ~= "Running") and field("Rose Field")) or rbc_farm.zone or best_field_for(R.preset or "Red") or field("Pepper Patch")
    if not z then return false end
    set_status("Keeping Precision up in " .. z.Name)
    SPROUT.swing = true
    farm_step(z)
    return true
end
SPROUT.precision_trip_hold = function(ac, need)
    if SPROUT.blue() then return false end
    if not R.maintain_precision then return false end
    local combo, left = 0, 0
    if SPROUT.precision_info then combo, left = SPROUT.precision_info() end
    if combo <= 0 or left > (need or 20) then return false end
    if XS.planter_busy then return false end
    XS.engaging = true
    local z
    if ac and ac.RoundState == "Running" then
        local _, r = get_char()
        local zones = workspace:FindFirstChild("FlowerZones")
        for _, fz in ipairs((r and zones) and zones:GetChildren() or {}) do
            if fz:IsA("BasePart") and inside(fz, r.Position, 0) then z = fz break end
        end
    else
        z = field("Rose Field") or rbc_farm.zone
    end
    if not z then return false end
    set_status(("Refreshing Precision first (x%d, %ds left)"):format(combo, math.floor(left)))
    SPROUT.swing = true
    farm_step(z)
    return true
end
local BUILD_MAX = 180
local build_since = nil
SPROUT.build_precision_first = function()
    if SPROUT.blue() then return false end
    if not R.maintain_precision or (R.precision_round or 1) > 1 then build_since = nil return false end
    local combo = SPROUT.precision_info and SPROUT.precision_info() or 0
    if combo >= 10 then build_since = nil return false end
    build_since = build_since or os.clock()
    if os.clock() - build_since > BUILD_MAX then return false end
    local z = field("Rose Field")
    if not z then return false end
    set_status(("Building 10x Precision in Rose Field (x%d)"):format(combo))
    SPROUT.swing = true
    farm_step(z)
    return true
end
SPROUT.build_precision_reset = function() build_since = nil end
local CONVERT_AT, HIVE_FALLBACK = 0.9, 45
local full_since = nil

local time_label, time_label_looked = nil, 0
local function round_time_left()
    if not (time_label and time_label.Parent) then
        time_label = nil
        if os.clock() - time_label_looked < 5 then return nil end
        time_label_looked = os.clock()
        local pg = local_player:FindFirstChildOfClass("PlayerGui")
        for _, d in ipairs(pg and pg:GetDescendants() or {}) do
            if d.Name == "TimeLabel" and d:IsA("TextLabel") and d.Text:sub(1, 5) == "TIME:" then time_label = d break end
        end
        if not time_label then return nil end
    end
    local secs, any = 0, false
    for n in time_label.Text:sub(6):gmatch("%d+") do secs = secs * 60 + tonumber(n) any = true end
    return any and secs or nil
end
SPROUT.rbc_time_left = round_time_left
local function quest_fraction(ac, s)
    local tasks = ac.ActiveQuest and ac.ActiveQuest.Tasks
    if type(tasks) ~= "table" or #tasks == 0 then return nil end
    local ok, prog = pcall(function() return require(ReplicatedStorage.Quests):GetProgression(tasks, s) end)
    if not ok or type(prog) ~= "table" then return nil end
    local f = 1
    for i in ipairs(tasks) do f = math.min(f, tonumber(prog[i] and prog[i][1]) or 0) end
    return f
end
local last_chance = { key = nil, done = false, samples = {} }
local function last_chance_drives(ac, s)
    local key = tostring(ac.Seed or "") .. ":" .. tostring(ac.Round)
    if last_chance.key ~= key then last_chance.key, last_chance.done, last_chance.samples, last_chance.waiting = key, false, {}, false end
    if last_chance.done then
        if not last_chance.waiting then return false end
        local p = SPROUT.robo_bear_pos and SPROUT.robo_bear_pos()
        local _, r = get_char()
        if p and r and (r.Position - p).Magnitude > 15 then tween_to_position(p + Vector3.new(0, 3, 8)) end
        set_status("Round lost: waiting at the Robo Bear")
        task.wait(0.5)
        return true
    end
    local left = round_time_left()
    if not left or left > 40 then return false end
    local f = quest_fraction(ac, s)
    if not f or f >= 1 then return false end
    local now, samples = os.clock(), last_chance.samples
    table.insert(samples, { t = now, f = f })
    while #samples > 1 and now - samples[1].t > 20 do table.remove(samples, 1) end
    local span = now - samples[1].t
    local rate = span >= 8 and (f - samples[1].f) / span or nil
    if not (left <= 10 or (rate and f + rate * left < 0.97)) then return false end
    last_chance.done = true
    local cogs = tonumber(s.Eggs and s.Eggs.Cog) or 0
    if cogs <= 0 then return false end
    SPROUT.stop_field_fight()
    set_status(string.format("Round looks lost (%ds left, %d%%): spending %d cogs on drives", left, math.floor(f * 100), cogs))
    local n = buy_drives() or 0
    last_chance.waiting = n > 0
    return true
end

local function play_round(ac, s)
    pcall(rbc_gear, ac, s, current_task(ac, s))
    pcall(use_drives, ac, s)
    local ok_lc, spent = pcall(last_chance_drives, ac, s)
    if ok_lc and spent then return end
    if R.kill_gold and (ac.Round or 0) <= (R.gold_max_round or 25) then
        local gold = monster_target("Golden Cogmower")
        if gold then
            if not SPROUT.stop_field_fight() then return end
            set_status("Fighting a Golden Cogmower")
            SPROUT.swing = true
            fight_and_collect(gold, true)
            return
        end
    end
    do
        SPROUT.cog_tried = SPROUT.cog_tried or setmetatable({}, { __mode = "k" })
        local col = workspace:FindFirstChild("Collectibles")
        local _, r = get_char()
        local cogs = {}
        for _, tk in ipairs(col and r and col:GetChildren() or {}) do
            if tk:IsA("BasePart") and not SPROUT.cog_tried[tk] and SPROUT.is_cog_token(tk) and flat_dist(tk.Position, r.Position) < 250 then
                SPROUT.cog_tried[tk] = true
                cogs[tk] = true
            end
        end
        if next(cogs) and SPROUT.stop_field_fight() then
            set_status("Collecting cogs")
            SPROUT.swing = true
            local was = XS.engaging
            XS.engaging = false
            pcall(SPROUT.sweep_planter_drops, cogs, os.clock() + 12, 0.25)
            XS.engaging = was
            return
        end
    end
    local t = current_task(ac, s)
    if not t then
        SPROUT.stop_field_fight()
        SPROUT.swing = false
        set_status("Round " .. tostring(ac.Round) .. " done")
        fire("RoboBearRoundEnd", false)
        local t0 = os.clock()
        while rbc_on() and os.clock() - t0 < 5 do
            local now_ac = challenge()
            if not now_ac or now_ac.Round ~= ac.Round or now_ac.RoundState ~= "Running" then break end
            if hold_precision(ac) then task.wait() else task.wait(0.2) end
        end
        return
    end
    local full, pollen, cap = bag_full()
    SPROUT.convert_on_target = cap > 0 and pollen >= cap * CONVERT_AT
    if not full then full_since = nil end
    if full then
        full_since = full_since or os.clock()
        if os.clock() - full_since > HIVE_FALLBACK then
            if SPROUT.precision_trip_hold(ac, 40) then return end
            full_since = nil
            SPROUT.convert_on_target = false
            convert_at_hive(t.Type == "Convert Pollen" or t.Type == "Make Honey")
            return
        end
    end
    if t.Type == "Defeat Monsters" then
        local kind = t.MonsterType or t.Monster
        local roams = type(kind) == "string" and kind:find("Cogmower", 1, true) ~= nil
        local target = roams and monster_target(kind)
        if target then
            if not SPROUT.stop_field_fight() then return end
            local where = nil
            local zones = workspace:FindFirstChild("FlowerZones")
            for _, fz in ipairs(zones and zones:GetChildren() or {}) do
                if fz:IsA("BasePart") and inside(fz, target.root.Position, 0) then where = fz break end
            end
            local home = where or best_field_for(R.preset or "Red") or field("Pepper Patch")
            local round_now = ac.Round
            if home and (sprinkled_zone ~= home or sprinkled_round ~= round_now) then
                sprinkled_zone, sprinkled_round = home, round_now
                set_status("Placing sprinkler in " .. home.Name)
                place_sprinklers(home)
                return
            end
            set_status("Fighting " .. tostring(kind or "monsters"))
            SPROUT.swing = true
            fight_and_collect(target, type(kind) == "string" and kind:find("Golden", 1, true) ~= nil)
            return
        end
    end
    local z
    if t.Type == "Defeat Monsters" then
        z = sprinkled_zone or best_field_for(R.preset or "Red") or field("Pepper Patch")
    elseif t.Zone then z = field(t.Zone)
    elseif t.Color then z = best_field_for(t.Color)
    elseif not z then z = best_field_for(R.preset or "Red") or field("Pepper Patch") end
    if z then SPROUT.rbc_next_field = z.Name end
    set_status("Round " .. tostring(ac.Round) .. ": " .. tostring(t.Type) .. (z and (" @ " .. z.Name) or ""))
    farm_step(z, (R.goo_method or "Gumdrops") == "Gumdrops" and SPROUT.goo_owed(ac, s))
end

local robo_npc_pos
local function robo_bear_pos()
    if robo_npc_pos then return robo_npc_pos end
    for _, d in ipairs(workspace:GetDescendants()) do
        if d.Name == "Robo Bear" and (d:IsA("Model") or d:IsA("BasePart")) then
            local ok, cf = pcall(function() return d:GetPivot() end)
            if ok then robo_npc_pos = cf.Position break end
        end
    end
    return robo_npc_pos
end
SPROUT.robo_bear_pos = robo_bear_pos
local function talk_to_robo_bear(tag)
    local p = robo_bear_pos()
    if not p then set_status("Can't find the Robo Bear") task.wait(2) return end
    local _, r = get_char()
    if r and (r.Position - p).Magnitude > 12 then tween_to_position(p + Vector3.new(0, 3, 8)) end
    local _, r2 = get_char()
    if not XS.script_enabled or not rbc_on() or not r2 or (r2.Position - p).Magnitude > 20 then return end
    fire("SelectNPCOption", tag)
    task.wait(0.4)
end

local DRIVE_ORDER = { "White", "Red", "Blue", "Glitched" }
local DRIVE_CAP = 5
local function drive_affordable(col, s)
    if not s then return false end
    if ((s.Eggs and s.Eggs[col .. "Drive"]) or 0) >= DRIVE_CAP then return false end
    local ok, cost = pcall(function()
        local b = require(ReplicatedStorage.BundleTypes).Get("Robo Bear " .. col .. " Drive")
        return b and b.Cost and b.Cost(s)
    end)
    if not ok or type(cost) ~= "table" then return true end
    for _, c in ipairs(cost) do
        local amt = tonumber(c.Amount) or 0
        if c.Category == "Honey" then
            if (tonumber(s.Honey) or 0) < amt then return false end
        elseif c.Category == "Eggs" and c.Type then
            if ((s.Eggs and tonumber(s.Eggs[c.Type])) or 0) < amt then return false end
        end
    end
    return true
end
buy_drives = function()
    local s0 = stats()
    local need_blue = SPROUT.is_blue_hive() and ((s0 and s0.Eggs and tonumber(s0.Eggs.BlueDrive)) or 0) <= 0
    local function want(col, st)
        if R.drives[col] then return true end
        return col == "Blue" and SPROUT.is_blue_hive() and ((st and st.Eggs and tonumber(st.Eggs.BlueDrive)) or 0) <= 0
    end
    if (type(R.drives) ~= "table" or not next(R.drives)) and not need_blue then return 0 end
    if type(R.drives) ~= "table" then R.drives = {} end
    local any_ok = false
    for _, col in ipairs(DRIVE_ORDER) do
        if want(col, s0) and drive_affordable(col, s0) then any_ok = true break end
    end
    if not any_ok then return 0 end
    local shops = workspace:FindFirstChild("Shops")
    local shop = shops and shops:FindFirstChild("RoboBearChallenge")
    local zone = shop and shop:FindFirstChildWhichIsA("BasePart")
    if zone then tween_to_position(zone.Position + Vector3.new(0, zone.Size.Y / 2 + 3, 0)) end
    local ok_ev, Ev = pcall(require, ReplicatedStorage.Events)
    local total = 0
    local any = true
    local function next_colour(st)
        local best, bn, bi = nil, math.huge, math.huge
        local start = table.find(DRIVE_ORDER, SPROUT.last_drive_bought or "") or 0
        if want("Blue", st) and not R.drives.Blue and drive_affordable("Blue", st) then return "Blue" end
        for i, col in ipairs(DRIVE_ORDER) do
            if want(col, st) and drive_affordable(col, st) then
                local n = (st and st.Eggs and tonumber(st.Eggs[col .. "Drive"])) or 0
                local turn = (i - start - 1) % #DRIVE_ORDER
                if n < bn or (n == bn and turn < bi) then best, bn, bi = col, n, turn end
            end
        end
        return best
    end
    while any and rbc_on() and total < 100 do
        any = false
        local s1 = stats()
        for _, col in ipairs({ next_colour(s1) }) do
            if want(col, s1) and rbc_on() and drive_affordable(col, s1) then
                local pkg = { Category = "Bundle", Type = "Robo Bear " .. col .. " Drive", Amount = 1 }
                local ok, bought = pcall(function()
                    if ok_ev and type(Ev) == "table" and Ev.ClientCall then
                        return Ev.ClientCall("ItemPackageEvent", "Purchase", pkg)
                    end
                    return Events.ItemPackageEvent:InvokeServer("Purchase", pkg)
                end)
                if ok and bought then
                    any = true
                    total += 1
                    SPROUT.last_drive_bought = col
                    set_status("Bought " .. col .. " Drive (" .. total .. ")")
                    task.wait(0.15)
                    s1 = stats()
                end
            end
        end
    end
    return total
end

local PASS_FILE = "vbhgr_robopass_buy_" .. user_id .. ".json"
local function try_buy_pass(s)
    if not R.auto_buy_pass then return false end
    local saved = read_json(PASS_FILE)
    local last = saved and tonumber(saved.at) or 0
    if os.time() - last < (tonumber(R.pass_cooldown) or 0) * 60 then return false end
    local toys = workspace:FindFirstChild("Toys")
    local toy = toys and toys:FindFirstChild("Robo Pass Dispenser")
    local plat = toy and toy:FindFirstChild("Platform")
    if not plat then return false end
    local cost = toy:FindFirstChild("CostAmount") and toy.CostAmount.Value or 50
    local tickets = (s and s.Eggs and tonumber(s.Eggs.Ticket)) or 0
    local before = (s and s.Eggs and tonumber(s.Eggs.RoboPass)) or 0
    local cap = 10
    pcall(function() cap = require(ReplicatedStorage.EggTypes).Get("RoboPass").Capacity or 10 end)
    if tickets < cost or before >= cap then return false end
    set_status("Buying a Robo Pass")
    local half_up = math.abs(plat.CFrame.RightVector.Y) * plat.Size.X / 2 + math.abs(plat.CFrame.UpVector.Y) * plat.Size.Y / 2
        + math.abs(plat.CFrame.LookVector.Y) * plat.Size.Z / 2
    local stand = Vector3.new(plat.Position.X, plat.Position.Y + half_up + 3, plat.Position.Z)
    if not tween_to_position(stand) or not rbc_on() then return false end
    fire("ToyEvent", "Robo Pass Dispenser")
    local t0 = os.clock()
    while os.clock() - t0 < 4 do
        local now = stats()
        local n = now and now.Eggs and tonumber(now.Eggs.RoboPass) or before
        if n > before then
            write_json(PASS_FILE, { at = os.time() })
            return true
        end
        task.wait(0.2)
    end
    return false
end

local help = { field = nil, last_follow = 0 }
local function the_main()
    for name, info in pairs(roster) do
        if name ~= local_player.Name and info.role == "main" then return name, info end
    end
    return nil
end
SPROUT.rbc_help = function()
    SPROUT.stop_field_fight()
    if not find_own_hive() then
        set_status("Claiming a hive")
        if not claim_hive() then task.wait(1) end
        return
    end
    local name, info = the_main()
    if info and type(info.jobId) == "string" and info.jobId ~= "" and info.jobId ~= game.JobId then
        if os.clock() - help.last_follow >= 30 then
            help.last_follow = os.clock()
            set_status("Joining " .. name)
            if not wait_min_server_time() then return end
            XS.teleport_failed = false
            XS.teleporting_until = os.clock() + 25
            cloud.pause()
            SPROUT.quiet(20)
            SPROUT.note_teleport()
            pcall(TeleportService.TeleportToPlaceInstance, TeleportService, place_id, info.jobId, local_player)
            local t0 = os.clock()
            while alive() and not XS.teleport_failed and os.clock() - t0 < 20 do task.wait(0.25) end
            cloud.resume()
            XS.teleporting_until = 0
        else
            set_status("Waiting to join " .. name)
            task.wait(0.5)
        end
        return
    end
    if info and type(info.field) == "string" and info.field ~= "" and field(info.field) then
        help.field = info.field
    elseif info and type(info.status) == "string" then
        local f = info.status:match("@ (.+)$") or info.status:match("[Ss]prinkler in (.+)$")
        if f then
            f = f:gsub("%s+$", "")
            if field(f) then
                help.field = f
            elseif #f >= 3 then
                local hit, hits = nil, 0
                local zones = workspace:FindFirstChild("FlowerZones")
                for _, zz in ipairs(zones and zones:GetChildren() or {}) do
                    local n = zz.Name
                    if zz:IsA("BasePart") and not n:find("Brick", 1, true) and n ~= "Ant Field" and n ~= "Hub Field"
                        and n:sub(1, #f) == f then
                        hit, hits = n, hits + 1
                    end
                end
                if hits == 1 then help.field = hit end
            end
        end
    end
    local z = (help.field and field(help.field)) or best_field_for(R.preset or "Red") or field("Pepper Patch")
    if not z then task.wait(0.5) return end
    if bag_full() and os.clock() >= ((SPROUT.convert_fail or {}).until_t or 0) then convert_at_hive(false) return end
    set_status("Helping " .. (name or "(no main on the relay)") .. " @ " .. z.Name)
    farm_step(z, false)
end

local last_start_try = 0
local planter_window_since, planters_done_for = nil, nil
local function planters_before_round(round_key)
    local any_disp = false
    for _, on in pairs(CONFIG.dispensers) do if on then any_disp = true break end end
    if not (CONFIG.planters.auto or any_disp) or planters_done_for == round_key then return false end
    if not planter_window_since then
        local due = (CONFIG.planters.auto and (not SPROUT.planters_due_now or SPROUT.planters_due_now()))
            or (any_disp and (not SPROUT.dispensers_due_now or SPROUT.dispensers_due_now()))
        if not due then planters_done_for = round_key return false end
    end
    local now = os.clock()
    if not planter_window_since then
        planter_window_since = now
        SPROUT.rbc_planter_window = true
        XS.engaging = false
    end
    local elapsed = now - planter_window_since
    if (elapsed > 3 and not XS.planter_busy and not XS.planters_pending and not XS.dispensers_pending) or elapsed > 120 then
        planter_window_since, planters_done_for = nil, round_key
        SPROUT.rbc_planter_window = false
        return false
    end
    SPROUT.stop_field_fight()
    SPROUT.swing = false
    set_status("Planters / dispensers before the next round")
    task.wait(0.3)
    return true
end

SPROUT.rbc_run = function()
    XS.engaging = not SPROUT.rbc_planter_window
    if R.help_main then
        SPROUT.rbc_help()
        return
    end
    local ac, s = challenge()
    if s and SPROUT.rbc_info then SPROUT.rbc_info(ac, (s.Eggs and s.Eggs.Cog) or 0, (s.Eggs and s.Eggs.RoboPass) or 0) end
    if not find_own_hive() then
        SPROUT.stop_field_fight()
        set_status("Claiming a hive")
        if not claim_hive() then task.wait(1) end
        return
    end
    if not (ac and (choosing(ac) or ac.RoundState == "Running")) and SPROUT.precision_trip_hold(ac, 20) then return end
    if ac and ac.RoundState == "Lost" then
        SPROUT.stop_field_fight()
        local key = tostring(ac.Seed or "")
        if SPROUT.lost_shopped ~= key then
            SPROUT.lost_shopped = key
            local cogs = tonumber(s and s.Eggs and s.Eggs.Cog) or 0
            local n = 0
            if cogs > 0 then
                SPROUT.drive_shopping = true
                local ok, r = pcall(buy_drives)
                n = ok and tonumber(r) or 0
                SPROUT.drive_shopping = false
            end
        end
        ac = nil
    end
    if not ac then
        SPROUT.swing = false
        local passes = (s and s.Eggs and s.Eggs.RoboPass) or 0
        if passes <= 0 then
            if try_buy_pass(s) then return end
            set_status("No Robo Pass to start a challenge")
            task.wait(1)
        elseif planters_before_round("new") then
            return
        elseif SPROUT.boosts_before_round(1) then
            return
        elseif SPROUT.build_precision_first() then
            return
        elseif os.clock() - last_start_try > 6 then
            last_start_try = os.clock()
            planters_done_for = nil
            set_status("Starting a challenge")
            talk_to_robo_bear("StartRoboBearChallenge")
        elseif not hold_precision(nil, true) then
            task.wait(0.3)
        end
        return
    end
    if choosing(ac) then
        SPROUT.stop_field_fight()
        SPROUT.swing = false
        if false then
            if ac.RoundState == "ChoosingUpgrades" and os.clock() - last_upgrade_event > UPGRADE_SCREEN_WAIT
                and type(ac.ActiveUpgradeOptions) == "table" then
                last_upgrade_event = os.clock()
                task.spawn(on_upgrade_options, ac.ActiveUpgradeOptions)
            end
            return
        end
        if ac.RoundState == "ChoosingUpgrades" and os.clock() - last_upgrade_event > UPGRADE_SCREEN_WAIT
            and type(ac.ActiveUpgradeOptions) == "table" then
            last_upgrade_event = os.clock()
            task.spawn(on_upgrade_options, ac.ActiveUpgradeOptions)
        end
        if ac.RoundState == "ChoosingQuest" and not ac.PickedQuest and type(ac.ActiveQuestOptions) == "table"
            and os.clock() - (SPROUT.last_quest_event or 0) > 8 then
            SPROUT.last_quest_event = os.clock()
            task.spawn(on_quest_options, ac.ActiveQuestOptions, SPROUT.quest_reroll_total)
        end
        task.wait(0.3)
        return
    end
    if ac.RoundState == "Running" and round_running(s) then
        SPROUT.build_precision_reset()
        if R.disable_at_round and (ac.Round or 0) > (R.end_round or 25) then
            set_status("Reached round " .. tostring(R.end_round) .. ": RBC off")
            if SPROUT.set_rbc_start then SPROUT.set_rbc_start(false) end
            return
        end
        if R.end_at_round and (ac.Round or 0) > (R.end_round or 25) then
            if drives_bought_for ~= ac.Round then
                drives_bought_for = ac.Round
                SPROUT.stop_field_fight()
                buy_drives()
            end
            set_status("Ending challenge at round " .. tostring(R.end_round))
            fire("RoboBearRoundEnd", true)
            task.wait(3)
            return
        end
        play_round(ac, s)
        return
    end
    SPROUT.stop_field_fight()
    SPROUT.swing = false
    if os.clock() - last_upgrade_event < 4 then
        task.wait(0.3)
        return
    end
    if R.disable_at_round and (ac.Round or 0) >= (R.end_round or 25) then
        set_status("Reached round " .. tostring(R.end_round) .. ": RBC off")
        if SPROUT.set_rbc_start then SPROUT.set_rbc_start(false) end
        return
    end
    if ac.RoundState == "Complete" then
        local next_round = (ac.Round or 0) + 1
        if drives_bought_for ~= next_round and buy_drives then
            drives_bought_for = next_round
            pcall(buy_drives)
            return
        end
        if planters_before_round(ac.Round or 0) then return end
        if SPROUT.boosts_before_round((ac.Round or 0) + 1) then return end
    elseif os.clock() - last_start_try <= 8 then
        set_status("Waiting for the choices")
        task.wait(0.2)
        return
    end
    if os.clock() - last_start_try > 8 then
        last_start_try = os.clock()
        local next_round = (ac.Round or 0) + 1
        set_status(R.end_at_round and next_round > (R.end_round or 25) and "Ending challenge" or ("Starting round " .. next_round))
        talk_to_robo_bear("StartRoboBearChallengeRound")
    elseif ac.RoundState ~= "Complete" or not hold_precision(ac, true) then
        task.wait(0.3)
    end
end

SPROUT.rbc_stop = function()
    task.spawn(SPROUT.stop_field_fight)
    SPROUT.swing = false
    XS.engaging = false
end
end)()
