local print, warn = function() end, function() end

if setthreadidentity then
    local mt = getmetatable(task)
    local real_task = type(mt) == "table" and rawget(mt, "vbh_real") or task
    local raw_set = type(mt) == "table" and rawget(mt, "vbh_set") or setthreadidentity
    local raw_get = getthreadidentity
    local guard = { until_t = 0 }
    if raw_get then
        setthreadidentity = function(n)
            if os.clock() < guard.until_t then return end
            local ok, cur = pcall(raw_get)
            if ok and cur == n then return end
            return raw_set(n)
        end
    end
    task = setmetatable({
        wait = function(...)
            local r = real_task.wait(...)
            while os.clock() < guard.until_t do real_task.wait(0.25) end
            pcall(setthreadidentity, 8)
            return r
        end,
    }, { __index = real_task, vbh_real = real_task, vbh_set = raw_set, vbh_guard = guard })
end

if not LPH_OBFUSCATED then
    LPH_NO_VIRTUALIZE = function(f) return f end
end

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local TeleportService   = game:GetService("TeleportService")
local HttpService       = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService      = game:GetService("TweenService")
local UserInputService  = game:GetService("UserInputService")

pcall(function()
    local t0 = os.clock()
    while not Players.LocalPlayer and os.clock() - t0 < 10 do task.wait() end
    local f = Players.LocalPlayer and "vbhgr_settings_" .. Players.LocalPlayer.UserId .. ".json"
    local txt = f and isfile(f) and readfile(f) or ""
    local k = isfile("xkiller_fps.json") and readfile("xkiller_fps.json") or ""
    local at = tonumber(k:match('"at"%s*:%s*(%d+)'))
    if at and os.time() - at < 120 and k:match('"alt_no3d"%s*:%s*true') and not txt:match('"relay_role"%s*:%s*"main"')
        and not k:find('"' .. tostring(Players.LocalPlayer.UserId) .. '"', 1, true) then
        game:GetService("RunService"):Set3dRenderingEnabled(false)
    end
end)

task.spawn(function()
    local t0 = os.clock()
    while not Players.LocalPlayer and os.clock() - t0 < 30 do task.wait(0.25) end
    local lp = Players.LocalPlayer
    if not lp then return end
    local genv = type(getgenv) == "function" and getgenv() or _G
    if genv.xhop_guard_job == game.JobId then return end
    genv.xhop_guard_job = game.JobId
    local GS = game:GetService("GuiService")
    local uid = tostring(lp.UserId)
    local fired, rechecking = false, false
    local function quiet_left()
        local mt = getmetatable(task)
        local q = type(mt) == "table" and rawget(mt, "vbh_guard")
        return math.max(q and q.until_t or 0, tonumber(genv.xhop_tp_until) or 0) - os.clock()
    end
    local function running()
        local ok, txt = pcall(readfile, "vbhgr_settings_" .. uid .. ".json")
        if not ok or type(txt) ~= "string" then return false end
        local at = tonumber(txt:match('"saved_at"%s*:%s*(%d+)'))
        return txt:match('"start_enabled"%s*:%s*true') ~= nil and at ~= nil and os.time() - at < 3600
    end
    local function note(n, msg)
        pcall(function()
            if makefolder and isfolder and not isfolder("xrelauncher") then makefolder("xrelauncher") end
            writefile("xrelauncher/rejoin_" .. uid .. ".json",
                HttpService:JSONEncode({ uid = uid, at = os.time(), tries = n, msg = string.sub(msg, 1, 120) }))
        end)
    end
    local check
    check = function(msg)
        if fired or type(msg) ~= "string" or msg == "" then return end
        task.wait(1)
        if fired then return end
        local okc, code = pcall(function() return GS:GetErrorCode().Value end)
        code = okc and tonumber(code) or 0
        local nc = game:FindService("NetworkClient")
        if (code >= 769 and code <= 779) or (nc and nc:FindFirstChildOfClass("ClientReplicator")) then return end
        local left = quiet_left()
        if left > 0 then
            if not rechecking then
                rechecking = true
                task.delay(left + 2, function()
                    rechecking = false
                    local ok, m = pcall(function() return GS:GetErrorMessage() end)
                    if ok then check(m) end
                end)
            end
            return
        end
        local low = string.lower(msg)
        for _, w in ipairs({ "another device", "different device", "banned", "terminated", "moderat", "account has been deleted" }) do
            if string.find(low, w, 1, true) then return end
        end
        if code == 600 or not running() then return end
        fired = true
        note(0, msg)
        task.wait((string.find(low, "session locked", 1, true) or string.find(low, "still saving", 1, true)) and 20 or 2)
        for n = 1, 20 do
            note(n, msg)
            pcall(function() TeleportService:Teleport(game.PlaceId, lp) end)
            task.wait(10 + n * 5)
        end
    end
    GS.ErrorMessageChanged:Connect(function(m) task.spawn(check, m) end)
    local ok, cur = pcall(function() return GS:GetErrorMessage() end)
    if ok then task.spawn(check, cur) end
end)

pcall(function() if not game:IsLoaded() then game.Loaded:Wait() end end)

local require = (function(real_require)
    local ready = false
    task.spawn(function()
        local t0 = os.clock()
        pcall(function() if not game:IsLoaded() then game.Loaded:Wait() end end)
        local csc = ReplicatedStorage:WaitForChild("ClientStatCache", 60)
        while csc and os.clock() - t0 < 90 do
            local ok, mods = pcall(getloadedmodules)
            if not ok or type(mods) ~= "table" or table.find(mods, csc) then break end
            task.wait(0.1)
        end
        local lp = Players.LocalPlayer or Players.PlayerAdded:Wait()
        while not lp.Character and os.clock() - t0 < 90 do task.wait(0.1) end
        ready = true
    end)
    return function(module)
        while not ready do task.wait(0.1) end
        return real_require(module)
    end
end)(require)

local local_player = Players.LocalPlayer or Players.PlayerAdded:Wait()
local place_id = game.PlaceId
local user_id = tostring(local_player.UserId)
local joined_at = (function()
    local now = os.clock()
    local ok, last = pcall(function() return tonumber(readfile("vbhgr_lasttp_" .. user_id .. ".txt")) end)
    if ok and last and now - last > 5 and now - last < 40 then
        return now - (now - last - 5)
    end
    return now - time()
end)()

local claim_hive_remote = ReplicatedStorage:WaitForChild("Events"):WaitForChild("ClaimHive")
local honeycombs = workspace:WaitForChild("Honeycombs")

local CONFIG = {
    mob_name               = "vicious bee",
    claim_height           = 3,
    tween_speed            = 12,
    arrive_threshold       = 1.5,
    velocity_lerp_alpha    = 0.15,
    claim_hive_each_target = true,
    kill_timeout           = 90,
    hop_delay              = 2,
    min_server_time        = 8,
    alt_min_server_time    = 6,
    rejoin_delay           = 15,
    gifted_only            = false,
    min_level              = 1,
    max_level              = 12,
    walk_speed             = 50,
    walkspeed_enabled      = true,
    anti_slide             = true,
    slide_mass             = 2,

    hover_height           = 11,
    mondo_avoid_radius     = 30,
    hover_start_chase      = 6,
    hover_stop_chase       = 1.5,
    hover_vertical_rate    = 12,

    relay_key              = "",
    webhook_url            = "",
    relay_role             = "off",
    multi_main             = false,
    mondo_loot             = true,
    bosses                 = { ["Commando Chick"] = false, ["King Beetle"] = false, ["Coconut Crab"] = false, ["Tunnel Bear"] = false,
        ["Stump Snail"] = false },
    blue_hive              = false,
    boss_loot              = true,
    crab_tween             = true,
    amulets                = {
        kb    = { auto_amulet = false, keep_old_amulet = false, amulet_want = {}, amulet_req = {}, amulet_min = {} },
        snail = { auto_amulet = false, keep_old_amulet = false, amulet_want = {}, amulet_req = {}, amulet_min = {} },
    },
    aphid_loot             = true,
    prep_mondo             = false,
    mondo_chick            = false,
    mondo_hop              = false,
    follow_main            = true,
    dont_hop               = false,
    friend_report          = false,
    friend_codes           = "",
    multi_wait_max         = 45,
    relay_url              = "https://vicsniper-relay.exoticbeam05.workers.dev",
    relay_code             = "",

    ground_proximity_range = 18,
    field_radius           = 60,
    hazard_scan_radius     = 22,
    hazard_scan_interval   = 0.08,
    spike_margin           = 1.5,
    spike_exit_margin      = 3,
    warning_weight         = 0.7,
    warning_fresh_transparency = 0.45,
    vic_fresh_transparency = 1.01,
    vic_spike_margin       = 2.5,
    vic_hot_transparency   = 0.5,
    vic_hot_weight         = 4,
    vic_hot_extra          = 1.5,
    vic_gone_secs          = 1.0,
    collect_tokens         = false,
    interrupt_gifted       = false,
    token_scan_radius      = 40,
    token_give_up          = 4,
    walk_targets           = true,
    use_oil                = false,
    use_stingers           = false,
    stingers_gifted_only   = false,
    auto_swing             = false,
    swing_interval         = 0.5,
    stand_in_flames        = true,
    save_orange_flames     = true,
    flame_bee_range        = 30,
    flame_stand_radius     = 2,
    flame_hit_radius       = 14,
}

local PLANTER_OPTIONS = { "Paper", "Plastic", "Ticket", "Sticker", "Candy", "Festive", "Red Clay", "Blue Clay",
    "Tacky", "Pesticide", "Hydroponic", "Heat-Treated", "Petal", "Plenty" }
local FIELD_OPTIONS = { "Sunflower", "Dandelion", "Mushroom", "Blue Flower", "Clover", "Spider", "Strawberry",
    "Bamboo", "Pineapple", "Stump", "Cactus", "Pumpkin", "Pine Tree", "Rose", "Mountain Top", "Coconut", "Pepper" }
local NECTAR_ORDER = { "Comforting", "Motivating", "Satisfying", "Refreshing", "Invigorating" }
local NECTAR_PRESETS = {
    Red   = { Invigorating = 1, Refreshing = 2, Motivating = 3, Satisfying = 4, Comforting = 5 },
    Blue  = { Comforting = 1, Motivating = 2, Satisfying = 3, Refreshing = 4, Invigorating = 5 },
    White = { Satisfying = 1, Motivating = 2, Refreshing = 3, Comforting = 4, Invigorating = 5 },
}

CONFIG.hop_mode = "vic"
CONFIG.rbc = {
    auto_start = false,
    end_at_round = false, end_round = 15,
    disable_at_round = false,
    preset = "Red",
    drives = {},
    drives_use = {},
    reset_drives = false,
    drive_round = 5,
    reset_full = false,
    auto_buy_pass = false, pass_cooldown = 0,
    maintain_precision = false, precision_round = 5,
    reroll_digital = false, digital_rerolls = 2,
    kill_gold = true, gold_max_round = 6,
    auto_upgrades = true,
    cog_upgrades = false,
    reroll_after_buying = false, max_rerolls = 2,
    auto_lock = true,
    custom_upgrades = false,
    custom = {},
    auto_bees = true,
    auto_quest = true,
    skip_honey = true,
    skip_tickets = true,
    help_main = false,
    auto_materials = false,
    auto_boosts = false,
    materials = {},
    boosts = {},
    best_field = { Blue = "Pine Tree Forest", Red = "Pepper Patch", White = "Coconut Field" },
    goo_method = "Gumdrops",
    auto_homepage = false, homepage_level = 1,
    highest_cog_quest = false, allow_convert = false, cog_quest_max_round = 9,
    reroll_color = false, reroll_color_round = 10,
    auto_mask = false, mask_round = 5,
    mask = { Blue = "Diamond Mask", Red = "Demon Mask", White = "Gummy Mask" },
    auto_tool = false, tool_round = 4,
    tool = { Blue = "Tide Popper", Red = "Dark Scythe", White = "Gummyballer" },
    auto_amulet = false, keep_old_amulet = false,
    amulet_stats = {},
    amulet_want = {},
    amulet_req = {},
    amulet_min = {},
}
CONFIG.pepper = {
    field = "Pepper",
    follow_main = true,
    auto_materials = false,
    auto_boosts = false,
    practice = false,
    materials = {},
    boosts = {},
}
CONFIG.sprout = {
    types = { Rare = true, Epic = true, Legendary = true, Moon = true, Gummy = true, Supreme = true },
    fields = {},
    skip_honey = false,
    skip_treats = false,
    avoid_mobs = true,
    place_sprinkler = false,
    reset_convert = false,
    fast_tween_rares = true,
    interrupt_higher = true,
    interrupt_types = { Epic = true, Legendary = true, Moon = true, Gummy = true, Supreme = true },
    sticker_printer = false,
    printer_eggs = {},
    rares = { ["Caustic Wax"] = true, ["Loaded Dice"] = true, ["Super Smoothie"] = true,
        ["Swirled Wax"] = true, Turpentine = true },
}
for _, f in ipairs(FIELD_OPTIONS) do CONFIG.sprout.fields[f] = true end
local SPROUT_TYPE_OPTIONS = { "Basic", "Rare", "Epic", "Legendary", "Moon", "Gummy", "Supreme" }
local SPROUT_RARES_OPTIONS = { "Blue Extract", "Caustic Wax", "Cloud Vial", "Diamond Egg", "Enzymes",
    "Gifted Diamond Egg", "Gifted Gold Egg", "Gifted Mythic Egg", "Gifted Silver Egg", "Gingerbread Bear",
    "Glitter", "Glue", "Gold Egg", "Loaded Dice", "Magic Bean", "Marshmallow Bee", "Moon Charm", "Mythic Egg",
    "Neonberry", "Oil", "Purple Potion", "Red Extract", "Star Egg", "Star Jelly", "Star Treat", "Sticker",
    "Stinger", "Super Smoothie", "Swirled Wax", "Tropical Drink", "Turpentine" }
local XS = { BUILD = "20261130031524", API = 1, parts = {}, loading = {}, ready = false, main_thread = coroutine.running() }
local SPROUT = { swing = false, farmed = 0, tokens = 0, sess = { drops = {}, sprouts = {}, gifted = 0 } }
do
    local wake = Instance.new("BindableEvent")
    local queued = false
    SPROUT.poke = function()
        if queued then return end
        queued = true
        task.defer(function()
            queued = false
            wake:Fire()
        end)
    end
    SPROUT.idle = function(max)
        local th, done, conn = coroutine.running(), false, nil
        local function go()
            if done then return end
            done = true
            if conn then conn:Disconnect() end
            task.spawn(th)
        end
        conn = wake.Event:Connect(go)
        task.delay(max or 60, go)
        coroutine.yield()
        if setthreadidentity then pcall(setthreadidentity, 8) end
    end
end
SPROUT.PRINTER_EGGS = { "Basic Egg", "Silver Egg", "Gold Egg", "Diamond Egg", "Mythic Egg", "Star Egg",
    "Gifted Silver Egg", "Gifted Gold Egg", "Gifted Diamond Egg", "Gifted Mythic Egg" }
SPROUT.is_blue_hive = function()
    return CONFIG.blue_hive == true
end
SPROUT.blue = function()
    return (CONFIG.hop_mode == "sprout" or CONFIG.hop_mode == "rbc") and SPROUT.is_blue_hive()
end
SPROUT.quiet = function(sec)
    local mt = getmetatable(task)
    local g = type(mt) == "table" and rawget(mt, "vbh_guard")
    if g then g.until_t = sec > 0 and os.clock() + sec or 0 end
    if type(getgenv) == "function" then getgenv().xhop_tp_until = sec > 0 and os.clock() + sec or 0 end
end
SPROUT.RBC_MATERIALS = {
    { "Cloud Vial", 3, "mins" }, { "Tropical Drink", 10, "mins" }, { "Purple Potion", 15, "mins" },
    { "Super Smoothie", 20, "mins" }, { "Snowflake", 3, "secs" }, { "Blue Extract", 10, "mins" },
    { "Red Extract", 10, "mins" }, { "Jelly Beans", 1, "mins" }, { "Gumdrops", 2, "secs" },
    { "Stinger", 10, "secs" }, { "Enzymes", 10, "mins" }, { "Glue", 10, "mins" }, { "Oil", 10, "mins" },
}
SPROUT.PEPPER_BOOSTS = {
    { "Glitter", 15, "mins" }, { "Field Dice", 10, "mins" }, { "Smooth Dice", 10, "mins" }, { "Loaded Dice", 10, "mins" },
    { "Red Field Booster", 45, "mins", "toy" }, { "Blue Field Booster", 45, "mins", "toy" }, { "Field Booster", 45, "mins", "toy" },
    { "Sticker Stack", 0, "mins", "sticker" }, { "Wind Shrine", 60, "mins", "shrine" },
}
SPROUT.PEPPER_ORDER = { "Sticker Stack", "Red Field Booster", "Blue Field Booster", "Field Booster", "Glitter", "Wind Shrine", "Super Smoothie" }
SPROUT.SHRINE_ITEMS = { "Purple Potion", "Atomic Treat", "Red Extract", "Blue Extract", "Tropical Drink", "Cloud Vial", "Glue", "Oil", "Star Jelly", "Field Dice" }
SPROUT.RBC_BOOSTS = {
    { "Red Field Booster", 45, "mins", "toy" }, { "Blue Field Booster", 45, "mins", "toy" },
    { "Field Booster", 45, "mins", "toy" }, { "Sticker Stack", 10, "mins", "sticker" },
    { "Glitter", 15, "mins", "item" }, { "Field Dice", 10, "mins", "item" },
    { "Smooth Dice", 10, "mins", "item" }, { "Loaded Dice", 10, "mins", "item" },
}
SPROUT.AMULET_TIERS = { "Bronze", "Silver", "Gold", "Diamond", "Supreme" }
SPROUT.amulet_mod_key = function(m)
    local p = type(m.Params) == "table" and (m.Params.Color or m.Params.Tag or m.Params.Zone) or nil
    if type(p) == "table" then p = p[1] end
    return tostring(m.Type) .. "|" .. tostring(p or "")
end
SPROUT.amulet_mods = function(tier)
    return SPROUT.amulet_mods_of(tier .. " Cog Amulet")
end
SPROUT.amulet_mods_of = function(type_name)
    local out, seen, slot_keys, slot_select = {}, {}, {}, {}
    pcall(function()
        local A = require(ReplicatedStorage.Amulets)
        local def = A.GetTypeDef(type_name)
        for slot, sm in ipairs(def.Mods or {}) do
            slot_keys[slot] = {}
            slot_select[slot] = tonumber(sm.Select) or 1
            for _, m in ipairs(sm.Pool or { sm }) do
                local variants = { m.Params or false }
                if m.RandomizedParams and type(m.Params) == "table" then
                    variants = {}
                    for k, v in pairs(m.Params) do
                        for _, one in ipairs(type(v) == "table" and v or { v }) do table.insert(variants, { [k] = one }) end
                    end
                end
                for _, params in ipairs(variants) do
                    local mm = { Type = m.Type, Params = params or nil, Op = m.Op, Src = m.Src }
                    mm.Value = type(m.Value) == "table" and (m.Value[2] or m.Value[1]) or m.Value
                    local key = SPROUT.amulet_mod_key(mm)
                    if not table.find(slot_keys[slot], key) then table.insert(slot_keys[slot], key) end
                    if not seen[key] then
                        seen[key] = true
                        local ok, desc = pcall(A.ModsDescription, { Type = type_name, Mods = { mm } })
                        local name = ok and tostring(desc):gsub("^%s+", ""):gsub("^%+?[%d,%.]+%%?%s*", "") or key
                        if m.Type == "BeeAttackMultiplier" then name = name .. " (%)" end
                        local lo = type(m.Value) == "table" and tonumber(m.Value[1]) or tonumber(m.Value) or 0
                        local hi = type(m.Value) == "table" and tonumber(m.Value[2] or m.Value[1]) or lo
                        local pct = (hi < 1 and m.Type ~= "BeeAttack") or (ok and tostring(desc):find("%", 1, true) ~= nil)
                        table.insert(out, { key = key, name = name, slot = slot, lo = lo, hi = hi, pct = pct,
                            step = pct and 1 or (tonumber(m.Resolution) or 1) })
                    end
                end
            end
        end
    end)
    return out, slot_keys, slot_select
end
SPROUT.amulet_groups = function(type_name)
    local mods, slot_keys, slot_select = SPROUT.amulet_mods_of(type_name)
    local by_key = {}
    for _, m in ipairs(mods) do by_key[m.key] = m end
    local groups, by_sig = {}, {}
    for slot, keys in ipairs(slot_keys) do
        local n = slot_select[slot] or 1
        local sorted = table.clone(keys)
        table.sort(sorted)
        local sig = table.concat(sorted, ",")
        if by_sig[sig] then
            by_sig[sig].count += n
        else
            local g = { count = n, mods = {} }
            for _, k in ipairs(keys) do if by_key[k] then table.insert(g.mods, by_key[k]) end end
            by_sig[sig] = g
            table.insert(groups, g)
        end
    end
    return groups
end
SPROUT.amulet_types = function(base)
    local out = {}
    pcall(function()
        local A = require(ReplicatedStorage.Amulets)
        for _, tier in ipairs(SPROUT.AMULET_TIERS) do
            local ok, def = pcall(A.GetTypeDef, tier .. " " .. base)
            if ok and def then table.insert(out, tier .. " " .. base) end
        end
        if #out == 0 then
            local ok, def = pcall(A.GetTypeDef, base)
            if ok and def then table.insert(out, base) end
        end
    end)
    return out
end
SPROUT.AMULET_STATS = {
    ["Capacity"] = "ContainerSpace", ["Bee Attack"] = "BeeAttack", ["Pollen"] = "PollenBonus",
    ["Super-Crit Power"] = "SuperCritPower", ["Instant Conversion"] = "PollenConversion",
    ["Critical Power"] = "CriticalPower", ["Critical Chance"] = "CriticalChance",
    ["Ability Rate"] = "BeeAbilityRate", ["Convert Rate"] = "BaseConversionRate",
    ["Bee Attack x"] = "BeeAttackMultiplier", ["Gather Amount"] = "BaseProductionRate",
}

CONFIG.sprout_planter = { plant = false, day = false, night = false, target = 50, collect = false, fast_rares = false,
    rares = { ["Caustic Wax"] = true, ["Loaded Dice"] = true, ["Super Smoothie"] = true, ["Swirled Wax"] = true, Turpentine = true } }
CONFIG.blender = { on = false, queue = {}, next = 1, running = 0, max_tickets = 100 }
CONFIG.planters = {
    auto = false,
    dont_harvest_smoking = false,
    ignore_degradation = true,
    preset = "Red",
    allowed_planters = { Plastic = true, Candy = true, ["Red Clay"] = true, ["Blue Clay"] = true, Tacky = true,
        Pesticide = true, Hydroponic = true, ["Heat-Treated"] = true, Petal = true, Plenty = true },
    allowed_fields = {},
    harvest_at_percent = false,
    harvest_at = 100,
    harvest_after_time = true,
    harvest_hours = 2,
    monthly = { on = false, swirled = true, caustic = true, smoothie = false },
    nectars = {
        Comforting   = { farm = true, priority = 5, min_hours = 10 },
        Motivating   = { farm = true, priority = 3, min_hours = 18 },
        Satisfying   = { farm = true, priority = 4, min_hours = 15 },
        Refreshing   = { farm = true, priority = 2, min_hours = 18 },
        Invigorating = { farm = true, priority = 1, min_hours = 18 },
    },
}
for _, f in ipairs(FIELD_OPTIONS) do CONFIG.planters.allowed_fields[f] = true end

local planter_ui = {}

local DISPENSERS = {
    { "Auto Blueberry Dispenser",   "Blueberry Dispenser" },
    { "Auto Honey Dispenser",       "Honey Dispenser" },
    { "Auto Strawberry Dispenser",  "Strawberry Dispenser" },
    { "Auto Treat Dispenser",       "Treat Dispenser" },
    { "Auto Coconut Dispenser",     "Coconut Dispenser" },
    { "Auto Ant Pass Dispenser",    "Free Ant Pass Dispenser" },
    { "Auto Robo Pass Dispenser",   "Free Robo Pass Dispenser" },
    { "Auto Royal Jelly Dispenser", "Free Royal Jelly Dispenser" },
    { "Auto Glue Dispenser",        "Glue Dispenser" },
    { "Auto Wealth Clock",          "Wealth Clock" },
}
CONFIG.dispensers = {}
for _, d in ipairs(DISPENSERS) do CONFIG.dispensers[d[2]] = false end

CONFIG.combo = { farm = false, alt = false, fast_tween = false }

CONFIG.debug = {
    hide_tokens = false, hide_particles = false, hide_precise = false,
    hide_duped = false, hide_blooms = false, hide_marks = false, hide_bees = false, hide_flowers = false,
    destroy_balloons = false, destroy_textures = false, destroy_decorations = false,
    disable_3d = false, hide_players = false, hide_ui = false, anti_lag = false,
}

local function merge_saved(defaults, saved, free_keys)
    if type(saved) ~= "table" then return end
    for k, v in pairs(saved) do
        local d = defaults[k]
        if free_keys then
            if v == true then defaults[k] = true end
        elseif type(d) == "table" and type(v) == "table" then
            if k == "custom" or k == "materials" or k == "boosts" or k == "queue" then
                defaults[k] = v
            elseif k == "amulet_min" then
                for kk, vv in pairs(v) do
                    if type(vv) == "number" then d[kk] = vv end
                end
            elseif k == "best_field" or k == "mask" or k == "tool" then
                for kk, vv in pairs(v) do
                    if type(vv) == "string" and vv ~= "" then d[kk] = vv end
                end
            elseif k == "allowed_planters" or k == "allowed_fields" or k == "rares" or k == "types" or k == "fields" or k == "drives" or k == "drives_use" or k == "printer_eggs" or k == "interrupt_types"
                or k == "amulet_stats" or k == "amulet_want" or k == "amulet_req" then
                table.clear(d)
                merge_saved(d, v, true)
            else
                merge_saved(d, v)
            end
        elseif d ~= nil and type(d) == type(v) then
            defaults[k] = v
        end
    end
end

local WANTED_TOKEN_ICONS = {
    ["1442700745"] = "Rage",
    ["1629547638"] = "Token Link",
    ["253828517"]  = "Melody",
    ["1629649299"] = "Focus",
    ["8173559749"] = "Target Practice",
    ["4519549299"] = "Inferno",
    ["4528208186"] = "Flame Fuel",
}
SPROUT.IGNORE_TOKEN_ICONS = { ["65867881"] = true }
SPROUT.ignore_token = function(t)
    local id = t and SPROUT.icon_id(t)
    return id ~= nil and SPROUT.IGNORE_TOKEN_ICONS[id] == true
end

local BASE_DIVISOR = 60 / 5

task.wait()

local GUI_NAME = "XHopGui"
local OLD_GUI_NAMES = { [GUI_NAME] = true, XoticzVicSniperGui2 = true, XoticzVicSniperGroundGui = true, XoticzVicSniperGui = true }

local function resolve_gui_parent()
    local ok, h = pcall(function() return gethui and gethui() end)
    if ok and h then return h end
    local ok2, cg = pcall(function() return game:GetService("CoreGui") end)
    if ok2 and cg then return cg end
    return local_player:WaitForChild("PlayerGui")
end

local gui_parent = resolve_gui_parent()
for _, container in ipairs({ gui_parent, local_player:FindFirstChild("PlayerGui") }) do
    for _, old in ipairs(container:GetChildren()) do
        if OLD_GUI_NAMES[old.Name] then old:Destroy() end
    end
end

local gui = Instance.new("ScreenGui")
gui.Name = GUI_NAME
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 999
if not pcall(function() gui.Parent = gui_parent end) or not gui.Parent then
    gui.Parent = local_player:WaitForChild("PlayerGui")
end

local function gui_parent_of() return gui.Parent end
local function alive()
    local ok, p = pcall(gui_parent_of)
    if not ok then
        if setthreadidentity then pcall(setthreadidentity, 8) end
        ok, p = pcall(gui_parent_of)
        if not ok then return true end
    end
    return p ~= nil
end

local connections = {}
local function track(conn)
    table.insert(connections, conn)
    return conn
end
gui.Destroying:Connect(function()
    for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
    table.clear(connections)
end)
gui.Destroying:Connect(function() SPROUT.poke() end)

do
    local cache = setmetatable({}, { __mode = "k" })
    SPROUT.icon_id = function(part)
        local v = cache[part]
        if v then return v end
        local d = part:FindFirstChild("FrontDecal")
        if not d or not d:IsA("Decal") then return nil end
        local tex = tostring(d.Texture)
        v = tex:match("(%d+)%s*$") or tex:match("%d+")
        if v then cache[part] = v end
        return v
    end
    task.spawn(function()
        local col = workspace:WaitForChild("Collectibles", 120)
        if col and alive() then track(col.ChildAdded:Connect(function(t) cache[t] = nil end)) end
    end)
end

task.wait()

local SETTINGS_FILE       = "vbhgr_settings_" .. user_id .. ".json"
local ALLTIME_FILE        = "vbhgr_alltime_" .. user_id .. ".json"
local RECENT_SERVERS_FILE = "vbhgr_recent_servers_" .. user_id .. ".json"
local SERVER_POOL_FILE    = "vbhgr_server_pool_" .. user_id .. ".json"

local function read_json(path)
    local ok, data = pcall(function()
        if isfile and readfile and isfile(path) then
            return HttpService:JSONDecode(readfile(path))
        end
        return nil
    end)
    return (ok and type(data) == "table") and data or nil
end

local function write_json(path, tbl)
    pcall(function()
        if writefile then writefile(path, HttpService:JSONEncode(tbl)) end
    end)
end

XS.script_enabled = false

local session_started_at = nil
local session_frozen_elapsed = 0
local session_kills = 0
local session_stingers = 0

local function get_session_elapsed()
    return session_frozen_elapsed + (session_started_at and (os.time() - session_started_at) or 0)
end

local function save_settings_now()
    write_json(SETTINGS_FILE, {
        start_enabled          = XS.script_enabled,
        hop_mode               = CONFIG.hop_mode,
        pepper                 = CONFIG.pepper,
        rbc                    = CONFIG.rbc,
        sprout                 = CONFIG.sprout,
        gifted_only            = CONFIG.gifted_only,
        min_level              = CONFIG.min_level,
        max_level              = CONFIG.max_level,
        hop_delay              = CONFIG.hop_delay,
        walk_speed             = CONFIG.walk_speed,
        tween_speed            = CONFIG.tween_speed,
        use_oil                = CONFIG.use_oil,
        use_stingers           = CONFIG.use_stingers,
        stingers_gifted_only   = CONFIG.stingers_gifted_only,
        auto_swing             = CONFIG.auto_swing,
        collect_tokens         = CONFIG.collect_tokens,
        interrupt_gifted       = CONFIG.interrupt_gifted,
        walkspeed_enabled      = CONFIG.walkspeed_enabled,
        anti_slide             = CONFIG.anti_slide,
        slide_mass             = CONFIG.slide_mass,
        relay_key             = CONFIG.relay_key,
        webhook_url            = CONFIG.webhook_url,
        relay_role             = CONFIG.relay_role,
        multi_main             = CONFIG.multi_main,
        follow_main            = CONFIG.follow_main,
        dont_hop               = CONFIG.dont_hop,
        friend_report          = CONFIG.friend_report,
        friend_codes           = CONFIG.friend_codes,
        prep_mondo             = CONFIG.prep_mondo,
        mondo_chick            = CONFIG.mondo_chick,
        mondo_loot             = CONFIG.mondo_loot,
        mondo_hop              = CONFIG.mondo_hop,
        bosses                 = CONFIG.bosses,
        boss_loot              = CONFIG.boss_loot,
        crab_tween             = CONFIG.crab_tween,
        blue_hive              = CONFIG.blue_hive,
        amulets                = CONFIG.amulets,
        aphid_loot             = CONFIG.aphid_loot,
        planters               = CONFIG.planters,
        sprout_planter         = CONFIG.sprout_planter,
        blender                = CONFIG.blender,
        dispensers             = CONFIG.dispensers,
        debug                  = CONFIG.debug,
        combo                  = CONFIG.combo,
        session_kills          = session_kills,
        session_sprouts        = SPROUT.farmed,
        session_sprout_tokens  = SPROUT.tokens,
        session_drops          = SPROUT.sess,
        session_stingers       = session_stingers,
        session_frozen_elapsed = get_session_elapsed(),
        saved_at               = os.time(),
    })
    pcall(function()
        local rbc_json = HttpService:JSONEncode(CONFIG.rbc)
        if string.sub(rbc_json, 1, 1) == "{" and string.find(rbc_json, '"preset"', 1, true)
            and rbc_json ~= SPROUT.rbc_backup_last and writefile then
            writefile("vbhgr_rbc_backup_" .. user_id .. ".json", rbc_json)
            SPROUT.rbc_backup_last = rbc_json
        end
    end)
    SPROUT.poke()
end

local settings_dirty = false
local function mark_settings_dirty()
    settings_dirty = true
    SPROUT.poke()
end

local initial_start = false
do
    local saved = read_json(SETTINGS_FILE)
    if saved then
        for _, key in ipairs({ "min_level", "max_level", "hop_delay", "walk_speed", "tween_speed", "slide_mass" }) do
            if type(saved[key]) == "number" then CONFIG[key] = saved[key] end
        end
        for _, key in ipairs({ "gifted_only", "use_oil", "use_stingers", "stingers_gifted_only", "auto_swing", "collect_tokens", "interrupt_gifted", "walkspeed_enabled", "anti_slide", "multi_main", "follow_main", "dont_hop", "friend_report", "prep_mondo", "mondo_loot", "boss_loot", "crab_tween", "blue_hive" }) do
            if type(saved[key]) == "boolean" then CONFIG[key] = saved[key] end
        end
        if type(saved.mondo_chick) == "boolean" then CONFIG.mondo_chick = saved.mondo_chick else CONFIG.mondo_chick = CONFIG.prep_mondo end
        if type(saved.mondo_hop) == "boolean" then CONFIG.mondo_hop = saved.mondo_hop end
        if type(saved.relay_key) == "string" then CONFIG.relay_key = saved.relay_key end
        if type(saved.friend_codes) == "string" then CONFIG.friend_codes = saved.friend_codes end
        if type(saved.webhook_url) == "string" then CONFIG.webhook_url = saved.webhook_url end
        if saved.relay_role == "main" or saved.relay_role == "alt" then CONFIG.relay_role = saved.relay_role end
        if saved.hop_mode == "vic" or saved.hop_mode == "sprout" or saved.hop_mode == "pepper" or saved.hop_mode == "rbc" then CONFIG.hop_mode = saved.hop_mode end
        merge_saved(CONFIG.rbc, saved.rbc)
        if type(saved.rbc) == "table" and saved.rbc.drives_use == nil and type(saved.rbc.drives) == "table" then
            for col, on in pairs(saved.rbc.drives) do if on == true then CONFIG.rbc.drives_use[col] = true end end
        end
        merge_saved(CONFIG.pepper, saved.pepper)
        merge_saved(CONFIG.sprout, saved.sprout)
        merge_saved(CONFIG.planters, saved.planters)
        merge_saved(CONFIG.sprout_planter, saved.sprout_planter)
        merge_saved(CONFIG.blender, saved.blender)
        merge_saved(CONFIG.dispensers, saved.dispensers)
        merge_saved(CONFIG.debug, saved.debug)
        merge_saved(CONFIG.combo, saved.combo)
        merge_saved(CONFIG.bosses, saved.bosses)
        merge_saved(CONFIG.amulets, saved.amulets)

        local gap = type(saved.saved_at) == "number" and (os.time() - saved.saved_at) or math.huge
        if saved.start_enabled and type(saved.saved_at) == "number" and gap >= 3600 then SPROUT.stale_session = saved end
        if saved.start_enabled and gap >= 0 and gap < 3600 then
            initial_start = true
            session_kills = tonumber(saved.session_kills) or 0
            SPROUT.farmed = tonumber(saved.session_sprouts) or 0
            SPROUT.tokens = tonumber(saved.session_sprout_tokens) or 0
            local sd = saved.session_drops
            if type(sd) == "table" then
                SPROUT.sess = { drops = type(sd.drops) == "table" and sd.drops or {},
                    sprouts = type(sd.sprouts) == "table" and sd.sprouts or {}, gifted = tonumber(sd.gifted) or 0 }
            end
            session_stingers = tonumber(saved.session_stingers) or 0
            session_frozen_elapsed = tonumber(saved.session_frozen_elapsed) or 0
            if gap > 0 and gap <= 120 then session_frozen_elapsed += gap end
            session_started_at = os.time()
        end
    end

    if not (saved and type(saved.rbc) == "table" and saved.rbc.preset ~= nil) then
        local backup = read_json("vbhgr_rbc_backup_" .. user_id .. ".json")
        if backup and backup.preset ~= nil then
            merge_saved(CONFIG.rbc, backup)
            settings_dirty = true
        end
    end

    if not saved or saved.relay_key == nil then
        local old = read_json("vbh_settings_" .. user_id .. ".json")
        if old then
            if type(old.relay_key) == "string" then CONFIG.relay_key = old.relay_key end
            if old.relay_role == "main" or old.relay_role == "alt" then CONFIG.relay_role = old.relay_role end
        end
    end
end

XS.alltime_kills = 0
do
    local data = read_json(ALLTIME_FILE)
    if data and type(data.alltime_kills) == "number" then XS.alltime_kills = data.alltime_kills end
    SPROUT.alltime = data and type(data.alltime_sprouts) == "number" and data.alltime_sprouts or 0
end

local STINGER_DROPS = {
    { max_level = 3,  normal = 1, gifted = 6 },
    { max_level = 6,  normal = 2, gifted = 9 },
    { max_level = 9,  normal = 3, gifted = 12 },
    { max_level = 12, normal = 4, gifted = 15 },
}

local function get_stinger_reward(level, gifted)
    if not level then
        return 0
    end
    for _, tier in ipairs(STINGER_DROPS) do
        if level <= tier.max_level then return gifted and tier.gifted or tier.normal end
    end
    local last = STINGER_DROPS[#STINGER_DROPS]
    return gifted and last.gifted or last.normal
end

task.wait()

local COLORS = {
    panel = Color3.fromRGB(11, 11, 11),
    title = Color3.fromRGB(11, 11, 11),
    rail = Color3.fromRGB(15, 15, 15),
    card = Color3.fromRGB(22, 22, 22),
    card_hover = Color3.fromRGB(30, 30, 30),
    inset = Color3.fromRGB(11, 11, 11),
    stroke = Color3.fromRGB(34, 34, 34),
    accent = Color3.fromRGB(214, 214, 214),
    accent_dim = Color3.fromRGB(38, 38, 38),
    tab_off = Color3.fromRGB(15, 15, 15),
    tab_on = Color3.fromRGB(30, 30, 30),
    text = Color3.fromRGB(226, 226, 226),
    text_dim = Color3.fromRGB(162, 162, 162),
    label = Color3.fromRGB(212, 212, 212),
    stat_label = Color3.fromRGB(162, 162, 162),
    track = Color3.fromRGB(52, 52, 52),
    fill = Color3.fromRGB(214, 214, 214),
    on = Color3.fromRGB(214, 214, 214),
    switch_off = Color3.fromRGB(52, 52, 52),
    knob = Color3.fromRGB(226, 226, 226),
    knob_on = Color3.fromRGB(14, 14, 14),
    knob_off = Color3.fromRGB(226, 226, 226),
    button_text = Color3.fromRGB(14, 14, 14),
    open_card = Color3.fromRGB(22, 22, 22),
    open_stroke = Color3.fromRGB(90, 90, 90),
}

local function new(class, props, parent)
    local inst = Instance.new(class)
    for k, v in pairs(props) do inst[k] = v end
    inst.Parent = parent
    return inst
end

local function round(inst, radius)
    new("UICorner", { CornerRadius = radius or UDim.new(1, 0) }, inst)
end

local UI = { ROW_PAD = 12, CARD_RADIUS = UDim.new(0, 5), TITLE_H = 48, RAIL_W = 190, WIN_W = 300 }

function UI.stroke(inst, color, transparency)
    new("UIStroke", { Color = color or COLORS.stroke, Thickness = 1, Transparency = transparency or 0,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, inst)
end

function UI.group(container, order)
    local g = new("Frame", {
        BackgroundColor3 = COLORS.card, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order or 0,
    }, container)
    round(g, UI.CARD_RADIUS)
    UI.stroke(g)
    new("UIListLayout", { Padding = UDim.new(0, 0), SortOrder = Enum.SortOrder.LayoutOrder }, g)
    new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }, g)
    g:SetAttribute("Group", true)
    return g
end

function UI.text(parent, props)
    props.BackgroundTransparency = 1
    props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
    props.Font = props.Font or Enum.Font.Gotham
    props.TextColor3 = props.TextColor3 or COLORS.text
    props.TextSize = props.TextSize or 12
    props.TextTruncate = Enum.TextTruncate.AtEnd
    return new("TextLabel", props, parent)
end

function UI.stack(parent, order, gap, pad)
    local f = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        LayoutOrder = order or 0 }, parent)
    new("UIListLayout", { Padding = UDim.new(0, gap or 6), SortOrder = Enum.SortOrder.LayoutOrder }, f)
    if pad then
        new("UIPadding", { PaddingLeft = UDim.new(0, pad), PaddingRight = UDim.new(0, pad), PaddingTop = UDim.new(0, pad),
            PaddingBottom = UDim.new(0, pad) }, f)
    end
    return f
end

function UI.caption(parent, text, order)
    return UI.text(parent, { Text = text, Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = COLORS.text_dim,
        Size = UDim2.new(1, 0, 0, 24), LayoutOrder = order, TextYAlignment = Enum.TextYAlignment.Bottom })
end

function UI.outline(parent, text, order, on_click)
    local b = new("TextButton", { Size = UDim2.fromOffset(112, 28), BackgroundColor3 = COLORS.tab_on, AutoButtonColor = false,
        LayoutOrder = order or 0, Font = Enum.Font.GothamMedium, Text = text, TextColor3 = COLORS.text, TextSize = 12 }, parent)
    round(b, UDim.new(0, 6))
    UI.stroke(b)
    b.MouseEnter:Connect(function() b.BackgroundColor3 = COLORS.accent_dim end)
    b.MouseLeave:Connect(function() b.BackgroundColor3 = COLORS.tab_on end)
    b.MouseButton1Click:Connect(on_click)
    return b
end

function UI.set_run(mode, on)
    local setter = ({ vic = SPROUT.set_vic_start, sprout = SPROUT.set_start, pepper = SPROUT.set_pepper_start,
        rbc = SPROUT.set_rbc_start })[mode]
    if setter then setter(on) elseif SPROUT.apply_start then SPROUT.apply_start(mode, on) end
    pcall(UI.refresh_status)
end

function UI.run_button(parent, order, mode, name)
    local b = new("TextButton", { Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = order,
        BackgroundColor3 = COLORS.accent, AutoButtonColor = false, Font = Enum.Font.GothamMedium, Text = "Start " .. name,
        TextColor3 = COLORS.button_text, TextSize = 12 }, parent)
    round(b, UDim.new(0, 6))
    new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, b)
    b.MouseButton1Click:Connect(function()
        if SPROUT.paused == mode then
            SPROUT.paused = nil
            if SPROUT.session_report then SPROUT.session_report("Stopped") end
            if SPROUT.reset_session then pcall(SPROUT.reset_session) end
            pcall(UI.refresh_status)
            return
        end
        UI.set_run(mode, not (XS.script_enabled and CONFIG.hop_mode == mode))
    end)
    UI.run_buttons = UI.run_buttons or {}
    table.insert(UI.run_buttons, { b, mode, name })
    return b
end

function UI.pause_button(parent, order, mode)
    local b = UI.outline(parent, "Pause", order, function()
        if SPROUT.paused == mode then
            SPROUT.paused = nil
            UI.set_run(mode, true)
        elseif XS.script_enabled and CONFIG.hop_mode == mode then
            SPROUT.pausing = true
            pcall(UI.set_run, mode, false)
            SPROUT.pausing = false
            SPROUT.paused = mode
        end
        pcall(UI.refresh_status)
    end)
    b.Size = UDim2.fromOffset(80, 28)
    UI.pause_buttons = UI.pause_buttons or {}
    table.insert(UI.pause_buttons, { b, mode })
    return b
end

function UI.hunt_page(page, eyebrow, name, mode, figures)
    local top = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 52), LayoutOrder = 1 }, page)
    UI.text(top, { Text = eyebrow, Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = COLORS.accent,
        Size = UDim2.fromOffset(120, 12), Position = UDim2.fromOffset(1, 10) })
    UI.text(top, { Text = name, Font = Enum.Font.GothamBold, TextSize = 22, Size = UDim2.fromOffset(130, 26),
        Position = UDim2.fromOffset(1, 25) })
    local actions = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Size = UDim2.new(1, -135, 0, 28),
        Position = UDim2.new(1, 0, 0, 22) }, top)
    new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right,
        Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, actions)
    UI.outline(actions, "Reset session", 1, function() if SPROUT.reset_session then SPROUT.reset_session() end end)
    UI.pause_button(actions, 2, mode)
    UI.run_button(actions, 3, mode, name)

    local strip = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 78), LayoutOrder = 2 }, page)
    UI.stroke(strip)
    local function writer(label, format)
        return function(v)
            local text = format and string.format(format, tostring(v)) or tostring(v)
            if pcall(function() label.Text = text end) then return end
            if setthreadidentity then pcall(setthreadidentity, 8) end
            pcall(function() label.Text = text end)
        end
    end
    local out = {}
    for i, f in ipairs(figures) do
        local cell = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(0.25, 1), Position = UDim2.fromScale((i - 1) * 0.25, 0) }, strip)
        if i > 1 then new("Frame", { Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = COLORS.stroke, BorderSizePixel = 0 }, cell) end
        UI.text(cell, { Text = f[1], TextSize = 11, TextColor3 = COLORS.text_dim, Size = UDim2.new(1, -16, 0, 14),
            Position = UDim2.fromOffset(10, 9) })
        local big = UI.text(cell, { Text = "-", Font = f[2] > 12 and Enum.Font.Code or Enum.Font.GothamMedium, TextSize = f[2],
            Size = UDim2.new(1, -16, 0, 20), Position = UDim2.fromOffset(10, 29) })
        local note = UI.text(cell, { Text = f[4] or "", TextSize = 10, TextColor3 = COLORS.text_dim, Size = UDim2.new(1, -16, 0, 14),
            Position = UDim2.fromOffset(10, 55) })
        out[i] = { writer(big), writer(note, f[3]) }
    end

    local card = UI.stack(page, 3, 0)
    round(card, UI.CARD_RADIUS)
    UI.stroke(card)
    local head = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 36), LayoutOrder = 1 }, card)
    UI.text(head, { Text = name .. " settings", Font = Enum.Font.GothamMedium, TextSize = 13, Size = UDim2.new(1, -28, 0, 16),
        Position = UDim2.fromOffset(14, 10) })
    new("Frame", { Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1), BackgroundColor3 = COLORS.stroke,
        BorderSizePixel = 0 }, head)
    local function section(order, caption)
        local sec = UI.stack(card, order, 6, 14)
        if caption then UI.caption(sec, caption, 0) end
        return sec
    end
    return out, section
end

function UI.collapsible(container, title, order, build, eager)
    local holder = new("Frame", {
        BackgroundColor3 = COLORS.card, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order or 0,
    }, container)
    round(holder, UI.CARD_RADIUS)
    local box_stroke = new("UIStroke", { Color = COLORS.stroke, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, holder)
    new("UIListLayout", { Padding = UDim.new(0, 0), SortOrder = Enum.SortOrder.LayoutOrder }, holder)
    local header = new("TextButton", {
        Size = UDim2.new(1, 0, 0, 36), BackgroundTransparency = 1, AutoButtonColor = false, Text = "", LayoutOrder = 0,
    }, holder)
    local marker = new("Frame", {
        Size = UDim2.fromOffset(3, 16), Position = UDim2.new(0, 8, 0.5, -8), BackgroundColor3 = COLORS.accent,
        BorderSizePixel = 0, Visible = false,
    }, header)
    round(marker)
    local title_label = new("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.new(1, -44, 1, 0), Position = UDim2.fromOffset(UI.ROW_PAD, 0),
        Font = Enum.Font.GothamBold, Text = title, TextColor3 = COLORS.label, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
    }, header)
    local arrow = new("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.fromOffset(20, 36), Position = UDim2.new(1, -28, 0, 0),
        Font = Enum.Font.GothamBold, Text = "◀", TextColor3 = COLORS.text_dim, TextSize = 10,
    }, header)
    local line = new("Frame", {
        Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = COLORS.open_stroke, BorderSizePixel = 0, LayoutOrder = 1, Visible = false,
    }, holder)
    local body = new("Frame", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, Visible = false,
    }, holder)
    new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, body)
    new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, body)
    local function paint(hover)
        local open = body.Visible
        holder.BackgroundColor3 = open and COLORS.open_card or (hover and COLORS.card_hover or COLORS.card)
        box_stroke.Color = open and COLORS.open_stroke or COLORS.stroke
        box_stroke.Thickness = open and 2 or 1
        title_label.Position = UDim2.fromOffset(open and UI.ROW_PAD + 8 or UI.ROW_PAD, 0)
        title_label.TextColor3 = open and COLORS.text or COLORS.label
        marker.Visible, line.Visible = open, open
        arrow.Text = open and "▼" or "◀"
    end
    header.MouseEnter:Connect(function() paint(true) end)
    header.MouseLeave:Connect(function() paint(false) end)
    local built = false
    header.MouseButton1Click:Connect(function()
        body.Visible = not body.Visible
        paint(true)
        if body.Visible and not built then
            built = true
            pcall(build, body)
        end
    end)
    if eager then
        built = true
        pcall(build, body)
    end
    return holder
end

function UI.button(container, text, order, on_click)
    local b = new("TextButton", {
        Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = COLORS.accent, AutoButtonColor = false, LayoutOrder = order or 0,
        Font = Enum.Font.GothamBold, Text = text, TextColor3 = COLORS.button_text, TextSize = 12,
    }, container)
    round(b, UI.CARD_RADIUS)
    b.MouseEnter:Connect(function() b.BackgroundColor3 = COLORS.knob end)
    b.MouseLeave:Connect(function() b.BackgroundColor3 = COLORS.accent end)
    b.MouseButton1Click:Connect(on_click)
    return b
end

function UI.divider(row, parent)
    local n = parent:GetAttribute("Rows") or 0
    if n > 0 then
        new("Frame", {
            Name = "Divider", Size = UDim2.new(1, -2 * UI.ROW_PAD, 0, 1), Position = UDim2.fromOffset(UI.ROW_PAD, 0),
            BackgroundColor3 = COLORS.stroke, BorderSizePixel = 0, ZIndex = 2,
        }, row)
    end
    parent:SetAttribute("Rows", n + 1)
end

function UI.card(props, parent)
    if parent:GetAttribute("Group") then
        props.BackgroundTransparency = 1
        props.BorderSizePixel = 0
        local f = new("Frame", props, parent)
        UI.divider(f, parent)
        return f
    end
    props.BackgroundColor3 = props.BackgroundColor3 or COLORS.card
    props.BorderSizePixel = 0
    local f = new("Frame", props, parent)
    round(f, UI.CARD_RADIUS)
    UI.stroke(f)
    f.MouseEnter:Connect(function() f.BackgroundColor3 = COLORS.card_hover end)
    f.MouseLeave:Connect(function() f.BackgroundColor3 = props.BackgroundColor3 end)
    return f
end

local PANEL_W, PANEL_H = 672, 480
UI.MIN_W, UI.MIN_H = 260, 180
UI.MINI_W = 280
pcall(function()
    local w, h = string.match(readfile("vbhgr_panel_size_" .. user_id .. ".txt"), "(%d+)x(%d+)")
    if w and h then PANEL_W, PANEL_H = math.clamp(tonumber(w), UI.MIN_W, 1600), math.clamp(tonumber(h), UI.MIN_H, 1200) end
end)

local panel = new("Frame", {
    Name = "Panel", Size = UDim2.fromOffset(PANEL_W, PANEL_H), Position = UDim2.fromOffset(20, 120),
    BackgroundColor3 = COLORS.panel, BorderSizePixel = 0, ClipsDescendants = true,
}, gui)
round(panel, UDim.new(0, 10))
UI.stroke(panel)

UI.save_panel = function()
    local p = panel.Position
    pcall(writefile, "vbhgr_panel_pos_" .. user_id .. ".txt",
        string.format("%d,%d,%d", p.X.Offset, p.Y.Offset, UI.minimized and 1 or 0))
end
pcall(function()
    local x, y, m = string.match(readfile("vbhgr_panel_pos_" .. user_id .. ".txt"), "^(%-?%d+),(%-?%d+),([01])")
    if not x then return end
    x, y = tonumber(x), tonumber(y)
    UI.start_minimized = m == "1"
    local view = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize
    if view and view.X > 200 and view.Y > 200 then
        local width = UI.start_minimized and UI.MINI_W or PANEL_W
        x = math.clamp(x, 40 - width, math.floor(view.X) - 40)
        y = math.clamp(y, -60, math.floor(view.Y) - 40)
    end
    panel.Position = UDim2.fromOffset(x, y)
end)

local title_bar = new("Frame", {
    Name = "TitleBar", Size = UDim2.new(1, 0, 0, UI.TITLE_H), BackgroundColor3 = COLORS.title, BorderSizePixel = 0,
    BackgroundTransparency = 1,
}, panel)
new("Frame", {
    Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1), BackgroundColor3 = COLORS.stroke, BorderSizePixel = 0,
}, title_bar)
do
    local mark = new("Frame", {
        Size = UDim2.fromOffset(24, 24), Position = UDim2.new(0, 16, 0.5, -12), BackgroundColor3 = COLORS.accent,
        BorderSizePixel = 0,
    }, title_bar)
    UI.mark = mark
    round(mark, UDim.new(0, 6))
    local logo_ok = pcall(function()
        local dec = (crypt and (crypt.base64decode or crypt.base64_decode)) or base64decode
        if type(getcustomasset) ~= "function" or type(writefile) ~= "function" or type(dec) ~= "function" then error("no") end
        if not (isfile and isfile("xhop_logo_v1.png")) then writefile("xhop_logo_v1.png", dec("iVBORw0KGgoAAAANSUhEUgAAAGAAAABgCAYAAADimHc4AAAAAXNSR0IArs4c6QAAAARnQU1BAACxjwv8YQUAAAAJcEhZcwAADsMAAA7DAcdvqGQAACAsSURBVHhe7Z0HdFVV1seB0CEJaaQ3UkhoSaghkN5DGgRSSCCUgIAgTbpOREBRsQAqiKjg4NhmRmZUHB1rHDsflrGBvVdQOqHtb/33zXnc7Hffuy8NdX3fWeu/8t59t5zz2/vsU+69J+3a/X/646dly2qDqqtnF5eXV60YN67srsLCcbvz88f+Oze38Gm98vIaf3dMBc1WdnbrKC+v+On8/HH/KC4uvaesbNKqadNmlaxatSZUcrioqbZ2fVB19fTLCgrG1qWmZh5PTEyh+PhRNGTIcIqLG0KxsYMpJiaukQYNiqWBAx2Ttm8MDRhgW9rvg6h/fyMNpH79zDSA+vXrbyqca+DAQRQTE0tDhw6nkSNHUVJS2sm8vKJXJk2atmTVqjVhkk+bpUWLVkSVl0+6PTMz93BCQiINGhRH0dH9KSqqH//VCqUJGVfSb3dEOJeZcE0j9e0b7YCimqTIyL4UERFJ4eERFBYWzoqO7kfDhsUTHHD8+Mp7Fi68IkbyarW0Z8+eLlVV02ozM3OP46JaYaOtwNmShGcmCdVI1lA1RUYCmJn6NkmAb6SwsDDq0yeMa0dqakb9xIlTrr/11od6Sn4tSpdeunRgUdGE10eNSrLAkYDtScI1kwRtJAn9t4Df2BDhbAiEqPz8se8sXLh0uOTYrDRt2qWF2dn5RxDTURUBSAK2JT1MCdlIerASuB68AtkYvh6sBK4HH9kga9BSERF9KTwcYccauJGwX0hIH85PWlrWqZqaOZWSZ5PS1KkzqzIycs4BpqMQJdCmSHqzkayhOu7VEpiZFHxHFRaG9iGCQkPDWMnJ6TRlyow5kqtDafr0eQUZGTlWUB2VhGsmCdpI1tB/f/CV+vQJ59qQlJRGU6fOrpJ87ab585dGZ2fnH2sOSEdhOgbWHLIEZyQJy0wSppkA21hhbIS0tKwzDrcJe/Yc6FJQMG4f+uGAI+GaScI1kzVoI1mD//3D1wQDoC3Jyyv6aOPGjS6St1WqqKi+auTI0ZwZCctM1uDMZA1VSgJtClgJy0wSnplUrDdTUFAIxcQMobKyqk2Sd6O0fHlteHp69ilYTMI1kzVcM1nDlpLQ/4jwlQICgigxMfXcokXL4iR3SyopmXhnXNxQLoA1MNuCwZoma6hSGHEaSYIzkoTVp4/RtubDRFhpioKDQykoKJj69u1HRUUT/ia5c6qtXR+Qmpp5AgWQgG3L2mvtyxq0lPTkCx5t7tV6oOovtuN4te1ig9fL3z+QRo1KPrtiRW2U5N+uomLKomHDRnLGrD3WlqwB2pP0ZiNJqBKuPSnIKCjirgIhQbYWUDMhD3oFBATyJGJpadVayb9dXl7hK5hcAlhrz22s5sE3U2PgymsROyVoIymo/v4BVFVVzTOzPFEY1d/QCBKumSRcM0n4SvgtPT3nfSJyssBftWpNIKZXMZ8hYUtpQCMclD58SOAXpHm4JmWAwMBgSk5Oo+XLrmDPUd4tpYeJzzgOU+OYqlbH6H/Xw5SQjaSHKSEbCfshD5CED/n6+tOIEaPOrVhR289igOrqWSXwGAwcpOdKSXj2ZR1KlADDXnhB4TGvn5qSzgWTHqyXn58/+fj4WQD4+QUwAJxDAVHwg4IdA6kH2hQp+LaEvMXGDqHKyuk1FgOUlVVeOXjwUJ7Rk8CbD992o4kQhnsEEjpqAAqhB4B4LoErAShCTkF+MZWMK+WOwaCBsRQainJE8Tlx4wU3iZRHqmMlaCNJuHrJfRAqIVwHeYanS/gQanNUVH8qLi67yWKAoqKSnWgcAEdCNINpJAUUn/38AzhjajsKj3EDpm1RAD1Q7JeenklpaZkME7/rQ4deqsA+Pr5UMm4CTaqa0jAdPIIwkMQ0CiDAscaMKeQaomoCJIFKSXBKgIvrKgPAo729ffmOX3T0AL4O8o7y4foqn0qaQ4VTTk7hoxYDjBlT/BhmPG0ZQAI2EwoP2ChIbs4Y3KigwMALjakCoIeP35E5xP3SCRW0ZMkKKiwYy31nPXgFAdfAdAnOg4ICAq4NKMoTAWTIkGHk4uJqqQEKpATuCHzVIVAOoAyMkKKMAoMgHwMHxPBnIwMEBoZQRkbefywGyM0teA5eKUFC1mHCtgASx8THJ7AXAN7tt26jdWvXNwol0pshxHoYGyAhAOaC67wN33Gd9PQsumPrXVRcVEK9e/vwdhR29ep1/NvmTVuppKSUAaG6Y1tkZHRD4a3BSshSOA7n9/LypvXXbqDq6mnk5ubB3o48I9zhM/ZD3j08vPja+C6F8+BvenrO/1gMkJU15kUAawl8VVu4oWvwbmxXoQQGVqBUWFGeiu/9+w3k/XCOxMRkigiPpC2330nb7riHIeM3T8/eVFExia5Zdz3f8MGx2F8ZJn5EArcv11xzAyUlpfD+2H7zTZtpZPwohiOB24OvoAUFajEfn7Oycrnmubt7ch5wfhVqcL2UlDSaUj2dDWQE/4IBst7WGSC/DhnXg1feKkEbSXk+5OnV29IAZWRkUULCaO4Swih4gmHYsBH8GZkYPjyeQ4Svn+YtADR6dDLdt+shyssrYHCrVtay5ylI2A8eWFQ0jguM7i0MqMIQGnfAgBcCEgqM6yljG0kPW+/x+BwSFEopo9MoKzWbQkPC+BqI73PmXEaLFy+n4cNH8nVwjFdvbx5/JCWmWMKUgo78QRcMkP2WlQH0QJsiXEx5yLy5C7hH4u3jywVHo7p50xb+bXXtWnrqyef4MzKDzKIwocFhFBXZj/fv7a15u4tLL4a/bOlKcnf3sMB3dXWjWZdcSjNqZrH3I7/h4X257w+DZGRkcy3A9vXrN/DjMTCg9G4jT9d7Ka4XHhpJNVNm0nvvfEizZ8yliPC+tOOe+6isrJLy84t4n/KyiTR//mLq1cudAvy1c2k1IZ25IDQp+HojpKUZGECCdUQqhisD3LvzL7Ro4RLy8uqteYWXN11++XLKzMjm3g0aWGznuB4USgF+gTR1cg2tX7eBsrPyaMWKK/m5ImQUMDPSsyw9mJDgPhzSUEA3N3fKH1NEmDzEbwgNMIICOf+yxfTJx19xrUMIk9BtwvcP4JCTMGw0bd96D508cZqQrlu3gR0FDW55eSU7C3pXN27YSFWV1TwWUZ6Ov6gpErxdA6j43RSpxlGT1oNAuEFh8MzQzBmzuTF9+MFHOGSkp2VSVEP3ENV5+OAR9KcVtfTDdz/RyRNnaO6sy6i4YJzFA2FEGBDndXZ2oSWXr6D9H35GISFhfA4fXz9LodH9vGzeQurl6kZJSam0/c6dtHjRMho/voxDI/bRw9Z7uwIDDw4J7EPji0tp3xtvMfj6k+eJzhPtffUtGj44np0BIQcaN3YCh0rkEeMNGFoPGvsaCb8JA+TVYRAkAdtTY/ihXEhsj4yIorTUDH56rO75V+j7bw/S9m07OCbDe+GRYaHhlJ9TQP954WUu5NnTROfPEX343gFKGplEGWlZVFFeRc7OrlzA3Jx8ruJoH2bMmG3xXBVj0cCPGJHQEPO1ng62u7j2sjTStuCr3kugfzB7/cYbb6WDPx3mfB0/epqF/H328ddUNGYcnw/AcSwaWtUbkh4vods1QGZmXh0GBxKqLcl+s+r1wAgoDBpCGGNMXgEV5BfxrUq/htg4rXoG1a5aTV9+/g0X8sSxM1pBj2hV/c2971JyQgrHWxQU58WjirgGagT69BKmKrDeo9V3/Xb5OxTgF0SRYVE0Z+Y8jvVIZ+qJjh3R4EMnj5+l+pNnadqkGvJtgC2h6qW60raEfdLSMptnAAleL31PBd4J4B6eXlzo4MAQqiyfRHfctp1OnzpP5882LqQS0j3b/0zRkf1pQP9BfDxqA4yIjEv4Eq6ZAN8b50HvKCCEstJy6W8P7qYz9VqokfnR5+v2Tdv4GAVS5UFvEAnbSIYGQFyVQKVk901KFRKfVZhAg9YnOJxKiibQuw0edurEOfZ4WUjlbefOEq2+ci1tvW07x3CEIglSwWyKUHj0snBs3/BoWn75Kvr6y+8u5MkgPxYDnCd64dmXKSqin3ae3j5WwLHNEWFfAwNoAygjSdBGQq9k3tyFNHv2PO4qYltoUB9KHJlEWzbfQYd+PkJ0Dh7WEHLsCN549MgJWrZoJQ2OHcoFBcDmgsfxCpifTwDFDRhMO+/exeBRE+X1jVR/8hz9evAYlRSVko+3H4fHCwawhmxP2F8YILcO4UVCVZJdNyl4OjIzfFg8YW4EM5RhIRE0bfIM+uC9A1zQ0yKu2hP2Qy346fuDdMn0ORTeJ8JiBAXUUcHjUWg/H3+uiVMn1dDrr+5zyOulkK5YXkveXr5sAM3rvZsktGP4m5LioAEkbCOpmI9M4XP80ATuNx87cpIzLQviiGAEVPsfvjtE6clZHLNV/HRUyusDfAMpNTGd7rv3AW5Mm5snpDu33k3+voHk6QWgMK41ZHty2AAKrIJrJNUIqv1Q2LDQCCovqaRfDx7lDB87Um9VkKYI6e8PP0r9IrTxg4JqT1o192Wvj44cwLH+i8++bpbX64Wu8oEPPqMRQ0fyNTw9vah3bw2omeCc6JTYNABivYRrJqNGEdvDQyNowdzFdLr+HDeqsiBNEbqpSDdedwsFB4Q2AiyF7Rybvf0oKCCYysZPpOeffZFrkqOx3lBHTnPPDWnva29RRkom+fn6k4eHZ8Ng0VyAr4Q82jWABG0kCV8JgGCIqPBoeuSvjza7uuuFBvB0/VlatnglBTd0A6UR4FX46+vjzz2c1X9aS0cPH+frW8YazRAciMtwrJ5u37SVhsYO4wk6b29v8vTysgJtJD18QwNkZOTWIexImLYkexmycQQcdzcP2rblbs48hvOONsBGwrEYjR49fIImT5xCAb4BDcBVz8KbfH392DiYRnj6qWfZ6+WAqinijsAZbYT+3DN1VFk2iccAuB48X0K1JcwAWAuTdRnNM4CELuErubr2ourJ0+i2TVtp//ufsiGaC0MBAdTPPvmSstJyuFGGd8EICAfwzM233EZHfm251+PY0/Xn6asvvqElC5dxjfLp7cdA3VsM39AAOXUIKxKqlISsJGOx6q1g2sCjlxd3R3/+8ZDN0a/DapiueGvfuzy+8PcN4NnUsvEVtPf1N/m306fI5iDPVBzrMTggOnfmPM2bs4DcXD3Ii2dfPXiuyRqmsdSEnbG8KDm5CQaQwO2BbxyX0WPxZUjVlVPo11+OcihpSc/oWEPP6IFdD9OYjDE8tXH41xNanG74XR5jJjiFaux/OXiUblx/M7297wOqKKuiTp27kJu7hxVgW7KGbSwDAyC8oAFtLAUaIPVSgCV0aQCECcRoGGHpohV07hzRqZPn6OiReobVHB0/doaP/+rz7xnaqZMYOTfvfDjurMaennriGcrLyud5qKOHT1Ltn9ZQu3YdrODZk5ohNZOBAeDtmFJVAnzAhhc3FuKuJmvoevhKuE3p3duXQoPC6KYbNnHDpiA2Vzi+/hRZbW+KYAAkzAehhxXRpy+5urjx3bQP3v+Ili5ZSU5OnazgSSnwmDI3k00DaE+XSS/Xw74gPVxbQldLLzRKMEJYSDgPrJAkkIspTI0or89IziJvT+1pBsDB7VDkWQ/MTBK0mZKT06UBtD68WXyXoI0k4SuhgD6YCUzKoK+/+J4n544crqejF1Enj59j8D98f5BnXKPCosnL05vjvN6bMQPrqAEkXHvCRCXUyADp6Tl1aGzNIEugRpJdMSNhLmXGlJk8XYG+toTUFuJuLHeFT9F9Ox/g+wDoWsIp9KAlMDMpoI4KtQtKSjIwgATeFvBRYOzr5+1P0yfPoEM//cojXQBqCx09jJG0No1Q99xLVDq2nAJ8gsjDXQs3vwX8JhtAgjaSBG1PqOYwRG8Pb1pTey3DwX0CCa81pJ27nm7ZcCtFR/QnDzcNPIA0N4y0FL6BAbLqEHokVEfByr6wmWAAFAKfY/rH0ZOPP0tnT2vTFa0heD26pkivvbyXysZVkJ93AHs9btQDSGvCNBPaEylTA0jIRpJgzaTvL6Pg8DyEoqKcsfTNlz9Y5oxaKkygff/tz7T5pttpQN+B5OGmXQ/wf2vwNg2AUNNUuHIQYiZV1VEYfEcjOL6ojF596Q06eRyj0tYJQ6hN+15/h5JGJFNvT2/q6ezCQNoSqJF69nSxqaSkNNsGkKCNJOGaSd/geXr05nh8wzU30ZGGaQQJsaVCenLPs3wTHdd0dnH93cC3aQA9WAlcD141XBKykay83suPxhaMp/+88ApD4tHsYWuALRVqE9I1V1/HE4JGMCVkI+lhSshGwn49ejizJHQl/JaYqDNAampWnaentxU8I+l7Do4IheAG192LBkXH0s03bKJff9GmjI8daZ2QY0u4i/Xzj79QYV4xz2oyIGfHQOqBNkUKvi11796TZWAArXtoTxKuPalGz93Nk/y9A2nyxKm0b+87mtefbBuvl8I1MLX84Xsf8dN2br08qEdPZyvItiThmknCNpINA2TWIbxIiBKoo1Je797Lk2L6xdGWzdvoVMPTCBJSW4uNQERvvLqPBvWP5ck2gJDwpCQ4Mymw9tStWw+LEhNTGhsAHi5BKsnegy2puAlPC/QLppnTZtM7b+GdZDyNcJ6OXQSvtyWkp598ngZEDaReLm4MREJsCkxbYG2pa9fujTR6tIMGkJBtCb0M7O/p5kVpSZn0yF//oc2zn2+Z1584dtbyUFfLpDXKf3von3zvGF7ezcAIEq6ZJGgjSfgOG0BCNlIjr/cNooXzLqfvvv6RCwt41iAcF25houZ8cuCrhpvy1vs0RcgPHGLurPlcC3r0cGGIFxu+QwaQoI2kvN7d1YPiBg2hXTsf4Jst8PzmwtImz9h+tP+DT9ighTnF9N5/DzC85p5XCc+d/vjDIRpbUEKuzr2oe/ceVmAdkQRtJAkd6tKlG8uuASRoKeX1ePRExfr3/ru/VbweT67hQd6NN91Kg2OGcffR092LstNz6YtPv+aupTymKVKN8nvv7OcnKfBGDWBJwPYkQRtJgnfIABK0lBqYsNf38qQhMcPozzv+wg/S4uaKLGxTdKrB6wF49sy55NrTjVzYQ3tS9x49qWd3Z1q/9gbeRx7bZDUYoe7Zl6lvWDSHH8CRoI0kQRtJQpfwDQ3g5mZuAHRHMY2AJ58vm7OQ3n9Xe/IZd5msCumgOC4T0aGfj9H9ux6mj/d/QTGDBlOnTl24wKpL2K5dO7pk5hzeF+0BrtmScKRGytetu5Efeezl6s7wJGz53UwSuhF8KwOkpMAA2hy5LcH78R5VVVk1vfj8S9xAIt7LgjmswxeePHt09x7KzRxDEX0i6Zl/11FAQDBnUt8vhwHGjh3P133o/r/Tr4dO8Kyn1XkdFO6S4dqHfzlJmSnZXKNlLejatZvFCBK0kSR0W/CbZYCu3brz7OWsmkv5oduWxGLl9XhPbP7cxdyOdOnUlQb0j6HvvjlIMTGDyaljJysDjMkr5ONyMnJpw3U3NzscoebgscUTx+pp3uz5VFVezS8QqloHdezYmZ/sw1IHeDJCwpaS0O3Bd8gA+sYYcR+vgXpjxtTNi+7f9VcufHNCAB6AQgjZ/ffHKHFkMnseahcKjFc9n3n6BV7pCt+lAcaPL+frwhCBfkH0xqvaq6RNyYeCj9q3cumV1MvZjYYPG8kPIgCMPtzgPeZevTwsNcGWJHQz+KYGABDcotQbAs+O4qYN2oDU0Wn09r73uPGVBbQljrn8yB/R2quu5TtUiLuYHANgGBmFAXj8lXMxMMDEiZMZON5S79DeidJTMujAh59yt1dez0iAjxCG50fnX7qIvD18+NztOzg1gq+EGtEW8G0aAOBxYazngBc2kDnsrCAAiouzK7m5ulNh3lg6eVx7OEoWVIpj/VntJbevv/iBRo4YTZ07dW00MaaugevrwesNcO01Wi9o5Yo/8XfnHs40vXombzPrCKju5w/fHaSq8snk5uLO5+1mMA5QvSKUXQJvDfiaAZIbGwCTcZgRBQx4uqoRS5eu5JgMT4CBVEjy9fan9Ws3WF68kwVGI6uewfn8069oycLlFDtwML395vu8jA28S8K3JdUL+tcTz/D58OY9vmM7XgTcefdfeLthPnTwP/noc8rPKWT4Pbo7M0TUcEBv396J4eEz/uK64CGhtxR+585dWY0MkJiYym9J4k10ZACgUThcqHrydH5ZWm3HlANGwACH1/qfeaqOC6ePw/gMrz996hxt23IXv+LfvWtPiosdSj/9+Auv6eDk1NEh+EqdOnXmhZ927LiXEkaO5u/IE2Y3QwJCuGeknr6WQvrow08pIyWLXHpeKBuOR0hFufDPKeB4MCxeNhwxfCT/haO0FvzGBjAIQXimX3k4npTDsiv6g1QNgNdoI2FPSk/OpI8PfM7P06Owyuu/++YnmjF1Fj/yB0jt2rWn7Ow8/g2LXaCgErI9IU8dOnTk42A8bFMgnTp0pKuuXMPnlvcakN55811KGZVKrs7aLCiOwTwQ2pv27TvwClarr1rH6w3hhXBVMzt3bhv4RgZ4UYUcwMWF8DkpMZW7n1hHAqtOocBqGkIZyqWHK9217V4uKLz+xPEz9MRjT1JeVoGlh6MmuzDYQy1D1bYV621Jzlh269bd8r19+/ZUVjqRXn9tL3djVU1AevnF12h4XDyPqhHvAQLHw4hYbCMzI4eXw8FT0Bh/YFkEGAZQ2wo+NGpUyoUFm9LScp5TUxEoLNqDDTds5CVgcIE3Xn+HFi1apjV8zi7cPqhpCXj2TRs2cWHxJnxpSQX5+wQxfBVilEdpsJwa4DsefiR8XN/Hx7/Bk7VtHZw6Um9PH5pePYO++uI77nE9/a/nKHZAnAU+9kd3E/ujLOhaxwyK4zUuBg2M4zyq0KaH3trwGwxwYcmyzMzcx+GVgApPQDzc9ecHeTUqGCYlOZ3jfmHhOB6YqBqi7d+Oli5ZwQZYU3sNObXXYjvAGN1/lXDNpIevYCNPeJkQxkRh1B07AOnRrSddueIqOrD/Ux5gIUx20Y1osR/yXFk5mdeRw2csMHXzjZv5s/R8OIotA0jQRpLgoS5duuO5oJcsBsjNLdqFBggFDOPVayM5M4i58DSAw1MTmZk53D3FfhdqQDtevQpp9qy5ltguwbcGfCUUHufDyllYbhONuq9vADeY7du1p8ryyXTqVD198tGXnG+EFNW7wd8J4yvo+ede4gWXOnTo0LAcQwgDk2FHHSclQRtJgoeQR5QhPT37cYsBSkrKVyMDGHJjqWAst4XlIxNHJ/MB/v5BvDIUXlzASRR8ZYAJDSPU0tKJDWGqbeBjO/KIPMHrsSATVtkCJBRYhRaszKWFxP2cV+RZ7YPwuvbq9bxIIMInIGM7ekO4hh6+hN5S+BCcAe+IFRaWXPhnDtOmzSpHddSqnAtX8WlTZ/BcCAqEQmDVEz34CwZoz20FUk72GP4u95FwzSTBKyE+Y5kyLAoFI6BA8GJcA4bB4qn9ogfwVAYm2t547W3q0eOCcZQRUGtwHYQCnAejfhgFf1W3U0JvDfgQogoa+6qqqbMtBrj22pv6xMYOPY0LK2joguGCg+OGsrfpf9MLJxw9KolvpCAU4HtbwIeQH6y4hVWxUFA8wzp1Sg3/haNgvIL2CmMadEdfeWkvH6dqgAoncDC9t2M7nKstPV8JbSwWlF25cm2sxQBIqamZ+1TDqrqYUG5uPhcQcCR8CPMoCFWYHcVabWgY2wI+hH3UjGXHjh35ejt33Mdd0prplzD8PEzUBQRzN3T3I4+zYZQBFGCA0oca/TYJvTXhQwhB8fFJnxBRp0YGqKioXoVFm5BR/aQcXtOU0PVCyEHjjIR4rEKQhGsmCduelDcjfyg4CpWclMaDR6z+WFU5hX764TBt3XIXh8exxeOpQwcnK+hSEnprw0eY9PLyoZKS8hsbwUdas+b6sKFD4zkMKfhKEnpjA7TjlWyRrll3g6UX1BRJwPaE/QEf11bgsB01D9dGBwIdho/2f0GP/vNJXtQbXVYAkMAvJnwI4ad//xi64oqrjf+RT0FByf0YqKCQjsCH0I1D9/Pgz4do1iVzeWgvAduTBOyIVA2A1Hf1F0DwGV3QO7ftICcnJ8P5nIsNX93fyM4e86TkbknLll0dM2TIiHPIlCPwlVDw4OA+XBgJ2J4kWDPpwUup3wEbef/+20O0dct2rhUS+MWGDyE0w/uXLFmRKLk3SqWlVbcAJjIhQdsSYKoBhoRsSxKumSRwW0KcxWDx6JFT9M/dT3ANRVkk+IsJH+ERC3QUF5feK3lbpd27dzunp2d/jHYABZewjSThmknCNZOEbE/weEyZIP34/S888FJ32X4L+Lg2lJSU9u1ddz3oJXkbpqVLV8YPH55wFhkFMAn89wofQmGx8Mhjjz5B69ZdbxnP/BbwERUQevBvDOfPX5otOdtNNTVzpmBhbNwJs2UECddMEq6ZJFwzAa4yAmoC9NvCb0dRUQNo0qSZCyRfh1J19cwFsbFDLXPvv3f4RqCNtklJ0EaSgO1Jc4D2PHNcVTWtVnJtUqqpmT192LCEs2qo/keAbyQJva3gY8AHAyDsTJ16yULJs1lp8eJVKenpuR9hEgkXQaElZFuScM0k4ZpJgjaShN4W8JXXY6YzMTH9qwULlo6RHFuUHnzwQffS0srb4+KGcZcKF0XhJPD/a/DR7cUIF/nHP54bN65ix+bN2/0kv1ZLixatGl1QUPII2gbcJ8CFu3TpyoUCFAnVEUmwZpKQjSSBtwZ4NKzwdO3hgA78GW+XYoCVk1O4Z8GC5RmSV5slzGdMmFB5XWJi2ge4kY3l7zGNgalr5f0SnC1JeGaSUI0koZrBlaD1wjYc27279mABHA+9m4SE5AMlJRU3L11aGy/5XLRERB2vuOLamEmTamYVF4/fmJGR+0RKSsZLeOxi1KiUD0aNSnnfvpKbpISEliixOfogISHp7cTEtJfT0nL+VVhYsrmqqubSlSvXDiaizpLH7yrBOPi3rX9wdZTlas30v61/pXCSiSErAAAAAElFTkSuQmCC")) end
        new("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = getcustomasset("xhop_logo_v1.png"),
            ScaleType = Enum.ScaleType.Fit }, mark)
        mark.BackgroundTransparency = 1
    end)
    if not logo_ok then
        for _, angle in ipairs({ 45, -45 }) do
            local bar = new("Frame", {
                Size = UDim2.fromOffset(12, 2), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
                BackgroundColor3 = COLORS.button_text, BorderSizePixel = 0, Rotation = angle,
            }, mark)
            round(bar)
        end
    end
    UI.text(title_bar, { Text = "XHop", Font = Enum.Font.GothamBold, TextSize = 14, Size = UDim2.fromOffset(42, 18),
        Position = UDim2.new(0, 52, 0.5, -9) })
    new("Frame", { Size = UDim2.fromOffset(1, 20), Position = UDim2.new(0, 100, 0.5, -10), BackgroundColor3 = COLORS.stroke,
        BorderSizePixel = 0 }, title_bar)
    UI.head_tab = UI.text(title_bar, { Text = "", TextColor3 = COLORS.text_dim, Size = UDim2.fromOffset(160, 18),
        Position = UDim2.new(0, 113, 0.5, -9) })
    UI.role_badge = new("TextLabel", {
        BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -72, 0.5, 0),
        Size = UDim2.fromOffset(0, 20), AutomaticSize = Enum.AutomaticSize.X, Font = Enum.Font.GothamBold,
        Text = "SOLO", TextColor3 = COLORS.label, TextSize = 10, ZIndex = 3,
    }, title_bar)
    round(UI.role_badge)
    UI.stroke(UI.role_badge)
    new("UIPadding", { PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9) }, UI.role_badge)
end

local function title_button(text, x, hover)
    local b = new("TextButton", {
        Size = UDim2.fromOffset(24, 22), Position = UDim2.new(1, x, 0.5, -11), BackgroundColor3 = COLORS.title,
        AutoButtonColor = false, Font = Enum.Font.GothamBold, Text = text, TextColor3 = COLORS.text_dim, TextSize = 15,
        ZIndex = 3,
    }, title_bar)
    round(b, UDim.new(0, 6))
    b.MouseEnter:Connect(function() b.BackgroundColor3 = hover; b.TextColor3 = COLORS.text end)
    b.MouseLeave:Connect(function() b.BackgroundColor3 = COLORS.title; b.TextColor3 = COLORS.text_dim end)
    return b
end
local close_button = title_button("×", -30, Color3.fromRGB(200, 64, 72))
local minimize_button = title_button("–", -58, COLORS.tab_on)

do
    local dragging, drag_start, start_pos = false, nil, nil
    local from_mini, moved = false, 0
    title_bar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging, drag_start, start_pos = true, input.Position, panel.Position
            from_mini, moved = UI.minimized == true, 0
        end
    end)
    track(UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - drag_start
            moved = math.max(moved, delta.Magnitude)
            panel.Position = UDim2.fromOffset(start_pos.X.Offset + delta.X, start_pos.Y.Offset + delta.Y)
        end
    end))
    track(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            if dragging and from_mini and moved < 6 and UI.set_minimized then
                UI.set_minimized(false)
            elseif dragging and moved > 0 then
                UI.save_panel()
            end
            dragging, from_mini = false, false
        end
    end))
end

do
    local grip = new("TextButton", {
        Name = "ResizeGrip", Size = UDim2.fromOffset(18, 18), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -2, 1, -2),
        BackgroundTransparency = 1, AutoButtonColor = false, Text = "", ZIndex = 10,
    }, panel)
    UI.resize_grip = grip
    local resizing, start_mouse, start_w, start_h = false, nil, 0, 0
    grip.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            resizing, start_mouse, start_w, start_h = true, input.Position, PANEL_W, PANEL_H
        end
    end)
    track(UserInputService.InputChanged:Connect(function(input)
        if resizing and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local view = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1920, 1080)
            local delta = input.Position - start_mouse
            PANEL_W = math.clamp(math.floor(start_w + delta.X), UI.MIN_W, math.max(UI.MIN_W, math.floor(view.X)))
            PANEL_H = math.clamp(math.floor(start_h + delta.Y), UI.MIN_H, math.max(UI.MIN_H, math.floor(view.Y)))
            panel.Size = UDim2.fromOffset(PANEL_W, PANEL_H)
        end
    end))
    track(UserInputService.InputEnded:Connect(function(input)
        if resizing and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
            resizing = false
            pcall(writefile, "vbhgr_panel_size_" .. user_id .. ".txt", PANEL_W .. "x" .. PANEL_H)
        end
    end))
end

function UI.window(title, build)
    local w = new("Frame", {
        Name = "ConfigWindow", Size = UDim2.fromOffset(UI.WIN_W, PANEL_H), BackgroundColor3 = COLORS.panel,
        BorderSizePixel = 0, ClipsDescendants = true, Visible = false,
    }, gui)
    round(w, UDim.new(0, 10))
    UI.stroke(w)
    local bar = new("Frame", { Size = UDim2.new(1, 0, 0, UI.TITLE_H), BackgroundColor3 = COLORS.title, BorderSizePixel = 0,
        BackgroundTransparency = 1 }, w)
    new("Frame", { Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1), BackgroundColor3 = COLORS.stroke, BorderSizePixel = 0 }, bar)
    round(new("Frame", {
        Size = UDim2.fromOffset(8, 8), Position = UDim2.new(0, 12, 0.5, -4), BackgroundColor3 = COLORS.accent, BorderSizePixel = 0,
    }, bar))
    new("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.new(1, -70, 1, 0), Position = UDim2.fromOffset(28, 0),
        Font = Enum.Font.GothamBold, Text = title, TextColor3 = COLORS.text, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left,
    }, bar)
    local close = new("TextButton", {
        Size = UDim2.fromOffset(24, 22), Position = UDim2.new(1, -30, 0.5, -11), BackgroundColor3 = COLORS.title,
        AutoButtonColor = false, Font = Enum.Font.GothamBold, Text = "×", TextColor3 = COLORS.text_dim, TextSize = 15, ZIndex = 3,
    }, bar)
    round(close, UDim.new(0, 6))
    close.MouseEnter:Connect(function() close.BackgroundColor3 = Color3.fromRGB(200, 64, 72); close.TextColor3 = COLORS.text end)
    close.MouseLeave:Connect(function() close.BackgroundColor3 = COLORS.title; close.TextColor3 = COLORS.text_dim end)
    local dragging, drag_start, start_pos = false, nil, nil
    bar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging, drag_start, start_pos = true, input.Position, w.Position
        end
    end)
    track(UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - drag_start
            w.Position = UDim2.fromOffset(start_pos.X.Offset + delta.X, start_pos.Y.Offset + delta.Y)
        end
    end))
    track(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))
    local body = new("ScrollingFrame", {
        BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, -16, 1, -(UI.TITLE_H + 12)),
        Position = UDim2.fromOffset(8, UI.TITLE_H + 6), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 3, ScrollBarImageColor3 = COLORS.stroke,
    }, w)
    new("UIPadding", { PaddingRight = UDim.new(0, 7), PaddingBottom = UDim.new(0, 8), PaddingTop = UDim.new(0, 2) }, body)
    new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, body)
    local win = { frame = w, body = body }
    function win.show(on)
        if on == nil then on = not w.Visible end
        if on and build then
            local b = build
            build = nil
            local ok, err = pcall(b, body)
            if not ok and SPROUT.log_error then SPROUT.log_error("window " .. title .. ": " .. tostring(err)) end
        end
        if on then
            if UI.open_window and UI.open_window ~= win then UI.open_window.show(false) end
            UI.open_window = win
            local px, py = panel.Position.X.Offset, panel.Position.Y.Offset
            local view = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize.X or 1920
            local x = px + PANEL_W + 10
            if x + UI.WIN_W > view then x = math.max(0, px - UI.WIN_W - 10) end
            w.Position = UDim2.fromOffset(x, py)
        elseif UI.open_window == win then
            UI.open_window = nil
        end
        w.Visible = on
    end
    close.MouseButton1Click:Connect(function() win.show(false) end)
    return win
end

local tab_bar = new("Frame", {
    Name = "Rail", Size = UDim2.new(0, UI.RAIL_W, 1, -UI.TITLE_H), Position = UDim2.fromOffset(0, UI.TITLE_H),
    BackgroundColor3 = COLORS.rail, BorderSizePixel = 0,
}, panel)
new("Frame", {
    Size = UDim2.new(0, 1, 1, 0), Position = UDim2.new(1, -1, 0, 0), BackgroundColor3 = COLORS.stroke, BorderSizePixel = 0,
}, tab_bar)
do
    UI.text(tab_bar, { Text = "XHop Control Center", Font = Enum.Font.GothamBold, TextSize = 11, Size = UDim2.new(1, -28, 0, 18),
        Position = UDim2.fromOffset(18, 12) })
end
UI.tab_list = new("ScrollingFrame", { BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, -24, 1, -94),
    Position = UDim2.fromOffset(12, 38), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
    ScrollBarThickness = 2, ScrollBarImageColor3 = COLORS.stroke }, tab_bar)
new("UIListLayout", { Padding = UDim.new(0, 1), SortOrder = Enum.SortOrder.LayoutOrder }, UI.tab_list)
new("UIPadding", { PaddingLeft = UDim.new(0, 1), PaddingRight = UDim.new(0, 2), PaddingTop = UDim.new(0, 1) }, UI.tab_list)
do
    local gap = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 9), LayoutOrder = 11 }, UI.tab_list)
    new("Frame", { Size = UDim2.new(1, 0, 0, 1), Position = UDim2.fromOffset(0, 4), BackgroundColor3 = COLORS.stroke,
        BorderSizePixel = 0 }, gap)
    local box = new("Frame", { Size = UDim2.new(1, -24, 0, 42), Position = UDim2.new(0, 12, 1, -50),
        BackgroundColor3 = COLORS.card, BorderSizePixel = 0 }, tab_bar)
    round(box, UDim.new(0, 6))
    UI.stroke(box)
    UI.status_dot = new("Frame", { Size = UDim2.fromOffset(6, 6), Position = UDim2.fromOffset(12, 12),
        BackgroundColor3 = Color3.fromRGB(248, 113, 113), BorderSizePixel = 0 }, box)
    round(UI.status_dot)
    UI.status_text = UI.text(box, { Text = "Idle", Font = Enum.Font.GothamMedium, TextSize = 11, Size = UDim2.new(1, -32, 0, 14),
        Position = UDim2.fromOffset(26, 8) })
    UI.text(box, { Text = local_player.Name, TextSize = 11, TextColor3 = COLORS.text_dim, Size = UDim2.new(1, -20, 0, 14),
        Position = UDim2.fromOffset(12, 24) })
end

local content_area = new("Frame", {
    Name = "Content", BackgroundTransparency = 1, Size = UDim2.new(1, -(UI.RAIL_W + 26), 1, -(UI.TITLE_H + 8)),
    Position = UDim2.fromOffset(UI.RAIL_W + 18, UI.TITLE_H + 4),
}, panel)

local TAB_KEYS = { "Main", "VicHop", "SproutHop", "Pepper Farm", "RBC", "Bosses", "Planters", "Sprout Planter", "Blender", "Dispensers", "Debug" }
UI.TAB_LOOK = {
    Main = { "Main", "\u{25A6}", "GENERAL", "Main settings", "" },
    VicHop = { "VicHop", "\u{25CE}", "VICHOP", "VicHop", "Configure the active VicHop behavior.", "vic" },
    SproutHop = { "SproutHop", "\u{273F}", "SPROUTHOP", "SproutHop", "Hops servers to find and farm rare sprouts.", "sprout" },
    ["Pepper Farm"] = { "Pepper Farm", "\u{2668}", "PEPPER FARM / FARM MODULE", "Pepper Farm", "Farms a boost field in the main's server.", "pepper" },
    RBC = { "RBC", "\u{2699}", "ROBO BEAR / CHALLENGE MODULE", "Robo Bear Challenge", "Quests, upgrades, equipment and amulets.", "rbc" },
    Bosses = { "Bosses", "\u{25C6}", "BOSSES", "Bosses", "Kills bosses when they're up, between your other tasks.", nil },
    Planters = { "Planters", "\u{2740}", "PLANTERS / AUTOMATION", "Planters", "Places and harvests planters by nectar.", nil },
    ["Sprout Planter"] = { "Sprout Planter", "\u{2740}", "SPROUT PLANTER / AUTOMATION", "Sprout Planter", "Plants Magic Beans in your field, one sprout after another.", nil },
    Blender = { "Blender", "\u{25A3}", "BLENDER / AUTOMATION", "Blender", "Crafts your queue in the Blender, one recipe after another.", nil },
    Dispensers = { "Dispensers", "\u{2295}", "DISPENSERS / AUTOMATION", "Dispensers", "Collects free dispensers when they're ready.", nil },
    Debug = { "Debug", "\u{25C9}", "DEBUG / PERFORMANCE", "Debug", "Hide or remove visuals to cut lag.", nil },
}
UI.ICON_FONT = Enum.Font.SourceSans
UI.page_badges = {}
local SCROLLING_TABS = { Main = true, VicHop = true, SproutHop = true, ["Pepper Farm"] = true, RBC = true, Bosses = true, Planters = true, ["Sprout Planter"] = true, Blender = true, Dispensers = true, Debug = true }
local tab_buttons, tab_pages = {}, {}
UI.scrollers = {}

local function select_tab(key)
    UI.current_tab = key
    local queued = UI.tab_queue and UI.tab_queue[key]
    if queued then
        UI.tab_queue[key] = nil
        for _, fn in ipairs(queued) do
            local ok, err = pcall(fn, true)
            if not ok and SPROUT.log_error then SPROUT.log_error("tab " .. key .. ": " .. tostring(err)) end
        end
    end
    for k, page in pairs(UI.scrollers) do page.Visible = (k == key) end
    UI.head_tab.Text = UI.TAB_LOOK[key][1]
    for k, btn in pairs(tab_buttons) do
        local on = k == key
        btn.BackgroundColor3 = on and COLORS.tab_on or COLORS.tab_off
        btn.BackgroundTransparency = on and 0 or 1
        btn.TextColor3 = on and COLORS.text or COLORS.text_dim
        local edge = btn:FindFirstChildOfClass("UIStroke")
        if edge then edge.Enabled = on end
        local icon = btn:FindFirstChild("Icon")
        if icon then icon.TextColor3 = on and COLORS.text or COLORS.text_dim end
        local bar = btn:FindFirstChild("Indicator")
        if bar then bar.Visible = on end
    end
    SPROUT.poke()
end

function UI.on_tab(key, fn)
    if UI.current_tab == key or UI.eager_tab == key then fn(false) return end
    UI.tab_queue = UI.tab_queue or {}
    UI.tab_queue[key] = UI.tab_queue[key] or {}
    table.insert(UI.tab_queue[key], fn)
end

function UI.refresh_status()
    for _, b in ipairs(UI.pause_buttons or {}) do
        local paused = SPROUT.paused == b[2]
        local live = paused or (XS.script_enabled and CONFIG.hop_mode == b[2])
        b[1].Text = paused and "Resume" or "Pause"
        b[1].TextColor3 = live and COLORS.text or COLORS.text_dim
    end
    for _, b in ipairs(UI.run_buttons or {}) do
        local on = (XS.script_enabled and CONFIG.hop_mode == b[2]) or SPROUT.paused == b[2]
        b[1].Text = (on and "Stop " or "Start ") .. b[3]
        b[1].BackgroundColor3 = on and Color3.fromRGB(205, 55, 55) or COLORS.accent
        b[1].TextColor3 = on and Color3.fromRGB(255, 255, 255) or COLORS.button_text
    end
    if UI.live then pcall(UI.live) end
    if SPROUT.pepper_live then pcall(SPROUT.pepper_live) end
    if UI.minimized and UI.mini_update then pcall(UI.mini_update) end
    local running = XS.script_enabled
    local MODE_NAMES = { vic = "VicHop", sprout = "SproutHop", pepper = "Pepper Farm", rbc = "RBC" }
    local planting = not running and not SPROUT.paused and CONFIG.sprout_planter.plant
    UI.status_text.Text = running and ("Running \u{00B7} " .. (MODE_NAMES[CONFIG.hop_mode] or ""))
        or SPROUT.paused and ("Paused \u{00B7} " .. (MODE_NAMES[SPROUT.paused] or ""))
        or planting and "Running \u{00B7} Sprout Planter" or "Idle"
    UI.status_dot.BackgroundColor3 = (running or planting) and Color3.fromRGB(74, 222, 128)
        or SPROUT.paused and Color3.fromRGB(250, 190, 70) or Color3.fromRGB(248, 113, 113)
    for _, b in pairs(UI.page_badges) do
        local on = running and CONFIG.hop_mode == b[2]
        b[1].Text = on and "Running" or "Ready"
        b[1].BackgroundColor3 = on and COLORS.accent or COLORS.panel
        b[1].TextColor3 = on and COLORS.button_text or COLORS.label
    end
    UI.role_badge.Text = ((CONFIG.relay_key or "") == "" and "SOLO") or (CONFIG.relay_role == "main" and "MAIN")
        or (CONFIG.relay_role == "alt" and "ALT") or "SOLO"
end

for i, key in ipairs(TAB_KEYS) do
    local look = UI.TAB_LOOK[key]
    local btn = new("TextButton", {
        Name = key .. "Tab", Size = UDim2.new(1, 0, 0, 28), LayoutOrder = i * 2,
        BackgroundColor3 = COLORS.tab_off, BackgroundTransparency = 1, AutoButtonColor = false, Font = Enum.Font.GothamMedium,
        Text = look[1], TextColor3 = COLORS.text_dim, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
    }, UI.tab_list)
    round(btn, UDim.new(0, 6))
    new("UIStroke", { Color = Color3.fromRGB(52, 52, 52), Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        Enabled = false }, btn)
    new("UIPadding", { PaddingLeft = UDim.new(0, 12) }, btn)
    local indicator = new("Frame", {
        Name = "Indicator", Size = UDim2.fromOffset(2, 14), Position = UDim2.new(0, -12, 0.5, -7),
        BackgroundColor3 = COLORS.accent, BorderSizePixel = 0, Visible = false,
    }, btn)
    round(indicator)
    btn.MouseEnter:Connect(function()
        if not indicator.Visible then btn.TextColor3 = COLORS.label; btn.BackgroundTransparency = 0.5; btn.BackgroundColor3 = COLORS.tab_on end
    end)
    btn.MouseLeave:Connect(function()
        if not indicator.Visible then btn.TextColor3 = COLORS.text_dim; btn.BackgroundTransparency = 1 end
    end)
    btn.MouseButton1Click:Connect(function()
        select_tab(key)
        pcall(writefile, "vbhgr_panel_tab_" .. user_id .. ".txt", key)
    end)
    tab_buttons[key] = btn

    local page
    if SCROLLING_TABS[key] then
        page = new("ScrollingFrame", {
            Name = key .. "Page", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1),
            Visible = false, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 3, ScrollBarImageColor3 = COLORS.stroke,
        }, content_area)
        new("UIPadding", { PaddingRight = UDim.new(0, 9), PaddingBottom = UDim.new(0, 10), PaddingTop = UDim.new(0, 2) }, page)
    else
        page = new("Frame", { Name = key .. "Page", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false }, content_area)
    end
    new("UIListLayout", { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }, page)
    UI.scrollers[key] = page
    if key ~= "VicHop" and key ~= "SproutHop" and key ~= "RBC" and key ~= "Pepper Farm" then
        local card = UI.stack(page, 1, 0)
        round(card, UI.CARD_RADIUS)
        UI.stroke(card)
        local header = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, look[5] == "" and 62 or 78), LayoutOrder = 1 }, card)
        UI.text(header, { Text = look[3], Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = COLORS.accent,
            Size = UDim2.new(1, -32, 0, 12), Position = UDim2.fromOffset(16, 12) })
        UI.text(header, { Text = look[4], Font = Enum.Font.GothamBold, TextSize = 20, Size = UDim2.new(1, look[6] and -170 or -32, 0, 24),
            Position = UDim2.fromOffset(16, 28) })
        UI.text(header, { Text = look[5], TextSize = 11, TextColor3 = COLORS.text_dim, Size = UDim2.new(1, -32, 0, 14),
            Position = UDim2.fromOffset(16, 56) })
        new("Frame", { Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1), BackgroundColor3 = COLORS.stroke,
            BorderSizePixel = 0 }, header)
        if look[6] then
            local slot = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(250, 28),
                Position = UDim2.new(1, -16, 0, 22) }, header)
            new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right,
                Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, slot)
            UI.pause_button(slot, 1, look[6])
            UI.run_button(slot, 2, look[6], look[1])
        end
        local body = UI.stack(card, 2, 6, 14)
        page = body
    end
    tab_pages[key] = page
end
UI.hidden = new("Frame", { Name = "HiddenRows", Visible = false, BackgroundTransparency = 1, Size = UDim2.new() }, panel)
pcall(UI.refresh_status)

local main_rows, vichop_rows, planter_rows = tab_pages.Main, tab_pages.VicHop, tab_pages.Planters
local dispenser_rows = tab_pages.Dispensers
SPROUT.rows = tab_pages.SproutHop
SPROUT.pepper_rows = tab_pages["Pepper Farm"]
SPROUT.rbc_rows = tab_pages.RBC
SPROUT.boss_rows = tab_pages.Bosses
local debug_rows = tab_pages.Debug

do
    UI.set_minimized = function(minimized)
        UI.minimized = minimized
        SPROUT.poke()
        if minimized and UI.open_window then UI.open_window.show(false) end
        tab_bar.Visible = not minimized
        content_area.Visible = not minimized
        if UI.resize_grip then UI.resize_grip.Visible = not minimized end
        if not UI.mini_info then
            local info = new("Frame", { Name = "MiniInfo", BackgroundTransparency = 1, Position = UDim2.fromOffset(UI.TITLE_H, 0),
                Size = UDim2.new(1, -UI.TITLE_H - 8, 1, 0), Visible = false }, title_bar)
            UI.mini_l1 = UI.text(info, { Text = "", Font = Enum.Font.GothamMedium, TextSize = 12, Size = UDim2.new(1, 0, 0, 15),
                Position = UDim2.fromOffset(0, 8), TextTruncate = Enum.TextTruncate.AtEnd })
            UI.mini_l2 = UI.text(info, { Text = "", TextSize = 11, TextColor3 = COLORS.text_dim, Size = UDim2.new(1, 0, 0, 14),
                Position = UDim2.fromOffset(0, 26), TextTruncate = Enum.TextTruncate.AtEnd })
            UI.mini_info = info
        end
        for _, c in ipairs(title_bar:GetChildren()) do
            if c ~= UI.mark and c ~= UI.mini_info and c:IsA("GuiObject") then c.Visible = not minimized end
        end
        UI.mini_info.Visible = minimized
        if minimized and UI.mini_update then pcall(UI.mini_update) end
        UI.mark.Position = UDim2.new(0, minimized and (UI.TITLE_H - 24) / 2 or 16, 0.5, -12)
        panel.Size = UDim2.fromOffset(minimized and UI.MINI_W or PANEL_W, minimized and UI.TITLE_H or PANEL_H)
        UI.save_panel()
    end
    if UI.start_minimized then UI.set_minimized(true) end
    minimize_button.MouseButton1Click:Connect(function() UI.set_minimized(true) end)
    close_button.MouseButton1Click:Connect(function()
        save_settings_now()
        if SPROUT.session_report then SPROUT.session_report("Panel closed") end
        if SPROUT.sp_report then SPROUT.sp_report("Panel closed") end
        gui:Destroy()
    end)
end
do
    local ok, saved = pcall(readfile, "vbhgr_panel_tab_" .. user_id .. ".txt")
    saved = ok and type(saved) == "string" and saved:match("^%s*(.-)%s*$") or nil
    local hunt = (CONFIG.hop_mode == "sprout" and "SproutHop") or (CONFIG.hop_mode == "pepper" and "Pepper Farm")
        or (CONFIG.hop_mode == "rbc" and "RBC") or nil
    if initial_start and hunt then UI.eager_tab = hunt end
    if saved and UI.TAB_LOOK[saved] and tab_buttons[saved] then
        select_tab(saved)
    else
        select_tab(not initial_start and "VicHop" or (CONFIG.hop_mode == "sprout" and "SproutHop")
            or (CONFIG.hop_mode == "pepper" and "Pepper Farm") or (CONFIG.hop_mode == "rbc" and "RBC") or "VicHop")
    end
end

local function MakeToggleRow(container, name, default, callback, order)
    local row = UI.card({ Size = UDim2.new(1, 0, 0, 34), LayoutOrder = order or 0 }, container)
    local sub = name:sub(1, 3) == "\u{21B3}"
    if sub then
        name = name:sub(4):gsub("^%s+", "")
        new("TextLabel", {
            BackgroundTransparency = 1, Size = UDim2.fromOffset(16, 34), Position = UDim2.fromOffset(UI.ROW_PAD + 4, 0),
            Font = Enum.Font.Garamond, Text = "\u{21B3}", TextColor3 = COLORS.text_dim, TextSize = 18,
        }, row)
    end
    local left = sub and (UI.ROW_PAD + 24) or UI.ROW_PAD
    new("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.new(1, -(left + 56), 1, 0), Position = UDim2.fromOffset(left, 0),
        Font = Enum.Font.GothamMedium, Text = name,
        TextColor3 = COLORS.label, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
    }, row)
    local switch = new("TextButton", {
        Size = UDim2.fromOffset(32, 18), Position = UDim2.new(1, -(32 + UI.ROW_PAD), 0.5, -9), AutoButtonColor = false,
        Text = "", BackgroundColor3 = COLORS.switch_off,
    }, row)
    round(switch)
    UI.stroke(switch)
    local knob = new("Frame", { Size = UDim2.fromOffset(14, 14), Position = UDim2.fromOffset(2, 2), BackgroundColor3 = COLORS.knob_off }, switch)
    round(knob)

    local state = default
    local function apply(animated)
        local color = state and COLORS.on or COLORS.switch_off
        local knob_color = state and COLORS.knob_on or COLORS.knob_off
        local pos = state and UDim2.fromOffset(16, 2) or UDim2.fromOffset(2, 2)
        if animated then
            TweenService:Create(switch, TweenInfo.new(0.15, Enum.EasingStyle.Quad), { BackgroundColor3 = color }):Play()
            TweenService:Create(knob, TweenInfo.new(0.15, Enum.EasingStyle.Quad), { Position = pos, BackgroundColor3 = knob_color }):Play()
        else
            switch.BackgroundColor3, knob.Position, knob.BackgroundColor3 = color, pos, knob_color
        end
    end

    local function set(new_state, fire)
        if new_state == state then return end
        state = new_state
        apply(true)
        if fire ~= false and callback then callback(state) end
    end

    switch.MouseButton1Click:Connect(function() set(not state) end)

    apply(false)
    if default and callback then callback(state) end
    return set
end

local function MakeTextboxRow(container, name, default, placeholder, callback, order)
    local row = UI.card({ Size = UDim2.new(1, 0, 0, 56), LayoutOrder = order or 0 }, container)
    new("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.new(1, -2 * UI.ROW_PAD, 0, 16), Position = UDim2.fromOffset(UI.ROW_PAD, 6),
        Font = Enum.Font.GothamMedium, Text = name,
        TextColor3 = COLORS.label, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
    }, row)
    local bg = new("Frame", {
        Size = UDim2.new(1, -2 * UI.ROW_PAD, 0, 24), Position = UDim2.fromOffset(UI.ROW_PAD, 26), BackgroundColor3 = COLORS.inset,
    }, row)
    round(bg, UDim.new(0, 6))
    UI.stroke(bg)
    local box = new("TextBox", {
        Size = UDim2.new(1, -14, 1, 0), Position = UDim2.fromOffset(7, 0), BackgroundTransparency = 1,
        Font = Enum.Font.Gotham, Text = default or "", PlaceholderText = placeholder or "",
        PlaceholderColor3 = COLORS.text_dim, TextColor3 = COLORS.text, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false,
    }, bg)
    local bg_stroke = bg:FindFirstChildOfClass("UIStroke")
    box.Focused:Connect(function() bg_stroke.Color = COLORS.accent end)
    box.FocusLost:Connect(function()
        bg_stroke.Color = COLORS.stroke
        if callback then callback(box.Text) end
    end)
end

local function MakeRosterRow(container, order)
    local row = UI.card({ Size = UDim2.new(1, 0, 0, 90), LayoutOrder = order or 0 }, container)
    local title = new("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.new(1, -2 * UI.ROW_PAD, 0, 16), Position = UDim2.fromOffset(UI.ROW_PAD, 6),
        Font = Enum.Font.GothamBold, Text = "CONNECTED",
        TextColor3 = COLORS.text_dim, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
    }, row)
    local body = new("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.new(1, -2 * UI.ROW_PAD, 1, -28), Position = UDim2.fromOffset(UI.ROW_PAD, 24),
        Font = Enum.Font.Gotham, Text = "no key set", TextColor3 = COLORS.label, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
        TextWrapped = true, RichText = true,
    }, row)
    body:GetPropertyChangedSignal("TextBounds"):Connect(function()
        row.Size = UDim2.new(1, 0, 0, math.max(52, body.TextBounds.Y + 34))
    end)
    return function(text, count)
        body.Text = text
        title.Text = count and (count .. " CONNECTED") or "CONNECTED"
    end
end

local function MakeSection(container, title, order)
    local holder = new("Frame", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order or 0,
    }, container)
    new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, holder)
    local header = new("Frame", {
        Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, LayoutOrder = 0,
    }, holder)
    new("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.new(1, -8, 1, 0), Position = UDim2.fromOffset(2, 4),
        Font = Enum.Font.GothamBold, Text = string.upper(title), TextColor3 = COLORS.text_dim, TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, header)
    local body = new("Frame", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1,
    }, holder)
    new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, body)
    return body
end

local function MakeDropdown(container, label, options, selected, callback, order, multi)
    local row = new("Frame", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order or 0,
    }, container)
    new("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, row)
    local button = new("TextButton", {
        Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = COLORS.card, AutoButtonColor = false, Text = "", LayoutOrder = 0,
    }, row)
    round(button, UI.CARD_RADIUS)
    if container:GetAttribute("FlatRows") then
        button.BackgroundTransparency = 1
        UI.divider(button, container)
    else
        UI.stroke(button)
    end
    local name_label = new("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.new(0.55, -UI.ROW_PAD, 1, 0), Position = UDim2.fromOffset(UI.ROW_PAD, 0),
        Font = Enum.Font.GothamMedium, Text = label,
        TextColor3 = COLORS.label, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
    }, button)
    local select_box = new("Frame", {
        AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.new(0.45, -8, 0, 24),
        BackgroundColor3 = COLORS.inset, BorderSizePixel = 0,
    }, button)
    round(select_box, UDim.new(0, 6))
    UI.stroke(select_box)
    local text = new("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.new(1, -30, 1, 0), Position = UDim2.fromOffset(9, 0),
        Font = Enum.Font.GothamMedium, TextColor3 = COLORS.text, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
    }, select_box)
    local arrow = new("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.fromOffset(20, 24), Position = UDim2.new(1, -22, 0, 0),
        Font = Enum.Font.GothamBold, Text = "▼", TextColor3 = COLORS.text_dim, TextSize = 8,
    }, select_box)
    button.MouseEnter:Connect(function() button.BackgroundColor3 = COLORS.card_hover end)
    button.MouseLeave:Connect(function() button.BackgroundColor3 = COLORS.card end)
    local list = new("Frame", {
        BackgroundColor3 = COLORS.inset, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Visible = false, LayoutOrder = 1,
    }, row)
    round(list, UI.CARD_RADIUS)
    UI.stroke(list)
    new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }, list)
    new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, list)

    local option_buttons = {}
    local function is_on(o)
        if multi then return selected[o] == true end
        return selected == o
    end
    local function refresh()
        if multi then
            local n = 0
            for _, o in ipairs(options) do if selected[o] then n += 1 end end
            text.Text = (n == #options) and "All" or (n == 0 and "None" or (n .. " / " .. #options))
        else
            text.Text = tostring(selected)
        end
        for o, b in pairs(option_buttons) do
            local on = is_on(o)
            b.Text = o
            b.TextColor3 = on and COLORS.text or COLORS.text_dim
            b.BackgroundColor3 = on and COLORS.accent_dim or COLORS.inset
            b.BackgroundTransparency = on and 0 or 1
            local check = b:FindFirstChild("Check")
            if check then check.Visible = on end
        end
    end
    local function set_open(open)
        list.Visible = open
        arrow.Text = open and "▲" or "▼"
    end

    for i, o in ipairs(options) do
        local b = new("TextButton", {
            Size = UDim2.new(1, 0, 0, 22), AutoButtonColor = false, Font = Enum.Font.Gotham, TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = i, BackgroundColor3 = COLORS.inset,
        }, list)
        round(b, UDim.new(0, 4))
        new("UIPadding", { PaddingLeft = UDim.new(0, 26) }, b)
        new("TextLabel", {
            Name = "Check", BackgroundTransparency = 1, Size = UDim2.fromOffset(16, 22), Position = UDim2.fromOffset(-20, 0),
            Font = Enum.Font.GothamBold, Text = "✓", TextColor3 = COLORS.accent, TextSize = 12, Visible = false,
        }, b)
        b.MouseEnter:Connect(function() if not is_on(o) then b.BackgroundTransparency = 0; b.BackgroundColor3 = COLORS.card end end)
        b.MouseLeave:Connect(function() refresh() end)
        option_buttons[o] = b
        b.MouseButton1Click:Connect(function()
            if multi then
                selected[o] = (not selected[o]) or nil
            else
                selected = o
                set_open(false)
            end
            refresh()
            if callback then callback(selected) end
        end)
    end
    button.MouseButton1Click:Connect(function() set_open(not list.Visible) end)
    refresh()
    return function(v)
        selected = v
        refresh()
    end
end

local function MakeBarSlider(container, name, min, max, default, step, suffix, callback, order)
    local grouped = container:GetAttribute("Group") == true
    local bar = new("TextButton", {
        Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = COLORS.card, BackgroundTransparency = grouped and 1 or 0,
        AutoButtonColor = false, Text = "", LayoutOrder = order or 0, ClipsDescendants = true,
    }, container)
    if grouped then UI.divider(bar, container) else round(bar, UI.CARD_RADIUS) end
    local fill = new("Frame", {
        Size = UDim2.fromScale(0, 1), BackgroundColor3 = COLORS.accent, BackgroundTransparency = 0, BorderSizePixel = 0,
        ClipsDescendants = true, ZIndex = 2,
    }, bar)
    round(fill, UI.CARD_RADIUS)
    local inner = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(bar.AbsoluteSize.X, 34), ZIndex = 3 }, fill)
    bar:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() inner.Size = UDim2.fromOffset(bar.AbsoluteSize.X, bar.AbsoluteSize.Y) end)
    local value_label, value_dark
    for i, layer in ipairs({ { bar, COLORS.label, COLORS.accent, 1 }, { inner, COLORS.button_text, COLORS.button_text, 3 } }) do
        new("TextLabel", {
            BackgroundTransparency = 1, Size = UDim2.new(0.7, -UI.ROW_PAD, 1, 0), Position = UDim2.fromOffset(UI.ROW_PAD, 0), ZIndex = layer[4],
            Font = Enum.Font.GothamMedium, Text = name, TextColor3 = layer[2], TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
        }, layer[1])
        local v = new("TextLabel", {
            BackgroundTransparency = 1, Size = UDim2.new(0.3, -UI.ROW_PAD, 1, 0), Position = UDim2.fromScale(0.7, 0), ZIndex = layer[4],
            Font = Enum.Font.GothamBold, TextColor3 = layer[3], TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right,
        }, layer[1])
        if i == 1 then value_label = v else value_dark = v end
    end

    local value = nil
    local function set_value(v, fire)
        v = math.clamp(math.floor(v / step + 0.5) * step, min, max)
        if v == value then return end
        value = v
        fill.Size = UDim2.fromScale((max > min) and ((v - min) / (max - min)) or 0, 1)
        value_label.Text = string.format(step < 0.1 and "%.2f%s" or step < 1 and "%.1f%s" or "%d%s", v, suffix or "")
        value_dark.Text = value_label.Text
        if fire ~= false and callback then callback(v) end
    end

    local dragging = false
    local function update_from_input(input)
        local rel = (input.Position.X - bar.AbsolutePosition.X) / bar.AbsoluteSize.X
        set_value(min + math.clamp(rel, 0, 1) * (max - min))
    end
    bar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            update_from_input(input)
        end
    end)
    track(UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            update_from_input(input)
        end
    end))
    track(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))

    set_value(default, false)
    return set_value
end

local function MakeLabelRow(container, text, order)
    new("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.new(1, -4, 0, 18), LayoutOrder = order or 0, Font = Enum.Font.Gotham,
        Text = text, TextColor3 = COLORS.stat_label, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
    }, container)
end

local function MakeStatRow(container, name, initial, order, split)
    split = split or 0.58
    local row = UI.card({ Size = UDim2.new(1, 0, 0, 26), LayoutOrder = order or 0 }, container)
    new("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.new(split, -UI.ROW_PAD, 1, 0), Position = UDim2.fromOffset(UI.ROW_PAD, 0),
        Font = Enum.Font.Gotham, Text = name,
        TextColor3 = COLORS.stat_label, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
    }, row)
    local value = new("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.new(1 - split, -UI.ROW_PAD, 1, 0), Position = UDim2.fromScale(split, 0),
        Font = Enum.Font.GothamBold, Text = tostring(initial), TextColor3 = COLORS.text, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd,
    }, row)
    return function(text)
        text = tostring(text)
        if pcall(function() value.Text = text end) then return end
        if setthreadidentity then pcall(setthreadidentity, 8) end
        pcall(function() value.Text = text end)
    end
end

local get_char
local refresh_walkspeed
local on_relay_config_changed

UI.caption(main_rows, "PERFORMANCE", 10)
UI.caption(main_rows, "MOVEMENT PROFILE", 20)
UI.caption(main_rows, "RELAY CONNECTION", 30)
UI.caption(main_rows, "FARMING", 40)
UI.caption(main_rows, "WEBHOOK", 50)
UI.grp = UI.group(main_rows, 21)
MakeToggleRow(UI.grp, "Enable Walkspeed", CONFIG.walkspeed_enabled, function(state)
    CONFIG.walkspeed_enabled = state
    if refresh_walkspeed then refresh_walkspeed() end
    mark_settings_dirty()
end, 0)

MakeBarSlider(UI.grp, "WalkSpeed", 30, 90, CONFIG.walk_speed, 1, "", function(v)
    CONFIG.walk_speed = v
    if refresh_walkspeed then refresh_walkspeed() end
    mark_settings_dirty()
end, 1)

MakeToggleRow(UI.grp, "Anti Slide", CONFIG.anti_slide, function(state)
    CONFIG.anti_slide = state
    if SPROUT.apply_mass then SPROUT.apply_mass() end
    mark_settings_dirty()
end, 2)

MakeBarSlider(UI.grp, "Mass Multiplier", 1, 5, math.clamp(CONFIG.slide_mass or 2, 1, 5), 1, "x", function(v)
    CONFIG.slide_mass = v
    if SPROUT.apply_mass then SPROUT.apply_mass() end
    mark_settings_dirty()
end, 3)

SPROUT.apply_alt = function()
    local d = isfile and isfile("xkiller_fps.json") and read_json("xkiller_fps.json")
    local alt = type(d) == "table" and os.time() - (tonumber(d.at) or 0) <= 120 and CONFIG.relay_role ~= "main"
    if alt then
        for _, u in ipairs(type(d.mains) == "table" and d.mains or {}) do
            if tostring(u) == tostring(user_id) then alt = false end
        end
    end
    if SPROUT.set_ext_no3d then pcall(SPROUT.set_ext_no3d, alt and d.alt_no3d == true) end
    pcall(function()
        local ugs = UserSettings():GetService("UserGameSettings")
        local vol = ugs.MasterVolume
        if alt and d.alt_mute == true then
            if vol > 0 then
                pcall(writefile, "vbhgr_master_volume.txt", tostring(vol))
                ugs.MasterVolume = 0
            end
        elseif vol <= 0 then
            local keep = tonumber(isfile("vbhgr_master_volume.txt") and readfile("vbhgr_master_volume.txt") or "")
            if keep and keep > 0 then ugs.MasterVolume = keep end
        end
    end)
end
SPROUT.apply_alt()

MakeBarSlider(main_rows, "Tween Speed", 6, 40, CONFIG.tween_speed, 1, "", function(v)
    CONFIG.tween_speed = v
    mark_settings_dirty()
end, 22)

MakeToggleRow(main_rows, "Auto Swing", CONFIG.auto_swing, function(state)
    CONFIG.auto_swing = state
    mark_settings_dirty()
end, 23)

MakeTextboxRow(main_rows, "Relay Key", CONFIG.relay_key, "shared key, same on every account", function(text)
    CONFIG.relay_key = text
    if on_relay_config_changed then on_relay_config_changed() end
    mark_settings_dirty()
end, 31)

local set_main_toggle, set_alt_toggle
UI.grp = UI.group(main_rows, 32)
set_main_toggle = MakeToggleRow(UI.grp, "Main Account", CONFIG.relay_role == "main", function(state)
    if state then
        CONFIG.relay_role = "main"
        if set_alt_toggle then set_alt_toggle(false, false) end
    elseif CONFIG.relay_role == "main" then
        CONFIG.relay_role = "off"
    end
    if on_relay_config_changed then on_relay_config_changed() end
    if SPROUT.apply_alt then pcall(SPROUT.apply_alt) end
    mark_settings_dirty()
end, 5)
MakeToggleRow(UI.grp, "↳ Multi Main", CONFIG.multi_main, function(state)
    CONFIG.multi_main = state
    mark_settings_dirty()
end, 6)
set_alt_toggle = MakeToggleRow(UI.grp, "Alt Account", CONFIG.relay_role == "alt", function(state)
    if state then
        CONFIG.relay_role = "alt"
        if set_main_toggle then set_main_toggle(false, false) end
    elseif CONFIG.relay_role == "alt" then
        CONFIG.relay_role = "off"
    end
    if on_relay_config_changed then on_relay_config_changed() end
    if SPROUT.apply_alt then pcall(SPROUT.apply_alt) end
    mark_settings_dirty()
end, 7)
MakeToggleRow(UI.grp, "\u{21B3} Follow Main's Hunt", CONFIG.follow_main, function(state)
    CONFIG.follow_main = state
    mark_settings_dirty()
    if state and SPROUT.follow_main then task.defer(SPROUT.follow_main) end
end, 8)
MakeToggleRow(UI.grp, "Don't Hop", CONFIG.dont_hop, function(state)
    CONFIG.dont_hop = state
    mark_settings_dirty()
end, 9)
SPROUT.friend_code_label = MakeStatRow(UI.grp, "Your Room Code", "connect to the relay", 10)
UI.button(UI.grp, "New Room Code", 11, function()
    if SPROUT.friend_new_code and SPROUT.friend_new_code() then
        if SPROUT.friend_code_label then SPROUT.friend_code_label("making a new one...") end
    elseif SPROUT.friend_code_label then
        SPROUT.friend_code_label("connect to the relay")
    end
end)
MakeToggleRow(UI.grp, "Report To Friends", CONFIG.friend_report, function(state)
    CONFIG.friend_report = state
    mark_settings_dirty()
end, 12)
MakeTextboxRow(UI.grp, "Room Codes To Report To", CONFIG.friend_codes, "e.g. ABCD-EFGH, WXYZ-2345", function(text)
    CONFIG.friend_codes = text
    mark_settings_dirty()
end, 13)

local set_roster_display = MakeRosterRow(main_rows, 1)

UI.grp = UI.group(main_rows, 41)
MakeToggleRow(UI.grp, "Farm Combo Coconut", CONFIG.combo.farm, function(state)
    CONFIG.combo.farm = state
    mark_settings_dirty()
end, 1)
MakeToggleRow(UI.grp, "\u{21B3} Coconut Helper", CONFIG.combo.alt, function(state)
    CONFIG.combo.alt = state
    mark_settings_dirty()
end, 2)
MakeToggleRow(UI.grp, "\u{21B3} Fast Tween", CONFIG.combo.fast_tween, function(state)
    CONFIG.combo.fast_tween = state
    mark_settings_dirty()
end, 3)
UI.grp = UI.group(main_rows, 42)
MakeToggleRow(UI.grp, "Blue Hive", CONFIG.blue_hive, function(state)
    CONFIG.blue_hive = state
    mark_settings_dirty()
end, 1)

XS.current_status_text = "Idle"
UI.vic = {}
do
    local top = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 52), LayoutOrder = 1 }, vichop_rows)
    UI.text(top, { Text = "VICHOP", Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = COLORS.accent,
        Size = UDim2.fromOffset(100, 12), Position = UDim2.fromOffset(1, 10) })
    UI.text(top, { Text = "VicHop", Font = Enum.Font.GothamBold, TextSize = 22, Size = UDim2.fromOffset(120, 26),
        Position = UDim2.fromOffset(1, 25) })
    UI.vic.actions = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Size = UDim2.new(1, -125, 0, 28),
        Position = UDim2.new(1, 0, 0, 22) }, top)
    new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right,
        Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, UI.vic.actions)
    UI.pause_button(UI.vic.actions, 2, "vic")
    UI.run_button(UI.vic.actions, 3, "vic", "VicHop")

    local strip = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 78), LayoutOrder = 2 }, vichop_rows)
    UI.stroke(strip)
    local function figure(i, title, big_size)
        local cell = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(0.25, 1), Position = UDim2.fromScale((i - 1) * 0.25, 0) }, strip)
        if i > 1 then
            new("Frame", { Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = COLORS.stroke, BorderSizePixel = 0 }, cell)
        end
        UI.text(cell, { Text = title, TextSize = 11, TextColor3 = COLORS.text_dim, Size = UDim2.new(1, -16, 0, 14),
            Position = UDim2.fromOffset(10, 9) })
        local big = UI.text(cell, { Text = "-", Font = big_size > 12 and Enum.Font.Code or Enum.Font.GothamMedium, TextSize = big_size,
            Size = UDim2.new(1, -16, 0, 20), Position = UDim2.fromOffset(10, 29) })
        local note = UI.text(cell, { Text = "", TextSize = 10, TextColor3 = COLORS.text_dim, Size = UDim2.new(1, -16, 0, 14),
            Position = UDim2.fromOffset(10, 55) })
        return big, note
    end
    local function writer(label, format)
        return function(v)
            local text = format and string.format(format, tostring(v)) or tostring(v)
            if pcall(function() label.Text = text end) then return end
            if setthreadidentity then pcall(setthreadidentity, 8) end
            pcall(function() label.Text = text end)
        end
    end
    local status, status_note = figure(1, "Current status", 12)
    local kills, kills_note = figure(2, "Session kills", 18)
    local rate, rate_note = figure(3, "Stingers / hr", 18)
    local clock, clock_note = figure(4, "Session time", 17)
    status.Text, kills.Text, rate.Text, clock.Text = "Idle", "0", "0.0", "00:00:00"
    status_note.Text, clock_note.Text = "Ready to scan", "Local session"
    UI.vic.status_note = status_note
    UI.vic.set = { status = writer(status), kills = writer(kills), alltime = writer(kills_note, "%s all-time"),
        rate = writer(rate), stingers = writer(rate_note, "%s this session"), clock = writer(clock) }
    UI.vic.set.kills(session_kills)
    UI.vic.set.stingers(session_stingers)
    UI.vic.set.alltime(XS.alltime_kills)

    local card = UI.stack(vichop_rows, 3, 0)
    round(card, UI.CARD_RADIUS)
    UI.stroke(card)
    local head = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 36), LayoutOrder = 1 }, card)
    UI.text(head, { Text = "VicHop settings", Font = Enum.Font.GothamMedium, TextSize = 13, Size = UDim2.new(1, -28, 0, 16),
        Position = UDim2.fromOffset(14, 10) })
    new("Frame", { Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1), BackgroundColor3 = COLORS.stroke,
        BorderSizePixel = 0 }, head)
    local hunt = UI.stack(card, 2, 6, 14)
    UI.vic.hunt = UI.group(hunt, 2)
end

local set_status_label     = UI.vic.set.status
local function set_status(text)
    if text == XS.current_status_text then return end
    XS.current_status_text = text
    if setthreadidentity then pcall(setthreadidentity, 8) end
    pcall(set_status_label, text)
    if SPROUT.status_label then pcall(SPROUT.status_label, text) end
    if SPROUT.pepper_status then pcall(SPROUT.pepper_status, text) end
    if SPROUT.rbc_status then SPROUT.rbc_status(text) end
end
local set_session_stingers = UI.vic.set.stingers
local set_session_kills    = UI.vic.set.kills
local set_stingers_per_hr  = UI.vic.set.rate
local set_alltime_kills    = UI.vic.set.alltime
local set_session_time     = UI.vic.set.clock

local function refresh_count_labels()
    set_session_stingers(session_stingers)
    set_session_kills(session_kills)
    set_alltime_kills(XS.alltime_kills)
end

local function format_hms(t)
    t = math.max(0, math.floor(t))
    return string.format("%02d:%02d:%02d", t // 3600, (t % 3600) // 60, t % 60)
end

do
    local function post(embed)
        local url = CONFIG.webhook_url
        if type(url) ~= "string" or not url:match("^https://") then return false end
        local requester = request or http_request
        if not requester then return false end
        embed.footer = embed.footer or { text = local_player.Name .. " \u{2022} XHop" }
        embed.timestamp = DateTime.now():ToIsoDate()
        local ok, body = pcall(HttpService.JSONEncode, HttpService, { username = "XHop", embeds = { embed } })
        if not ok then return false end
        task.spawn(function()
            pcall(requester, { Url = url, Method = "POST", Headers = { ["Content-Type"] = "application/json" }, Body = body })
        end)
        return true
    end
    local function per_hr(n, elapsed)
        return elapsed >= 1 and string.format("%.1f", n / (elapsed / 3600)) or "0.0"
    end
    local H = { file = "vbhgr_hourly_" .. user_id .. ".json" }
    H.fresh = function(start)
        return { start = start, drops = {}, sprouts = {}, kills = 0, gifted = 0, stingers = 0 }
    end
    H.data = read_json(H.file)
    if type(H.data) ~= "table" or type(H.data.start) ~= "number" then H.data = H.fresh(os.time()) end
    for _, k in ipairs({ "drops", "sprouts" }) do
        if type(H.data[k]) ~= "table" then H.data[k] = {} end
    end
    for _, k in ipairs({ "kills", "gifted", "stingers" }) do H.data[k] = tonumber(H.data[k]) or 0 end
    H.save = function() write_json(H.file, H.data) end
    H.SECTIONS = { { "Fruit", "\u{1F353}" }, { "Rare", "\u{1F48E}" }, { "Other", "\u{1F4E6}" },
        { "Eggs", "\u{1F95A}" }, { "Tickets", "\u{1F39F}\u{FE0F}" } }
    H.FRUIT = { ["Blueberry"] = true, ["Strawberry"] = true, ["Pineapple"] = true, ["Sunflower Seed"] = true,
        ["Neonberry"] = true, ["Bitterberry"] = true, ["Moon Charm"] = true, ["Coconut"] = true }
    H.OTHER = { ["Treat"] = true, ["Honeysuckle"] = true, ["Stinger"] = true, ["Honey"] = true, ["Other token"] = true }
    H.section_of = function(name)
        if H.FRUIT[name] then return "Fruit" end
        if name == "Ticket" then return "Tickets" end
        if string.match(name, "Egg$") then return "Eggs" end
        if H.OTHER[name] then return "Other" end
        return "Rare"
    end
    H.num = function(n)
        local s = string.reverse(tostring(math.floor(tonumber(n) or 0)))
        s = string.gsub(s, "(%d%d%d)", "%1,")
        s = string.gsub(string.reverse(s), "^,", "")
        return s
    end
    H.block = function(t)
        local list = {}
        for name, n in pairs(t) do list[#list + 1] = { tostring(name), tonumber(n) or 0 } end
        table.sort(list, function(a, b) return a[2] > b[2] or (a[2] == b[2] and a[1] < b[1]) end)
        local chunks, cur = {}, ""
        for _, e in ipairs(list) do
            local line = e[1] .. " x" .. H.num(e[2])
            if cur ~= "" and #cur + 1 + #line > 1000 then
                chunks[#chunks + 1] = cur
                cur = line
            else
                cur = cur == "" and line or (cur .. "\n" .. line)
            end
        end
        if cur ~= "" then chunks[#chunks + 1] = cur end
        return chunks
    end
    H.dur = function(t)
        t = math.max(0, math.floor(t))
        return string.format("%dh %02dm", t // 3600, (t % 3600) // 60)
    end
    H.MODES = { vic = "Vicious Bees", sprout = "Sprouts", pepper = "Pepper Farm", rbc = "RBC" }
    H.add_sections = function(fields, groups, sums)
        for _, sec in ipairs(H.SECTIONS) do
            local g = groups[sec[1]]
            if g then
                for i, chunk in ipairs(H.block(g)) do
                    if #fields < 25 then
                        fields[#fields + 1] = { name = i == 1 and (sec[2] .. " " .. sec[1] .. "  \u{00B7}  " .. H.num(sums[sec[1]])) or "\u{200B}",
                            inline = true, value = chunk }
                    end
                end
            end
        end
    end
    SPROUT.session_report = function(reason, old)
        pcall(function()
            local S, farmed, kills, stingers, elapsed, ended
            if old then
                S = type(old.session_drops) == "table" and old.session_drops or {}
                farmed, kills = tonumber(old.session_sprouts) or 0, tonumber(old.session_kills) or 0
                stingers, elapsed = tonumber(old.session_stingers) or 0, tonumber(old.session_frozen_elapsed) or 0
                ended = old.saved_at
            else
                S, farmed, kills = SPROUT.sess, SPROUT.farmed, session_kills
                stingers, elapsed, ended = session_stingers, get_session_elapsed(), os.time()
            end
            local total, groups, sums = 0, {}, {}
            for name, n in pairs(type(S.drops) == "table" and S.drops or {}) do
                n = tonumber(n) or 0
                if n > 0 then
                    total += n
                    local sec = H.section_of(tostring(name))
                    groups[sec] = groups[sec] or {}
                    groups[sec][name] = n
                    sums[sec] = (sums[sec] or 0) + n
                end
            end
            if total == 0 and farmed == 0 and kills == 0 then return end
            local key = farmed .. ":" .. total .. ":" .. kills
            if not old then
                if H.reported == key then return end
                H.reported = key
            end
            local fields = {
                { name = "\u{1F331} Sprouts", inline = true, value = string.format("**%s** destroyed\n%s per hour\n%s all-time",
                    H.num(farmed), per_hr(farmed, elapsed), H.num(SPROUT.alltime or 0)) },
                { name = "\u{1FA99} Tokens", inline = true, value = string.format("**%s** collected\n%s per hour",
                    H.num(total), per_hr(total, elapsed)) },
                { name = "\u{23F1}\u{FE0F} Session", inline = true, value = string.format("**%s**\n%s", H.dur(elapsed), reason) },
            }
            local types = {}
            for t, n in pairs(type(S.sprouts) == "table" and S.sprouts or {}) do
                if (tonumber(n) or 0) > 0 then types[#types + 1] = { tostring(t), tonumber(n) } end
            end
            table.sort(types, function(a, b)
                return (table.find(SPROUT_TYPE_OPTIONS, a[1]) or 99) < (table.find(SPROUT_TYPE_OPTIONS, b[1]) or 99)
            end)
            for i, e in ipairs(types) do types[i] = e[1] .. " **" .. H.num(e[2]) .. "**" end
            if #types > 0 then fields[#fields + 1] = { name = "Sprout Types", inline = false, value = table.concat(types, "  \u{00B7}  ") } end
            if kills > 0 then
                fields[#fields + 1] = { name = "\u{1F41D} Vicious Bees", inline = false,
                    value = string.format("**%s** kills (%s gifted)  \u{00B7}  **%s** stingers  \u{00B7}  %s stingers/hr",
                        H.num(kills), H.num(S.gifted), H.num(stingers), per_hr(stingers, elapsed)) }
            end
            H.add_sections(fields, groups, sums)
            post({
                title = "XHop Session Report",
                color = 0x5865F2,
                description = string.format("%s  \u{00B7}  \u{1F552} Ended <t:%d:f>", local_player.Name, ended),
                fields = fields,
                footer = { text = "XHop \u{00B7} session totals" },
            })
        end)
    end
    H.send = function(d, end_t)
        local hour_tokens, hour_sprouts = 0, 0
        for _, n in pairs(d.drops) do hour_tokens += tonumber(n) or 0 end
        for _, n in pairs(d.sprouts) do hour_sprouts += tonumber(n) or 0 end
        if hour_tokens == 0 and hour_sprouts == 0 and d.kills == 0 then return end
        local S = SPROUT.sess
        local total, groups, sums = 0, {}, {}
        for name, n in pairs(S.drops) do
            n = tonumber(n) or 0
            if n > 0 then
                total += n
                local sec = H.section_of(tostring(name))
                groups[sec] = groups[sec] or {}
                groups[sec][name] = n
                sums[sec] = (sums[sec] or 0) + n
            end
        end
        local fields = {
            { name = "\u{1F331} Sprouts", inline = true, value = string.format("**%s** destroyed\n+%s this hour\n%s all-time",
                H.num(SPROUT.farmed), H.num(hour_sprouts), H.num(SPROUT.alltime or 0)) },
            { name = "\u{1FA99} Tokens", inline = true, value = string.format("**%s** collected\n+%s this hour",
                H.num(total), H.num(hour_tokens)) },
            { name = "\u{23F1}\u{FE0F} Session", inline = true, value = string.format("**%s**\n%s",
                H.dur(get_session_elapsed()), XS.script_enabled and ("Running " .. (H.MODES[CONFIG.hop_mode] or "")) or "Stopped") },
        }
        local types = {}
        for _, t in ipairs(SPROUT_TYPE_OPTIONS) do
            local n = tonumber(S.sprouts[t]) or 0
            if n > 0 then types[#types + 1] = t .. " **" .. H.num(n) .. "**" end
        end
        for t, n in pairs(S.sprouts) do
            if not table.find(SPROUT_TYPE_OPTIONS, t) and (tonumber(n) or 0) > 0 then types[#types + 1] = tostring(t) .. " **" .. H.num(n) .. "**" end
        end
        if #types > 0 then fields[#fields + 1] = { name = "Sprout Types", inline = false, value = table.concat(types, "  \u{00B7}  ") } end
        if session_kills > 0 then
            fields[#fields + 1] = { name = "\u{1F41D} Vicious Bees", inline = false,
                value = string.format("**%s** kills (%s gifted)  \u{00B7}  **%s** stingers  \u{00B7}  %s stingers/hr%s",
                    H.num(session_kills), H.num(S.gifted), H.num(session_stingers), per_hr(session_stingers, get_session_elapsed()),
                    d.kills > 0 and ("  \u{00B7}  +" .. d.kills .. " this hour") or "") }
        end
        H.add_sections(fields, groups, sums)
        post({
            title = "XHop Hourly Report",
            color = 0x5865F2,
            description = string.format("%s  \u{00B7}  \u{1F552} <t:%d:t> \u{2013} <t:%d:t>", local_player.Name, d.start, end_t),
            fields = fields,
            footer = { text = "XHop \u{00B7} session totals" },
        })
    end
    task.spawn(function()
        while alive() do
            local now = os.time()
            if now - H.data.start >= 3600 then
                local done = H.data
                H.data = H.fresh(now - done.start < 7200 and done.start + 3600 or now)
                H.save()
                pcall(H.send, done, H.data.start)
            end
            task.wait(math.clamp(H.data.start + 3600 - os.time(), 1, 3600))
        end
    end)
    SPROUT.webhook_sprout = function(stype, field, drops)
        pcall(function()
            local t = tostring(stype)
            for _, d in ipairs({ H.data, SPROUT.sess }) do
                for name, n in pairs(drops or {}) do d.drops[name] = (tonumber(d.drops[name]) or 0) + n end
                d.sprouts[t] = (tonumber(d.sprouts[t]) or 0) + 1
            end
            H.save()
        end)
        local elapsed = get_session_elapsed()
        local list = {}
        for name, n in pairs(drops or {}) do list[#list + 1] = { name, n } end
        table.sort(list, function(a, b) return a[2] > b[2] or (a[2] == b[2] and a[1] < b[1]) end)
        local lines = {}
        for _, e in ipairs(list) do lines[#lines + 1] = e[1] .. " x" .. e[2] end
        local tokens = #lines > 0 and table.concat(lines, "\n") or "none recorded"
        if #tokens > 1000 then tokens = tokens:sub(1, 1000) .. "..." end
        post({
            title = "XHop Sprout Report",
            color = 0x57F287,
            description = string.format("%s  \u{00B7}  Farmed a %s Sprout", local_player.Name, tostring(stype)),
            fields = {
                { name = "Field", value = tostring(field or "?"), inline = true },
                { name = "Tokens Collected", value = tokens, inline = false },
                { name = "Session", value = string.format("Sprouts: %d\nSprouts/hr: %s\nAll-Time Sprouts: %d\nSession Time: %s",
                    SPROUT.farmed, per_hr(SPROUT.farmed, elapsed), SPROUT.alltime or 0, format_hms(elapsed)), inline = false },
            },
        })
    end
    SPROUT.webhook_vic = function(level, gifted, stingers, field)
        pcall(function()
            H.data.kills += 1
            if gifted then
                H.data.gifted += 1
                SPROUT.sess.gifted = (tonumber(SPROUT.sess.gifted) or 0) + 1
            end
            H.data.stingers += tonumber(stingers) or 0
            H.save()
        end)
        local elapsed = get_session_elapsed()
        local held = "?"
        pcall(function() held = H.num(require(ReplicatedStorage.ClientStatCache):Get().Eggs.Stinger) end)
        post({
            title = "XHop Vicious Bee Report",
            color = gifted and 0xF1C40F or 0xED4245,
            description = string.format("%s  \u{00B7}  Killed a %sVicious Bee (Lv %s)", local_player.Name,
                gifted and "Gifted " or "", tostring(level or "?")),
            fields = {
                { name = "Level", value = tostring(level or "?"), inline = true },
                { name = "Stingers", value = "+" .. tostring(stingers or 0), inline = true },
                { name = "Field", value = tostring(field or "?"), inline = true },
                { name = "Session", value = string.format("Kills: %d\nSession Stingers: %d\nTotal Stingers: %s\nStingers/hr: %s\nAll-Time Kills: %d\nSession Time: %s",
                    session_kills, session_stingers, held, per_hr(session_stingers, elapsed), XS.alltime_kills, format_hms(elapsed)), inline = false },
            },
        })
    end
    SPROUT.webhook_boss = function(name)
        post({ title = "XHop Boss Report", color = 0xE67E22,
            description = string.format("%s  \u{00B7}  Killed %s", local_player.Name, tostring(name)),
            fields = { { name = "Session", value = "Session Time: " .. format_hms(get_session_elapsed()), inline = false } } })
    end
    SPROUT.webhook_planter = function(rep, why)
        local elapsed = math.max(1, os.time() - rep.started)
        local total, groups, sums = 0, {}, {}
        for name, n in pairs(rep.tokens) do
            n = tonumber(n) or 0
            if n > 0 then
                total += n
                local sec = H.section_of(tostring(name))
                groups[sec] = groups[sec] or {}
                groups[sec][name] = n
                sums[sec] = (sums[sec] or 0) + n
            end
        end
        local fields = {
            { name = "\u{1F331} Sprouts", inline = true, value = string.format("**%s** planted\n%s per hour\n%s Magic Beans left",
                H.num(rep.planted), per_hr(rep.planted, elapsed), H.num(rep.beans or 0)) },
            { name = "\u{1FA99} Tokens", inline = true, value = string.format("**%s** collected\n%s per hour\n%s ability tokens",
                H.num(total), per_hr(total, elapsed), H.num(rep.other)) },
            { name = "\u{23F1}\u{FE0F} Session", inline = true, value = string.format("**%s**\n%s", H.dur(elapsed), why) },
        }
        local types = {}
        for t, n in pairs(rep.types) do
            if (tonumber(n) or 0) > 0 then types[#types + 1] = { tostring(t), tonumber(n) } end
        end
        table.sort(types, function(a, b)
            return (table.find(SPROUT_TYPE_OPTIONS, a[1]) or 99) < (table.find(SPROUT_TYPE_OPTIONS, b[1]) or 99)
        end)
        for i, e in ipairs(types) do types[i] = e[1] .. " **" .. H.num(e[2]) .. "**" end
        if #types > 0 then fields[#fields + 1] = { name = "Sprout Types", inline = false, value = table.concat(types, "  \u{00B7}  ") } end
        H.add_sections(fields, groups, sums)
        post({
            title = "XHop Sprout Planter Report",
            color = 0x5865F2,
            description = string.format("%s  \u{00B7}  \u{1F552} Ended <t:%d:f>", local_player.Name, os.time()),
            fields = fields,
            footer = { text = "XHop \u{00B7} Sprout Planter totals" },
        })
    end
    MakeTextboxRow(main_rows, "Webhook URL", CONFIG.webhook_url, "webhook URL (leave blank for off)", function(text)
        CONFIG.webhook_url = (text:gsub("^%s+", ""):gsub("%s+$", ""))
        mark_settings_dirty()
    end, 51)
    UI.button(main_rows, "Test Webhook", 52, function()
        post({ title = "XHop Test Report", color = 0x5865F2,
            description = "Sprouts farmed and Vicious Bees killed on this account will be posted here, plus hourly and session reports of everything collected." })
    end)
    if SPROUT.stale_session then
        SPROUT.session_report("Ended unexpectedly", SPROUT.stale_session)
        SPROUT.stale_session = nil
        mark_settings_dirty()
    end
end

SPROUT.pepper_sess_file = "vbhgr_pepper_sess_" .. user_id .. ".json"
SPROUT.abbr = function(n)
    n = tonumber(n) or 0
    local neg = n < 0
    n = math.abs(n)
    local units = { { 1e15, "Qd" }, { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } }
    for _, u in ipairs(units) do
        if n >= u[1] then return (neg and "-" or "") .. string.format("%.2f%s", n / u[1], u[2]) end
    end
    return (neg and "-" or "") .. tostring(math.floor(n))
end
SPROUT.pepper_honey = function()
    local cs = local_player:FindFirstChild("CoreStats")
    local h = cs and cs:FindFirstChild("Honey")
    return h and tonumber(h.Value) or 0
end
SPROUT.pepper_live = function()
    if not SPROUT.pepper_honey_label then return end
    local hv = SPROUT.pepper_honey()
    local el = get_session_elapsed()
    if XS.script_enabled and CONFIG.hop_mode == "pepper" and not SPROUT.pepper_sess then
        local saved
        pcall(function() saved = game:GetService("HttpService"):JSONDecode(readfile(SPROUT.pepper_sess_file)) end)
        if type(saved) == "table" and tonumber(saved.honey0) and tonumber(saved.started) and os.time() - saved.started <= el + 120 then
            SPROUT.pepper_sess = { honey0 = saved.honey0, started = saved.started }
        else
            SPROUT.pepper_sess = { honey0 = hv, started = os.time() - el }
            pcall(writefile, SPROUT.pepper_sess_file, game:GetService("HttpService"):JSONEncode(SPROUT.pepper_sess))
        end
    end
    local s = SPROUT.pepper_sess
    local gained = s and math.max(0, hv - s.honey0) or 0
    pcall(SPROUT.pepper_honey_label, SPROUT.abbr(gained))
    pcall(SPROUT.pepper_total_label, SPROUT.abbr(hv))
    pcall(SPROUT.pepper_hr_label, el >= 30 and SPROUT.abbr(gained / (el / 3600)) or "0")
    pcall(SPROUT.pepper_time_label, format_hms(el))
end
UI.mini_update = function()
    if not (UI.mini_l1 and UI.mini_l2) then return end
    local el = get_session_elapsed()
    local hrs = el / 3600
    local running = XS.script_enabled
    local mode = CONFIG.hop_mode
    local planting = not running and CONFIG.sprout_planter and CONFIG.sprout_planter.plant
    local l1 = running and XS.current_status_text or (SPROUT.paused and "Paused") or (planting and "Sprout Planter") or "Idle"
    local rate
    if running and mode == "pepper" then
        local s = SPROUT.pepper_sess
        local gained = s and math.max(0, SPROUT.pepper_honey() - s.honey0) or 0
        rate = "Honey/hr " .. (el >= 30 and SPROUT.abbr(gained / hrs) or "0") .. " \u{00B7} " .. SPROUT.abbr(gained)
    elseif running and mode == "sprout" then
        rate = string.format("Sprouts/hr %.1f \u{00B7} %d farmed", el >= 30 and (SPROUT.farmed or 0) / hrs or 0, SPROUT.farmed or 0)
    elseif running and mode == "vic" then
        rate = string.format("Stingers/hr %.1f \u{00B7} %d stingers", el >= 30 and session_stingers / hrs or 0, session_stingers)
    elseif running and mode == "rbc" then
        rate = "RBC" .. (SPROUT.rbc_round_text and (" \u{00B7} " .. SPROUT.rbc_round_text) or "")
    else
        rate = "Not running"
    end
    local l2 = rate .. " \u{00B7} " .. format_hms(el)
    pcall(function() UI.mini_l1.Text = l1 UI.mini_l2.Text = l2 end)
end
SPROUT.reset_session = function()
    SPROUT.pepper_sess = nil
    pcall(delfile, SPROUT.pepper_sess_file)
    session_kills, session_stingers = 0, 0
    session_frozen_elapsed = 0
    session_started_at = XS.script_enabled and os.time() or nil
    SPROUT.farmed = 0
    SPROUT.tokens = 0
    SPROUT.sess = { drops = {}, sprouts = {}, gifted = 0 }
    if SPROUT.farmed_label then pcall(SPROUT.farmed_label, 0) end
    if SPROUT.tokens_hr_label then pcall(SPROUT.tokens_hr_label, "0.0") end
    if SPROUT.reset_planter_session then pcall(SPROUT.reset_planter_session) end
    refresh_count_labels()
    pcall(set_stingers_per_hr, "0.0")
    pcall(set_session_time, "00:00:00")
    if SPROUT.session_time_label then pcall(SPROUT.session_time_label, "00:00:00") end
    if SPROUT.per_hr_label then pcall(SPROUT.per_hr_label, "0.0") end
    save_settings_now()
end
UI.outline(UI.vic.actions, "Reset session", 1, SPROUT.reset_session)

local function apply_start(mode, state)
    if state then
        if CONFIG.hop_mode == "pepper" and mode ~= "pepper" and SPROUT.pepper_stop then SPROUT.pepper_stop() end
        if CONFIG.hop_mode == "rbc" and mode ~= "rbc" and SPROUT.rbc_stop then SPROUT.rbc_stop() end
        CONFIG.hop_mode = mode
        for m, setter in pairs({ vic = SPROUT.set_vic_start, sprout = SPROUT.set_start, pepper = SPROUT.set_pepper_start, rbc = SPROUT.set_rbc_start }) do
            if m ~= mode and setter then setter(false, false) end
        end
        local was_on = XS.script_enabled
        XS.script_enabled = true
        SPROUT.paused = nil
        if not was_on then
            session_started_at = session_started_at or os.time()
            refresh_count_labels()
            set_status("Idle")
        end
    else
        if CONFIG.hop_mode ~= mode then return end
        if mode == "pepper" and SPROUT.pepper_stop then SPROUT.pepper_stop() end
        if mode == "rbc" and SPROUT.rbc_stop then SPROUT.rbc_stop() end
        local was_on = XS.script_enabled
        XS.script_enabled = false
        if session_started_at then
            session_frozen_elapsed += os.time() - session_started_at
            session_started_at = nil
        end
        set_status(SPROUT.pausing and "Paused" or "Off")
        if was_on and SPROUT.session_report and not SPROUT.pausing then SPROUT.session_report("Stopped") end
        if was_on and not SPROUT.pausing and SPROUT.reset_session then pcall(SPROUT.reset_session) end
    end
    save_settings_now()
end
SPROUT.apply_start = apply_start
SPROUT.set_vic_start = MakeToggleRow(UI.hidden, "Start", initial_start and CONFIG.hop_mode == "vic", function(state)
    apply_start("vic", state)
end, 1)

MakeToggleRow(UI.vic.hunt, "Collect Tokens", CONFIG.collect_tokens, function(state)
    CONFIG.collect_tokens = state
    mark_settings_dirty()
end, 1)

MakeToggleRow(UI.vic.hunt, "Use Oil", CONFIG.use_oil, function(state)
    CONFIG.use_oil = state
    mark_settings_dirty()
end, 3)

MakeToggleRow(UI.vic.hunt, "Use Stingers", CONFIG.use_stingers, function(state)
    CONFIG.use_stingers = state
    mark_settings_dirty()
end, 4)

MakeToggleRow(UI.vic.hunt, "\u{21B3} Gifted Only", CONFIG.stingers_gifted_only, function(state)
    CONFIG.stingers_gifted_only = state
    mark_settings_dirty()
end, 5)

MakeToggleRow(UI.vic.hunt, "Gifted Only", CONFIG.gifted_only, function(state)
    CONFIG.gifted_only = state
    mark_settings_dirty()
end, 2)

MakeToggleRow(UI.vic.hunt, "Interrupt For Gifted", CONFIG.interrupt_gifted, function(state)
    CONFIG.interrupt_gifted = state
    mark_settings_dirty()
end, 6)

MakeBarSlider(UI.vic.hunt, "Minimum level", 1, 12, CONFIG.min_level, 1, "", function(v)
    CONFIG.min_level = v
    mark_settings_dirty()
end, 13)

MakeBarSlider(UI.vic.hunt, "Maximum level", 1, 12, CONFIG.max_level, 1, "", function(v)
    CONFIG.max_level = v
    mark_settings_dirty()
end, 14)

MakeBarSlider(UI.vic.hunt, "Hop delay", 0, 10, CONFIG.hop_delay, 0.1, "s", function(v)
    CONFIG.hop_delay = v
    mark_settings_dirty()
end, 15)

UI.live = function()
    UI.vic.status_note.Text = (XS.script_enabled and CONFIG.hop_mode == "vic") and "VicHop running" or "Ready to scan"
end

UI.on_tab("SproutHop", function(late)
    local S = CONFIG.sprout
    SPROUT.set_start = MakeToggleRow(UI.hidden, "Start", ((late and XS.script_enabled) or (not late and initial_start)) and CONFIG.hop_mode == "sprout", function(state)
        apply_start("sprout", state)
    end, 1)
    local figures, section = UI.hunt_page(SPROUT.rows, "SPROUTHOP", "SproutHop", "sprout", {
        { "Current status", 12 }, { "Sprouts farmed", 18, "%s all-time" },
        { "Sprouts / hr", 18, "%s tokens/hr" }, { "Session time", 17, nil, "Local session" } })
    SPROUT.status_label, SPROUT.farmed_label, SPROUT.alltime_label = figures[1][1], figures[2][1], figures[2][2]
    SPROUT.per_hr_label, SPROUT.tokens_hr_label = figures[3][1], figures[3][2]
    SPROUT.session_time_label = figures[4][1]
    SPROUT.status_label(XS.current_status_text)
    SPROUT.farmed_label(SPROUT.farmed)
    SPROUT.alltime_label(SPROUT.alltime)
    SPROUT.per_hr_label("0.0")
    SPROUT.tokens_hr_label("0.0")
    SPROUT.session_time_label(format_hms(get_session_elapsed()))

    local function toggle(group, label, key, order)
        MakeToggleRow(group, label, S[key], function(state)
            S[key] = state
            mark_settings_dirty()
        end, order)
    end
    local function dropdown(container, label, options, selected, order)
        MakeDropdown(container, label, options, selected, function()
            mark_settings_dirty()
        end, order, true)
    end

    local hunt = UI.group(section(2), 1)
    hunt:SetAttribute("FlatRows", true)
    toggle(hunt, "Skip Honey Tokens", "skip_honey", 1)
    toggle(hunt, "Skip Treats", "skip_treats", 2)
    toggle(hunt, "Auto Avoid Mobs", "avoid_mobs", 3)
    toggle(hunt, "Place Sprinkler", "place_sprinkler", 4)
    toggle(hunt, "Reset On Convert", "reset_convert", 5)
    toggle(hunt, "Fast Tween To Rares", "fast_tween_rares", 6)

    dropdown(hunt, "Sprouts", SPROUT_TYPE_OPTIONS, S.types, 10)
    dropdown(hunt, "Allowed Fields", FIELD_OPTIONS, S.fields, 11)
    dropdown(hunt, "Rares List", SPROUT_RARES_OPTIONS, S.rares, 7)
    toggle(hunt, "Interrupt For Higher Rarity", "interrupt_higher", 8)
    dropdown(hunt, "Interrupt For", SPROUT_TYPE_OPTIONS, S.interrupt_types, 9)

    local printer = section(4, "STICKER PRINTER")
    toggle(UI.group(printer, 1), "Auto Sticker Printer", "sticker_printer", 1)
    dropdown(printer, "Egg Types", SPROUT.PRINTER_EGGS, S.printer_eggs, 2)
end)

UI.on_tab("Pepper Farm", function(late)
    local P = CONFIG.pepper
    SPROUT.set_pepper_start = MakeToggleRow(UI.hidden, "Start", ((late and XS.script_enabled) or (not late and initial_start)) and CONFIG.hop_mode == "pepper", function(state)
        apply_start("pepper", state)
    end, 1)
    local figures, section = UI.hunt_page(SPROUT.pepper_rows, "PEPPER FARM", "Pepper Farm", "pepper", {
        { "Current status", 12 }, { "Session honey", 18, "%s total" }, { "Honey / hr", 18 }, { "Session time", 17, nil, "Local session" } })
    SPROUT.pepper_status = figures[1][1]
    SPROUT.pepper_honey_label, SPROUT.pepper_total_label = figures[2][1], figures[2][2]
    SPROUT.pepper_hr_label, SPROUT.pepper_time_label = figures[3][1], figures[4][1]
    SPROUT.pepper_status(XS.script_enabled and CONFIG.hop_mode == "pepper" and XS.current_status_text or "Off")
    pcall(SPROUT.pepper_live)
    local rows = section(2)
    MakeDropdown(rows, "Field", FIELD_OPTIONS, P.field, function(v)
        P.field = v
        mark_settings_dirty()
    end, 3)
    UI.grp = UI.group(rows, 4)
    MakeToggleRow(UI.grp, "Follow Main", P.follow_main, function(state)
        P.follow_main = state
        mark_settings_dirty()
    end, 1)
    local bg = UI.group(rows, 5)
    MakeToggleRow(bg, "Practice Mode", P.practice == true, function(state) P.practice = state mark_settings_dirty() end, 1)
    MakeToggleRow(bg, "Auto Use Materials", P.auto_materials == true, function(state) P.auto_materials = state mark_settings_dirty() end, 2)
    local mats_win
    UI.button(bg, "Configure Materials", 3, function() mats_win.show() end)
    mats_win = UI.window("Pepper Farm Materials", function(mats)
        for j, m in ipairs(SPROUT.RBC_MATERIALS) do
            local c = P.materials[m[1]]
            local mg = UI.group(mats, j)
            local function tog(label, key, order)
                MakeToggleRow(mg, label, c[key] == true, function(state) c[key] = state mark_settings_dirty() end, order)
            end
            tog(m[1], "use", 1)
            MakeBarSlider(mg, "Interval (" .. m[3] .. ")", 1, m[3] == "secs" and 60 or 30, tonumber(c.every) or m[2], 1, "", function(v)
                c.every = v mark_settings_dirty()
            end, 2)
            tog("Use After Interval", "after_interval", 3)
            if m[1] == "Stinger" then
                tog("Auto Star Saw", "star_saw", 4)
            end
            tog("Use When Scorching Star", "scorch", 5)
        end
    end)
    local mg = UI.group(rows, 6)
    MakeToggleRow(mg, "Mondo Chick", CONFIG.mondo_chick == true, function(state) CONFIG.mondo_chick = state mark_settings_dirty() end, 1)
    MakeToggleRow(mg, "\u{21B3} Prep Mondo", CONFIG.prep_mondo == true, function(state) CONFIG.prep_mondo = state mark_settings_dirty() end, 2)
    MakeToggleRow(bg, "Auto Use Boosts", P.auto_boosts == true, function(state) P.auto_boosts = state mark_settings_dirty() end, 4)
    local boost_win
    UI.button(bg, "Configure Boosts", 6, function() boost_win.show() end)
    boost_win = UI.window("Pepper Farm Boosts", function(bb)
        for j, m in ipairs(SPROUT.PEPPER_BOOSTS) do
            local c = P.boosts[m[1]]
            local mg = UI.group(bb, j)
            MakeToggleRow(mg, m[4] == "sticker" and "Sticker Stack (25 Tickets)" or m[1], c.use == true, function(state) c.use = state mark_settings_dirty() end, 1)
            if m[4] == "shrine" then
                MakeDropdown(mg, "Donate", SPROUT.SHRINE_ITEMS, c.item or "Purple Potion", function(v) c.item = v mark_settings_dirty() end, 2)
                MakeBarSlider(mg, "Amount", 1, 25, tonumber(c.amount) or 1, 1, "", function(v) c.amount = v mark_settings_dirty() end, 3)
            end
            if m[4] ~= "sticker" then
                MakeBarSlider(mg, "Interval (" .. m[3] .. ")", 1, (m[4] == "toy" or m[4] == "shrine") and 90 or 60, tonumber(c.every) or m[2], 1, "", function(v)
                    c.every = v mark_settings_dirty()
                end, 4)
                MakeToggleRow(mg, "Use After Interval", c.after_interval == true, function(state) c.after_interval = state mark_settings_dirty() end, 5)
            end
        end
    end)
end)

do
    local R = CONFIG.rbc
    for _, m in ipairs(SPROUT.RBC_MATERIALS) do
        local c = R.materials[m[1]]
        if type(c) ~= "table" or c.round then R.materials[m[1]] = { use = false, every = m[2] } end
    end
    for _, m in ipairs(SPROUT.RBC_BOOSTS) do
        if type(R.boosts[m[1]]) ~= "table" then R.boosts[m[1]] = { use = false, every = m[2] } end
    end
    local P = CONFIG.pepper
    for _, m in ipairs(SPROUT.RBC_MATERIALS) do
        if type(P.materials[m[1]]) ~= "table" then P.materials[m[1]] = { use = false, every = m[2] } end
    end
    for _, m in ipairs(SPROUT.PEPPER_BOOSTS) do
        if type(P.boosts[m[1]]) ~= "table" then P.boosts[m[1]] = { use = false, every = m[2], keep = 0, refresh = 0 } end
    end
end
UI.on_tab("RBC", function(late)
    local rows = SPROUT.rbc_rows
    local R = CONFIG.rbc
    SPROUT.set_rbc_start = MakeToggleRow(UI.hidden, "Auto RBC", ((late and XS.script_enabled) or (not late and initial_start)) and CONFIG.hop_mode == "rbc", function(state)
        apply_start("rbc", state)
    end, -3)
    local figures, section = UI.hunt_page(rows, "RBC", "RBC", "rbc", {
        { "Current status", 12 }, { "Round", 18 }, { "Cogs", 18 }, { "Robo passes", 18 } })
    SPROUT.rbc_status = figures[1][1]
    SPROUT.rbc_status("Off")
    local set_round, set_round_state = figures[2][1], figures[2][2]
    local set_cogs, set_passes = figures[3][1], figures[4][1]
    set_round("-")
    set_cogs("-")
    set_passes("-")
    SPROUT.rbc_info = function(ac, cogs, passes)
        SPROUT.rbc_round_text = ac and ("Round " .. tostring(ac.Round or 0)) or nil
        set_round(ac and tostring(ac.Round or 0) or "-")
        set_round_state(ac and tostring(ac.RoundState or "") or "no challenge")
        set_cogs(cogs)
        set_passes(passes)
    end
    local box = section(2)
    do
        local g = UI.group(box, 0)
        MakeToggleRow(g, "Help Main", R.help_main, function(state)
            R.help_main = state
            mark_settings_dirty()
        end, 1)
    end
    UI.collapsible(box, "Robo Bear Challenge", 1, function(body)
        local g
        MakeDropdown(body, "Preset", { "Red", "Blue", "White" }, R.preset, function(v) R.preset = v mark_settings_dirty() end, 2)
        MakeDropdown(body, "Drives To Buy", { "White", "Red", "Blue", "Glitched" }, R.drives, function() mark_settings_dirty() end, 3, true)
        MakeDropdown(body, "Drives To Use", { "White", "Red", "Blue", "Glitched" }, R.drives_use, function() mark_settings_dirty() end, 4, true)
        g = UI.group(body, 5)
        MakeBarSlider(g, "Drives Minimum Round", 1, 25, R.drive_round or 5, 1, "", function(v) R.drive_round = v mark_settings_dirty() end, 1)
        MakeToggleRow(g, "Reset To Use Drives", R.reset_drives, function(state) R.reset_drives = state mark_settings_dirty() end, 2)
        MakeToggleRow(g, "\u{21B3} Only When Full", R.reset_full, function(state) R.reset_full = state mark_settings_dirty() end, 3)
        MakeToggleRow(g, "Quit When Reached Round", R.end_at_round, function(state) R.end_at_round = state mark_settings_dirty() end, 4)
        MakeToggleRow(g, "Disable RBC When Reached Round", R.disable_at_round, function(state) R.disable_at_round = state mark_settings_dirty() end, 5)
        MakeBarSlider(g, "Minimum Round", 1, 25, R.end_round, 1, "", function(v) R.end_round = v mark_settings_dirty() end, 6)
        g = UI.group(body, 6)
        MakeToggleRow(g, "Auto Buy Robo Pass", R.auto_buy_pass, function(state) R.auto_buy_pass = state mark_settings_dirty() end, 1)
        MakeBarSlider(g, "Purchase Cooldown (mins)", 0, 60, R.pass_cooldown, 1, "", function(v) R.pass_cooldown = v mark_settings_dirty() end, 2)
        g = UI.group(body, 7)
        MakeToggleRow(g, "Maintain 10x Precision", R.maintain_precision, function(state) R.maintain_precision = state mark_settings_dirty() end, 1)
        MakeBarSlider(g, "Minimum Round", 1, 25, R.precision_round, 1, "", function(v) R.precision_round = v mark_settings_dirty() end, 2)
        g = UI.group(body, 8)
        MakeToggleRow(g, "Reroll Bees For Digital", R.reroll_digital, function(state) R.reroll_digital = state mark_settings_dirty() end, 1)
        MakeBarSlider(g, "Maximum Rerolls", 0, 10, R.digital_rerolls, 1, "", function(v) R.digital_rerolls = v mark_settings_dirty() end, 2)
        g = UI.group(body, 9)
        MakeToggleRow(g, "Kill Gold Cogmowers", R.kill_gold, function(state) R.kill_gold = state mark_settings_dirty() end, 1)
        MakeBarSlider(g, "Maximum Round", 1, 25, R.gold_max_round, 1, "", function(v) R.gold_max_round = v mark_settings_dirty() end, 2)
        g = UI.group(body, 10)
        MakeToggleRow(g, "Skip Honey Tokens", R.skip_honey, function(state) R.skip_honey = state mark_settings_dirty() end, 1)
        MakeToggleRow(g, "Skip Ticket Tokens", R.skip_tickets, function(state) R.skip_tickets = state mark_settings_dirty() end, 2)
        MakeToggleRow(body, "Auto Use Materials", R.auto_materials, function(state) R.auto_materials = state mark_settings_dirty() end, 11)
        local mats_win
        UI.button(body, "Configure Materials", 12, function() mats_win.show() end)
        mats_win = UI.window("Configure Materials", function(mats)
        for j, m in ipairs(SPROUT.RBC_MATERIALS) do
            local c = R.materials[m[1]]
            local mg = UI.group(mats, j)
            local function tog(label, key, order)
                MakeToggleRow(mg, label, c[key] == true, function(state) c[key] = state mark_settings_dirty() end, order)
            end
            tog(m[1], "use", 1)
            local secs = m[3] == "secs"
            MakeBarSlider(mg, "Interval (" .. m[3] .. ")", 1, secs and 60 or 30, tonumber(c.every) or m[2], 1, "", function(v)
                c.every = v mark_settings_dirty()
            end, 2)
            MakeBarSlider(mg, "Rounds To Use", 1, 25, tonumber(c.from_round) or 1, 1, "", function(v)
                c.from_round = v mark_settings_dirty()
            end, 3)
            tog("Use After Interval", "after_interval", 4)
            if m[1] == "Stinger" then
                tog("Auto Star Saw", "star_saw", 5)
            else
                tog("Use When Pop Star", "pop", 5)
                tog("Use When Scorching Star", "scorch", 6)
                tog("Use When Gummy Star", "gummy", 7)
            end
        end
        end)
        MakeToggleRow(body, "Auto Use Boosts", R.auto_boosts == true, function(state) R.auto_boosts = state mark_settings_dirty() end, 13)
        local boost_win
        UI.button(body, "Configure Boosts", 14, function() boost_win.show() end)
        boost_win = UI.window("Configure Boosts", function(bb)
        for j, m in ipairs(SPROUT.RBC_BOOSTS) do
            local c = R.boosts[m[1]]
            local mg = UI.group(bb, j)
            local function tog(label, key, order)
                MakeToggleRow(mg, label, c[key] == true, function(state) c[key] = state mark_settings_dirty() end, order)
            end
            tog(m[4] == "sticker" and "Sticker Stack (25 Tickets)" or m[1], "use", 1)
            if m[4] ~= "sticker" then
                MakeBarSlider(mg, "Interval (" .. m[3] .. ")", 1, m[4] == "toy" and 90 or 60, tonumber(c.every) or m[2], 1, "", function(v)
                    c.every = v mark_settings_dirty()
                end, 2)
            end
            MakeBarSlider(mg, "Rounds To Use", 1, 25, tonumber(c.from_round) or 1, 1, "", function(v)
                c.from_round = v mark_settings_dirty()
            end, 3)
            if m[4] ~= "sticker" then tog("Use After Interval", "after_interval", 4) end
            if m[4] == "item" then
                tog("Use When Pop Star", "pop", 5)
                tog("Use When Scorching Star", "scorch", 6)
                tog("Use When Gummy Star", "gummy", 7)
            end
        end
        end)
    end, true)
    UI.collapsible(box, "Quest Settings", 3, function(body)
        local g
        local field_names = { "Bamboo Field", "Blue Flower Field", "Cactus Field", "Clover Field", "Coconut Field",
            "Dandelion Field", "Mountain Top Field", "Mushroom Field", "Pepper Patch", "Pine Tree Forest", "Pineapple Patch",
            "Pumpkin Patch", "Rose Field", "Spider Field", "Strawberry Field", "Stump Field", "Sunflower Field" }
        for i, col in ipairs({ "Blue", "Red", "White" }) do
            MakeDropdown(body, "Best " .. col .. " Field", field_names, R.best_field[col], function(v)
                R.best_field[col] = v mark_settings_dirty()
            end, 1 + i)
        end
        MakeDropdown(body, "Goo Method", { "Gumdrops", "None" }, R.goo_method, function(v) R.goo_method = v mark_settings_dirty() end, 5)
        g = UI.group(body, 6)
        MakeToggleRow(g, "Auto Homepage", R.auto_homepage, function(state) R.auto_homepage = state mark_settings_dirty() end, 1)
        MakeBarSlider(g, "Minimum Level", 1, 10, R.homepage_level, 1, "", function(v) R.homepage_level = v mark_settings_dirty() end, 2)
        g = UI.group(body, 7)
        MakeToggleRow(g, "Choose Highest Cog Quest", R.highest_cog_quest, function(state) R.highest_cog_quest = state mark_settings_dirty() end, 1)
        MakeToggleRow(g, "\u{21B3} Allow Convert Quests", R.allow_convert, function(state) R.allow_convert = state mark_settings_dirty() end, 2)
        MakeBarSlider(g, "Maximum Round For Cog Quest", 1, 25, R.cog_quest_max_round, 1, "", function(v) R.cog_quest_max_round = v mark_settings_dirty() end, 3)
        g = UI.group(body, 8)
        MakeToggleRow(g, "Reroll If Hive Color Not Met", R.reroll_color, function(state) R.reroll_color = state mark_settings_dirty() end, 1)
        MakeBarSlider(g, "Minimum Round For Reroll", 1, 25, R.reroll_color_round, 1, "", function(v) R.reroll_color_round = v mark_settings_dirty() end, 2)
    end, true)
    UI.collapsible(box, "Upgrade Settings", 4, function(body)
        local g = UI.group(body, 1)
        MakeToggleRow(g, "Auto Buy Upgrades", R.auto_upgrades, function(state) R.auto_upgrades = state mark_settings_dirty() end, 1)
        MakeToggleRow(g, "\u{21B3} Cog Upgrades", R.cog_upgrades, function(state) R.cog_upgrades = state mark_settings_dirty() end, 2)
        MakeToggleRow(g, "Reroll After Buying", R.reroll_after_buying, function(state) R.reroll_after_buying = state mark_settings_dirty() end, 3)
        MakeBarSlider(g, "Maximum Rerolls", 0, 10, R.max_rerolls, 1, "", function(v) R.max_rerolls = v mark_settings_dirty() end, 4)
        MakeToggleRow(g, "Buy Custom Upgrades", R.custom_upgrades, function(state) R.custom_upgrades = state mark_settings_dirty() end, 5)
        MakeToggleRow(g, "Lock Upgrades To Save For", R.auto_lock, function(state) R.auto_lock = state mark_settings_dirty() end, 6)
        local up_win = UI.window("Configure Upgrades", function(holder)
            local ROUND_OPTIONS = {}
            for i = 1, 25 do ROUND_OPTIONS[i] = tostring(i) end
            for i, rarity in ipairs({ "Common", "Rare", "Epic", "Legendary" }) do
                UI.collapsible(holder, rarity .. " Upgrades", i, function(body)
                    local ups = require(ReplicatedStorage.RBCUpgrades).GetUpgrades()
                    local names = {}
                    for name, u in pairs(ups) do if u.Rarity == rarity then table.insert(names, name) end end
                    table.sort(names)
                    for j, name in ipairs(names) do
                        local maxs = tonumber(ups[name].MaxStacks) or 10
                        local c = R.custom[name]
                        if type(c) ~= "table" then
                            c = { buy = false, lock = false, max = maxs, rounds = {} }
                            for _, ro in ipairs(ROUND_OPTIONS) do c.rounds[ro] = true end
                            R.custom[name] = c
                        end
                        c.rounds = c.rounds or {}
                        local g = UI.group(body, j)
                        MakeToggleRow(g, name, c.buy == true, function(state) c.buy = state mark_settings_dirty() end, 1)
                        MakeToggleRow(g, "Lock Upgrade", c.lock == true, function(state) c.lock = state mark_settings_dirty() end, 2)
                        MakeBarSlider(g, "Maximum Level", 1, math.max(1, maxs), math.min(tonumber(c.max) or maxs, maxs), 1, "", function(v)
                            c.max = v mark_settings_dirty()
                        end, 3)
                        MakeDropdown(g, "Rounds To Buy At", ROUND_OPTIONS, c.rounds, function() mark_settings_dirty() end, 4, true)
                        local text = ""
                        pcall(function()
                            for k, d in ipairs(require(ReplicatedStorage.Buffs).GetModDescArray(name, 1)) do
                                text ..= (k > 1 and ",  " or "") .. string.format('<font color="%s">%s</font>', d[2] and "#ff6040" or "#5aff5a", tostring(d[1]))
                            end
                        end)
                        new("TextLabel", {
                            BackgroundTransparency = 1, Size = UDim2.new(1, -2 * UI.ROW_PAD, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
                            Position = UDim2.fromOffset(UI.ROW_PAD, 0), LayoutOrder = 5, RichText = true, TextWrapped = true,
                            Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = COLORS.stat_label, TextXAlignment = Enum.TextXAlignment.Left,
                            Text = "Buffs: " .. (text ~= "" and text or "-"),
                        }, g)
                    end
                end)
            end
        end)
        UI.button(body, "Configure Upgrades", 2, function() up_win.show() end)
    end, true)
    UI.collapsible(box, "Equipment Settings", 5, function(body)
        local masks, tools = {}, {}
        pcall(function()
            local st = require(ReplicatedStorage.ClientStatCache):Get()
            for _, a in pairs(st.Accessories or {}) do if tostring(a):find("Mask", 1, true) then table.insert(masks, a) end end
            for _, c in pairs(st.Collectors or {}) do table.insert(tools, c) end
        end)
        local function with(list, v) if v and not table.find(list, v) then table.insert(list, v) end end
        for _, col in ipairs({ "Blue", "Red", "White" }) do with(masks, R.mask[col]) with(tools, R.tool[col]) end
        table.sort(masks) table.sort(tools)
        local g = UI.group(body, 1)
        MakeToggleRow(g, "Auto Equip Mask", R.auto_mask, function(state) R.auto_mask = state mark_settings_dirty() end, 1)
        MakeBarSlider(g, "Minimum Round", 1, 25, R.mask_round, 1, "", function(v) R.mask_round = v mark_settings_dirty() end, 2)
        for i, col in ipairs({ "Blue", "Red", "White" }) do
            MakeDropdown(body, "Best " .. col .. " Mask", masks, R.mask[col], function(v) R.mask[col] = v mark_settings_dirty() end, 1 + i)
        end
        g = UI.group(body, 5)
        MakeToggleRow(g, "Auto Equip Tool", R.auto_tool, function(state) R.auto_tool = state mark_settings_dirty() end, 1)
        MakeBarSlider(g, "Minimum Round", 1, 25, R.tool_round, 1, "", function(v) R.tool_round = v mark_settings_dirty() end, 2)
        for i, col in ipairs({ "Blue", "Red", "White" }) do
            MakeDropdown(body, "Best " .. col .. " Tool", tools, R.tool[col], function(v) R.tool[col] = v mark_settings_dirty() end, 5 + i)
        end
    end)
    UI.collapsible(box, "Amulet Settings", 6, function(body)
        local g = UI.group(body, 1)
        MakeToggleRow(g, "Auto Cog Amulet", R.auto_amulet, function(state) R.auto_amulet = state mark_settings_dirty() end, 1)
        MakeToggleRow(g, "Auto Keep Old", R.keep_old_amulet, function(state) R.keep_old_amulet = state mark_settings_dirty() end, 2)
        local am_win
        UI.button(body, "Configure Amulet", 2, function() am_win.show() end)
        am_win = UI.window("Configure Amulet", function(holder)
        MakeLabelRow(holder, "Tick the mods you want; Required = must have", 0)
        for ti, tier in ipairs(SPROUT.AMULET_TIERS) do
            UI.collapsible(holder, tier .. " Cog Amulet", ti, function(tb)
                for mi, mod in ipairs(SPROUT.amulet_mods(tier)) do
                    local g = UI.group(tb, mi)
                    local id = tier .. "|" .. mod.key
                    MakeToggleRow(g, mod.name, R.amulet_want[id] == true, function(state)
                        R.amulet_want[id] = state or nil
                        mark_settings_dirty()
                    end, 1)
                    MakeToggleRow(g, "\u{21B3} Required", R.amulet_req[id] == true, function(state)
                        R.amulet_req[id] = state or nil
                        if state then R.amulet_want[id] = true end
                        mark_settings_dirty()
                    end, 2)
                    if mod.hi > mod.lo then
                        local k = mod.pct and 100 or 1
                        local saved = tonumber(R.amulet_min[id]) or mod.lo
                        MakeBarSlider(g, "Minimum", mod.lo * k, mod.hi * k, saved * k, mod.step, mod.pct and "%" or "", function(v)
                            local raw = v / k
                            R.amulet_min[id] = raw > mod.lo + 1e-9 and raw or nil
                            mark_settings_dirty()
                        end, 3)
                    end
                end
            end)
        end
        end)
    end, true)
end)

SPROUT.BOSSES = {
    { name = "Commando Chick", spawner = "Commando Chick", cd = 1800, pad = 240, reach = 4.5, avoid = 20, limit = 300,
        stand = Vector3.new(530, 48, 160), shell_exit = Vector3.new(465, 60, 160) },
    { name = "King Beetle", spawner = "King Beetle Cave", cd = 86400, pad = 960, reach = 17, avoid = 25, limit = 300,
        stand = Vector3.new(182, 9, 150) },
    { name = "Coconut Crab", spawner = "CoconutCrab", cd = 129600, pad = 20, reach = 25, limit = 1200,
        platform = Vector3.new(-258, 106, 483), field = "Coconut Field" },
    { name = "Tunnel Bear", spawner = "TunnelBear", cd = 172800, pad = 960, reach = 15, avoid = 25, limit = 170,
        stand = Vector3.new(403, 7, -37) },
    { name = "Stump Snail", spawner = "StumpSnail", cd = 345600, pad = 960, reach = 15, avoid = 25, limit = nil,
        field = "Stump Field", stand = Vector3.new(450, 97.5, -175), farm_center = Vector3.new(450, 97.5, -175),
        disc = { center = Vector3.new(427, 93, -175), r = 63.5 } },
}
SPROUT.boss_wait = function(b)
    local ok, last = pcall(function()
        local st = require(ReplicatedStorage.ClientStatCache):Get()
        return st.MonsterTimes and st.MonsterTimes[b.spawner]
    end)
    if not ok then return nil end
    last = tonumber(last)
    if not last then return 0 end
    local okc, cd = pcall(function() return require(ReplicatedStorage.ClientMonsterTools).GetSpawnerCooldown(b.spawner) end)
    cd = okc and tonumber(cd) or b.cd
    return math.max(0, cd + (b.pad or 0) - (os.time() - last))
end
UI.on_tab("Bosses", function()
    local timer_grp = UI.group(MakeSection(SPROUT.boss_rows, "Timers", 0), 1)
    local timers = {}
    for i, b in ipairs(SPROUT.BOSSES) do
        timers[b] = MakeStatRow(timer_grp, b.name, "...", i)
    end
    local mondo_timer = MakeStatRow(timer_grp, "Mondo Chick", "...", #SPROUT.BOSSES + 1)
    local list = UI.group(MakeSection(SPROUT.boss_rows, "Bosses", 1), 1)
    for i, b in ipairs(SPROUT.BOSSES) do
        MakeToggleRow(list, b.name, CONFIG.bosses[b.name], function(state)
            CONFIG.bosses[b.name] = state
            mark_settings_dirty()
        end, i * 2 - 1)
        if b.platform then
            MakeToggleRow(list, "\u{21B3} Tween", CONFIG.crab_tween, function(state)
                CONFIG.crab_tween = state
                mark_settings_dirty()
            end, i * 2)
        end
    end
    task.spawn(function()
        while alive() do
            if UI.current_tab ~= "Bosses" or UI.minimized then
                SPROUT.idle(60)
                continue
            end
            for b, set in pairs(timers) do
                local w = SPROUT.boss_wait(b)
                pcall(set, w == nil and "?" or (w <= 0 and "Ready" or format_hms(w)))
            end
            local out = false
            local monsters = workspace:FindFirstChild("Monsters")
            for _, m in ipairs(monsters and monsters:GetChildren() or {}) do
                if m.Name:find("Mondo Chick", 1, true) then out = true break end
            end
            pcall(mondo_timer, out and "Out" or format_hms(3600 - os.time() % 3600))
            task.wait(1)
        end
    end)
    MakeToggleRow(list, "Mondo Chick", CONFIG.mondo_chick, function(state)
        CONFIG.mondo_chick = state
        mark_settings_dirty()
    end, #SPROUT.BOSSES * 2 + 1)
    MakeToggleRow(list, "\u{21B3} Prep Mondo", CONFIG.prep_mondo, function(state)
        CONFIG.prep_mondo = state
        mark_settings_dirty()
    end, #SPROUT.BOSSES * 2 + 2)
    MakeToggleRow(list, "\u{21B3} Collect Mondo Loot", CONFIG.mondo_loot, function(state)
        CONFIG.mondo_loot = state
        mark_settings_dirty()
    end, #SPROUT.BOSSES * 2 + 3)
    MakeToggleRow(list, "\u{21B3} Mondo Hop", CONFIG.mondo_hop, function(state)
        CONFIG.mondo_hop = state
        mark_settings_dirty()
    end, #SPROUT.BOSSES * 2 + 4)
    for ai, am in ipairs({ { "King Beetle Amulet", CONFIG.amulets.kb }, { "Shell Amulet", CONFIG.amulets.snail } }) do
        local title, S = am[1], am[2]
        local base = title:gsub("%s*%b()", "")
        UI.collapsible(SPROUT.boss_rows, title, 2 + ai, function(body)
            local g = UI.group(body, 1)
            MakeToggleRow(g, "Auto Amulet", S.auto_amulet, function(state) S.auto_amulet = state mark_settings_dirty() end, 1)
            MakeToggleRow(g, "Auto Keep Old", S.keep_old_amulet, function(state) S.keep_old_amulet = state mark_settings_dirty() end, 2)
            local win
            UI.button(body, "Configure Amulet", 2, function() win.show() end)
            win = UI.window("Configure " .. base, function(holder)
                MakeLabelRow(holder, "Tick the mods you want; Required = must have", 0)
                local types = SPROUT.amulet_types(base)
                if #types == 0 then MakeLabelRow(holder, "Couldn't read this amulet from the game", 1) end
                local function tier_body(ti, type_name, fill)
                    if #types > 1 then
                        UI.collapsible(holder, type_name, ti, fill)
                    else
                        fill(MakeSection(holder, type_name, ti))
                    end
                end
                for ti, type_name in ipairs(types) do
                    tier_body(ti, type_name, function(tb)
                        local order = 0
                        for gi, grp in ipairs(SPROUT.amulet_groups(type_name)) do
                            order += 1
                            MakeLabelRow(tb, ("Section %d: %d mod%s from these"):format(gi, grp.count, grp.count == 1 and "" or "s"), order)
                            for _, mod in ipairs(grp.mods) do
                                order += 1
                                local mg = UI.group(tb, order)
                                local id = type_name .. "|" .. mod.key
                                MakeToggleRow(mg, mod.name, S.amulet_want[id] == true, function(state)
                                    S.amulet_want[id] = state or nil
                                    mark_settings_dirty()
                                end, 1)
                                MakeToggleRow(mg, "\u{21B3} Required", S.amulet_req[id] == true, function(state)
                                    S.amulet_req[id] = state or nil
                                    if state then S.amulet_want[id] = true end
                                    mark_settings_dirty()
                                end, 2)
                                if mod.hi > mod.lo then
                                    local k = mod.pct and 100 or 1
                                    local saved = tonumber(S.amulet_min[id]) or mod.lo
                                    MakeBarSlider(mg, "Minimum", mod.lo * k, mod.hi * k, saved * k, mod.pct and 1 or mod.step, mod.pct and "%" or "", function(v)
                                        local raw = v / k
                                        S.amulet_min[id] = raw > mod.lo + 1e-9 and raw or nil
                                        mark_settings_dirty()
                                    end, 3)
                                end
                            end
                        end
                    end)
                end
            end)
        end, true)
    end
end)

task.wait()
;(function()
local SP = CONFIG.sprout_planter
local Lighting = game:GetService("Lighting")
local st = { left = tonumber(SP.target) or 50, sess = 0, ui = {} }
SPROUT.sp = st
local function ui(k, v) local f = st.ui[k] if f then pcall(f, v) end end
do
    local spawned = {}
    local ev = ReplicatedStorage:FindFirstChild("Events") and ReplicatedStorage.Events:FindFirstChild("CollectibleEvent")
    if ev then
        track(ev.OnClientEvent:Connect(function(kind, data)
            if kind == "Spawn" and type(data) == "table" and data.ID ~= nil then
                if st.rep then spawned[data.ID] = { icon = data.Icon, color = data.Color } elseif next(spawned) then table.clear(spawned) end
            elseif kind == "Collect" and type(data) == "table" and data.ID ~= nil then
                local info = spawned[data.ID]
                spawned[data.ID] = nil
                local rep = st.rep
                if rep and info then
                    local name = SPROUT.sp_token_name and SPROUT.sp_token_name(info.icon, info.color)
                    if name then rep.tokens[name] = (rep.tokens[name] or 0) + 1 else rep.other += 1 end
                end
            elseif kind == "Destroy" and data ~= nil then
                spawned[data] = nil
            end
        end))
    end
end
function SPROUT.sp_report(why)
    local rep = st.rep
    st.rep = nil
    if not rep or (rep.planted == 0 and rep.other == 0 and next(rep.tokens) == nil) then return end
    local ok, s = pcall(function() return require(ReplicatedStorage.ClientStatCache):Get() end)
    rep.beans = ok and type(s) == "table" and s.Eggs and tonumber(s.Eggs.MagicBean) or 0
    if SPROUT.webhook_planter then pcall(SPROUT.webhook_planter, rep, why) end
end
local function beans()
    local ok, s = pcall(function() return require(ReplicatedStorage.ClientStatCache):Get() end)
    return ok and type(s) == "table" and s.Eggs and tonumber(s.Eggs.MagicBean) or 0
end
local function is_night() local t = Lighting.ClockTime return t < 6 or t >= 18 end
local function zone() return local_player:GetAttribute("CurrentZone") end
local function field_sprout()
    local n, zs, f = zone(), workspace:FindFirstChild("FlowerZones"), workspace:FindFirstChild("Sprouts")
    local z = n and zs and zs:FindFirstChild(n)
    if not (z and f) then return nil end
    for _, sp in ipairs(f:GetChildren()) do
        if sp.Name == "Sprout" and sp:IsA("BasePart") then
            local r = z.CFrame:PointToObjectSpace(sp.Position)
            if math.abs(r.X) <= z.Size.X / 2 + 2 and math.abs(r.Z) <= z.Size.Z / 2 + 2 then return sp end
        end
    end
    return nil
end
local function sprout_type(p)
    if p:FindFirstChild("RainbowTag") then return "Supreme" end
    local h, sat = p.Color:ToHSV()
    local m = p.Material
    if m == Enum.Material.Plastic and sat < 0.2 then return "Basic" end
    if sat < 0.15 then return "Rare" end
    if m == Enum.Material.Neon then
        if h >= 0.2 and h < 0.45 then return "Supreme" end
        if h >= 0.45 and h < 0.75 then return "Moon" end
    end
    if h >= 0.07 and h < 0.2 then return "Epic" end
    if h >= 0.4 and h < 0.6 then return "Legendary" end
    if h >= 0.6 and h < 0.72 then return "Moon" end
    if h >= 0.72 or h < 0.03 then return "Gummy" end
    return "Sprout"
end
local function sprout_pollen(p)
    local g = p:FindFirstChild("GuiPos")
    local l = g and g:FindFirstChildWhichIsA("TextLabel", true)
    return l and l.Text or ""
end
local passes, cstate, collected = {}, {}, false
local function field()
    local zs, n = workspace:FindFirstChild("FlowerZones"), zone()
    if n and SP.plant then st.home = n end
    n = n or st.home
    return zs and n and zs:FindFirstChild(n)
end
local function collect_once()
    if SP.plant and (SP.collect or SP.fast_rares) and not XS.script_enabled and SPROUT.sp_collect_step and field() then
        local ok, went = pcall(SPROUT.sp_collect_step, field(), SP.rares, SP.fast_rares, passes, cstate, not SP.collect)
        collected = ok and went or collected
        return true
    end
    if collected then
        collected = false
        local _, r, h = get_char()
        if r and SPROUT.drive then pcall(SPROUT.drive, r, h, nil) end
    end
    return false
end
local function wait_for(sec)
    local e = os.clock() + sec
    while alive() and os.clock() < e do
        if collect_once() then task.wait() else task.wait(0.2) end
    end
end
local function wait_break(sp)
    local kind, t = sprout_type(sp), 0
    table.clear(passes)
    while alive() and SP.plant and sp.Parent do
        if os.clock() - t > 0.5 then
            t = os.clock()
            local pl = sprout_pollen(sp)
            ui("sprout", kind .. (pl ~= "" and (" \u{00B7} " .. pl) or ""))
        end
        if collect_once() then task.wait() else task.wait(0.05) end
    end
    if st.rep and not sp.Parent then st.rep.types[kind] = (st.rep.types[kind] or 0) + 1 end
    if SP.plant and (SP.collect or SP.fast_rares) then wait_for(4) end
    ui("sprout", "None")
end
local last_use = -10
task.spawn(function()
    while alive() do
        ui("beans", beans())
        if SP.plant and not st.rep and st.left > 0 then
            st.rep = { started = os.time(), planted = 0, types = {}, tokens = {}, other = 0 }
        elseif not SP.plant and st.rep then
            SPROUT.sp_report("Stopped")
        end
        local sp = SP.plant and zone() and field_sprout()
        if not SP.plant then
            ui("status", "Off") ui("sprout", "None") SPROUT.idle(60)
        elseif sp then
            ui("status", "Waiting for the sprout to break") wait_break(sp)
        elseif st.left <= 0 then
            if st.rep then SPROUT.sp_report("Finished planting") end
            ui("status", "Done") wait_for(0.5)
        elseif SP.day and is_night() then
            ui("status", "Waiting for day") wait_for(1)
        elseif SP.night and not is_night() then
            ui("status", "Waiting for night") wait_for(1)
        elseif not zone() then
            if st.home and (SP.collect or SP.fast_rares) and not XS.script_enabled then
                ui("status", "Going back to the field") wait_for(1)
            else
                ui("status", "Stand in a field") task.wait(1)
            end
        elseif beans() <= 0 then
            ui("status", "Out of Magic Beans") task.wait(2)
        else
            while alive() and os.clock() - last_use < 5.1 do task.wait(0.05) end
            local b = beans()
            ui("status", "Planting...")
            last_use = os.clock()
            pcall(function() ReplicatedStorage.Events.PlayerActivesCommand:FireServer({ Name = "Magic Bean" }) end)
            local t0, ok = os.clock(), false
            while alive() and os.clock() - t0 < 3 do
                if beans() < b then ok = true break end
                task.wait(0.05)
            end
            if ok then
                st.left -= 1
                st.sess += 1
                if st.rep then st.rep.planted += 1 end
                ui("left", st.left) ui("sess", st.sess) ui("beans", beans()) ui("status", "Planted")
                local t1 = os.clock()
                while alive() and os.clock() - t1 < 3 and not field_sprout() do task.wait(0.05) end
            else
                ui("status", "Can't plant yet, retrying") wait_for(1)
            end
        end
    end
end)
end)()

UI.on_tab("Sprout Planter", function()
    local SP, st = CONFIG.sprout_planter, SPROUT.sp
    local rows = tab_pages["Sprout Planter"]
    local sec = MakeSection(rows, "Sprout Planter", 1)
    local g = UI.group(sec, 1)
    local set_day, set_night
    MakeToggleRow(g, "Auto Plant Sprouts", SP.plant, function(v) SP.plant = v mark_settings_dirty() end, 1)
    set_day = MakeToggleRow(g, "\u{21B3} Day Only", SP.day, function(v)
        SP.day = v
        if v and SP.night then SP.night = false if set_night then set_night(false, false) end end
        mark_settings_dirty()
    end, 2)
    set_night = MakeToggleRow(g, "\u{21B3} Night Only", SP.night, function(v)
        SP.night = v
        if v and SP.day then SP.day = false if set_day then set_day(false, false) end end
        mark_settings_dirty()
    end, 3)
    MakeToggleRow(g, "Collect Tokens", SP.collect, function(v) SP.collect = v mark_settings_dirty() end, 4)
    MakeToggleRow(g, "Fast Tween To Rares", SP.fast_rares, function(v) SP.fast_rares = v mark_settings_dirty() end, 5)
    MakeDropdown(g, "Rares List", SPROUT_RARES_OPTIONS, SP.rares, function() mark_settings_dirty() end, 6, true)
    MakeTextboxRow(sec, "Amount To Plant", tostring(SP.target), "How many sprouts", function(text)
        local n = tonumber((tostring(text):gsub("%D", "")))
        if n then
            SP.target, st.left = n, n
            if st.ui.left then pcall(st.ui.left, n) end
            mark_settings_dirty()
        end
    end, 2)
    local g2 = UI.group(sec, 3)
    st.ui.left = MakeStatRow(g2, "Amount Left", st.left, 1)
    st.ui.beans = MakeStatRow(g2, "Magic Beans", "-", 2)
    st.ui.sess = MakeStatRow(g2, "Session Sprouts", st.sess, 3)
    st.ui.sprout = MakeStatRow(g2, "Current Sprout", "None", 4)
    st.ui.status = MakeStatRow(g2, "Status", SP.plant and "Starting" or "Off", 5)
    UI.button(sec, "Reset Session", 4, function()
        st.sess = 0
        pcall(st.ui.sess, 0)
    end)
end)

task.wait()
;(function()
local B = CONFIG.blender
if type(B.queue) ~= "table" then B.queue = {} end
local RECIPES = { "RedExtract", "BlueExtract", "Enzymes", "Oil", "Glue", "TropicalDrink", "Gumdrops", "MoonCharm",
    "Glitter", "StarJelly", "PurplePotion", "SoftWax", "HardWax", "SwirledWax", "CausticWax", "FieldDice",
    "SmoothDice", "LoadedDice", "SuperSmoothie", "Turpentine" }
local st = { ui = {}, names = {}, by_name = {}, options = { "None" } }
SPROUT.blend = st
local function ui(k, v) local f = st.ui[k] if f then pcall(f, v) end end
local function cache() return require(ReplicatedStorage.ClientStatCache) end
local function call(...)
    local ok, r = pcall(require(ReplicatedStorage.Events).ClientCall, "BlenderCommand", ...)
    return ok and r or nil
end
for _, n in ipairs(RECIPES) do
    local ok, e = pcall(function() return require(ReplicatedStorage.EggTypes).Get(n) end)
    local d = ok and type(e) == "table" and e.DisplayName or n
    st.names[n], st.by_name[d] = d, n
    table.insert(st.options, d)
end
local function eggs()
    local ok, s = pcall(function() return cache():Get() end)
    return ok and type(s) == "table" and type(s.Eggs) == "table" and s.Eggs or {}
end
local function recipe(n)
    local ok, r = pcall(function() return require(ReplicatedStorage.BlenderRecipes).Get(n) end)
    return ok and type(r) == "table" and r or nil
end
local function affordable(n, c)
    local r, e, best = recipe(n), eggs(), math.huge
    if not r then return 0 end
    for _, i in ipairs(r.Ingredients) do
        local have = tonumber(e[i.Type]) or 0
        if c and c.mat == i.Type then have -= math.max(0, tonumber(c.keep) or 0) end
        best = math.min(best, math.floor(math.max(0, have) / math.max(1, i.Amount)))
    end
    return best == math.huge and 0 or best
end
local function waiting_on(c)
    return type(c) == "table" and type(c.mat) == "string" and c.mat ~= ""
end
local function trigger_met(c)
    if not waiting_on(c) then return true end
    return (tonumber(eggs()[c.mat]) or 0) >= math.max(0, tonumber(c.reach) or 0)
end
function st.disp(t)
    local ok, e = pcall(function() return require(ReplicatedStorage.EggTypes).Get(t) end)
    return ok and type(e) == "table" and e.DisplayName or t
end
function st.capped(t)
    local ok, e = pcall(function() return require(ReplicatedStorage.EggTypes).Get(t) end)
    return ok and type(e) == "table" and e.Capacity ~= nil
end
function st.ingredients(n)
    local r, out = recipe(n), {}
    for _, i in ipairs(r and r.Ingredients or {}) do table.insert(out, i.Type) end
    return out
end
local function uses(n, item)
    local r = recipe(n)
    for _, i in ipairs(r and r.Ingredients or {}) do if i.Type == item then return true end end
    return false
end
local function progress()
    local C = cache()
    local s = C:Get("BlenderState")
    if type(s) ~= "table" or not s.Recipe then return nil end
    local r, p, l = recipe(s.Recipe), C:Get("PlaytimeAtLoad"), C:Get("LoadTime")
    if not (r and p and l) then return nil end
    local ran = p + (C:Get("OfflineProgressTime") or 0) + (require(ReplicatedStorage.OsTime)() - l) - s.StartTime
    local total = s.Count * r.Time
    local done = math.floor(math.clamp(ran / total, 0, 1) * s.Count)
    local per = math.max(1, r.AutoCompletePerTicket or 1)
    return { recipe = s.Recipe, count = s.Count, done = done, left = total - ran, ran = ran, time = r.Time,
        cost = math.ceil((s.Count - math.floor(done / per) * per) / per) }
end
local function slot(i)
    local c = B.queue[i]
    if type(c) ~= "table" then return nil, 0, nil end
    return st.by_name[c.recipe], math.max(0, math.floor(tonumber(c.amount) or 0)), c
end
local function coconuts_full()
    local cap = 500
    pcall(function() cap = require(ReplicatedStorage.EggTypes).Get("Coconut").Capacity or 500 end)
    return (tonumber(eggs().Coconut) or 0) >= cap - 50
end
local function coconut_slot()
    for i = 1, #B.queue do
        local n, _, c = slot(i)
        if n and uses(n, "Coconut") and trigger_met(c) and affordable(n, c) > 0 then return i end
    end
    return nil
end
local function start_next(prefer, dry)
    local n_q = #B.queue
    if n_q == 0 then return false end
    local order = {}
    if prefer then table.insert(order, prefer) end
    local from = math.clamp(math.floor(tonumber(B.next) or 1), 1, n_q)
    for k = 0, n_q - 1 do
        local i = (from - 1 + k) % n_q + 1
        local _, _, c = slot(i)
        if waiting_on(c) and trigger_met(c) then table.insert(order, i) end
    end
    for k = 0, n_q - 1 do table.insert(order, (from - 1 + k) % n_q + 1) end
    for _, i in ipairs(order) do
        local n, amt, c = slot(i)
        if n and trigger_met(c) then
            local can = affordable(n, c)
            local count = amt > 0 and math.min(amt, can) or can
            if count >= 1 and dry then return true end
            if count >= 1 then
                local r = call("PlaceOrder", { Recipe = n, Count = count })
                if type(r) == "table" then
                    pcall(function() cache():Set("BlenderState", r) end)
                    B.running = i
                    B.next = i % n_q + 1
                    mark_settings_dirty()
                    return true
                end
            end
        end
    end
    return false
end
local function clock(sec)
    sec = math.max(0, math.floor(sec))
    local h, m = sec // 3600, (sec % 3600) // 60
    return h > 0 and ("%dh %dm"):format(h, m) or ("%dm %ds"):format(m, sec % 60)
end
local function trip(fn)
    if SPROUT.blender_trip then return SPROUT.blender_trip(fn) end
    return false
end
local WAITING = "Waiting to go to the Blender"
task.spawn(function()
    while alive() do
        if not B.on and (UI.current_tab ~= "Blender" or UI.minimized) then
            ui("status", "Off")
            SPROUT.idle(60)
            continue
        end
        local p = progress()
        local e = eggs()
        ui("current", p and ("%s %d/%d \u{00B7} %s left"):format(st.names[p.recipe] or p.recipe, p.done, p.count, clock(p.left)) or "Nothing")
        ui("coconuts", tonumber(e.Coconut) or 0)
        ui("tickets", tonumber(e.Ticket) or 0)
        if not B.on then
            ui("status", "Off")
        elseif p and p.done >= p.count then
            ui("status", "Collecting")
            local went = trip(function()
                call("StopOrder")
                pcall(function() cache():Set("BlenderState", nil) end)
                task.wait(1)
                start_next()
            end)
            if not went then ui("status", WAITING) end
        elseif p then
            local _, _, c = slot(B.running)
            if not (c and st.by_name[c.recipe] == p.recipe) then
                c = nil
                for i = 1, #B.queue do
                    local n, _, ci = slot(i)
                    if n == p.recipe then c = ci break end
                end
            end
            local rush, prefer = false, nil
            if c and c.tickets then
                if coconuts_full() then prefer = coconut_slot() end
                rush = start_next(prefer, true)
            end
            if rush and p.cost > B.max_tickets then
                ui("status", ("Finishing costs %d tickets (max %d)"):format(p.cost, B.max_tickets))
            elseif rush then
                ui("status", ("Finishing with %d tickets"):format(p.cost))
                local went = trip(function()
                    call("SpeedUpOrder")
                    task.wait(1.5)
                    if not progress() then start_next(prefer) end
                end)
                if not went then ui("status", WAITING) end
            else
                local top
                if p.time and p.done < p.count and (p.ran % p.time) < 15 then
                    for i = 1, #B.queue do
                        local n, amt, ci = slot(i)
                        if n == p.recipe and amt == 0 and waiting_on(ci) and trigger_met(ci) and not st.capped(ci.mat)
                            and affordable(n, ci) >= 1 then top = i break end
                    end
                end
                if top then
                    ui("status", "Adding more")
                    local went = trip(function()
                        call("StopOrder")
                        pcall(function() cache():Set("BlenderState", nil) end)
                        task.wait(1.5)
                        start_next(top)
                    end)
                    if not went then ui("status", WAITING) end
                else
                    ui("status", "Blending")
                end
            end
        elseif start_next(nil, true) then
            ui("status", "Going to the Blender")
            if not trip(function() start_next() end) then ui("status", WAITING) end
        else
            ui("status", "Nothing in the queue can be made")
        end
        task.wait(3)
    end
end)
end)()

UI.on_tab("Blender", function()
    local B, st = CONFIG.blender, SPROUT.blend
    local rows = tab_pages.Blender
    local sec = MakeSection(rows, "Blender", 1)
    local g = UI.group(sec, 1)
    MakeToggleRow(g, "Auto Blender", B.on, function(v) B.on = v mark_settings_dirty() end, 1)
    st.ui.current = MakeStatRow(g, "Blending", "Nothing", 3, 0.3)
    st.ui.tickets = MakeStatRow(g, "Tickets", "-", 5)
    MakeBarSlider(sec, "Max Tickets", 1, 1000, B.max_tickets, 1, "", function(v)
        B.max_tickets = v
        mark_settings_dirty()
    end, 2)
    local q = MakeSection(rows, "Craft Queue", 2)
    local list = UI.stack(q, 1, 8)
    local rebuild
    rebuild = function()
        for _, ch in ipairs(list:GetChildren()) do
            if not ch:IsA("UIListLayout") then ch:Destroy() end
        end
        for i, c in ipairs(B.queue) do
            local qg = UI.group(list, i)
            MakeDropdown(qg, "Craft " .. i, st.options, c.recipe or "None", function(v)
                if v ~= c.recipe then c.mat = nil end
                c.recipe = v
                mark_settings_dirty()
                task.defer(rebuild)
            end, 1)
            MakeTextboxRow(qg, "Amount", tostring(c.amount or 0), "0 = as many as you can", function(text)
                c.amount = tonumber((tostring(text):gsub("%D", ""))) or 0
                mark_settings_dirty()
            end, 2)
            local internal = st.by_name[c.recipe]
            if internal then
                local mats, by_disp, shown = { "Nothing" }, {}, "Nothing"
                for _, t in ipairs(st.ingredients(internal)) do
                    local d = st.disp(t)
                    table.insert(mats, d)
                    by_disp[d] = t
                    if c.mat == t then shown = d end
                end
                MakeDropdown(qg, "Wait For", mats, shown, function(v)
                    c.mat = by_disp[v]
                    mark_settings_dirty()
                    task.defer(rebuild)
                end, 3)
                if type(c.mat) == "string" and c.mat ~= "" then
                    MakeTextboxRow(qg, "When It Reaches", tostring(c.reach or 0), "e.g. 100000", function(text)
                        c.reach = tonumber((tostring(text):gsub("%D", ""))) or 0
                        mark_settings_dirty()
                    end, 4)
                    MakeTextboxRow(qg, "Always Keep", tostring(c.keep or 0), "e.g. 50000", function(text)
                        c.keep = tonumber((tostring(text):gsub("%D", ""))) or 0
                        mark_settings_dirty()
                    end, 5)
                end
            end
            MakeToggleRow(qg, "Finish With Tickets", c.tickets == true, function(v)
                c.tickets = v
                mark_settings_dirty()
            end, 6)
            local bar = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 38), LayoutOrder = 7 }, qg)
            local rm = UI.outline(bar, "Remove", 1, function()
                table.remove(B.queue, i)
                if B.running == i then B.running = 0 elseif B.running > i then B.running -= 1 end
                if B.next > i then B.next -= 1 end
                mark_settings_dirty()
                task.defer(rebuild)
            end)
            rm.AnchorPoint = Vector2.new(1, 0.5)
            rm.Position = UDim2.new(1, -UI.ROW_PAD, 0.5, 0)
        end
    end
    rebuild()
    UI.button(q, "Add Craft", 2, function()
        table.insert(B.queue, { recipe = "None", amount = 0, tickets = false })
        mark_settings_dirty()
        rebuild()
    end)
end)

UI.on_tab("Planters", function()
    local P = CONFIG.planters

    local general = UI.group(MakeSection(planter_rows, "Planters", 1), 1)
    MakeToggleRow(general, "Auto Planters", P.auto, function(state)
        P.auto = state
        mark_settings_dirty()
    end, 1)
    planter_ui.harvested = MakeStatRow(general, "Planters harvested", "0", 2, 0.45)
    planter_ui.slots = {
        MakeStatRow(general, "Planter 1", "-", 3, 0.3),
        MakeStatRow(general, "Planter 2", "-", 4, 0.3),
        MakeStatRow(general, "Planter 3", "-", 5, 0.3),
    }

    local nectar = MakeSection(planter_rows, "Nectar", 2)
    MakeToggleRow(nectar, "Don't Harvest Smoking", P.dont_harvest_smoking, function(state)
        P.dont_harvest_smoking = state
        mark_settings_dirty()
    end, 2)
    MakeToggleRow(nectar, "Ignore Field Degradation", P.ignore_degradation, function(state)
        P.ignore_degradation = state
        mark_settings_dirty()
    end, 3)

    local priority_setters = {}
    local set_preset_dropdown
    local applying_preset = false
    set_preset_dropdown = MakeDropdown(nectar, "Preset", { "Red", "Blue", "White", "Custom" }, P.preset, function(v)
        P.preset = v
        local preset = NECTAR_PRESETS[v]
        if preset then
            applying_preset = true
            for n, prio in pairs(preset) do
                P.nectars[n].priority = prio
                if priority_setters[n] then priority_setters[n](prio, false) end
            end
            applying_preset = false
        end
        mark_settings_dirty()
    end, 4)

    MakeDropdown(nectar, "Allowed Planters", PLANTER_OPTIONS, P.allowed_planters, function()
        mark_settings_dirty()
    end, 5, true)
    MakeDropdown(nectar, "Allowed Fields", FIELD_OPTIONS, P.allowed_fields, function()
        mark_settings_dirty()
    end, 6, true)

    local g = UI.group(nectar, 7)
    MakeToggleRow(g, "Harvest At Percentage", P.harvest_at_percent, function(state)
        P.harvest_at_percent = state
        mark_settings_dirty()
    end, 1)
    MakeBarSlider(g, "Harvest At", 1, 100, P.harvest_at, 1, "%", function(v)
        P.harvest_at = v
        mark_settings_dirty()
    end, 2)
    g = UI.group(nectar, 9)
    MakeToggleRow(g, "Harvest After Time", P.harvest_after_time, function(state)
        P.harvest_after_time = state
        mark_settings_dirty()
    end, 1)
    MakeBarSlider(g, "Time To Harvest (hours)", 0.5, 16, P.harvest_hours, 0.5, "", function(v)
        P.harvest_hours = v
        mark_settings_dirty()
    end, 2)
    g = UI.group(nectar, 10)
    for i, opt in ipairs({ { "Auto Monthly Rewards", "on" }, { "Swirled Wax", "swirled" }, { "Caustic Wax", "caustic" },
        { "Super Smoothie (Plenty in Bamboo)", "smoothie" } }) do
        MakeToggleRow(g, opt[1], P.monthly[opt[2]], function(state)
            P.monthly[opt[2]] = state
            mark_settings_dirty()
        end, i)
    end

    local priorities = MakeSection(planter_rows, "Nectar Priority", 3)
    for i, n in ipairs(NECTAR_ORDER) do
        local cfg = P.nectars[n]
        local base = 0
        local ng = UI.group(priorities, i)
        MakeToggleRow(ng, "Farm " .. n .. " Nectar", cfg.farm, function(state)
            cfg.farm = state
            mark_settings_dirty()
        end, base + 1)
        priority_setters[n] = MakeBarSlider(ng, "Priority", 1, 5, cfg.priority, 1, "", function(v)
            cfg.priority = v
            if not applying_preset and P.preset ~= "Custom" then
                P.preset = "Custom"
                set_preset_dropdown("Custom")
            end
            mark_settings_dirty()
        end, base + 2)
        MakeBarSlider(ng, "Minimum (hours)", 0, 24, cfg.min_hours, 1, "", function(v)
            cfg.min_hours = v
            mark_settings_dirty()
        end, base + 3)
    end
    MakeLabelRow(priorities, "Priority 1 is more important", 100)
end)

UI.on_tab("Dispensers", function()
for i, d in ipairs(DISPENSERS) do
    local label, toy = d[1], d[2]
    MakeToggleRow(dispenser_rows, label, CONFIG.dispensers[toy], function(state)
        CONFIG.dispensers[toy] = state
        mark_settings_dirty()
    end, i)
end
end)

do
    local D = CONFIG.debug
    local Lighting = game:GetService("Lighting")
    local EFFECT = { ParticleEmitter = true, Trail = true, Beam = true, Fire = true, Smoke = true, Sparkles = true }

    local function hide_one(inst, store)
        if store[inst] ~= nil then return end
        if EFFECT[inst.ClassName] then
            store[inst] = inst.Enabled
            inst.Enabled = false
        elseif inst:IsA("BasePart") or inst:IsA("Decal") then
            store[inst] = inst.LocalTransparencyModifier
            inst.LocalTransparencyModifier = 1
        end
    end

    local function restore_all(store)
        for inst, v in pairs(store) do
            if inst.Parent then
                pcall(function()
                    if EFFECT[inst.ClassName] then inst.Enabled = v else inst.LocalTransparencyModifier = v end
                end)
            end
        end
        table.clear(store)
    end

    local function make_hider(get_roots, filter)
        local h = { store = {}, conns = {}, on_ = false }
        local function try(inst)
            if h.on_ and inst.Parent and filter(inst) then hide_one(inst, h.store) end
        end
        function h.set(on)
            if on == h.on_ then return end
            h.on_ = on
            if on then
                for _, root in ipairs(get_roots()) do
                    for _, d in ipairs(root:GetDescendants()) do try(d) end
                    table.insert(h.conns, track(root.DescendantAdded:Connect(function(d) task.defer(try, d) end)))
                end
            else
                for _, c in ipairs(h.conns) do c:Disconnect() end
                table.clear(h.conns)
                restore_all(h.store)
            end
        end
        return h
    end

    local function roots(...)
        local list = {}
        for _, r in ipairs({ ... }) do if r then table.insert(list, r) end end
        return list
    end
    local function visual(inst) return inst:IsA("BasePart") or inst:IsA("Decal") end
    local function visual_or_effect(inst) return visual(inst) or EFFECT[inst.ClassName] ~= nil end

    local happenings = workspace:FindFirstChild("Happenings")
    local hiders = {
        hide_tokens = make_hider(function() return roots(workspace:FindFirstChild("Collectibles")) end, visual),
        hide_particles = make_hider(function() return { workspace } end, function(inst)
            return EFFECT[inst.ClassName] ~= nil
        end),
        hide_duped = make_hider(function() return roots(workspace.CurrentCamera and workspace.CurrentCamera:FindFirstChild("Collectibles")) end, visual),
        hide_blooms = make_hider(function()
            return roots(happenings and happenings:FindFirstChild("PoppablePlants"), happenings and happenings:FindFirstChild("BrickBlooms"))
        end, visual_or_effect),
        hide_marks = make_hider(function() return roots(workspace:FindFirstChild("Particles")) end, function(inst)
            if not visual_or_effect(inst) then return false end
            local a = inst
            while a and a ~= workspace and a.Name ~= "Particles" do
                if a.Name:lower():find("mark", 1, true) then return true end
                a = a.Parent
            end
            return false
        end),
        hide_bees = make_hider(function() return roots(workspace:FindFirstChild("Bees")) end, visual_or_effect),
        hide_flowers = make_hider(function() return roots(workspace:FindFirstChild("Flowers")) end, visual),
    }

    local precise_store = {}
    task.spawn(function()
        local ok, mod = pcall(function() return require(ReplicatedStorage.LocalFX.LocalTargetPracticeBeam) end)
        while alive() do
            if D.hide_precise and UI.visual_live and not D.disable_3d and ok and type(mod) == "table" then
                task.wait(0.25)
                local touch = rawget(mod, "__vbhgr_touch") or mod.Touch
                local got, targets = pcall(debug.getupvalue, touch, 1)
                if got and type(targets) == "table" then
                    for _, t in pairs(targets) do
                        if type(t) == "table" then
                            for _, part in ipairs({ t.BeamPart, t.Disk and t.Disk.Part }) do
                                if typeof(part) == "Instance" and part.Parent then
                                    hide_one(part, precise_store)
                                    for _, d in ipairs(part:GetDescendants()) do
                                        if visual_or_effect(d) then hide_one(d, precise_store) end
                                    end
                                end
                            end
                        end
                    end
                end
            else
                if next(precise_store) then restore_all(precise_store) end
                SPROUT.idle(60)
            end
        end
    end)

    local players_store, players_conns = {}, {}
    local function set_hide_players(on)
        for _, c in ipairs(players_conns) do c:Disconnect() end
        table.clear(players_conns)
        restore_all(players_store)
        if not on then return end
        local function hide_char(c)
            for _, d in ipairs(c:GetDescendants()) do if visual_or_effect(d) then hide_one(d, players_store) end end
            table.insert(players_conns, track(c.DescendantAdded:Connect(function(d)
                task.defer(function() if D.hide_players and visual_or_effect(d) then hide_one(d, players_store) end end)
            end)))
        end
        local function watch(p)
            if p == local_player then return end
            if p.Character then hide_char(p.Character) end
            table.insert(players_conns, track(p.CharacterAdded:Connect(hide_char)))
        end
        for _, p in ipairs(Players:GetPlayers()) do watch(p) end
        table.insert(players_conns, track(Players.PlayerAdded:Connect(watch)))
    end

    local ui_store, ui_conn = {}, nil
    local function set_hide_ui(on)
        if ui_conn then ui_conn:Disconnect(); ui_conn = nil end
        local pg = local_player:FindFirstChild("PlayerGui")
        if on and pg then
            local function hide(g)
                if g:IsA("ScreenGui") and g ~= gui and ui_store[g] == nil then
                    ui_store[g] = g.Enabled
                    g.Enabled = false
                end
            end
            for _, g in ipairs(pg:GetChildren()) do hide(g) end
            ui_conn = track(pg.ChildAdded:Connect(function(g) task.defer(hide, g) end))
        else
            for g, was in pairs(ui_store) do if g.Parent then g.Enabled = was end end
            table.clear(ui_store)
        end
    end

    local destroy_conns = { balloons = {}, textures = {}, decorations = {} }
    local function clear_conns(list) for _, c in ipairs(list) do c:Disconnect() end table.clear(list) end
    local function set_destroy_balloons(on)
        clear_conns(destroy_conns.balloons)
        local balloons = workspace:FindFirstChild("Balloons")
        if not on or not balloons or SPROUT.blue() then return end
        for _, folder in ipairs(balloons:GetChildren()) do
            folder:ClearAllChildren()
            table.insert(destroy_conns.balloons, track(folder.ChildAdded:Connect(function(c) task.defer(function() c:Destroy() end) end)))
        end
    end
    local function texture_ok_to_destroy(inst)
        if not inst:IsA("Decal") then return false end
        local gates = workspace:FindFirstChild("Gates")
        if gates and inst:IsDescendantOf(gates) then return false end
        local coll = workspace:FindFirstChild("Collectibles")
        return not (coll and inst:IsDescendantOf(coll)) and not (workspace.CurrentCamera and inst:IsDescendantOf(workspace.CurrentCamera))
    end
    local function set_destroy_textures(on)
        clear_conns(destroy_conns.textures)
        if not on then return end
        for _, d in ipairs(workspace:GetDescendants()) do
            if texture_ok_to_destroy(d) then d:Destroy() end
        end
        table.insert(destroy_conns.textures, track(workspace.DescendantAdded:Connect(function(d)
            task.defer(function() if d.Parent and texture_ok_to_destroy(d) then d:Destroy() end end)
        end)))
    end
    local function stump_field()
        local zones = workspace:FindFirstChild("FlowerZones")
        return zones and zones:FindFirstChild("Stump Field")
    end
    local function is_stump_platform(part, stump, z)
        if not part:IsA("Part") or part.Shape ~= Enum.PartType.Cylinder or not part:IsDescendantOf(stump) then return false end
        local axis = part.CFrame.RightVector
        if math.abs(axis.Y) < 0.9 then return false end
        local top = part.Position.Y + part.Size.X / 2
        local rel = z.CFrame:PointToObjectSpace(part.Position)
        return top > z.Position.Y - 4 and top < z.Position.Y + 1
            and math.abs(rel.X) < z.Size.X / 2 and math.abs(rel.Z) < z.Size.Z / 2
    end
    local function holds_up_field(part)
        local deco = workspace:FindFirstChild("Decorations")
        local stump = deco and deco:FindFirstChild("Stump")
        local z = stump_field()
        if not stump or not z or not part:IsDescendantOf(stump) then return false end
        if is_stump_platform(part, stump, z) then return true end
        for _, p in ipairs(stump:GetDescendants()) do
            if p:IsA("BasePart") and is_stump_platform(p, stump, z) then return false end
        end
        local pos, size = part.Position, part.Size
        local top = pos.Y + math.max(size.X, size.Y, size.Z) / 2
        local reach = math.max(size.X, size.Z) / 2
        local rel = z.CFrame:PointToObjectSpace(pos)
        return math.abs(rel.X) < z.Size.X / 2 + reach and math.abs(rel.Z) < z.Size.Z / 2 + reach
            and top > z.Position.Y - 10 and pos.Y < z.Position.Y + 2
    end
    local function strip_decoration(inst)
        for _, d in ipairs(inst:GetDescendants()) do
            if d:IsA("BasePart") and not holds_up_field(d) then d:Destroy() end
        end
        if inst:IsA("BasePart") and not holds_up_field(inst) then inst:Destroy() end
    end
    local DECO_FOLDERS = { { "Decorations" }, { "FieldDecos" }, { "Map", "Fences" } }
    local function set_destroy_decorations(on)
        clear_conns(destroy_conns.decorations)
        destroy_conns.deco_gen = (destroy_conns.deco_gen or 0) + 1
        if not on then return end
        local gen = destroy_conns.deco_gen
        for _, path in ipairs(DECO_FOLDERS) do
            task.spawn(function()
                local deco = workspace
                for _, name in ipairs(path) do
                    deco = deco and deco:WaitForChild(name, 120)
                end
                if not deco or gen ~= destroy_conns.deco_gen or not alive() then return end
                for _, c in ipairs(deco:GetChildren()) do strip_decoration(c) end
                table.insert(destroy_conns.decorations, track(deco.DescendantAdded:Connect(function(d)
                    task.defer(function()
                        if d.Parent and d:IsA("BasePart") and not holds_up_field(d) then d:Destroy() end
                    end)
                end)))
                for _, wait_s in ipairs({ 3, 10 }) do
                    task.wait(wait_s)
                    if gen ~= destroy_conns.deco_gen or not alive() then return end
                    for _, c in ipairs(deco:GetChildren()) do strip_decoration(c) end
                end
            end)
        end
    end

    local black = new("Frame", {
        Name = "BlackScreen", Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(0, -60),
        BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 0, Visible = false,
    }, gui)
    black.Size = UDim2.new(1, 0, 1, 120)
    local function set_disable_3d(on)
        on = on or SPROUT.ext_no3d == true
        pcall(function() RunService:Set3dRenderingEnabled(not on) end)
        if not on then black.Visible = false return end
        task.spawn(function()
            local t0 = os.clock()
            while alive() and os.clock() - t0 < 60 do
                local ok, vis = pcall(function() return require(game:GetService("ReplicatedFirst").LoadingGui).VISIBLE end)
                if not ok or not vis then break end
                task.wait(0.05)
            end
            if alive() and (D.disable_3d or SPROUT.ext_no3d) then black.Visible = true end
        end)
    end
    SPROUT.set_ext_no3d = function(off)
        off = off == true
        if SPROUT.ext_no3d == off then return end
        SPROUT.ext_no3d = off
        set_disable_3d(D.disable_3d == true)
    end
    if SPROUT.apply_alt then pcall(SPROUT.apply_alt) end
    if D.disable_3d then set_disable_3d(true) end

    local lag_store = nil
    local function set_anti_lag(on)
        if on and not lag_store then
            lag_store = { lighting = {}, effects = {}, terrain = {} }
            lag_store.lighting.GlobalShadows = Lighting.GlobalShadows
            Lighting.GlobalShadows = false
            for _, e in ipairs(Lighting:GetDescendants()) do
                if e:IsA("PostEffect") then
                    lag_store.effects[e] = e.Enabled
                    e.Enabled = false
                end
            end
            local terrain = workspace:FindFirstChildOfClass("Terrain")
            if terrain then
                for _, prop in ipairs({ "Decoration", "WaterWaveSize", "WaterReflectance", "WaterWaveSpeed" }) do
                    pcall(function() lag_store.terrain[prop] = terrain[prop] end)
                end
                pcall(function() terrain.Decoration = false end)
                pcall(function() terrain.WaterWaveSize = 0 end)
                pcall(function() terrain.WaterReflectance = 0 end)
                pcall(function() terrain.WaterWaveSpeed = 0 end)
            end
            pcall(function()
                local ugs = UserSettings():GetService("UserGameSettings")
                if ugs.SavedQualityLevel ~= Enum.SavedQualitySetting.QualityLevel1 then
                    write_json("vbhgr_saved_quality.json", { level = ugs.SavedQualityLevel.Name })
                    ugs.SavedQualityLevel = Enum.SavedQualitySetting.QualityLevel1
                end
            end)
        elseif not on and lag_store then
            Lighting.GlobalShadows = lag_store.lighting.GlobalShadows
            for e, was in pairs(lag_store.effects) do if e.Parent then e.Enabled = was end end
            local terrain = workspace:FindFirstChildOfClass("Terrain")
            if terrain then
                for prop, v in pairs(lag_store.terrain) do pcall(function() terrain[prop] = v end) end
            end
            pcall(function()
                local saved = read_json("vbhgr_saved_quality.json")
                local item = type(saved) == "table" and type(saved.level) == "string" and Enum.SavedQualitySetting[saved.level]
                if item then UserSettings():GetService("UserGameSettings").SavedQualityLevel = item end
                if delfile then delfile("vbhgr_saved_quality.json") end
            end)
            lag_store = nil
        end
    end

    UI.VISUAL_KEYS = { hide_tokens = true, hide_particles = true, hide_duped = true, hide_blooms = true, hide_marks = true,
        hide_bees = true, hide_flowers = true, hide_players = true, destroy_balloons = true, destroy_textures = true, anti_lag = true }
    UI.DEFER_KEYS = { hide_tokens = true, hide_particles = true, hide_duped = true, hide_blooms = true, hide_marks = true,
        hide_bees = true, hide_flowers = true, hide_players = true, destroy_balloons = true, destroy_textures = true,
        destroy_decorations = true }
    local function apply(key, on)
        local ok, err = pcall(function()
            if key:sub(1, 8) == "destroy_" and isfile and isfile("vbhgr_nodestroy_" .. user_id .. ".flag") then on = false end
            if on and D.disable_3d and UI.VISUAL_KEYS[key] then return end
            if hiders[key] then
                hiders[key].set(on)
            elseif key == "hide_players" then set_hide_players(on)
            elseif key == "hide_ui" then set_hide_ui(on)
            elseif key == "destroy_balloons" then set_destroy_balloons(on)
            elseif key == "destroy_textures" then set_destroy_textures(on)
            elseif key == "destroy_decorations" then set_destroy_decorations(on)
            elseif key == "disable_3d" then
                set_disable_3d(on)
                if not on then
                    for k in pairs(UI.VISUAL_KEYS) do
                        if D[k] and (UI.visual_live or not UI.DEFER_KEYS[k]) then apply(k, true) end
                    end
                end
            elseif key == "anti_lag" then set_anti_lag(on)
            end
        end)
        if not ok  then end
    end

    local DEBUG_ROWS = {
        { "Hide Tokens", "hide_tokens" },
        { "Hide Particles", "hide_particles" },
        { "Hide Precise Targets", "hide_precise" },
        { "Hide Duped Tokens", "hide_duped" },
        { "Hide Blooms", "hide_blooms" },
        { "Hide Marks", "hide_marks" },
        { "Hide Bees", "hide_bees" },
        { "Hide Flowers", "hide_flowers" },
        { "Destroy Balloons", "destroy_balloons" },
        { "Destroy Textures", "destroy_textures" },
        { "Destroy Decorations", "destroy_decorations" },
        { "Disable 3D Rendering", "disable_3d" },
        { "Hide Other Players", "hide_players" },
        { "Hide BSS UI", "hide_ui" },
        { "Anti Lag", "anti_lag" },
    }
    UI.on_tab("Debug", function()
        UI.debug_building = true
        for i, row in ipairs(DEBUG_ROWS) do
            local key = row[2]
            MakeToggleRow(debug_rows, row[1], D[key], function(state)
                D[key] = state
                if not UI.debug_building then apply(key, state) end
                mark_settings_dirty()
            end, i)
        end
        UI.debug_building = false
    end)
    task.spawn(function()
        local lp = local_player
        if not lp.Character then pcall(function() lp.CharacterAdded:Wait() end) end
        task.wait(2)
        local t0 = os.clock()
        while alive() and os.clock() - t0 < 60 do
            local ok, vis = pcall(function() return require(game:GetService("ReplicatedFirst").LoadingGui).VISIBLE end)
            if not ok or not vis then break end
            task.wait(0.5)
        end
        if not alive() then return end
        for _, row in ipairs(DEBUG_ROWS) do
            if D[row[2]] and not UI.DEFER_KEYS[row[2]] then apply(row[2], true) end
        end
        while alive() and not (SPROUT.staying and SPROUT.staying()) do
            local any = false
            for k in pairs(UI.DEFER_KEYS) do if D[k] then any = true break end end
            if any then task.wait(0.25) else SPROUT.idle(60) end
        end
        if not alive() then return end
        UI.visual_live = true
        SPROUT.poke()
        for _, row in ipairs(DEBUG_ROWS) do
            if D[row[2]] and UI.DEFER_KEYS[row[2]] then apply(row[2], true) end
        end
    end)

    gui.Destroying:Connect(function()
        for key in pairs(hiders) do pcall(hiders[key].set, false) end
        restore_all(precise_store)
        pcall(set_hide_players, false)
        pcall(set_hide_ui, false)
        pcall(set_anti_lag, false)
        pcall(function() RunService:Set3dRenderingEnabled(true) end)
    end)
end

task.spawn(function()
    local last_heartbeat_save = os.clock()
    while alive() do
        local elapsed = get_session_elapsed()
        set_session_time(format_hms(elapsed))
        if SPROUT.session_time_label then pcall(SPROUT.session_time_label, format_hms(elapsed)) end
        if SPROUT.per_hr_label then pcall(SPROUT.per_hr_label, elapsed >= 1 and string.format("%.1f", SPROUT.farmed / (elapsed / 3600)) or "0.0") end
        if SPROUT.tokens_hr_label then pcall(SPROUT.tokens_hr_label, elapsed >= 1 and string.format("%.1f", SPROUT.tokens / (elapsed / 3600)) or "0.0") end
        local hrs = elapsed / 3600
        set_stingers_per_hr(elapsed >= 1 and string.format("%.1f", session_stingers / hrs) or "0.0")
        pcall(UI.refresh_status)

        if settings_dirty or (XS.script_enabled and os.clock() - last_heartbeat_save >= 15) then
            settings_dirty = false
            last_heartbeat_save = os.clock()
            save_settings_now()
        end
        task.wait(1)
    end
end)

task.wait()

get_char = function()
    local c = local_player.Character
    if not c then return nil end
    local r = c:FindFirstChild("HumanoidRootPart")
    local h = c:FindFirstChildOfClass("Humanoid")
    if not r or not h or h.Health <= 0 then return nil end
    return c, r, h
end

local walkspeed_conn = nil
local base_walkspeed = nil

local function watch_walkspeed(h)
    if walkspeed_conn then walkspeed_conn:Disconnect() end
    walkspeed_conn = track(h:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
        if CONFIG.walkspeed_enabled and alive() and h.WalkSpeed < CONFIG.walk_speed then
            h.WalkSpeed = CONFIG.walk_speed
        end
    end))
end

refresh_walkspeed = function()
    local c = local_player.Character
    local h = c and c:FindFirstChildOfClass("Humanoid")
    if not h then return end
    if CONFIG.walkspeed_enabled then
        if h.WalkSpeed < CONFIG.walk_speed then h.WalkSpeed = CONFIG.walk_speed end
        watch_walkspeed(h)
    else
        if walkspeed_conn then
            walkspeed_conn:Disconnect()
            walkspeed_conn = nil
            if base_walkspeed then h.WalkSpeed = base_walkspeed end
        end
    end
end

local function on_character(c)
    local h = c:WaitForChild("Humanoid", 10)
    if not h or not alive() then return end
    base_walkspeed = h.WalkSpeed
    refresh_walkspeed()
end
track(local_player.CharacterAdded:Connect(on_character))
if local_player.Character then task.spawn(on_character, local_player.Character) end

do
    local tracked = setmetatable({}, { __mode = "k" })
    local add_conn
    local function weigh(bp)
        if not bp:IsA("BasePart") then return end
        if not tracked[bp] and bp.CustomPhysicalProperties ~= nil then return end
        local k = math.clamp(tonumber(CONFIG.slide_mass) or 1, 1, 5)
        if CONFIG.anti_slide and k > 1 then
            local d = PhysicalProperties.new(bp.Material)
            bp.CustomPhysicalProperties = PhysicalProperties.new(d.Density * k, d.Friction, d.Elasticity, d.FrictionWeight, d.ElasticityWeight)
            tracked[bp] = true
        elseif tracked[bp] then
            bp.CustomPhysicalProperties = nil
            tracked[bp] = nil
        end
    end
    SPROUT.apply_mass = function()
        local c = local_player.Character
        if not c then return end
        for _, bp in ipairs(c:GetDescendants()) do pcall(weigh, bp) end
        if add_conn then add_conn:Disconnect() end
        add_conn = track(c.DescendantAdded:Connect(function(d) pcall(weigh, d) end))
    end
    track(local_player.CharacterAdded:Connect(function(c)
        c:WaitForChild("HumanoidRootPart", 10)
        task.wait(0.5)
        if alive() then pcall(SPROUT.apply_mass) end
    end))
    if local_player.Character then task.spawn(pcall, SPROUT.apply_mass) end
    gui.Destroying:Connect(function()
        if add_conn then add_conn:Disconnect() end
        for bp in pairs(tracked) do pcall(function() bp.CustomPhysicalProperties = nil end) end
    end)
end

do
    local want, at, bound = Vector3.zero, 0, false
    local bind_name = "VBHMoveHold"
    pcall(function() RunService:UnbindFromRenderStep(bind_name) end)
    local function step()
        if os.clock() - at > 0.25 then
            bound = false
            pcall(function() RunService:UnbindFromRenderStep(bind_name) end)
            return
        end
        local c = local_player.Character
        local h = c and c:FindFirstChildOfClass("Humanoid")
        if h then h:Move(want, false) end
    end
    SPROUT.note_move = function(dir)
        want, at = dir or Vector3.zero, os.clock()
        if not bound and alive() then
            bound = true
            RunService:BindToRenderStep(bind_name, Enum.RenderPriority.Character.Value + 1, step)
        end
    end
    gui.Destroying:Connect(function() pcall(function() RunService:UnbindFromRenderStep(bind_name) end) end)
end

do
    track(local_player.Idled:Connect(function()
        pcall(function()
            local vu = game:GetService("VirtualUser")
            vu:CaptureController()
            vu:ClickButton2(Vector2.new())
        end)
    end))
end

local function move_speed(h)
    if CONFIG.walkspeed_enabled then
        if h.WalkSpeed < CONFIG.walk_speed then h.WalkSpeed = CONFIG.walk_speed end
        return math.max(h.WalkSpeed, CONFIG.walk_speed)
    end
    return h.WalkSpeed
end

local flat = LPH_NO_VIRTUALIZE(function(v)
    return Vector3.new(v.X, 0, v.Z)
end)

local flat_dist = LPH_NO_VIRTUALIZE(function(a, b)
    local dx, dz = a.X - b.X, a.Z - b.Z
    return math.sqrt(dx * dx + dz * dz)
end)

task.wait()

local move_generation = 0

local function body_parts(c)
    local parts = {}
    for _, p in ipairs(c:GetDescendants()) do
        if p:IsA("BasePart") then table.insert(parts, p) end
    end
    return parts
end

local noclip_step = LPH_NO_VIRTUALIZE(function(parts, cache)
    for _, p in ipairs(parts) do
        if p.CanCollide then
            if cache[p] == nil then cache[p] = true end
            p.CanCollide = false
        end
    end
end)

local function restore_collision(cache)
    if not next(cache) then return end
    local function now_restore()
        for p, was in pairs(cache) do
            if p.Parent then p.CanCollide = was end
        end
    end
    local c = local_player.Character
    local r = c and c:FindFirstChild("HumanoidRootPart")
    if not r then now_restore() return end
    local params = OverlapParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { c, workspace.Terrain }
    params.RespectCanCollide = true
    local function stuck()
        local ok, hits = pcall(workspace.GetPartBoundsInBox, workspace, r.CFrame * CFrame.new(0, 0.5, 0), Vector3.new(2.5, 4, 2.5), params)
        return ok and #hits > 0
    end
    if not stuck() then now_restore() return end
    local gen, t0 = move_generation, os.clock()
    task.spawn(function()
        while r.Parent and os.clock() - t0 < 8 and move_generation == gen and stuck() do
            for p in pairs(cache) do
                if p.Parent and p.CanCollide then p.CanCollide = false end
            end
            RunService.Heartbeat:Wait()
        end
        now_restore()
    end)
end

local move_cancel_gen = nil

SPROUT.CAVE_SAFE_Y = 130
SPROUT.crosses_cave = function(a, b)
    local function in_box(p) return math.abs(p.X + 58) < 24 and math.abs(p.Z + 147) < 60 end
    if in_box(a) or in_box(b) then return false end
    for i = 1, 39 do
        local p = a:Lerp(b, i / 40)
        if in_box(p) and p.Y > 40 and p.Y < SPROUT.CAVE_SAFE_Y - 15 then return true end
    end
    return false
end

local function tween_to_position(target_pos, run_when_stopped)
    local c, r, h = get_char()
    if not r then return false end

    if SPROUT.crosses_cave(r.Position, target_pos) then
        local y = SPROUT.CAVE_SAFE_Y
        if not tween_to_position(Vector3.new(r.Position.X, y, r.Position.Z), run_when_stopped) then return false end
        if not tween_to_position(Vector3.new(target_pos.X, y, target_pos.Z), run_when_stopped) then return false end
        return tween_to_position(target_pos, run_when_stopped)
    end

    move_generation += 1
    local my_gen = move_generation
    local speed = CONFIG.tween_speed * BASE_DIVISOR
    local deadline = os.clock() + (target_pos - r.Position).Magnitude / speed * 2 + 5

    h.PlatformStand = true
    h.AutoRotate = false

    local start_dir = target_pos - r.Position
    local velocity = start_dir.Magnitude > 0.01 and start_dir.Unit * speed or Vector3.zero
    local cache = {}
    local parts = body_parts(c)
    local result = nil

    local function finish(arrived)
        if h.Parent then
            h.PlatformStand = false
            h.AutoRotate = true
        end
        if r.Parent then
            r.AssemblyLinearVelocity = Vector3.zero
            r.AssemblyAngularVelocity = Vector3.zero
        end
        restore_collision(cache)
        result = arrived
    end

    local conn
    conn = track(RunService.Heartbeat:Connect(LPH_NO_VIRTUALIZE(function(dt)
        if my_gen ~= move_generation then
            conn:Disconnect()
            result = false
            return
        end
        if not alive() or (not XS.script_enabled and not run_when_stopped) or not r.Parent or h.Health <= 0 or move_cancel_gen == my_gen
            or local_player.Character ~= c or os.clock() > deadline then
            conn:Disconnect()
            finish(false)
            return
        end

        noclip_step(parts, cache)

        local to_target = target_pos - r.Position
        local dist = to_target.Magnitude
        if dist < CONFIG.arrive_threshold then
            conn:Disconnect()
            r.CFrame = CFrame.new(target_pos) * r.CFrame.Rotation
            finish(true)
            return
        end

        velocity = velocity:Lerp(to_target.Unit * speed, CONFIG.velocity_lerp_alpha)
        local step = velocity * dt
        if step.Magnitude > dist then step = to_target end

        local new_pos = r.Position + step
        local face = flat(to_target)
        r.CFrame = face.Magnitude > 0.1 and CFrame.lookAt(new_pos, new_pos + face) or (CFrame.new(new_pos) * r.CFrame.Rotation)
        r.AssemblyLinearVelocity = Vector3.zero
    end)))

    while result == nil do task.wait() end
    return result
end

local function cancel_move()
    move_cancel_gen = move_generation
end

task.wait()

local function hive_owner(hive)
    local owner = hive:FindFirstChild("Owner")
    return owner, owner and owner.Value
end

local function find_own_hive()
    for i = 1, 6 do
        local hive = honeycombs:FindFirstChild("Hive" .. i)
        if hive then
            local _, owner = hive_owner(hive)
            if owner == local_player then return hive end
        end
    end
    return nil
end

local function hive_is_unclaimed(hive)
    local owner_val, owner = hive_owner(hive)
    return owner_val ~= nil and owner == nil
end

local function hive_circle(hive)
    local platform_ref = hive:FindFirstChild("Platform")
    local platform = platform_ref and platform_ref.Value
    return platform and platform:FindFirstChild("Circle")
end

local function claim_hive()
    local tried = {}
    for _ = 1, 3 do
        local _, r = get_char()
        if not r then return nil end

        local best, best_i, best_circle, best_dist = nil, nil, nil, math.huge
        for i = 1, 6 do
            local hive = honeycombs:FindFirstChild("Hive" .. i)
            local circle = hive and not tried[hive] and hive_is_unclaimed(hive) and hive_circle(hive)
            if circle then
                local d = (circle.Position - r.Position).Magnitude
                if d < best_dist then best, best_i, best_circle, best_dist = hive, i, circle, d end
            end
        end
        if not best then return nil end
        tried[best] = true

        local dash_done, arrived = false, false
        task.spawn(function()
            arrived = tween_to_position(best_circle.Position + Vector3.new(0, CONFIG.claim_height, 0)) == true
            dash_done = true
        end)
        while alive() and XS.script_enabled and not dash_done and hive_is_unclaimed(best) do task.wait() end
        if not dash_done then cancel_move() end
        if not alive() or not XS.script_enabled then return nil end

        if arrived then
            local give_up_at = os.clock() + 3
            while alive() and XS.script_enabled and hive_is_unclaimed(best) and os.clock() < give_up_at do
                pcall(function() claim_hive_remote:FireServer(best_i) end)
                task.wait(0.1)
            end
        end

        local _, owner = hive_owner(best)
        if owner == local_player then return best.Name end
        if not alive() or not XS.script_enabled then return nil end
    end
    return nil
end

task.wait()

local function get_mob_level(model)
    local lvl = model.Name:match("[Ll][Vv][Ll]%.?%s*(%d+)")
    if lvl then return tonumber(lvl) end
    for _, attr in ipairs({ "Level", "Lvl", "MonsterLevel", "MobLevel" }) do
        local v = model:GetAttribute(attr)
        if type(v) == "number" then return v end
    end
    return nil
end

local function bee_entry(inst)
    if not inst:IsA("Model") or not inst.Name:lower():find(CONFIG.mob_name, 1, true) then return nil end
    local h = inst:FindFirstChildOfClass("Humanoid")
    local r = inst:FindFirstChild("HumanoidRootPart") or inst.PrimaryPart
    if not h or h.Health <= 0 or not r then return nil end
    return {
        model = inst,
        hum = h,
        root = r,
        gifted = inst.Name:lower():find("gifted", 1, true) ~= nil,
        level = get_mob_level(inst),
    }
end

local function find_vicious_bees()
    local found = {}
    local monsters = workspace:FindFirstChild("Monsters")
    local list = monsters and monsters:GetChildren() or workspace:GetDescendants()
    for _, inst in ipairs(list) do
        local entry = bee_entry(inst)
        if entry then table.insert(found, entry) end
    end
    return found
end

local function find_mondo()
    local monsters = workspace:FindFirstChild("Monsters")
    if not monsters then return nil end
    for _, m in ipairs(monsters:GetChildren()) do
        if m.Name:find("Mondo Chick", 1, true) then
            local hum = m:FindFirstChildOfClass("Humanoid")
            local r = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
            if r and (not hum or hum.Health > 0) then return r end
        end
    end
    return nil
end

local found_here

local function bee_passes_filters(b)
    local f = CONFIG.relay_role == "alt" and CONFIG.relay_filter or nil
    if f then
        if f.gifted and not b.gifted then return false end
        if b.level and ((f.min and b.level < f.min) or (f.max and b.level > f.max)) then return false end
        return true
    end
    if CONFIG.gifted_only and not b.gifted then return false end
    if b.level and (b.level < CONFIG.min_level or b.level > CONFIG.max_level) then return false end
    return true
end

local function scan()
    local raw = find_vicious_bees()
    local filtered = {}
    for _, b in ipairs(raw) do
        if bee_passes_filters(b) then table.insert(filtered, b) end
    end
    return filtered, #raw
end

found_here = function()
    if CONFIG.hop_mode == "sprout" then return SPROUT.scan ~= nil and #SPROUT.scan() > 0 end
    return #scan() > 0
end

local function closest_bee(bees, from_pos)
    local best, best_dist = nil, math.huge
    for _, b in ipairs(bees) do
        local d = (b.root.Position - from_pos).Magnitude
        if d < best_dist then best, best_dist = b, d end
    end
    return best
end

local function disable_collision(model)
    for _, p in ipairs(model:GetDescendants()) do
        if p:IsA("BasePart") then p.CanCollide = false end
    end
end

task.wait()

local HAZARD_CONTAINERS = { particles = true, wts = true }

local hazard_params = OverlapParams.new()
hazard_params.FilterType = Enum.RaycastFilterType.Include
local hazard_params_folder = nil

local scan_hazards = LPH_NO_VIRTUALIZE(function(center, exclude)
    local particles = workspace:FindFirstChild("Particles")
    local params
    if particles then
        if hazard_params_folder ~= particles then
            hazard_params_folder = particles
            hazard_params.FilterDescendantsInstances = { particles }
        end
        params = hazard_params
    else
        params = OverlapParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = exclude
    end

    local ok, parts = pcall(workspace.GetPartBoundsInRadius, workspace, center, CONFIG.hazard_scan_radius, params)
    local hazards = {}
    if not ok then return hazards end

    for _, part in ipairs(parts) do
        local parent = part.Parent
        if parent and HAZARD_CONTAINERS[parent.Name:lower()] then
            local lname = part.Name:lower()
            local is_warning = lname:find("warning", 1, true) ~= nil
            if is_warning or lname:find("thorn", 1, true) then
                if part.CanCollide then part.CanCollide = false end
                local size = part.Size
                local hr = math.max(size.X, size.Z) * 0.5
                local pending = not is_warning and lname:find("thorn", 1, true) ~= nil and part.Transparency >= 0.5
                table.insert(hazards, {
                    pos = part.Position,
                    r = hr,
                    w = is_warning and CONFIG.warning_weight or 1,
                    fresh = is_warning and part.Transparency >= CONFIG.warning_fresh_transparency,
                    transp = is_warning and part.Transparency or 0,
                    pending = pending or nil, warn = is_warning or nil,
                })
            elseif lname == "grenade" then
                table.insert(hazards, { pos = part.Position, r = 15, w = 1, fresh = false })
            end
        end
    end
    for _, hz in ipairs(hazards) do
        if hz.pending then
            local covered = false
            for _, o in ipairs(hazards) do
                if o.warn and Vector3.new(o.pos.X - hz.pos.X, 0, o.pos.Z - hz.pos.Z).Magnitude < 1.5 then covered = true break end
            end
            if not covered then hz.r = math.max(hz.r, 5) end
        end
    end
    return hazards
end)

local min_clearance = LPH_NO_VIRTUALIZE(function(pos, hazards)
    local best = math.huge
    for _, hz in ipairs(hazards) do
        local c = flat_dist(pos, hz.pos) - hz.r
        if c < best then best = c end
    end
    return best
end)

local penetration_at = LPH_NO_VIRTUALIZE(function(pos, hazards, margin)
    local total = 0
    for _, hz in ipairs(hazards) do
        local reach = hz.r + margin
        local d = flat_dist(pos, hz.pos)
        if d < reach then total += (reach - d) * hz.w end
    end
    return total
end)

local ESCAPE_DIRECTIONS = 16
local ESCAPE_LOOKAHEADS = { 4, 8 }

local best_escape_direction = LPH_NO_VIRTUALIZE(function(pos, hazards, bee_pos, current_dir, inside)
    local best_dir, best_score = nil, math.huge
    for i = 0, ESCAPE_DIRECTIONS - 1 do
        local angle = (i / ESCAPE_DIRECTIONS) * 2 * math.pi
        local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
        local score, off_field = 0, false

        for _, la in ipairs(ESCAPE_LOOKAHEADS) do
            local p = pos + dir * la
            if flat_dist(p, bee_pos) > CONFIG.field_radius or (inside and not inside(p, 3)) then
                off_field = true
                break
            end
            score += penetration_at(p, hazards, CONFIG.spike_exit_margin)
        end

        if not off_field then
            local far_point = pos + dir * ESCAPE_LOOKAHEADS[#ESCAPE_LOOKAHEADS]
            score += math.max(0, flat_dist(far_point, bee_pos) - CONFIG.ground_proximity_range) * 0.05
            if current_dir then score += (1 - dir:Dot(current_dir)) * 0.5 end
            if score < best_score then best_score, best_dir = score, dir end
        end
    end

    if best_dir then return best_dir end
    local back = flat(bee_pos - pos)
    return back.Magnitude > 0.05 and back.Unit or Vector3.new(1, 0, 0)
end)

task.wait()
local RBC_GROUND_RANGE = 60
;(function()
    local SAW_R, SAW_AHEAD, SAW_STEP = 8.5, 1.2, 0.15
    local saws = {}
    track(workspace.ChildAdded:Connect(function(c)
        if c.Name == "CogSaw" and c:IsA("BasePart") then saws[c] = { pos = c.Position, t = os.clock(), vel = nil } end
    end))
    SPROUT.saw_hazards = function(pos, out)
        local now = os.clock()
        for part, st in pairs(saws) do
            if not part.Parent then
                saws[part] = nil
            else
                local p = part.Position
                local dt = now - st.t
                if dt > 0.02 then
                    local v = (p - st.pos) / dt
                    st.vel = st.vel and st.vel:Lerp(v, 0.5) or v
                    st.pos, st.t = p, now
                end
                if flat_dist(p, pos) < RBC_GROUND_RANGE + 30 then
                    local v = st.vel and Vector3.new(st.vel.X, 0, st.vel.Z) or Vector3.zero
                    local t = 0
                    while t <= SAW_AHEAD do
                        table.insert(out, { pos = p + v * t, r = SAW_R, w = 3, fresh = false })
                        if v.Magnitude < 1 then break end
                        t += SAW_STEP
                    end
                end
            end
        end
    end
end)()
SPROUT.rbc_ground_hazards = function(pos)
    local out = {}
    local function add(m, from_fe)
        if not m:IsA("Model") then return end
        local n = m.Name
        local r = n:find("Cogmower", 1, true) and 13 or n:find("Robo-Hopper", 1, true) and 18
            or n:find("Cogturret", 1, true) and 11 or nil
        if not r then return end
        local hum = m:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health <= 0 then return end
        local root = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart")
        if not root or flat_dist(root.Position, pos) > RBC_GROUND_RANGE then return end
        if not from_fe then
            for _, hz in ipairs(out) do
                if flat_dist(hz.pos, root.Position) < 4 then return end
            end
        end
        local v = root.AssemblyLinearVelocity
        table.insert(out, { pos = root.Position + Vector3.new(v.X, 0, v.Z) * 0.5, r = r, w = 1, fresh = false })
    end
    local fe = workspace:FindFirstChild("FEMonsters")
    for _, m in ipairs(fe and fe:GetChildren() or {}) do add(m, true) end
    for _, m in ipairs(workspace:GetChildren()) do
        if m.Name:find("Cogmower", 1, true) or m.Name:find("Cogturret", 1, true) then add(m, false) end
    end
    SPROUT.saw_hazards(pos, out)
    return out
end

local STEER_DIRS, STEER_LOOK, STEER_MARGIN = 24, { 3, 6, 10 }, 2
SPROUT.steer_around = LPH_NO_VIRTUALIZE(function(pos, desired, hazards, cur, inside)
    if #hazards == 0 then return desired end
    local function cost_of(d)
        local c = 0
        for i, la in ipairs(STEER_LOOK) do
            local p = pos + d * la
            c += penetration_at(p, hazards, STEER_MARGIN) * (4 - i)
            if inside and not inside(p, 3) then c += 40 end
        end
        return c
    end
    local here = penetration_at(pos, hazards, STEER_MARGIN)
    if desired and here == 0 and cost_of(desired) == 0 then return desired end
    if not desired and here == 0 then return nil end
    local best, best_cost = nil, math.huge
    local function try(d)
        local c = cost_of(d)
        if desired then c += (1 - d:Dot(desired)) * 2.5 end
        if cur then c += (1 - d:Dot(cur)) * 1.5 end
        if c < best_cost then best, best_cost = d, c end
    end
    if desired then try(desired) end
    for i = 0, STEER_DIRS - 1 do
        local a = (i / STEER_DIRS) * 2 * math.pi
        try(Vector3.new(math.cos(a), 0, math.sin(a)))
    end
    return best
end)

task.wait()
local find_token
do

local function wanted_token_name(part)
    local id = SPROUT.icon_id(part)
    local name = id and WANTED_TOKEN_ICONS[id] or nil
    if name and SPROUT.blue and SPROUT.blue() and not (name == "Rage" or name == "Rage+" or name == "Focus" or name == "Melody") then
        return nil
    end
    return name
end
SPROUT.wanted_token = wanted_token_name

local FIELD_TOKEN_ICONS = {
    ["8173559749"] = "Precise", ["8172818074"] = "Precision", ["2000457501"] = "Inspire",
    ["1442859163"] = "Red Boost", ["1442863423"] = "Blue Boost", ["3877732821"] = "White Boost",
    ["1472256444"] = "Baby Love", ["4528379338"] = "Mark Surge", ["4889470194"] = "Pollen Haze",
    ["4889322534"] = "Fuzz Bombs", ["4519523935"] = "Triangulate", ["1671281844"] = "Beamstorm",
    ["4528414666"] = "Summon Frog", ["3582519526"] = "Tornado", ["3582501342"] = "Rain Call",
    ["2305425690"] = "Puppy Love", ["1104415222"] = "Scratch", ["2319083910"] = "Impale",
    ["1874564120"] = "Pulse", ["5877998606"] = "Mind Hack", ["247422112"] = "Polar Power",
}
local function field_token_name(part)
    local id = SPROUT.icon_id(part)
    return id and (WANTED_TOKEN_ICONS[id] or FIELD_TOKEN_ICONS[id]) or nil
end
SPROUT.field_token = field_token_name

local token_params = OverlapParams.new()
token_params.FilterType = Enum.RaycastFilterType.Include
local token_params_folder = nil

local function path_clear(a, b, hazards)
    local d = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
    local len = d.Magnitude
    if len < 3 then return true end
    local u = d / len
    for step = 3, len - 1, 3 do
        if min_clearance(a + u * step, hazards) < CONFIG.spike_margin then return false end
    end
    return true
end

find_token = LPH_NO_VIRTUALIZE(function(pos, bee_pos, hazards, ignore, inside, field, path)
    local folder = workspace:FindFirstChild("Collectibles")
    if not folder then return nil end
    if token_params_folder ~= folder then
        token_params_folder = folder
        token_params.FilterDescendantsInstances = { folder }
    end
    local params = token_params

    local ok, parts = pcall(workspace.GetPartBoundsInRadius, workspace, pos, CONFIG.token_scan_radius, params)
    if not ok then return nil end

    local best, best_dist = nil, math.huge
    local link, link_dist = nil, math.huge
    local plain, plain_dist = nil, math.huge
    local others = 0
    for _, part in ipairs(parts) do
        local name = part.Parent == folder and not ignore[part] and (field and field_token_name(part) or wanted_token_name(part))
        if not name and field == "all" and part.Parent == folder and not ignore[part] and part:IsA("BasePart") then
            local tp = part.Position
            if flat_dist(tp, bee_pos) <= CONFIG.field_radius and min_clearance(tp, hazards) > CONFIG.spike_exit_margin
                and (not inside or inside(tp, 3)) and (not path or path_clear(pos, tp, hazards)) then
                local d = flat_dist(tp, pos)
                if d < plain_dist then plain, plain_dist = part, d end
            end
        end
        if name then
            local tp = part.Position
            if flat_dist(tp, bee_pos) <= CONFIG.field_radius and min_clearance(tp, hazards) > CONFIG.spike_exit_margin
                and (not inside or inside(tp, 3))
                and (not path or path_clear(pos, tp, hazards)) then
                local d = flat_dist(tp, pos)
                if name == "Token Link" then
                    if d < link_dist then link, link_dist = part, d end
                else
                    others += 1
                end
                if d < best_dist then best, best_dist = part, d end
            end
        end
    end
    if link and others > 3 then return link end
    return best or plain
end)

end

task.wait()
do

local OIL_FILE = "vbhgr_oil_" .. user_id .. ".json"

local function oil_count()
    if not get_char() then return nil end
    local ok, n = pcall(function()
        local stats = require(ReplicatedStorage.ClientStatCache):Get()
        return stats and stats.Eggs and stats.Eggs.Oil
    end)
    return ok and tonumber(n) or nil
end

local function oil_duration()
    local ok, d = pcall(function() return require(ReplicatedStorage.Buffs).GetType("Oil").Dur end)
    return (ok and tonumber(d)) or 600
end

task.spawn(function()
    local remote = ReplicatedStorage:WaitForChild("Events"):WaitForChild("PlayerActivesCommand", 30)
    if not remote then
        return
    end

    local saved = read_json(OIL_FILE)
    local expires_at = saved and tonumber(saved.expires_at) or 0
    local warned_empty = false

    while alive() do
        if CONFIG.use_oil and XS.script_enabled and CONFIG.hop_mode == "vic" and os.time() >= expires_at - 5 then
            local before = oil_count()
            if before and before <= 0 then
                if not warned_empty then
                    warned_empty = true
                end
            elseif before then
                warned_empty = false
                pcall(function() remote:FireServer({ Name = "Oil" }) end)

                local deadline = os.clock() + 5
                local after = before
                while os.clock() < deadline and after >= before do
                    task.wait(0.5)
                    after = oil_count() or after
                end

                if after < before then
                    local dur = oil_duration()
                    expires_at = os.time() + dur
                    write_json(OIL_FILE, { expires_at = expires_at })
                else
                    task.wait(10)
                end
            end
        end
        if not (CONFIG.use_oil and XS.script_enabled and CONFIG.hop_mode == "vic") or warned_empty then
            SPROUT.idle(60)
        else
            SPROUT.idle(math.clamp(expires_at - 5 - os.time(), 1, 600))
        end
    end
end)

end

task.wait()

local standing_in_flame = false

task.spawn(function()
    local remote = ReplicatedStorage:WaitForChild("Events"):WaitForChild("ToolCollect", 30)
    if not remote then
        return
    end
    local ok_lc, local_collect = pcall(function() return require(ReplicatedStorage.Collectors.LocalCollect) end)
    local run = ok_lc and type(local_collect) == "table" and local_collect.Run
    local last_fire = 0
    while alive() do
        if not XS.script_enabled and not CONFIG.sprout_planter.plant then
            SPROUT.idle(60)
            continue
        end
        local planting = CONFIG.sprout_planter.plant and local_player:GetAttribute("CurrentZone") ~= nil
        if ((XS.script_enabled and (CONFIG.auto_swing or standing_in_flame or SPROUT.swing)) or planting) and get_char()
            and not (SPROUT.flame_hold and SPROUT.flame_hold()) and not (rawget(SPROUT, "scorch_hold") and SPROUT.scorch_hold()) then
            if run then
                pcall(run)
            elseif os.clock() - last_fire >= CONFIG.swing_interval then
                last_fire = os.clock()
                pcall(function() remote:FireServer() end)
            end
        end
        task.wait(0.05)
    end
end)

local FLAME_FACE_RANGE = 8
local find_flame
do
local MY_FLAME_COLORS = {
    orange = Color3.fromRGB(255, 170, 0),
    dark   = Color3.fromRGB(255, 0, 0),
    dark_shared = Color3.fromRGB(76, 22, 18),
}
local function other_player_near(p, range)
    for _, pl in ipairs(Players:GetPlayers()) do
        if pl ~= local_player then
            local hrp = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
            if hrp and flat_dist(hrp.Position, p) < range then return true end
        end
    end
    return false
end
local FLAME_COLOR_TOLERANCE = 12 / 255

local function flame_kind(f)
    local pe = f:FindFirstChild("PF")
    if not pe or not pe:IsA("ParticleEmitter") then return nil end
    local c = pe.Color.Keypoints[1].Value
    for kind, mine in pairs(MY_FLAME_COLORS) do
        if math.abs(c.R - mine.R) <= FLAME_COLOR_TOLERANCE and math.abs(c.G - mine.G) <= FLAME_COLOR_TOLERANCE
            and math.abs(c.B - mine.B) <= FLAME_COLOR_TOLERANCE then
            return kind
        end
    end
    return nil
end

local function flame_owner_ok(f)
    for _, key in ipairs({ "Owner", "Player" }) do
        local attr = f:GetAttribute(key)
        if attr ~= nil then
            return attr == local_player or attr == local_player.Name or attr == local_player.UserId
        end
        local ref = f:FindFirstChild(key)
        if ref and ref:IsA("ObjectValue") then return ref.Value == local_player end
        if ref and ref:IsA("StringValue") then return ref.Value == local_player.Name end
    end
    return true
end

local function flame_position(f)
    if f:IsA("BasePart") then return f.Position end
    if f:IsA("Model") then
        local ok, pivot = pcall(f.GetPivot, f)
        if ok then return pivot.Position end
    end
    return nil
end

find_flame = function(pos, bee_pos, hazards, inside, ranges, prefer)
    local folder = workspace:FindFirstChild("PlayerFlames")
    if not folder then return nil end
    local best = { orange = nil, dark = nil }
    local best_dist = { orange = math.huge, dark = math.huge }
    local range = ranges or { orange = CONFIG.flame_bee_range, dark = CONFIG.ground_proximity_range }
    for _, f in ipairs(folder:GetChildren()) do
        local kind = flame_kind(f)
        local fp = kind and flame_position(f)
        if kind == "dark_shared" then
            if fp and not other_player_near(fp, 40) then kind = "dark" else kind, fp = nil, nil end
        end
        if fp and flat_dist(fp, bee_pos) <= range[kind] and (not inside or inside(fp, 3))
            and min_clearance(fp, hazards) > CONFIG.spike_exit_margin and flame_owner_ok(f) then
            local d = flat_dist(fp, pos)
            if prefer and flat_dist(fp, prefer) < 2 then d -= 12 end
            if d < best_dist[kind] then best[kind], best_dist[kind] = fp, d end
        end
    end
    if best.orange or best.dark then return best.orange, best.dark end
    return nil
end

local FLAME_DUE, SCYTHE_AHEAD, ZONE_HIT, ZONE_SIDE, ZONE_SPARE_PAD = 2, 16, 11, 18, 2
SPROUT.scythe_reach = SCYTHE_AHEAD + ZONE_HIT - 2
local function zone_frac(fp, r_pos, look, pad)
    local to = flat(fp - r_pos)
    local ahead = to:Dot(look) - SCYTHE_AHEAD
    local side = to:Dot(Vector3.new(-look.Z, 0, look.X))
    return (ahead / (ZONE_HIT + pad)) ^ 2 + (side / (ZONE_SIDE + pad)) ^ 2
end
SPROUT.flame_slots = function()
    if SPROUT.flames_mod == nil then
        local folder = workspace:FindFirstChild("PlayerFlames")
        if not folder or not folder:FindFirstChildWhichIsA("BasePart") then return nil end
        local fx = ReplicatedStorage:FindFirstChild("LocalFX")
        local lf = fx and fx:FindFirstChild("LocalFlames")
        local ok, m = pcall(function() return lf and require(lf) end)
        SPROUT.flames_mod = (ok and type(m) == "table" and type(m.ActiveFlames) == "table") and m or false
    end
    if not SPROUT.flames_mod then return nil end
    local map = {}
    local ok = pcall(function()
        for i, slot in ipairs(SPROUT.flames_mod.ActiveFlames) do
            for _, e in ipairs(slot) do
                if type(e) == "table" and e.F then map[e.F] = i end
            end
        end
    end)
    return ok and map or nil
end
SPROUT.orange_due = LPH_NO_VIRTUALIZE(function(pos, range, inside)
    local folder = workspace:FindFirstChild("PlayerFlames")
    local slots = folder and SPROUT.flame_slots()
    if not slots then return nil, false end
    local due, due_d, fresh = nil, math.huge, false
    for _, f in ipairs(folder:GetChildren()) do
        local left = slots[f]
        if left and flame_kind(f) == "orange" and flame_owner_ok(f) then
            local fp = flame_position(f)
            local d = fp and flat_dist(fp, pos)
            if d and d <= range and (not inside or inside(fp, 3)) then
                if left <= FLAME_DUE then
                    if d < due_d then due, due_d = fp, d end
                else
                    fresh = true
                end
            end
        end
    end
    return due, fresh
end)
SPROUT.pep_mode = function()
    return CONFIG.hop_mode == "pepper" or (CONFIG.hop_mode == "rbc" and os.clock() - (SPROUT.red_farm_at or -10) < 1)
end
SPROUT.flame_hold = function()
    if SPROUT.pep_mode() and os.clock() - (SPROUT.lineup_at or 0) < 0.6 then return false end
    if SPROUT.blue() then return false end
    if not (CONFIG.save_orange_flames and not SPROUT.blue()) then return false end
    local now = os.clock()
    if now - (SPROUT.flame_hold_at or 0) < 0.1 then return SPROUT.flame_hold_val == true end
    SPROUT.flame_hold_at = now
    local hold = false
    local _, r = get_char()
    local folder = workspace:FindFirstChild("PlayerFlames")
    local slots = r and folder and SPROUT.flame_slots()
    if slots then
        local look = flat(r.CFrame.LookVector)
        look = look.Magnitude > 0.05 and look.Unit or Vector3.new(0, 0, -1)
        local due_in, fresh_in = false, false
        for _, f in ipairs(folder:GetChildren()) do
            local left = slots[f]
            if left and flame_kind(f) == "orange" and flame_owner_ok(f) then
                local fp = flame_position(f)
                if fp then
                    if left <= FLAME_DUE then
                        if zone_frac(fp, r.Position, look, 0) <= 1 then due_in = true end
                    elseif zone_frac(fp, r.Position, look, ZONE_SPARE_PAD) <= 1 then
                        fresh_in = true
                    end
                end
            end
        end
        hold = fresh_in and not due_in
    end
    SPROUT.flame_hold_val = hold
    return hold
end
end

task.wait()

local tp_targets = {}
local TP_DURATION = 4
local TP_INSIDE_RADIUS = 3.5
do
    local cfg = ReplicatedStorage:FindFirstChild("Config")
    local dur = cfg and cfg:FindFirstChild("TargetPracticeBeamDur")
    if dur and dur:IsA("NumberValue") then TP_DURATION = dur.Value end
end

local function hook_target_practice()
    local fx = ReplicatedStorage:FindFirstChild("LocalFX")
    local beam = fx and fx:FindFirstChild("LocalTargetPracticeBeam")
    if not beam then
        return
    end
    local ok, mod = pcall(require, beam)
    if not ok or type(mod) ~= "table" then return end

    local orig_make = rawget(mod, "__vbhgr_make") or mod.Make
    local orig_touch = rawget(mod, "__vbhgr_touch") or mod.Touch
    if type(orig_make) ~= "function" or type(orig_touch) ~= "function" then
        return
    end
    mod.__vbhgr_make, mod.__vbhgr_touch = orig_make, orig_touch

    mod.Make = function(data, ...)
        pcall(function()
            if type(data) == "table" and data.Player == local_player and typeof(data.Pos) == "Vector3" and data.ID ~= nil then
                tp_targets[data.ID] = { pos = data.Pos, expires = os.clock() + TP_DURATION - 0.4, touched = false, mark = data.Mark and true or false }
                if SPROUT.tp_burst then SPROUT.tp_burst() end
            end
        end)
        return orig_make(data, ...)
    end

    mod.Touch = function(data, ...)
        pcall(function()
            local t = type(data) == "table" and tp_targets[data.ID]
            if t then t.touched = true end
        end)
        return orig_touch(data, ...)
    end

    gui.Destroying:Connect(function()
        mod.Make, mod.Touch = orig_make, orig_touch
    end)
end
task.spawn(hook_target_practice)

SPROUT.precision_needs_work = function()
    if SPROUT.blue() then return false end
    if not SPROUT.precision_info then return false end
    local combo, left = SPROUT.precision_info()
    if combo <= 0 then
        if CONFIG.hop_mode == "pepper" then return SPROUT.tp_seen_at ~= nil and os.clock() - SPROUT.tp_seen_at < 90 end
        return CONFIG.hop_mode == "rbc" and SPROUT.rbc_keep_precision ~= nil and SPROUT.rbc_keep_precision()
    end
    return combo < 10 or left <= (SPROUT.precision_refresh_at and SPROUT.precision_refresh_at() or 15)
end
SPROUT.precision_soon = function(extra)
    if SPROUT.blue() or not SPROUT.precision_info then return false end
    local combo, left = SPROUT.precision_info()
    if combo <= 0 then return false end
    return left <= (SPROUT.precision_refresh_at and SPROUT.precision_refresh_at() or 15) + (extra or 0)
end
;(function()
    local PRECISION_MAX, PRECISION_REFRESH = 10, 15
    local mode, checked = false, 0
    local last_burst, gaps = nil, {}
    SPROUT.tp_burst = function()
        local now = os.clock()
        SPROUT.tp_seen_at = now
        if last_burst and now - last_burst < 2 then return end
        if last_burst and now - last_burst < 90 then
            table.insert(gaps, now - last_burst)
            if #gaps > 4 then table.remove(gaps, 1) end
        end
        last_burst = now
    end
    local function refresh_at()
        local longest = 30
        if #gaps > 0 then longest = math.max(table.unpack(gaps)) end
        return math.clamp(longest + 6, PRECISION_REFRESH, 50)
    end
    SPROUT.precision_info = function()
        local ok, combo, left = pcall(function()
            local BT = require(ReplicatedStorage.Gui.TileDisplay.BuffTile)
            local start, c = BT.GetBuffInfo("Precision")
            local tile = BT.GetBuffTile("Precision")
            if not start or not tile or not tile.TimerDur then return 0, 0 end
            return tonumber(c) or 0, tile.TimerDur - (require(ReplicatedStorage.OsTime)() - start)
        end)
        if not ok or not combo or not left or left <= 0 then return 0, 0 end
        return combo, left
    end
    SPROUT.precision_refresh_at = refresh_at
    SPROUT.tp_mark_mode = function()
        local now = os.clock()
        if now - checked < 0.5 then return mode end
        checked = now
        local combo, left = SPROUT.precision_info()
        mode = combo >= PRECISION_MAX and left > refresh_at()
        return mode
    end
    SPROUT.tp_discs = function()
        if not SPROUT.tp_mark_mode() then return nil end
        local now, out = os.clock(), nil
        for _, t in pairs(tp_targets) do
            if not t.mark and not t.touched and now <= t.expires then
                out = out or {}
                table.insert(out, { pos = t.pos, r = 5.5, w = 3 })
            end
        end
        return out
    end
    SPROUT.tp_steer = function(r, dir, extra)
        local discs = SPROUT.tp_discs()
        if not discs then return dir end
        if extra then for _, hz in ipairs(extra) do table.insert(discs, hz) end end
        local v = r.AssemblyLinearVelocity
        local cur = Vector3.new(v.X, 0, v.Z)
        cur = cur.Magnitude > 3 and cur.Unit or nil
        local out = SPROUT.steer_around(r.Position, dir, discs, cur)
        if out and out ~= out then return dir end
        return out
    end
end)()

local next_tp_target; next_tp_target = LPH_NO_VIRTUALIZE(function(pos, hazards)
    local now = os.clock()
    local best, best_dist = nil, math.huge
    local marks_only = SPROUT.tp_mark_mode()
    for id, t in pairs(tp_targets) do
        if t.touched or now > t.expires then
            tp_targets[id] = nil
        elseif marks_only and not t.mark then
        elseif min_clearance(t.pos, hazards) > CONFIG.spike_margin then
            local d = flat_dist(t.pos, pos)
            if d < best_dist then best, best_dist = t, d end
        end
    end
    return best
end)

task.wait()

local follow_generation = 0

local function ground_and_collect(target)
    local _, start_root = get_char()
    if not start_root then return false end

    follow_generation += 1
    local my_gen = follow_generation

    pcall(disable_collision, target.model)

    local FIELD_EDGE_MARGIN = 5
    local field_part = target.bounds
    if not field_part then
        local zones = workspace:FindFirstChild("FlowerZones")
        local bp = target.root.Position
        if zones then
            for _, z in ipairs(zones:GetChildren()) do
                if z:IsA("BasePart") then
                    local rel = z.CFrame:PointToObjectSpace(bp)
                    if math.abs(rel.X) <= z.Size.X / 2 and math.abs(rel.Z) <= z.Size.Z / 2 then
                        field_part = z
                        break
                    end
                end
            end
        end
    end
    local function inside_field(p, margin)
        if not field_part then return true end
        local rel = field_part.CFrame:PointToObjectSpace(p)
        return math.abs(rel.X) <= field_part.Size.X / 2 - margin and math.abs(rel.Z) <= field_part.Size.Z / 2 - margin
    end
    local function clamp_to_field(p)
        if not field_part then return p end
        local rel = field_part.CFrame:PointToObjectSpace(p)
        local hx = math.max(0, field_part.Size.X / 2 - FIELD_EDGE_MARGIN)
        local hz = math.max(0, field_part.Size.Z / 2 - FIELD_EDGE_MARGIN)
        local clamped = field_part.CFrame:PointToWorldSpace(Vector3.new(math.clamp(rel.X, -hx, hx), 0, math.clamp(rel.Z, -hz, hz)))
        return Vector3.new(clamped.X, p.Y, clamped.Z)
    end

    local BM = target.bounds and { free = {}, at = 0 } or nil
    if BM then
        BM.params = RaycastParams.new()
        BM.params.FilterType = Enum.RaycastFilterType.Exclude
        BM.params.RespectCanCollide = true
        local skip = { target.model }
        for _, n in ipairs({ "Monsters", "Collectibles", "Particles", "Territories", "MonsterSpawners", "Flowers", "FlowerZones" }) do
            local f = workspace:FindFirstChild(n)
            if f then table.insert(skip, f) end
        end
        if local_player.Character then table.insert(skip, local_player.Character) end
        BM.params.FilterDescendantsInstances = skip
        BM.refresh = function(r)
            if os.clock() - BM.at < 0.15 then return end
            BM.at, BM.from = os.clock(), r.Position
            for i = 0, 23 do
                local a = (i / 24) * 2 * math.pi
                local d = Vector3.new(math.cos(a), 0, math.sin(a))
                local hit = workspace:Raycast(r.Position, d * 12, BM.params)
                BM.free[i] = (hit and hit.Normal.Y < 0.6) and (hit.Position - r.Position).Magnitude or 99
            end
        end
        BM.inside = function(p, margin)
            if not inside_field(p, margin) then return false end
            if not BM.from then return true end
            local off = Vector3.new(p.X - BM.from.X, 0, p.Z - BM.from.Z)
            local dist = off.Magnitude
            if dist < 0.5 then return true end
            local i = math.floor((math.atan2(off.Z, off.X) / (2 * math.pi)) * 24 + 0.5) % 24
            return dist <= (BM.free[i] or 99) - 2
        end
    end

    local side = flat(start_root.Position - target.root.Position)
    side = side.Magnitude > 0.5 and side.Unit or Vector3.new(1, 0, 0)
    local keep = target.keep or CONFIG.ground_proximity_range
    local dash_to = clamp_to_field(target.root.Position + side * (target.avoid and (target.avoid + 4) or keep * 0.5))
    local mondo = find_mondo()
    if mondo then
        local mp = mondo.Position
        local need = CONFIG.mondo_avoid_radius + CONFIG.spike_exit_margin + 1
        local away = flat(dash_to - mp)
        if away.Magnitude < need then
            if away.Magnitude < 0.5 then away = flat(start_root.Position - mp) end
            if away.Magnitude < 0.5 then away = Vector3.new(1, 0, 0) end
            dash_to = clamp_to_field(Vector3.new(mp.X, dash_to.Y, mp.Z) + away.Unit * need)
        end
        local a, seg = start_root.Position, flat(dash_to - start_root.Position)
        if seg.Magnitude > 1 then
            local t = math.clamp(flat(mp - a):Dot(seg.Unit), 0, seg.Magnitude)
            local closest = a + seg.Unit * t
            local off = flat(closest - mp)
            if off.Magnitude < need then
                local perp = Vector3.new(-seg.Unit.Z, 0, seg.Unit.X)
                if off.Magnitude > 0.5 and off.Unit:Dot(perp) < 0 then perp = -perp end
                local y = math.max(a.Y, dash_to.Y)
                tween_to_position(Vector3.new(mp.X, y, mp.Z) + perp * (need + 4))
            end
        end
    end
    tween_to_position(dash_to)

    local fight_char, fight_root, fight_hum = get_char()
    if not fight_root then return false end
    fight_hum.PlatformStand = false
    fight_hum.AutoRotate = true

    local start_time = os.clock()
    local following = true
    local seen_low_health = false

    local last_scan = 0
    local hazards = {}
    local clearance = math.huge
    local hazards_live, clearance_live = {}, math.huge
    local escape_dir = Vector3.new(1, 0, 0)
    local in_danger = false
    local mondo_pos = nil

    local heading = Vector3.zero
    local DODGE_ALPHA, APPROACH_ALPHA = 0.25, 0.15

    local token, token_since = nil, 0
    local cached_orange, cached_dark = nil, nil
    local FS = { last = nil, parked = false }
    local roam_goal, roam_until = nil, 0
    local scorch_active = false
    local orbit_goal, orbit_until = nil, 0
    local circle_sign, circle_flipped = 1, 0
    local ignored_tokens = {}
    local exclude = { fight_char, target.model }

    local PASS_RANGE, PASS_RECHECK, PASS_TRIES = 2.5, 1.5, 3
    local token_passes = {}
    local token_base_y = setmetatable({}, { __mode = "k" })
    local function token_floating(t)
        local y0 = token_base_y[t]
        if not y0 then token_base_y[t] = t.Position.Y return false end
        return t.Position.Y > y0 + 0.4
    end
    local function skip_token(t)
        if ignored_tokens[t] or SPROUT.ignore_token(t) then return true end
        local p = token_passes[t]
        if p and (p.n >= PASS_TRIES or os.clock() - p.at < PASS_RECHECK) then return true end
        return token_floating(t)
    end
    local token_ignore = setmetatable({}, { __index = function(_, t) return skip_token(t) end })

    local rbc_mode = target.rbc_ground == true
    local rbc_haz = {}
    local climbing = false
    local function drive(r, h, dir, max_speed)
        if h.PlatformStand then h.PlatformStand = false end
        if rbc_mode then
            local v = r.AssemblyLinearVelocity
            local cur = Vector3.new(v.X, 0, v.Z)
            cur = cur.Magnitude > 3 and cur.Unit or nil
            local haz = rbc_haz
            local discs = SPROUT.tp_discs()
            if discs then
                for _, hz in ipairs(rbc_haz) do table.insert(discs, hz) end
                haz = discs
            end
            dir = SPROUT.steer_around(r.Position, dir, haz, cur, inside_field)
            if dir and dir ~= dir then dir = nil end
        elseif BM then
            BM.refresh(r)
            local v = r.AssemblyLinearVelocity
            local cur = Vector3.new(v.X, 0, v.Z)
            cur = cur.Magnitude > 3 and cur.Unit or nil
            local haz = SPROUT.tp_discs() or {}
            if target.avoid and target.root.Parent then
                local tv = target.root.AssemblyLinearVelocity
                table.insert(haz, { pos = target.root.Position + Vector3.new(tv.X, 0, tv.Z) * 0.5, r = target.avoid, w = 1, fresh = false })
            end
            if dir and #haz == 0 and not BM.inside(r.Position + dir * 6, 0) then
                table.insert(haz, { pos = r.Position + Vector3.new(100000, 0, 0), r = 0, w = 0, fresh = false })
            end
            dir = SPROUT.steer_around(r.Position, dir, haz, cur, BM.inside)
            if dir and dir ~= dir then dir = nil end
        elseif not in_danger then
            dir = SPROUT.tp_steer(r, dir, hazards_live)
        end
        if dir and target.bounds and not inside_field(r.Position + dir * 4, 2) then
            local slid = flat(clamp_to_field(r.Position + dir * 4) - r.Position)
            dir = slid.Magnitude > 0.5 and slid.Unit or nil
        end
        local speed = move_speed(h)
        if max_speed then speed = math.min(speed, max_speed) end
        SPROUT.note_move(dir)
        local vy = r.AssemblyLinearVelocity.Y
        if dir then
            h:Move(dir, false)
            r.AssemblyLinearVelocity = Vector3.new(dir.X * speed, vy, dir.Z * speed)
        else
            h:Move(Vector3.zero, false)
            r.AssemblyLinearVelocity = Vector3.new(0, vy, 0)
        end
    end

    local gyro, facing = nil, false
    local function face(r, h, target_pos)
        if target_pos then
            if not gyro or gyro.Parent ~= r then
                gyro = Instance.new("BodyGyro")
                gyro.Name = "VBHFlameFace"
                gyro.P = 30000
                gyro.D = 500
                gyro.Parent = r
            end
            gyro.MaxTorque = Vector3.new(0, math.huge, 0)
            local look = flat(target_pos - r.Position)
            if look.Magnitude > 0.1 then
                local facing_cf = CFrame.lookAt(r.Position, r.Position + look)
                gyro.CFrame = facing_cf
                r.CFrame = facing_cf
                r.AssemblyAngularVelocity = Vector3.zero
            end
            if not facing then
                facing = true
                h.AutoRotate = false
            end
        elseif facing then
            facing = false
            if gyro then gyro.MaxTorque = Vector3.zero end
            h.AutoRotate = true
        end
    end

    local function steer(raw_dir, alpha)
        if heading.Magnitude < 0.05 then heading = raw_dir end
        heading = heading:Lerp(raw_dir, alpha)
        if heading.Magnitude < 0.05 then heading = raw_dir end
        return heading.Unit
    end

    local conn
    conn = track(RunService.Heartbeat:Connect(LPH_NO_VIRTUALIZE(function(dt)
        if my_gen ~= follow_generation or not following then
            conn:Disconnect()
            return
        end

        local bee_hum = target.hum
        local ok_h = bee_hum ~= nil
        local bee_health, bee_max = ok_h and bee_hum.Health or 0, ok_h and bee_hum.MaxHealth or 0
        if ok_h and bee_max > 0 and bee_health / bee_max <= 0.2 then seen_low_health = true end

        if not alive() or not XS.script_enabled or not ok_h or bee_health <= 0 or not target.model.Parent
            or os.clock() - start_time >= CONFIG.kill_timeout or (target.stop_when and target.stop_when()) then
            following = false
            conn:Disconnect()
            return
        end

        local c, r, h = get_char()
        if not r or c ~= fight_char then
            following = false
            conn:Disconnect()
            return
        end

        local bee_pos = target.root.Position
        local my_pos = r.Position
        local now = os.clock()

        if rbc_mode and (climbing or bee_pos.Y - my_pos.Y > 12) then
            if not climbing then
                climbing = true
                local away = flat(my_pos - bee_pos)
                away = away.Magnitude > 0.5 and away.Unit or Vector3.new(1, 0, 0)
                local goal = bee_pos + away * ((target.avoid or 6) + 4) + Vector3.new(0, 3, 0)
                task.spawn(function()
                    pcall(tween_to_position, goal)
                    climbing = false
                end)
            end
            return
        end

        local scanned = false
        if now - last_scan >= CONFIG.hazard_scan_interval then
            last_scan = now
            scanned = true
            hazards = scan_hazards(my_pos, exclude)
            local mondo = find_mondo()
            mondo_pos = mondo and mondo.Position or nil
            if mondo_pos then
                table.insert(hazards, { pos = mondo_pos, r = CONFIG.mondo_avoid_radius, w = 3, fresh = false })
            end
            if rbc_mode then
                rbc_haz = SPROUT.rbc_ground_hazards(my_pos)
            end
            if target.avoid and target.root.Parent and not rbc_mode and not BM then
                local tv = target.root.AssemblyLinearVelocity
                local lead = Vector3.new(tv.X, 0, tv.Z) * 0.5
                table.insert(hazards, { pos = target.root.Position + lead, r = target.avoid, w = 3, fresh = false })
            end
            if target.avoid_mobs then
                local function add_mob(m)
                    if m == target.model or not m:IsA("Model") then return end
                    local hum = m:FindFirstChildOfClass("Humanoid")
                    if hum and hum.Health <= 0 then return end
                    local mr = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
                    if not mr or flat_dist(mr.Position, my_pos) > 70 then return end
                    if target.root and target.root ~= target.model and flat_dist(mr.Position, target.root.Position) < 3 then return end
                    local n = m.Name
                    if n:find("Mechsquito", 1, true) then return end
                    if rbc_mode and (n:find("Cogmower", 1, true) or n:find("Robo-Hopper", 1, true)) then return end
                    local reach = 12
                    if n:find("Cogmower", 1, true) then reach = 13
                    elseif n:find("Robo-Hopper", 1, true) then reach = 18
                    elseif n:find("Stump Snail", 1, true) or n:find("Coconut Crab", 1, true) or n:find("King Beetle", 1, true)
                        or n:find("Tunnel Bear", 1, true) or n:find("Mondo Chick", 1, true) then reach = 30 end
                    local mv = mr.AssemblyLinearVelocity
                    table.insert(hazards, { pos = mr.Position + Vector3.new(mv.X, 0, mv.Z) * 0.5, r = reach, w = 2, fresh = false })
                end
                local mons = workspace:FindFirstChild("Monsters")
                for _, m in ipairs(mons and mons:GetChildren() or {}) do add_mob(m) end
                local fe = workspace:FindFirstChild("FEMonsters")
                for _, m in ipairs(fe and fe:GetChildren() or {}) do add_mob(m) end
                for _, m in ipairs(workspace:GetChildren()) do
                    if m.Name:find("Cogmower", 1, true) then add_mob(m) end
                end
            end
            if not target.field_farm and not target.rbc_ground and not target.bounds then
                for _, hz in ipairs(hazards) do
                    if hz.warn and (hz.transp or 1) <= CONFIG.vic_hot_transparency then
                        hz.r += CONFIG.vic_hot_extra
                        hz.w *= CONFIG.vic_hot_weight
                        hz.fresh = false
                    end
                end
                local live = {}
                local pf = workspace:FindFirstChild("Particles")
                for _, folder in ipairs({ pf, pf and pf:FindFirstChild("WTs") }) do
                    for _, p in ipairs(folder and folder:GetChildren() or {}) do
                        if p:IsA("BasePart") and p.Name:lower():find("warning", 1, true) then live[p] = p.Position end
                    end
                end
                target.vic_gone = target.vic_gone or {}
                for p, pos in pairs(target.vic_disks or {}) do
                    if not live[p] then table.insert(target.vic_gone, { pos = pos, t = now }) end
                end
                target.vic_disks = live
                for i = #target.vic_gone, 1, -1 do
                    local g = target.vic_gone[i]
                    if now - g.t > CONFIG.vic_gone_secs then
                        table.remove(target.vic_gone, i)
                    else
                        table.insert(hazards, { pos = g.pos, r = 5 + CONFIG.vic_hot_extra, w = CONFIG.vic_hot_weight, fresh = false })
                    end
                end
            end
            clearance = min_clearance(my_pos, hazards)
            hazards_live = {}
            local early = not target.field_farm and not target.rbc_ground and not target.bounds
            for _, hz in ipairs(hazards) do
                if not hz.fresh or (early and (hz.transp or 0) < CONFIG.vic_fresh_transparency) then table.insert(hazards_live, hz) end
            end
            clearance_live = min_clearance(my_pos, hazards_live)
            if target.field_farm then
                local stars = workspace:FindFirstChild("Particles")
                stars = stars and stars:FindFirstChild("ScorchingStars")
                scorch_active = stars ~= nil and #stars:GetChildren() > 0
            end
            local cur = heading.Magnitude > 0.05 and heading.Unit or nil
            escape_dir = best_escape_direction(my_pos, hazards, bee_pos, cur, BM and BM.inside or inside_field)
        end

        local function leave_flame()
            standing_in_flame = false
            face(r, h, nil)
        end

        if not (CONFIG.collect_tokens or target.collect_tokens) then
            token = nil
        else
            if token and (not token.Parent or now - token_since > CONFIG.token_give_up
                or min_clearance(token.Position, hazards_live) <= CONFIG.spike_margin) then
                if token.Parent then ignored_tokens[token] = true end
                token = nil
            end
            local just_passed = false
            if token and token_floating(token) then
                token = nil
                just_passed = true
            elseif token and flat_dist(token.Position, my_pos) <= PASS_RANGE then
                local p = token_passes[token] or { n = 0 }
                p.n += 1
                p.at = now
                token_passes[token] = p
                token = nil
                just_passed = true
            end
            if not token and (scanned or just_passed) then
                token = find_token(my_pos, bee_pos, hazards_live, token_ignore, inside_field,
                    target.field_farm and (scorch_active and "buffs" or "all") or nil,
                    not target.field_farm and not target.rbc_ground and not target.bounds)
                token_since = now
            end
        end

        local tp = (CONFIG.walk_targets and not SPROUT.blue()) and not (target.field_farm and scorch_active and not target.keep_precision)
            and next_tp_target(my_pos, hazards_live) or nil
        while tp and flat_dist(tp.pos, my_pos) <= TP_INSIDE_RADIUS do
            tp.touched = true
            tp = next_tp_target(my_pos, hazards_live)
        end

        local cl = (tp or token) and clearance_live or clearance
        if in_danger then
            in_danger = cl < CONFIG.spike_exit_margin
        else
            local early = not target.field_farm and not target.rbc_ground and not target.bounds
            in_danger = cl < (early and CONFIG.vic_spike_margin or CONFIG.spike_margin)
            if early and not in_danger then
                local v = r.AssemblyLinearVelocity
                local ahead = my_pos + Vector3.new(v.X, 0, v.Z) * 0.15
                in_danger = min_clearance(ahead, (tp or token) and hazards_live or hazards) < CONFIG.vic_spike_margin
            end
        end

        if in_danger then
            leave_flame()
            token = nil
            drive(r, h, steer(escape_dir, DODGE_ALPHA))
            return
        end

        if tp then
            leave_flame()
            drive(r, h, steer(flat(tp.pos - my_pos).Unit, 0.35))
            return
        end

        if scanned then
            if (CONFIG.stand_in_flames and not SPROUT.blue()) then
                local flame_ok, ranges = inside_field, nil
                if BM then
                    local tv = target.root.AssemblyLinearVelocity
                    local boss_soon = bee_pos + Vector3.new(tv.X, 0, tv.Z) * 0.5
                    local clear = (target.avoid or 0) + 6
                    flame_ok = function(p, m)
                        return BM.inside(p, m) and flat_dist(p, bee_pos) > clear and flat_dist(p, boss_soon) > clear
                    end
                    ranges = { orange = keep + 20, dark = keep + 20 }
                end
                cached_orange, cached_dark = find_flame(my_pos, bee_pos, hazards, flame_ok, ranges, FS.last)
                if (CONFIG.save_orange_flames and not SPROUT.blue()) and SPROUT.flame_slots() then
                    local due = SPROUT.orange_due(my_pos, 1000, flame_ok)
                    cached_orange = (due and flat_dist(due, bee_pos) <= (ranges and ranges.orange or CONFIG.flame_bee_range)) and due or nil
                end
            else
                cached_orange, cached_dark = nil, nil
            end
        end
        local flame, flame_radius = nil, CONFIG.flame_stand_radius
        if BM then
            local clear = (target.avoid or 0) + 6
            local function safe(p) return p and flat_dist(p, bee_pos) > clear end
            if not token then
                if safe(cached_dark) then flame, flame_radius = cached_dark, CONFIG.flame_stand_radius
                elseif safe(cached_orange) then flame, flame_radius = cached_orange, CONFIG.flame_hit_radius end
            end
        elseif not token then
            if cached_dark then
                flame = cached_dark
            elseif cached_orange then
                flame, flame_radius = cached_orange, CONFIG.flame_hit_radius
            end
        end
        local goal, stop_radius
        if token then
            goal, stop_radius = token.Position, 1
        elseif flame then
            goal, stop_radius = flame, flame_radius
        else
            goal, stop_radius = clamp_to_field(bee_pos), keep
            if target.roam and rbc_mode then
                local ring = ((target.avoid or 0) + keep) / 2
                local rel = flat(my_pos - bee_pos)
                if rel.Magnitude < 0.5 then rel = Vector3.new(1, 0, 0) end
                local out = rel.Unit
                local along = Vector3.new(-out.Z, 0, out.X) * circle_sign
                local dir = along + out * math.clamp((ring - rel.Magnitude) / 6, -1, 1)
                dir = dir.Magnitude > 0.05 and dir.Unit or along
                if not inside_field(my_pos + dir * 6, 3) and now - circle_flipped > 2 then
                    circle_sign = -circle_sign
                    circle_flipped = now
                end
                goal, stop_radius = my_pos + dir * 5, 0
            elseif target.roam then
                local goal_blocked = rbc_mode and roam_goal and penetration_at(roam_goal, rbc_haz, 2) > 0
                if not roam_goal or now > roam_until or flat_dist(roam_goal, my_pos) < 2 or goal_blocked then
                    local inner = (target.avoid or 0) + 3
                    for _ = 1, 12 do
                        local a, d = math.random() * math.pi * 2, inner + math.random() * math.max(1, keep - inner)
                        roam_goal = clamp_to_field(bee_pos + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d))
                        if not rbc_mode or penetration_at(roam_goal, rbc_haz, 2) == 0 then break end
                    end
                    roam_until = now + 3
                end
                goal, stop_radius = roam_goal, 1
            end
        end

        if mondo_pos then
            local need = CONFIG.mondo_avoid_radius + CONFIG.spike_exit_margin + 1
            local away = flat(goal - mondo_pos)
            if away.Magnitude < need then
                if away.Magnitude < 0.5 then away = flat(my_pos - mondo_pos) end
                if away.Magnitude < 0.5 then away = Vector3.new(1, 0, 0) end
                goal = clamp_to_field(Vector3.new(mondo_pos.X, my_pos.Y, mondo_pos.Z) + away.Unit * need)
                stop_radius = 2
            end
        end

        local to_goal = flat(goal - my_pos)
        local at_goal = to_goal.Magnitude <= stop_radius
        if flame then
            local circle = target.field_farm and (flame_radius >= 10 and flame_radius or 4) or stop_radius
            if FS.parked and FS.last and flat_dist(FS.last, flame) < 2 and to_goal.Magnitude <= circle + 2.5 then at_goal = true end
            FS.last = flame
        end
        FS.parked = flame ~= nil and at_goal
        if at_goal and target.field_farm and flame then
            local rad = flame_radius >= 10 and flame_radius or 4
            local rel = flat(my_pos - goal)
            if rel.Magnitude < 0.5 then rel = Vector3.new(1, 0, 0) end
            local out = rel.Unit
            local d = Vector3.new(-out.Z, 0, out.X) + out * math.clamp((rad - rel.Magnitude) / 2, -1, 1)
            drive(r, h, steer(d.Magnitude > 0.05 and d.Unit or out, 0.35))
        elseif at_goal and target.field_farm then
            if not orbit_goal or now > orbit_until or flat_dist(orbit_goal, my_pos) < 1.5 then
                local a = math.random() * math.pi * 2
                local rad = flame and (flame_radius >= 10 and flame_radius or 3) or 7
                orbit_goal = clamp_to_field(goal + Vector3.new(math.cos(a) * rad, 0, math.sin(a) * rad))
                orbit_until = now + 2
            end
            local to_o = flat(orbit_goal - my_pos)
            if to_o.Magnitude < 0.1 then
                local a = math.random() * math.pi * 2
                to_o = Vector3.new(math.cos(a), 0, math.sin(a))
            end
            drive(r, h, steer(to_o.Unit, 0.35))
        elseif at_goal then
            heading = Vector3.zero
            drive(r, h, nil)
        else
            drive(r, h, steer(to_goal.Unit, APPROACH_ALPHA))
        end

        local face_at = nil
        if cached_orange then
            face_at = cached_orange
        elseif flame and to_goal.Magnitude <= flame_radius + 1 then
            face_at = flame
        end
        if face_at then
            standing_in_flame = true
            face(r, h, face_at)
        else
            leave_flame()
        end
    end)))

    while following and my_gen == follow_generation do task.wait(0.1) end

    standing_in_flame = false
    if gyro then gyro:Destroy() end

    local _, end_root, end_hum = get_char()
    if end_hum then
        end_hum:Move(Vector3.zero, false)
        if facing then end_hum.AutoRotate = true end
    end
    if end_root then
        local v = end_root.AssemblyLinearVelocity
        end_root.AssemblyLinearVelocity = Vector3.new(0, v.Y, 0)
    end

    local ok_h, final_health = pcall(function() return target.hum.Health end)
    if ok_h and final_health <= 0 then return true end
    return not target.model.Parent and seen_low_health
end

task.wait()

local TORSO_PARTS = { UpperTorso = true, LowerTorso = true, Torso = true }

local function hover_and_follow(target)
    local fight_char, start_root = get_char()
    if not start_root then return false end

    follow_generation += 1
    local my_gen = follow_generation

    pcall(disable_collision, target.model)

    local mondo, mondo_checked = nil, 0
    local function goal_at(bee_y)
        local bp = target.root.Position
        local now = os.clock()
        if now - mondo_checked >= 0.5 then mondo_checked, mondo = now, find_mondo() end
        if mondo and mondo.Parent then
            local mp = mondo.Position
            local need = CONFIG.mondo_avoid_radius + CONFIG.spike_exit_margin + 1
            local away = flat(bp - mp)
            if away.Magnitude < need then
                if away.Magnitude < 0.5 then away = Vector3.new(1, 0, 0) end
                local p = Vector3.new(mp.X, bp.Y, mp.Z) + away.Unit * need
                bp = Vector3.new(p.X, bp.Y, p.Z)
            end
        end
        return Vector3.new(bp.X, bee_y + CONFIG.hover_height, bp.Z)
    end

    tween_to_position(goal_at(target.root.Position.Y))

    local c0, r0, h0 = get_char()
    if not r0 or c0 ~= fight_char then return false end
    if h0 and h0.PlatformStand then h0.PlatformStand = false end

    local floor = Instance.new("Part")
    floor.Name = "XVicPlatform"
    floor.Anchored, floor.CanCollide, floor.CanTouch, floor.Transparency = true, true, false, 1
    floor.Size = Vector3.new(24, 1, 24)
    floor.CFrame = CFrame.new(r0.Position.X, r0.Position.Y - ((h0 and h0.HipHeight or 2) + r0.Size.Y / 2) - 0.5, r0.Position.Z)
    floor.Parent = workspace

    local collision_cache = {}
    for _, p in ipairs(body_parts(fight_char)) do
        if not TORSO_PARTS[p.Name] and p.CanCollide then
            collision_cache[p] = true
            p.CanCollide = false
        end
    end

    local start_time = os.clock()
    local following = true
    local seen_low_health = false
    local smoothed_bee_y = target.root.Position.Y
    local chasing = false

    local conn
    conn = track(RunService.Heartbeat:Connect(LPH_NO_VIRTUALIZE(function(dt)
        if my_gen ~= follow_generation or not following then
            conn:Disconnect()
            return
        end

        local bee_hum = target.hum
        local ok_h = bee_hum ~= nil
        local bee_health, bee_max = ok_h and bee_hum.Health or 0, ok_h and bee_hum.MaxHealth or 0
        if ok_h and bee_max > 0 and bee_health / bee_max <= 0.2 then seen_low_health = true end

        if not alive() or not XS.script_enabled or not ok_h or bee_health <= 0 or not target.model.Parent
            or os.clock() - start_time >= CONFIG.kill_timeout or (target.stop_when and target.stop_when()) then
            following = false
            conn:Disconnect()
            return
        end

        local c, r, h = get_char()
        if not r or c ~= fight_char then
            following = false
            conn:Disconnect()
            return
        end

        local max_dy = CONFIG.hover_vertical_rate * dt
        smoothed_bee_y += math.clamp(target.root.Position.Y - smoothed_bee_y, -max_dy, max_dy)

        local goal = goal_at(smoothed_bee_y)
        local feet = h.HipHeight + r.Size.Y / 2
        if h.PlatformStand then h.PlatformStand = false end
        if r.Position.Y < goal.Y - feet - 4 then
            r.CFrame = CFrame.new(goal) * r.CFrame.Rotation
            r.AssemblyLinearVelocity = Vector3.zero
        end
        floor.CFrame = CFrame.new(r.Position.X, goal.Y - feet - 0.5, r.Position.Z)

        local to_goal = flat(goal - r.Position)
        local dist = to_goal.Magnitude
        if not chasing and dist > CONFIG.hover_start_chase then
            chasing = true
        elseif chasing and dist < CONFIG.hover_stop_chase then
            chasing = false
        end
        h:Move(chasing and dist > 0.01 and to_goal.Unit or Vector3.zero, false)
    end)))

    while following and my_gen == follow_generation do task.wait(0.1) end

    local _, _, end_hum = get_char()
    if end_hum then end_hum:Move(Vector3.zero, false) end
    restore_collision(collision_cache)
    pcall(function() floor:Destroy() end)

    local ok_h, final_health = pcall(function() return target.hum.Health end)
    if ok_h and final_health <= 0 then return true end
    return not target.model.Parent and seen_low_health
end

task.wait()

local ROSTER_STALE_SECONDS = 15

local roster = {}
local relay_recent_servers = {}
local relay_claims = {}
local relay_watched_topic, relay_since = nil, nil
local last_reported_job = nil
XS.engaging = false
SPROUT.staying = function()
    if not XS.script_enabled or XS.engaging then return true end
    if CONFIG.hop_mode == "rbc" or CONFIG.hop_mode == "pepper" then return true end
    return os.clock() - joined_at > CONFIG.min_server_time + 6
end
XS.relay_hopping = false
local normal_hopping = false
XS.planter_busy = false
XS.planters_pending, XS.dispensers_pending = false, false

local function relay_active()
    return CONFIG.relay_role == "main" or CONFIG.relay_role == "alt"
end

local function relay_topic()
    local key = (CONFIG.relay_key or ""):gsub("[^%w_%-]", "")
    if key == "" then return nil end
    return "vbhrelay-" .. key:sub(1, 80)
end

local function relay_http(method, url, body)
    local requester = request or http_request
    if not requester then return nil end
    local ok, resp = pcall(requester, { Url = url, Method = method, Body = body })
    if ok and type(resp) == "table" and type(resp.StatusCode) == "number" and resp.StatusCode >= 200
        and resp.StatusCode < 300 and type(resp.Body) == "string" then
        return resp.Body
    end
    return nil
end

local cloud = {
    socket = nil,
    connected = false,
    connecting = false,
    params = nil,
    pending = {},
    next_req = 0,
    servers_upload = nil,
    last_status = nil,
    roster_from_cloud = false,
    report_ok = {},
    coming = {},
    hold_until = 0,
    hoppers = {},
}
local on_cloud_go

local function cloud_url()
    local url = CONFIG.relay_url or ""
    if url == "" then return nil end
    url = url:gsub("^https://", "wss://"):gsub("^http://", "ws://"):gsub("/+$", "")
    return url
end

local function ws_lib()
    local lib = WebSocket or websocket
    return type(lib) == "table" and type(lib.connect) == "function" and lib or nil
end

local function cloud_send(payload)
    local sock = cloud.socket
    if not cloud.connected or not sock then return false end
    local text = type(payload) == "string" and payload or HttpService:JSONEncode(payload)
    local ok = pcall(function() sock:Send(text) end)
    if not ok then
        local lib = ws_lib()
        ok = lib ~= nil and lib.Send ~= nil and pcall(lib.Send, sock, text)
    end
    return ok
end

local function cloud_close()
    local sock = cloud.socket
    cloud.socket, cloud.connected, cloud.params = nil, false, nil
    CONFIG.relay_filter = nil
    CONFIG.relay_sprout_filter = nil
    if sock then pcall(function() sock:Close() end) end
end

cloud.pause = function()
    cloud.hold_until = os.clock() + 25
    if cloud.hop_note then pcall(cloud.hop_note) end
    cloud_close()
end
cloud.resume = function()
    cloud.hold_until = 0
    local t0 = os.clock()
    while alive() and not cloud.connected and os.clock() - t0 < 4 do task.wait(0.1) end
end

local refresh_roster_display

cloud.start_setters = function()
    return { vic = SPROUT.set_vic_start, sprout = SPROUT.set_start, pepper = SPROUT.set_pepper_start, rbc = SPROUT.set_rbc_start }
end
cloud.remove = function(reason)
    cloud.hold_until = os.clock() + 60
    task.defer(cloud_close)
    if not cloud.removed then
        cloud.removed = { was_on = XS.script_enabled, mode = CONFIG.hop_mode }
        if XS.script_enabled then
            local mode = CONFIG.hop_mode
            if SPROUT.session_report then SPROUT.session_report("Removed by relay") end
            if mode == "pepper" and SPROUT.pepper_stop then SPROUT.pepper_stop() end
            if mode == "rbc" and SPROUT.rbc_stop then SPROUT.rbc_stop() end
            XS.script_enabled = false
            local setter = cloud.start_setters()[mode]
            if setter then setter(false, false) end
        end
    end
    set_status(("Removed by relay: %s"):format(reason):sub(1, 60))
end
cloud.follow_main = function()
    if not CONFIG.follow_main or CONFIG.relay_role ~= "alt" or cloud.removed or not SPROUT.apply_start then return end
    local picked = (cloud.report_to or "") ~= ""
    local main = picked and roster[cloud.report_to] or nil
    if picked and not main then return end
    if not main then
        local names = {}
        for n, info in pairs(roster) do if info.role == "main" then table.insert(names, n) end end
        table.sort(names)
        main = names[1] and roster[names[1]] or nil
    end
    if not main or main.on == nil then return end
    local want = main.on and (main.mode == "vic" or main.mode == "sprout") and main.mode or nil
    local setters = cloud.start_setters()
    local other_mode = main.on == true and not want
    if want or other_mode then
        cloud.main_off_since = nil
    else
        local now = os.clock()
        cloud.main_off_since = cloud.main_off_since or now
        if now - cloud.main_off_since < 8 then
            task.delay(8.5, function() if cloud.main_off_since then cloud.follow_main() end end)
            return
        end
    end
    if want then
        if not XS.script_enabled or CONFIG.hop_mode ~= want then
            if setters[want] then setters[want](true, false) end
            SPROUT.apply_start(want, true)
        end
    elseif XS.script_enabled and (CONFIG.hop_mode == "vic" or CONFIG.hop_mode == "sprout") then
        if setters[CONFIG.hop_mode] then setters[CONFIG.hop_mode](false, false) end
        SPROUT.apply_start(CONFIG.hop_mode, false)
    end
end
SPROUT.follow_main = function() cloud.follow_main() end
cloud.restore = function()
    local r = cloud.removed
    cloud.removed = nil
    if r and r.was_on and not XS.script_enabled then
        local setter = cloud.start_setters()[r.mode]
        if setter then setter(true, false) end
        SPROUT.apply_start(r.mode, true)
    end
end

pcall(function()
    local gs = game:GetService("GuiService")
    local function check()
        local text = tostring(gs:GetErrorMessage() or "")
        local low = text:lower()
        if low:find("session locked") or low:find("still saving") then
            SPROUT.lock_kick_at = os.time()
            pcall(writefile, "vbhgr_lockwait_" .. user_id .. ".txt", tostring(SPROUT.lock_kick_at))
        end
        local code = gs:GetErrorCode()
        local own = low:gsub("you have been kicked by this experience or its moderators%.?", "")
        local is_ban = own:find("banned") or own:find("terminated") or own:find("account has been deleted")
            or own:find("moderat") or (code ~= nil and code.Value == 600)
        if is_ban and SPROUT.session_report then SPROUT.session_report("Banned") end
        if is_ban and relay_active() then
            cloud_send({ kind = "banned", reason = text:sub(1, 120) })
        end
        local kicked = (code ~= nil and code.Value == 267) or low:find("kick") ~= nil
        local reason = own:gsub("you have been kicked from the game", ""):gsub("moderation message:", "")
            :gsub("%(error code: %d+%)", ""):gsub("[%s%p]", "")
        if kicked and reason == "" and not is_ban and not SPROUT.blank_kick_sent and relay_active() then
            SPROUT.blank_kick_sent = true
            cloud_send({ kind = "kicked_blank" })
        end
    end
    gs.ErrorMessageChanged:Connect(check)
    task.spawn(check)
end)

SPROUT.SEEN_KEEP = 60
SPROUT.relay_seen = function()
    local now = os.clock()
    if SPROUT.seen_cache and now - (SPROUT.seen_at or 0) < 3 then return SPROUT.seen_cache end
    SPROUT.seen_at = now
    local d = read_json("vbhgr_relay_seen.json")
    SPROUT.seen_cache = type(d) == "table" and d or {}
    return SPROUT.seen_cache
end
SPROUT.relay_seen_note = function(members)
    local seen = SPROUT.relay_seen()
    local t = os.time()
    for _, m in ipairs(members) do
        if type(m) == "table" and type(m.name) == "string" then
            local st = type(m.status) == "string" and m.status or ""
            local stopped = m.on == false and (st == "Off" or st:find("Paused", 1, true) ~= nil)
            seen[m.name] = { role = m.role, on = not stopped, at = t, key = relay_topic() }
        end
    end
    if os.clock() - (SPROUT.seen_saved or 0) >= 3 then
        SPROUT.seen_saved = os.clock()
        local file = read_json("vbhgr_relay_seen.json")
        if type(file) == "table" then
            for n, s in pairs(file) do
                if type(s) == "table" and (not seen[n] or (tonumber(s.at) or 0) > (tonumber(seen[n].at) or 0)) then seen[n] = s end
            end
        end
        for n, s in pairs(seen) do
            if type(s) ~= "table" or t - (tonumber(s.at) or 0) > 3600 then seen[n] = nil end
        end
        write_json("vbhgr_relay_seen.json", seen)
        SPROUT.seen_cache, SPROUT.seen_at = seen, os.clock()
    end
end

SPROUT.friend_codes = function()
    local out = {}
    for c in string.gmatch(string.upper(CONFIG.friend_codes or ""), "[^,;%s]+") do
        local t = c:gsub("[^%w]", "")
        if #t == 8 then
            local code = t:sub(1, 4) .. "-" .. t:sub(5)
            if not table.find(out, code) then table.insert(out, code) end
        end
        if #out >= 5 then break end
    end
    return out
end
SPROUT.friend_new_code = function()
    return cloud.connected and cloud_send({ kind = "share_new" }) or false
end
SPROUT.friend_sent = {}
SPROUT.friend_report_here = function()
    local FRIEND_RANK = { Basic = 1, Rare = 2, Unknown = 3, Epic = 3, Legendary = 4, Moon = 5, Gummy = 5, Supreme = 6 }
    local function friend_sprout_type(part)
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
    if not CONFIG.friend_report or not cloud.connected then return end
    local job = game.JobId
    if SPROUT.friend_sent[job] then return end
    local codes = SPROUT.friend_codes()
    if #codes == 0 then return end
    local msg
    if CONFIG.hop_mode == "vic" then
        local folder = workspace:FindFirstChild("Sprouts")
        local best, br = nil, -1
        for _, p in ipairs(folder and folder:GetChildren() or {}) do
            if p.Name == "Sprout" and p:IsA("BasePart") then
                local t = friend_sprout_type(p)
                local r = FRIEND_RANK[t] or 3
                if r > br then best, br = t, r end
            end
        end
        if best then msg = { kind = "cross_report", mode = "sprout", stype = best, level = br, gifted = false } end
    elseif CONFIG.hop_mode == "sprout" then
        local bees = find_vicious_bees()
        local b = bees[1]
        for _, e in ipairs(bees) do if e.gifted then b = e break end end
        if b then msg = { kind = "cross_report", mode = "vic", level = tonumber(b.level), gifted = b.gifted == true } end
    end
    if not msg then return end
    msg.jobId, msg.placeId, msg.to = job, game.PlaceId, codes
    if cloud_send(msg) then SPROUT.friend_sent[job] = true end
end

local function cloud_handle(text)
    if text == "pong" then return end
    local ok, msg = pcall(HttpService.JSONDecode, HttpService, text)
    if not ok or type(msg) ~= "table" then return end
    if msg.kind == "roster" and type(msg.members) == "table" then
        local prev = table.clone(roster)
        table.clear(roster)
        local now = os.time()
        for _, m in ipairs(msg.members) do
            if type(m) == "table" and type(m.name) == "string" then
                roster[m.name] = { role = m.role, status = m.status, jobId = m.job, ts = now,
                    field = type(m.field) == "string" and m.field or nil,
                    mode = type(m.mode) == "string" and m.mode or nil, on = type(m.on) == "boolean" and m.on or nil }
            end
        end
        cloud.roster_from_cloud = true
        pcall(SPROUT.relay_seen_note, msg.members)
        for n, i in pairs(prev) do
            if not roster[n] and type(i.status) == "string" and i.status:find("Hopping", 1, true) then
                cloud.hoppers[n] = cloud.hoppers[n] or { role = i.role, since = now }
            end
        end
        for n in pairs(roster) do cloud.hoppers[n] = nil end
        local w = msg.wanted
        CONFIG.relay_filter = type(w) == "table" and {
            min = tonumber(w.min), max = tonumber(w.max), gifted = w.gifted == true,
        } or nil
        CONFIG.relay_sprout_filter = type(msg.wanted_sprouts) == "table" and msg.wanted_sprouts or nil
        if CONFIG.relay_role == "alt" and CONFIG.relay_sprout_filter then
            local changed = false
            for _, t in ipairs(SPROUT_TYPE_OPTIONS) do
                local want = CONFIG.relay_sprout_filter[t] == true
                if (CONFIG.sprout.types[t] == true) ~= want then
                    CONFIG.sprout.types[t] = want
                    changed = true
                end
            end
            if changed then mark_settings_dirty() end
        end
        cloud.report_to = type(msg.report_to) == "string" and msg.report_to or ""
        if cloud.removed then cloud.restore() end
        if cloud.follow_main then task.defer(cloud.follow_main) end
        refresh_roster_display()
    elseif msg.kind == "assign" and msg.reqId ~= nil then
        if cloud.pending[msg.reqId] == false then cloud.pending[msg.reqId] = msg.jobId or "" end
    elseif msg.kind == "go" and type(msg.jobId) == "string" then
        local accepted = on_cloud_go and on_cloud_go(msg.jobId, msg.placeId, msg.from, msg.mode, tonumber(msg.level), msg.stype, msg.gifted == true)
        if not accepted then cloud_send({ kind = "decline", jobId = msg.jobId }) end
    elseif msg.kind == "coming" and type(msg.jobId) == "string" then
        cloud.coming[msg.jobId] = type(msg.names) == "table" and msg.names or {}
    elseif msg.kind == "report_ok" and type(msg.jobId) == "string" then
        cloud.report_ok[msg.jobId] = true
    elseif msg.kind == "claimed" and type(msg.jobId) == "string" then
        relay_claims[msg.jobId] = true
    elseif msg.kind == "removed" then
        cloud.remove(type(msg.reason) == "string" and msg.reason or "removed")
    elseif msg.kind == "share_code" then
        cloud.share_code = type(msg.code) == "string" and msg.code or ""
        if SPROUT.friend_code_label then
            SPROUT.friend_code_label(cloud.share_code ~= "" and cloud.share_code or "relay can't make one yet")
        end
    elseif msg.kind == "no_main" then
    end
end

local function cloud_send_status(force)
    local filter = CONFIG.relay_role == "main"
        and { min = CONFIG.min_level, max = CONFIG.max_level, gifted = CONFIG.gifted_only == true } or nil
    local shown = (CONFIG.relay_role == "alt" and CONFIG.combo.farm and CONFIG.combo.alt and "\u{1F965} " or "")
        .. (CONFIG.relay_role == "main" and CONFIG.combo.farm and rawget(SPROUT, "combo_live") and SPROUT.combo_live()
            and (rawget(SPROUT, "combo_remote_tag") and SPROUT.combo_remote_tag() or "COMBO \u{00B7} ") or "")
        .. XS.current_status_text
    local s = shown .. "|" .. tostring(XS.engaging) .. "|" .. CONFIG.relay_role
        .. (filter and ("|" .. tostring(filter.min) .. "|" .. tostring(filter.max) .. "|" .. tostring(filter.gifted)) or "")
        .. "|" .. tostring(CONFIG.multi_main)
    local sprouts = nil
    if CONFIG.relay_role == "main" and (CONFIG.hop_mode == "sprout" or rawget(SPROUT, "filter")) and SPROUT.filter then
        sprouts = SPROUT.filter()
        for _, t in ipairs({ "Basic", "Rare", "Epic", "Legendary", "Moon", "Gummy", "Supreme", "Unknown" }) do
            s ..= sprouts[t] and "1" or "0"
        end
    end
    s ..= "|" .. CONFIG.hop_mode
    local next_field = (CONFIG.hop_mode == "rbc" and SPROUT.rbc_next_field) or ""
    s ..= "|" .. next_field .. "|" .. tostring(XS.script_enabled)
    local farm_rank = CONFIG.relay_role == "main" and CONFIG.hop_mode == "sprout" and CONFIG.sprout.interrupt_higher
        and XS.engaging and SPROUT.farm_rank or false
    local interrupt_for = false
    if farm_rank and SPROUT.RANK then
        interrupt_for = {}
        for _, t in ipairs(SPROUT_TYPE_OPTIONS) do
            if CONFIG.sprout.interrupt_types[t] and (SPROUT.RANK[t] or 0) > farm_rank then
                interrupt_for[t] = true
                s ..= t
            end
        end
    end
    s ..= "|" .. tostring(farm_rank)
    local leave_gifted = CONFIG.relay_role == "main" and CONFIG.hop_mode == "vic" and CONFIG.interrupt_gifted == true
        and XS.engaging and SPROUT.vic_fight_gifted == false
    s ..= "|" .. tostring(leave_gifted)
    if not force and s == cloud.last_status then return end
    if cloud_send({ kind = "status", status = shown, engaging = XS.engaging, job = game.JobId,
        role = CONFIG.relay_role, filter = filter or false,
        multi = CONFIG.relay_role == "main" and CONFIG.multi_main == true,
        mode = CONFIG.hop_mode, sprouts = sprouts or false, field = next_field, on = XS.script_enabled,
        farm_rank = farm_rank, interrupt_for = interrupt_for, interrupt_gifted = leave_gifted }) then
        cloud.last_status = s
    end
end

cloud.hop_note = function()
    if not cloud.connected then return end
    local was = XS.current_status_text
    XS.current_status_text = "Hopping"
    pcall(cloud_send_status, true)
    XS.current_status_text = was
    task.wait(0.15)
end

local function cloud_connect()
    local url, lib, topic = cloud_url(), ws_lib(), relay_topic()
    if not url or not lib or not topic or not relay_active() then return false end
    local params = url .. "|" .. topic .. "|" .. CONFIG.relay_role
    local full = ("%s/ws?key=%s&name=%s&role=%s&job=%s"):format(url, HttpService:UrlEncode(topic),
        HttpService:UrlEncode(local_player.Name), CONFIG.relay_role, HttpService:UrlEncode(game.JobId))
    if (CONFIG.relay_code or "") ~= "" then full ..= "&code=" .. HttpService:UrlEncode(CONFIG.relay_code) end
    full ..= "&uid=" .. tostring(local_player.UserId)

    cloud.connecting = true
    local result, done = nil, false
    task.spawn(function()
        local ok, sock = pcall(lib.connect, full)
        result = ok and sock or nil
        done = true
        if result and (not cloud.connecting or not alive()) then pcall(function() result:Close() end) end
    end)
    local t0 = os.clock()
    while not done and os.clock() - t0 < 8 do task.wait(0.1) end
    cloud.connecting = false
    local sock = done and result or nil
    if not sock then return false end

    local hooked = pcall(function()
        sock.OnMessage:Connect(function(m) if alive() then cloud_handle(tostring(m)) end end)
    end)
    if not hooked then
        pcall(function() sock:Close() end)
        return false
    end
    pcall(function()
        sock.OnClose:Connect(function()
            if cloud.socket == sock then cloud.socket, cloud.connected = nil, false end
        end)
    end)

    cloud.socket, cloud.connected, cloud.params = sock, true, params
    cloud.last_status = nil
    cloud_send_status(true)
    cloud_send({ kind = "share_get" })
    if cloud.servers_upload then
        cloud_send({ kind = "servers", list = cloud.servers_upload })
        cloud.servers_upload = nil
    end
    return true
end

task.spawn(function()
    local backoff, last_ping = 2, os.clock()
    while alive() do
        local want = cloud_url() and ws_lib() and relay_active() and relay_topic()
        local params = want and (cloud_url() .. "|" .. relay_topic() .. "|" .. CONFIG.relay_role) or nil
        if cloud.socket and cloud.params ~= params then cloud_close() end
        if not want and not cloud.socket then
            SPROUT.idle(60)
            continue
        end
        if want and not cloud.connected and os.clock() >= cloud.hold_until then
            if cloud_connect() then
                backoff = 2
            else
                task.wait(backoff)
                backoff = math.min(backoff * 2, 30)
            end
        elseif cloud.connected then
            cloud_send_status(false)
            if os.clock() - last_ping >= 20 then
                last_ping = os.clock()
                if not cloud_send("ping") then cloud_close() end
            end
        end
        task.wait(0.5)
    end
    cloud_close()
end)

local function cloud_next_server(exclude)
    if not cloud.connected then return nil end
    cloud.next_req += 1
    local id = cloud.next_req
    cloud.pending[id] = false
    if not cloud_send({ kind = "next", reqId = id, exclude = exclude }) then
        cloud.pending[id] = nil
        return nil
    end
    local t0 = os.clock()
    while cloud.pending[id] == false and os.clock() - t0 < 2.5 and alive() do task.wait(0.05) end
    local job = cloud.pending[id]
    cloud.pending[id] = nil
    return (type(job) == "string" and job ~= "") and job or nil
end

local relay_warned = false
local function relay_publish(payload)
    local topic = relay_topic()
    if not topic or not relay_active() then return false end
    if cloud.connected and cloud_send(payload) then return true end
    if payload.kind == "decline" then return false end
    local ok = relay_http("POST", "https://ntfy.sh/" .. topic, HttpService:JSONEncode(payload)) ~= nil
    if not ok and not relay_warned then
        relay_warned = true
    end
    return ok
end

refresh_roster_display = function()
    if not relay_active() or not relay_topic() then
        set_roster_display(relay_topic() and "relay off (pick Main or Alt)" or "no key set")
        return
    end
    local now = os.time()
    local mine, others = nil, {}
    for name, info in pairs(roster) do
        if cloud.connected or now - info.ts <= ROSTER_STALE_SECONDS then
            local line = ("• <b>%s</b>%s  %s · %s"):format(name, name == local_player.Name and " (you)" or "",
                info.role == "main" and "Main" or "Alt", tostring(info.status))
            if name == local_player.Name and info.role ~= "main" and (cloud.report_to or "") ~= "" then
                line ..= (" · scouting for <b>%s</b>"):format(cloud.report_to)
            end
            if name == local_player.Name then mine = line else table.insert(others, { name = name, line = line }) end
        end
    end
    for name, h in pairs(cloud.hoppers) do
        if roster[name] or now - h.since > 120 then
            cloud.hoppers[name] = nil
        elseif name ~= local_player.Name then
            table.insert(others, { name = name, line = ("• <b>%s</b>  %s · Hopping"):format(name, h.role == "main" and "Main" or "Alt") })
        end
    end
    local listed = {}
    for _, o in ipairs(others) do listed[o.name] = true end
    local oks, seen = pcall(SPROUT.relay_seen)
    for name, s in pairs(oks and seen or {}) do
        if type(s) == "table" and not roster[name] and not listed[name] and name ~= local_player.Name and s.on ~= false
            and s.key == relay_topic() and now - (tonumber(s.at) or 0) <= SPROUT.SEEN_KEEP then
            listed[name] = true
            table.insert(others, { name = name, line = ("• <b>%s</b>  %s · Hopping"):format(name, s.role == "main" and "Main" or "Alt") })
        end
    end
    table.sort(others, function(a, b) return a.name < b.name end)
    local lines = {}
    if mine then table.insert(lines, mine) end
    for _, o in ipairs(others) do table.insert(lines, o.line) end
    set_roster_display(#lines > 0 and table.concat(lines, "\n") or "no one else on this key yet", #lines)
end

on_relay_config_changed = function()
    last_reported_job = nil
    relay_watched_topic, relay_since = nil, nil
    table.clear(roster)
    table.clear(cloud.hoppers)
    refresh_roster_display()
end
refresh_roster_display()

task.wait()

local AVOID_SERVER_SECONDS = 600

local function recent_servers()
    local list = read_json(RECENT_SERVERS_FILE) or {}
    local now, map, pruned = os.time(), {}, {}
    for _, e in ipairs(list) do
        if type(e) == "table" and e.id and type(e.left_at) == "number" and now - e.left_at < AVOID_SERVER_SECONDS then
            if not map[e.id] then
                map[e.id] = e.left_at
                table.insert(pruned, e)
            end
        end
    end
    for id, left_at in pairs(relay_recent_servers) do
        if now - left_at < AVOID_SERVER_SECONDS then
            if not map[id] then map[id] = left_at end
        else
            relay_recent_servers[id] = nil
        end
    end
    return map, pruned
end

local function remember_server(job_id)
    local _, pruned = recent_servers()
    local now = os.time()
    table.insert(pruned, 1, { id = job_id, left_at = now })
    write_json(RECENT_SERVERS_FILE, pruned)
    if relay_active() then task.spawn(relay_publish, { kind = "visited", jobId = job_id, leftAt = now }) end
end

local function http_get(url)
    local requester = request or http_request
    if requester then
        local ok, resp = pcall(requester, { Url = url, Method = "GET" })
        if ok and type(resp) == "table" and resp.StatusCode == 200 and type(resp.Body) == "string" then
            return resp.Body
        end
        return nil
    end
    local ok, body = pcall(game.HttpGet, game, url)
    return ok and body or nil
end

local function pick_server(servers, current_job)
    local recent = recent_servers()
    local fresh, stale = {}, {}
    for _, srv in ipairs(servers) do
        if srv.id ~= current_job and type(srv.playing) == "number" and type(srv.maxPlayers) == "number"
            and srv.playing < srv.maxPlayers - 1 then
            if recent[srv.id] then
                table.insert(stale, { id = srv.id, left_at = recent[srv.id] })
            else
                table.insert(fresh, srv)
            end
        end
    end

    if #fresh == 0 then
        if #stale == 0 then return nil end
        table.sort(stale, function(a, b) return a.left_at < b.left_at end)
        return stale[1].id
    end

    table.sort(fresh, function(a, b) return a.playing < b.playing end)
    local slice = math.min(#fresh, math.max(5, math.ceil(#fresh * 0.2)))
    return fresh[math.random(1, slice)].id
end

XS.teleport_failed = false
XS.teleporting_until = 0
local teleport_fail_result = nil
track(TeleportService.TeleportInitFailed:Connect(function(player, result, message)
    if player == local_player then
        SPROUT.quiet(0)
        XS.teleport_failed = true
        teleport_fail_result = result
    end
end))

local function load_pool()
    local saved = read_json(SERVER_POOL_FILE) or {}
    local pool = type(saved.servers) == "table" and saved.servers or {}
    local now = os.time()
    for id, info in pairs(pool) do
        if type(info) ~= "table" or type(info.fetched_at) ~= "number" or now - info.fetched_at > 300 then
            pool[id] = nil
        end
    end
    return pool, saved.cursor, tonumber(saved.last_fetch) or 0
end

task.spawn(function()
    local pool, cursor, last_fetch = load_pool()
    local now = os.time()
    if now - last_fetch < 20 then return end

    local url = ("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100"):format(place_id)
    if type(cursor) == "string" and cursor ~= "" then
        url ..= "&cursor=" .. HttpService:UrlEncode(cursor)
    end
    local body = http_get(url)
    local ok, decoded = pcall(function() return body and HttpService:JSONDecode(body) end)
    if not alive() then return end

    pool, cursor = load_pool()
    if ok and type(decoded) == "table" and type(decoded.data) == "table" then
        for _, srv in ipairs(decoded.data) do
            pool[tostring(srv.id)] = { id = srv.id, playing = srv.playing, maxPlayers = srv.maxPlayers, fetched_at = now }
        end
        cursor = (type(decoded.nextPageCursor) == "string" and decoded.nextPageCursor ~= "") and decoded.nextPageCursor or nil
        local page = {}
        for _, srv in ipairs(decoded.data) do
            table.insert(page, { id = tostring(srv.id), playing = srv.playing, maxPlayers = srv.maxPlayers })
        end
        if cloud.connected then cloud_send({ kind = "servers", list = page }) else cloud.servers_upload = page end
    else
    end
    write_json(SERVER_POOL_FILE, { servers = pool, cursor = cursor, last_fetch = now })
end)

SPROUT.note_teleport = function()
    pcall(writefile, "vbhgr_lasttp_" .. user_id .. ".txt", tostring(os.clock()))
end

SPROUT.lock_kick_at = (function()
    local ok, v = pcall(function() return tonumber(readfile("vbhgr_lockwait_" .. user_id .. ".txt")) end)
    return ok and v or nil
end)()
SPROUT.min_wait = function()
    local recent = SPROUT.lock_kick_at and os.time() - SPROUT.lock_kick_at < 24 * 3600
    if CONFIG.relay_role == "alt" and not recent then return CONFIG.alt_min_server_time end
    return CONFIG.min_server_time
end

local function wait_min_server_time()
    local until_t = joined_at + SPROUT.min_wait()
    while alive() and XS.script_enabled and os.clock() < until_t do task.wait(0.1) end
    return alive() and XS.script_enabled
end

SPROUT.pace_hop = function()
    local GAP, FILE, MAXW = 1.5, "vbhgr_hoppace_" .. user_id .. ".txt", 6
    local main = CONFIG.relay_role == "main"
    if not main then
        local d = isfile and isfile("xkiller_fps.json") and read_json("xkiller_fps.json")
        for _, u in ipairs(type(d) == "table" and type(d.mains) == "table" and d.mains or {}) do
            if tostring(u) == tostring(user_id) then main = true end
        end
    end
    if not main then GAP, MAXW = 3, 12 end
    local t0 = os.clock()
    while os.clock() - t0 < MAXW do
        local last = 0
        pcall(function()
            for n in string.gmatch(readfile(FILE), "%d+") do last = math.max(last, tonumber(n) or 0) end
        end)
        local now = DateTime.now().UnixTimestampMillis
        local left = GAP - (now - last) / 1000
        if left <= 0 then break end
        task.wait(left + math.random() * 0.4)
    end
    pcall(function()
        local keep = {}
        local now = DateTime.now().UnixTimestampMillis
        for n in string.gmatch(isfile(FILE) and readfile(FILE) or "", "%d+") do
            if now - (tonumber(n) or 0) < 30000 then table.insert(keep, n) end
        end
        table.insert(keep, tostring(now))
        writefile(FILE, table.concat(keep, "\n"))
    end)
end

local function hop_server()
    if not wait_min_server_time() then return end
    if XS.relay_hopping then
        while alive() and XS.relay_hopping do task.wait(0.25) end
        return
    end
    if not SPROUT.skip_errands and CONFIG.planters.auto and (not SPROUT.planters_due_now or SPROUT.planters_due_now()) then XS.planters_pending = true end
    local any_disp = false
    for _, on in pairs(CONFIG.dispensers) do if on then any_disp = true end end
    if CONFIG.sprout.sticker_printer then any_disp = true end
    if not SPROUT.skip_errands and any_disp and (not SPROUT.dispensers_due_now or SPROUT.dispensers_due_now()) then XS.dispensers_pending = true end
    if not XS.planters_pending and not XS.dispensers_pending and not XS.planter_busy then
    end
    local pw = os.clock()
    local waited_note = false
    local last_scan = 0
    local errand_seen = false
    while alive() and XS.script_enabled and not SPROUT.skip_errands and (XS.planter_busy or XS.planters_pending or XS.dispensers_pending) and os.clock() - pw < 120 do
        if XS.planter_busy then errand_seen = true end
        if not errand_seen and os.clock() - pw > 2 then break end
        if not waited_note then
            waited_note = true
            set_status("Planters/Dispensers")
        end
        if os.clock() - last_scan >= 1 then
            last_scan = os.clock()
            if found_here() then return end
        end
        task.wait(0.1)
    end
    if not alive() or not XS.script_enabled then return end
    normal_hopping = true

    set_status("Hopping")
    local current_job = game.JobId
    remember_server(current_job)
    save_settings_now()

    local pool, cursor, last_fetch = load_pool()

    local list = {}
    for _, info in pairs(pool) do table.insert(list, info) end
    local pick = cloud_next_server(current_job)
    if not pick then pick = pick_server(list, current_job) end

    pcall(SPROUT.pace_hop)
    if not alive() or not XS.script_enabled then normal_hopping = false return end
    XS.teleport_failed = false
    XS.teleporting_until = os.clock() + 25
    cloud.pause()
    SPROUT.note_teleport()
    if pick then
        SPROUT.quiet(20)
        pcall(TeleportService.TeleportToPlaceInstance, TeleportService, place_id, pick, local_player)
    else
        SPROUT.quiet(20)
        pcall(TeleportService.Teleport, TeleportService, place_id, local_player)
    end

    local t0 = os.clock()
    while alive() and not XS.teleport_failed and os.clock() - t0 < 20 do task.wait(0.25) end
    cloud.resume()
    if XS.teleport_failed and pick then
        pool[tostring(pick)] = nil
        write_json(SERVER_POOL_FILE, { servers = pool, cursor = cursor, last_fetch = last_fetch })
        remember_server(pick)
    end
    normal_hopping = false
end

;(function()
    local file = "vbhgr_loadtimes_" .. user_id .. ".json"
    local data = read_json(file)
    local times = type(data) == "table" and type(data.t) == "table" and data.t or {}
    local function limit()
        if #times < 5 then return 25 end
        local sorted = table.clone(times)
        table.sort(sorted)
        local p90 = tonumber(sorted[math.max(1, math.ceil(#sorted * 0.9))]) or 10
        return math.clamp(p90 * 1.5, 8, 40)
    end
    local function ready()
        local ch = local_player.Character
        if not ch or not ch:FindFirstChild("HumanoidRootPart") then return false end
        local csc = ReplicatedStorage:FindFirstChild("ClientStatCache")
        if not csc then return false end
        local ok, mods = pcall(getloadedmodules)
        if not ok or type(mods) ~= "table" then return true end
        return table.find(mods, csc) ~= nil
    end
    task.spawn(function()
        local lim = limit()
        while alive() do
            local waited = os.clock() - joined_at
            if ready() then
                if waited > 0 and waited < 45 then
                    table.insert(times, math.floor(waited * 10 + 0.5) / 10)
                    while #times > 30 do table.remove(times, 1) end
                    write_json(file, { t = times })
                end
                return
            end
            if waited >= lim and XS.script_enabled and (CONFIG.hop_mode == "vic" or CONFIG.hop_mode == "sprout")
                and not normal_hopping and not XS.relay_hopping then
                normal_hopping = true
                set_status("Stuck loading - hopping")
                pcall(remember_server, game.JobId)
                pcall(SPROUT.note_teleport)
                pcall(function() cloud.pause() end)
                XS.teleport_failed = false
                XS.teleporting_until = os.clock() + 25
                SPROUT.quiet(20)
                pcall(TeleportService.Teleport, TeleportService, place_id, local_player)
                local t0 = os.clock()
                while alive() and not XS.teleport_failed and os.clock() - t0 < 20 do task.wait(0.25) end
                pcall(function() cloud.resume() end)
                normal_hopping = false
                lim = (os.clock() - joined_at) + limit()
            end
            task.wait(0.5)
        end
    end)
end)()

task.wait()

local last_relay_hop_job = nil
local relay_cancel = false
XS.relay_committed = false
local relay_join_status = "Joining"

;(function()
    local hold_since, seen, free_until = nil, false, 0
    SPROUT.errands_hold = function()
        local now = os.clock()
        local due = XS.planter_busy
        if not due and CONFIG.planters.auto and (XS.planters_pending or not SPROUT.planters_due_now or SPROUT.planters_due_now()) then
            due = true
        end
        if not due then
            local any_disp = CONFIG.sprout.sticker_printer == true
            for _, on in pairs(CONFIG.dispensers) do if on then any_disp = true end end
            if any_disp and (XS.dispensers_pending or not SPROUT.dispensers_due_now or SPROUT.dispensers_due_now()) then due = true end
        end
        if not due or now < free_until or not get_char() then
            hold_since, seen = nil, false
            return false
        end
        if not hold_since then hold_since, seen = now, false end
        if XS.planter_busy then seen = true end
        if now - hold_since > (seen and 120 or 6) then
            hold_since, seen = nil, false
            free_until = now + 60
            return false
        end
        if not XS.planter_busy then set_status("Planters/Dispensers") end
        return true
    end
end)()

local function try_relay_hop(job_id, reported_place, from, mode, level, stype, gifted)
    if CONFIG.relay_role ~= "main" or not XS.script_enabled or XS.relay_hopping or normal_hopping then return false end
    if SPROUT.boss_looting then return false end
    if CONFIG.hop_mode == "pepper" or CONFIG.hop_mode == "rbc" then return false end
    if type(job_id) ~= "string" or job_id == "" or job_id == game.JobId or job_id == last_relay_hop_job then return false end
    local interrupt = XS.engaging and CONFIG.hop_mode == "sprout" and mode == "sprout" and CONFIG.sprout.interrupt_higher
        and SPROUT.farm_rank ~= nil and level ~= nil and level > SPROUT.farm_rank
        and type(stype) == "string" and CONFIG.sprout.interrupt_types[stype] == true
    local for_gifted = XS.engaging and CONFIG.hop_mode == "vic" and mode ~= "sprout" and CONFIG.interrupt_gifted == true
        and gifted == true and SPROUT.vic_fight_gifted == false
    if XS.engaging and not interrupt and not for_gifted then
        return false
    end
    if CONFIG.hop_mode == "vic" and not for_gifted and SPROUT.errands_hold and SPROUT.errands_hold() then return false end
    last_relay_hop_job = job_id
    XS.relay_hopping, relay_cancel, XS.relay_committed = true, false, false
    relay_join_status = interrupt and ("Leaving for " .. tostring(stype or "rarer") .. " Sprout")
        or for_gifted and "Leaving for Gifted Vicious Bee"
        or ("Joining " .. ((type(from) == "string" and from ~= "") and from or "alt"))
    set_status(relay_join_status)

    task.spawn(function()
        local until_t = joined_at + SPROUT.min_wait()
        local function called_off()
            if interrupt then return SPROUT.farm_rank == nil end
            if for_gifted then return false end
            return XS.engaging
        end
        while alive() and XS.script_enabled and not relay_cancel and not called_off() and os.clock() < until_t do
            task.wait(0.1)
        end
        if not alive() or not XS.script_enabled or relay_cancel or called_off() then
            if relay_cancel or XS.engaging then
            end
            relay_publish({ kind = "decline", jobId = job_id })
            last_relay_hop_job = nil
            XS.relay_hopping, relay_cancel = false, false
            return
        end

        XS.relay_committed = true
        if for_gifted then SPROUT.vic_leaving = true end
        relay_publish({ kind = "claimed", jobId = job_id, by = local_player.Name })
        remember_server(game.JobId)
        save_settings_now()

        XS.teleport_failed, teleport_fail_result = false, nil
        XS.teleporting_until = os.clock() + 25
        cloud.pause()
        SPROUT.quiet(20)
        SPROUT.note_teleport()
        pcall(TeleportService.TeleportToPlaceInstance, TeleportService,
            tonumber(reported_place) or place_id, job_id, local_player)
        local t0 = os.clock()
        while alive() and not XS.teleport_failed and os.clock() - t0 < 20 do task.wait(0.25) end
        cloud.resume()
        if XS.teleport_failed then
            XS.teleporting_until = 0
            if CONFIG.multi_main then cloud_send({ kind = "join_failed", jobId = job_id }) end
        end
        XS.relay_hopping, XS.relay_committed = false, false
    end)
    return true
end
on_cloud_go = try_relay_hop

local function relay_poll_once(topic)
    local url = ("https://ntfy.sh/%s/json?poll=1&since=%s"):format(topic, HttpService:UrlEncode(relay_since or tostring(os.time())))
    local body = relay_http("GET", url)
    if not body then return end
    for line in body:gmatch("[^\r\n]+") do
        local ok, msg = pcall(HttpService.JSONDecode, HttpService, line)
        if ok and type(msg) == "table" then
            if msg.id then relay_since = msg.id end
            if msg.event == "message" and type(msg.message) == "string" then
                local ok2, data = pcall(HttpService.JSONDecode, HttpService, msg.message)
                if ok2 and type(data) == "table" then
                    if data.kind == "presence" and type(data.name) == "string" and data.name ~= "" then
                        roster[data.name] = { role = data.role, status = data.status, jobId = data.jobId, ts = os.time() }
                    elseif data.kind == "report" then
                        try_relay_hop(data.jobId, data.placeId, data.from)
                    elseif data.kind == "visited" and type(data.jobId) == "string" then
                        relay_recent_servers[data.jobId] = tonumber(data.leftAt) or os.time()
                    elseif data.kind == "claimed" and type(data.jobId) == "string" then
                        relay_claims[data.jobId] = true
                    end
                end
            end
        end
    end
end

task.spawn(function()
    local last_presence = 0
    while alive() do
        if not (relay_active() and relay_topic()) then
            if next(roster) then table.clear(roster) refresh_roster_display() end
            SPROUT.idle(60)
            continue
        end
        task.wait(3)
        local topic = relay_topic()
        if relay_active() and topic and not cloud.connected then
            if cloud.roster_from_cloud then
                cloud.roster_from_cloud = false
                table.clear(roster)
            end
            if topic ~= relay_watched_topic then
                relay_watched_topic = topic
                relay_since = tostring(os.time())
            end
            pcall(relay_poll_once, topic)
            if os.time() - last_presence >= 5 then
                last_presence = os.time()
                relay_publish({ kind = "presence", name = local_player.Name, role = CONFIG.relay_role,
                    status = XS.current_status_text, jobId = game.JobId })
            end
        end
        if not cloud.connected then
            local now = os.time()
            for name, info in pairs(roster) do
                if now - info.ts > ROSTER_STALE_SECONDS then roster[name] = nil end
            end
        end
        refresh_roster_display()
    end
end)

local function report_and_leave(target)
    local job = game.JobId
    local report = { kind = "report", jobId = job, placeId = place_id, level = target.level,
        gifted = target.gifted, from = local_player.Name }
    set_status("Reported to Main")

    local t0 = os.clock()
    while alive() and cloud_url() and ws_lib() and not cloud.connected and os.clock() - t0 < 6 do task.wait(0.1) end

    if cloud.connected then
        for _ = 1, 4 do
            if not cloud_send(report) then break end
            local t1 = os.clock()
            while alive() and not cloud.report_ok[job] and cloud.connected and os.clock() - t1 < 1 do task.wait(0.05) end
            if cloud.report_ok[job] then
                return
            end
        end
    end
    if relay_publish(report) then
    else
    end
end

task.wait()

local function busy_elsewhere()
    return XS.engaging or XS.relay_hopping or normal_hopping or not alive() or not XS.script_enabled
end

;(function()
local PLANTER_FILE = "vbhgr_planters_" .. user_id .. ".json"
local MAX_PLANTERS = 3
local FIELD_ZONE = { ["Pine Tree"] = "Pine Tree Forest", Pineapple = "Pineapple Patch", Pumpkin = "Pumpkin Patch",
    Pepper = "Pepper Patch" }
local function zone_name(short) return FIELD_ZONE[short] or (short .. " Field") end

local planter_log = read_json(PLANTER_FILE) or {}
local planter_failed = {}
local planter_char_since = nil
local planter_list_trusted = false

local PLANTER_STATS_FILE = "vbhgr_planter_stats_" .. user_id .. ".json"
local planter_stats = read_json(PLANTER_STATS_FILE) or {}
planter_stats.total = tonumber(planter_stats.total) or 0
local planters_harvested_session = 0
SPROUT.reset_planter_session = function() planters_harvested_session = 0 end
local planting_paused_until = 0
local last_planter_harvest = -math.huge

local LocalPlantersMod, PlanterTypesMod, BuffsMod, NectarTypesMod, StatCache
local function planter_modules()
    if LocalPlantersMod then return true end
    if not get_char() then return false end
    local ok = pcall(function()
        LocalPlantersMod = require(ReplicatedStorage.LocalPlanters)
        PlanterTypesMod = require(ReplicatedStorage.PlanterTypes)
        BuffsMod = require(ReplicatedStorage.Buffs)
        NectarTypesMod = require(ReplicatedStorage.NectarTypes)
        StatCache = require(ReplicatedStorage.ClientStatCache)
    end)
    if not ok then LocalPlantersMod = nil end
    return ok
end

local function my_planters()
    local ok, list = pcall(debug.getupvalue, LocalPlantersMod.CheckForNearbyHarvestablePlanters, 1)
    if not (ok and type(list) == "table") then return {} end
    local mine = {}
    for _, p in ipairs(list) do
        if p.IsMine ~= false then table.insert(mine, p) end
    end
    return mine
end

local function nectar_hours(n)
    local ok, secs = pcall(BuffsMod.GetActiveDuration, BuffsMod, StatCache:Get(), n .. " Nectar")
    return ((ok and tonumber(secs)) or 0) / 3600
end

local function planters_owned(ptype)
    local ok, n = pcall(function() return StatCache:Get().Eggs[ptype .. "Planter"] end)
    return (ok and tonumber(n)) or 0
end

local zone_cache = {}
local function zone_info(zone)
    if zone_cache[zone] then return zone_cache[zone] end
    local zones = workspace:FindFirstChild("FlowerZones")
    local part = zones and zones:FindFirstChild(zone)
    if not part then return nil end
    local function val(n) local v = part:FindFirstChild(n); return v and tonumber(v.Value) or 0 end
    local info = { part = part, red = val("Red"), white = val("White") }
    info.blue = math.max(0, 1 - info.red - info.white)
    for name, t in pairs(NectarTypesMod.GetTypes()) do
        if table.find(t.Fields, zone) then info.nectar = name end
    end
    zone_cache[zone] = info
    return info
end

local function field_at(pos)
    local zones = workspace:FindFirstChild("FlowerZones")
    if not zones then return nil end
    for _, z in ipairs(zones:GetChildren()) do
        if z:IsA("BasePart") then
            local rel = z.CFrame:PointToObjectSpace(pos)
            if math.abs(rel.X) <= z.Size.X / 2 + 2 and math.abs(rel.Z) <= z.Size.Z / 2 + 2 then return z.Name end
        end
    end
    return nil
end
SPROUT.field_at = field_at

local function growth_mult(ptype, zone)
    local gm = PlanterTypesMod.Get(ptype).GrowthMultipliers
    local m = (gm.Zones and gm.Zones[zone]) or 1
    local info = zone_info(zone)
    for color, mult in pairs(gm.Colors or {}) do
        local share = info and info[color:lower()] or 0
        m *= 1 + (mult - 1) * share
    end
    return m
end

local function nectar_mult(ptype, n)
    local nm = PlanterTypesMod.Get(ptype).NectarMultipliers
    return (nm and nm[n]) or 1
end

local DEG_FILE = "vbhgr_fielddeg_" .. user_id .. ".json"
local fdeg = read_json(DEG_FILE) or {}
fdeg.zones = type(fdeg.zones) == "table" and fdeg.zones or {}
fdeg.bump = tonumber(fdeg.bump) or 0.08
fdeg.decay = tonumber(fdeg.decay) or 0.08
fdeg.samples, fdeg.last_sample = nil, nil
local fdeg_saved_at = -math.huge
local function fdeg_save(force)
    if force or os.clock() - fdeg_saved_at > 60 then
        fdeg_saved_at = os.clock()
        write_json(DEG_FILE, fdeg)
    end
end
local function field_deg(zone)
    local r = fdeg.zones[zone]
    if type(r) ~= "table" or not tonumber(r.d) then return 0 end
    local hrs = math.max(os.time() - (tonumber(r.t) or 0), 0) / 3600
    return math.clamp(r.d * math.exp(-fdeg.decay * hrs), 0, 0.9)
end
local function observe_planters(placed)
    local now = os.time()
    for _, p in ipairs(placed) do
        local d = not p.FromRecord and tonumber(p.FieldDeg)
        local zone = d and field_at(p.Pos)
        if zone then
            local r = fdeg.zones[zone]
            local hrs = type(r) == "table" and tonumber(r.d) and (now - (tonumber(r.t) or now)) / 3600
            if hrs and r.harvested then
                if (tonumber(p.GrowthPercent) or 1) < 0.05 then
                    local before = math.max(r.d - fdeg.bump, 0) * math.exp(-fdeg.decay * hrs)
                    fdeg.bump = math.clamp(fdeg.bump * 0.7 + (d - before) * 0.3, 0, 0.5)
                end
                fdeg.zones[zone] = { d = d, t = now }
            elseif hrs and hrs >= 0.25 then
                if d > 0.005 and r.d > d then
                    fdeg.decay = math.clamp(fdeg.decay * 0.8 + (math.log(r.d / d) / hrs) * 0.2, 0.005, 2)
                end
                fdeg.zones[zone] = { d = d, t = now }
            elseif not hrs then
                fdeg.zones[zone] = { d = d, t = now }
            end
        end
    end
    fdeg_save()
end

local function save_planter_log() write_json(PLANTER_FILE, planter_log) end

local ERRAND_FILE = "vbhgr_errands_" .. user_id .. ".json"
local errands = read_json(ERRAND_FILE) or {}
local function grown_hours(p)
    local base = PlanterTypesMod.Get(p.Type).MaxGrowth or 3600
    local z = field_at(p.Pos)
    local speed = (z and growth_mult(p.Type, z) or 1) * (1 - math.clamp(tonumber(p.FieldDeg) or 0, 0, 0.9))
    return (p.GrowthPercent or 0) * base / math.max(speed, 0.05) / 3600
end
local function est_grown_hours(rec)
    local gh = tonumber(rec.grown_h)
    if gh and rec.seen_at then return gh + (os.time() - rec.seen_at) / 3600 end
    return (os.time() - (rec.placed_at or os.time())) / 3600
end

local function record_due_now()
    local P = CONFIG.planters
    if not P.auto then return false end
    if P.harvest_at_percent then return true end
    local now, planted = os.time(), 0
    for _, rec in pairs(planter_log) do
        if type(rec) == "table" and rec.placed_at then
            planted += 1
            if P.harvest_after_time and not rec.monthly and est_grown_hours(rec) >= P.harvest_hours then return true end
        end
    end
    return planted < MAX_PLANTERS and now >= (tonumber(errands.plant_skip_until) or 0)
end
SPROUT.note_nothing_to_plant = function()
    errands.plant_skip_until = os.time() + 600
    write_json(ERRAND_FILE, errands)
end

local function planter_smoking(p)
    if p.Puffshroom then return true end
    local spores = p.BulbPart and p.BulbPart:FindFirstChild("PuffshroomSpores")
    return spores ~= nil and spores.Enabled == true
end

local MONTHLY = {
    { k = "swirled", p = "Plastic", z = "Coconut Field", cd = 2628000 },
    { k = "swirled", p = "Candy", z = "Cactus Field", cd = 3110400 },
    { k = "swirled", p = "Red Clay", z = "Sunflower Field", cd = 2628000 },
    { k = "swirled", p = "Blue Clay", z = "Spider Field", cd = 2628000 },
    { k = "swirled", p = "Tacky", z = "Pumpkin Patch", cd = 2628000 },
    { k = "swirled", p = "Pesticide", z = "Strawberry Field", cd = 3110400 },
    { k = "swirled", p = "Heat-Treated", z = "Blue Flower Field", cd = 3110400 },
    { k = "swirled", p = "Hydroponic", z = "Mushroom Field", cd = 3110400 },
    { k = "swirled", p = "Petal", z = "Strawberry Field", cd = 2628000 },
    { k = "caustic", p = "Plastic", z = "Rose Field", cd = 2628000 },
    { k = "caustic", p = "Candy", z = "Mountain Top Field", cd = 3110400 },
    { k = "caustic", p = "Red Clay", z = "Clover Field", cd = 2628000 },
    { k = "caustic", p = "Blue Clay", z = "Clover Field", cd = 2628000 },
    { k = "caustic", p = "Tacky", z = "Bamboo Field", cd = 2628000 },
    { k = "caustic", p = "Heat-Treated", z = "Coconut Field", cd = 3110400 },
    { k = "caustic", p = "Hydroponic", z = "Coconut Field", cd = 3110400 },
    { k = "caustic", p = "Petal", z = "Dandelion Field", cd = 2628000 },
    { k = "smoothie", p = "Plenty", z = "Bamboo Field", cd = 0 },
}
local MONTHLY_FILE = "vbhgr_monthly_" .. user_id .. ".json"
local monthly_t = read_json(MONTHLY_FILE) or {}

local function monthly_pick(placed)
    local M = CONFIG.planters.monthly
    if not (M and M.on) then return nil end
    local used_types, used_zones = {}, {}
    for _, p in ipairs(placed) do
        used_types[p.Type] = true
        local z = field_at(p.Pos)
        if z then used_zones[z] = true end
    end
    local allowed = CONFIG.planters.allowed_planters or {}
    for _, m in ipairs(MONTHLY) do
        if M[m.k] and allowed[m.p] and not used_types[m.p] and not used_zones[m.z] and planters_owned(m.p) > 0
            and not (planter_failed[m.p .. "|" .. m.z] and os.clock() - planter_failed[m.p .. "|" .. m.z] < 120) then
            local last = tonumber(monthly_t[m.k .. "|" .. m.p]) or 0
            if m.cd == 0 or os.time() - last > m.cd then return m end
        end
    end
    return nil
end

local function is_monthly(p)
    local rec = planter_log[p.Type]
    return type(rec) == "table" and rec.monthly ~= nil
end

local NEC = { gain = math.clamp(tonumber(planter_stats.nectar_gain) or 1, 0.3, 3),
    pending = {} }
NEC.farm_zone = function()
    if CONFIG.hop_mode == "pepper" then return zone_name(CONFIG.pepper.field or "Pepper") end
    return nil
end
NEC.write = function() end
NEC.zone = function(p)
    if p.FromRecord then return planter_log[p.Type] and planter_log[p.Type].field end
    return field_at(p.Pos)
end
NEC.target = function(ptype, zone, deg, monthly)
    local P = CONFIG.planters
    if monthly then return 1 end
    local full = (PlanterTypesMod.Get(ptype).MaxGrowth or 3600) / 3600
    local t = 1
    if P.harvest_at_percent then t = math.min(t, P.harvest_at / 100) end
    if P.harvest_after_time then t = math.min(t, P.harvest_hours * growth_mult(ptype, zone) * (1 - deg) / full) end
    return t
end
NEC.yield = function(p)
    local z = NEC.zone(p)
    local info = z and zone_info(z)
    local n = info and info.nectar
    if not n then return nil, 0, 0 end
    local full = (PlanterTypesMod.Get(p.Type).MaxGrowth or 3600) / 3600
    local deg = math.clamp(tonumber(p.FieldDeg) or field_deg(z), 0, 0.9)
    local g = tonumber(p.GrowthPercent)
    if not g then
        local rec = planter_log[p.Type]
        g = type(rec) == "table" and math.min(1, est_grown_hours(rec) * growth_mult(p.Type, z) * (1 - deg) / full) or 0
    end
    local per = full * nectar_mult(p.Type, n) * NEC.gain
    return n, g * per, math.max(g, NEC.target(p.Type, z, deg, is_monthly(p))) * per
end
NEC.state = function(placed)
    local st = {}
    for _, n in ipairs(NECTAR_ORDER) do
        local h = nectar_hours(n)
        st[n] = { h = h, proj = h, now = 0, count = 0 }
    end
    for _, p in ipairs(placed) do
        local ok, n, now_h, at_h = pcall(NEC.yield, p)
        local s = ok and n and st[n]
        if s then
            s.count += 1
            s.proj += at_h
            s.now += now_h
        end
    end
    for n, q in pairs(NEC.pending) do
        local s = st[n]
        if not s or os.clock() - q.at > 120 or s.h >= math.min(q.before + q.amt * 0.5, 23.5) then
            NEC.pending[n] = nil
        else
            s.proj += q.amt
            s.landing = q.amt
        end
    end
    return st
end
NEC.entries = function(st)
    local P = CONFIG.planters
    local top = math.huge
    for _, n in ipairs(NECTAR_ORDER) do
        local c = P.nectars[n]
        if c.farm then top = math.min(top, c.priority) end
    end
    local list = {}
    for _, n in ipairs(NECTAR_ORDER) do
        local c, s = P.nectars[n], st[n]
        if c.farm and s.proj < 23 and s.count < 2 then
            local below = s.proj < c.min_hours
            local w = 1 / (1 + 0.25 * (c.priority - 1))
            local need = below and (1 - s.proj / math.max(c.min_hours, 0.1)) * w or (24 - s.proj) / 24 * w
            local tier
            if s.count == 0 then
                tier = below and 1 or 3
            elseif below then
                tier = (c.priority == top and s.proj < c.min_hours * 0.6) and 1 or 2
            end
            if tier then
                table.insert(list, { n = n, tier = tier, need = need, prio = c.priority,
                    first = tier == 1 and s.count == 0 and c.priority == top and s.proj < c.min_hours * 0.6 })
            end
        end
    end
    table.sort(list, function(a, b)
        if a.tier ~= b.tier then return a.tier < b.tier end
        if a.first ~= b.first then return a.first end
        if math.abs(a.need - b.need) > 0.001 then return a.need > b.need end
        return a.prio < b.prio
    end)
    return list
end
NEC.summary = function(st)
    local parts = {}
    for _, n in ipairs(NECTAR_ORDER) do
        local s = st[n]
        local txt = ("%s %.1f"):format(n:sub(1, 3), s.h)
        if s.count > 0 or s.landing then txt ..= ("+%.1f"):format(s.proj - s.h) .. (s.count > 1 and (" x" .. s.count) or "") end
        if s.landing then txt ..= " (landing)" end
        if not CONFIG.planters.nectars[n].farm then txt ..= " (off)" end
        table.insert(parts, txt)
    end
    return table.concat(parts, ", ")
end

local function should_harvest(p)
    local P = CONFIG.planters
    if P.dont_harvest_smoking and planter_smoking(p) then return false end
    if is_monthly(p) then return p.GrowthPercent >= 1, "monthly, fully grown" end
    if p.GrowthPercent >= 1 then return true, "fully grown" end
    if not P.ignore_degradation and (p.FieldDeg or 0) >= 0.5 then return true, "field degradation" end
    if P.harvest_at_percent and p.GrowthPercent * 100 >= P.harvest_at then return true, "at " .. P.harvest_at .. "%" end
    if P.harvest_after_time then
        local gh = grown_hours(p)
        if gh >= P.harvest_hours then return true, ("grown %.1fh"):format(gh) end
    end
    local ok, n, now_h = pcall(NEC.yield, p)
    if ok and n and now_h >= 1 then
        local h = nectar_hours(n)
        if h + now_h >= 24 then return true, ("fills %s (%.1fh + %.1fh)"):format(n, h, now_h) end
    end
    return false
end

local function choose_planting(placed)
    local P = CONFIG.planters
    local used_types, used_zones = {}, {}
    for _, p in ipairs(placed) do
        used_types[p.Type] = true
        local z = NEC.zone(p)
        if z then used_zones[z] = true end
    end

    local owned = {}
    local function can_use(ptype, zone)
        if used_types[ptype] or used_zones[zone] then return false end
        if owned[ptype] == nil then owned[ptype] = planters_owned(ptype) end
        local f = planter_failed[ptype .. "|" .. zone]
        return owned[ptype] > 0 and not (f and os.clock() - f < 120)
    end
    local farm_zone = NEC.farm_zone()
    local opts_of = {}
    local function options(n)
        if opts_of[n] then return opts_of[n] end
        local list = {}
        for _, ptype in ipairs(PLANTER_OPTIONS) do
            if P.allowed_planters[ptype] then
                for _, short in ipairs(FIELD_OPTIONS) do
                    local zone = zone_name(short)
                    local info = P.allowed_fields[short] and zone_info(zone)
                    if info and info.nectar == n and can_use(ptype, zone) then
                        table.insert(list, { p = ptype, z = zone,
                            s = nectar_mult(ptype, n) * growth_mult(ptype, zone) * (1 - field_deg(zone))
                                * (zone == farm_zone and 3 or 1) })
                    end
                end
            end
        end
        table.sort(list, function(a, b) return a.s > b.s end)
        while #list > 8 do table.remove(list) end
        opts_of[n] = list
        return list
    end

    local st = NEC.state(placed)
    local free = math.max(MAX_PLANTERS - #placed, 1)
    local targets = {}
    for _ = 1, free do
        local pick
        for _, e in ipairs(NEC.entries(st)) do
            if #options(e.n) > 0 then pick = e break end
        end
        if not pick then break end
        table.insert(targets, pick)
        local b, s = options(pick.n)[1], st[pick.n]
        local full = (PlanterTypesMod.Get(b.p).MaxGrowth or 3600) / 3600
        s.count += 1
        s.proj += NEC.target(b.p, b.z, field_deg(b.z), false) * full * nectar_mult(b.p, pick.n) * NEC.gain
    end
    NEC.picked = targets
    if #targets == 0 then return nil end

    local WEIGHT = { 1, 0.9, 0.8 }
    local best_total, best_first = -1, nil
    local used_p, used_z = {}, {}
    local function search(i, total, first)
        if i > #targets then
            if first and total > best_total then best_total, best_first = total, first end
            return
        end
        local any = false
        for _, o in ipairs(options(targets[i].n)) do
            if not used_p[o.p] and not used_z[o.z] then
                any = true
                used_p[o.p], used_z[o.z] = true, true
                search(i + 1, total + o.s * (WEIGHT[i] or 0.7), first or { o.p, o.z, targets[i].n })
                used_p[o.p], used_z[o.z] = nil, nil
            end
        end
        if i > 1 or not any then search(i + 1, total, first) end
    end
    search(1, 0, nil)
    if best_first then return best_first[1], best_first[2], best_first[3] end
    local o = options(targets[1].n)[1]
    return o.p, o.z, targets[1].n
end

local function rebalance_target(placed)
    local P = CONFIG.planters
    local st = NEC.state(placed)
    local extra, extra_now, extra_n, why
    for _, p in ipairs(placed) do
        if p.FromRecord then return nil end
        if not is_monthly(p) and not (P.dont_harvest_smoking and planter_smoking(p)) then
            local ok, n, now_h, at_h = pcall(NEC.yield, p)
            local s = ok and n and st[n]
            local c = s and P.nectars[n]
            if s and c then
                local full = s.h >= 23
                local spare = s.count >= 2 and (s.proj - at_h >= c.min_hours or s.proj >= 23)
                if (full or spare) and (not extra or now_h < extra_now) then
                    extra, extra_now, extra_n, why = p, now_h, n, full and "full" or "spare 2nd planter"
                end
            end
        end
    end
    if not extra then return nil end
    local rest = {}
    for _, p in ipairs(placed) do if p ~= extra then table.insert(rest, p) end end
    local ptype, _, n = choose_planting(rest)
    if not ptype or n == extra_n then return nil end
    if why ~= "full" and (st[n].count > 0 or st[n].proj >= P.nectars[n].min_hours) then return nil end
    return extra, ("%s on %s %.1fh, slot for %s"):format(why, extra_n, st[extra_n].h, n)
end

local function collect_planter_drops(center, drops)
    if not get_char() then return 0 end
    local t0 = os.clock()
    while not next(drops) and os.clock() - t0 < 2.5 and not busy_elsewhere() do task.wait(0.05) end
    if not next(drops) then return 0 end
    move_generation += 1
    SPROUT.sweep_planter_drops(drops, os.clock() + 12)
    local got = 0
    for t in pairs(drops) do if not t.Parent then got += 1 end end
    return got
end

NEC.fails = NEC.fails or {}
NEC.blocked = function(key)
    local f = NEC.fails[key]
    return f ~= nil and os.clock() < f.until_t
end
NEC.attempt = function(key, res, what)
    if res == "done" then NEC.fails[key] = nil return true end
    local f = NEC.fails[key] or { n = 0 }
    local wait
    if res == "busy" then
        wait = 20
    else
        f.n += 1
        wait = f.n >= 3 and 600 or 120
        NEC.write(("%s didn't happen: %s - next try in %s"):format(what, tostring(res), wait >= 120 and (wait // 60 .. " min") or (wait .. "s")))
    end
    f.until_t = os.clock() + wait
    NEC.fails[key] = f
    return false
end

local function harvest_planter(p)
    local zone = field_at(p.Pos)
    if not tween_to_position(p.Pos + Vector3.new(0, 3, 0)) then return busy_elsewhere() and "busy" or "couldn't get to it" end
    if busy_elsewhere() then return "busy" end
    local id = p.ActorID
    local okn, nec, pred = pcall(NEC.yield, p)
    if not okn then nec = nil end
    local nec_before = nec and nectar_hours(nec)
    local grown_pct = math.floor((tonumber(p.GrowthPercent) or 0) * 100)
    local drops_seen = {}
    local folder = workspace:FindFirstChild("Collectibles")
    local watch = folder and folder.ChildAdded:Connect(function(t)
        if t:IsA("BasePart") and flat_dist(t.Position, p.Pos) <= 30 then drops_seen[t] = true end
    end)
    local function gone_within(secs)
        local t0 = os.clock()
        while os.clock() - t0 < secs do
            local still = false
            for _, q in ipairs(my_planters()) do if q.ActorID == id then still = true end end
            if not still then return true end
            task.wait(0.1)
        end
        return false
    end
    pcall(function() ReplicatedStorage.Events.PlanterModelCollect:FireServer(id) end)
    local gone = gone_within(4)
    if not gone and not busy_elsewhere() then
        tween_to_position(p.Pos + Vector3.new(0, 3, 0))
        if not busy_elsewhere() then
            pcall(function() ReplicatedStorage.Events.PlanterModelCollect:FireServer(id) end)
            gone = gone_within(4)
        end
    end
    if not gone then
        if watch then watch:Disconnect() end
        return busy_elsewhere() and "busy" or "the game didn't harvest it (tried twice)"
    end
    local rec = planter_log[p.Type]
    if type(rec) == "table" and rec.monthly and p.GrowthPercent >= 0.99 then
        monthly_t[rec.monthly .. "|" .. p.Type] = os.time()
        write_json(MONTHLY_FILE, monthly_t)
    end
    planter_log[p.Type] = { field = zone or (planter_log[p.Type] and planter_log[p.Type].field) }
    save_planter_log()
    if nec and nec_before and (tonumber(pred) or 0) > 0 then
        NEC.pending[nec] = { amt = pred, before = nec_before, at = os.clock() }
    end
    planters_harvested_session += 1
    planter_stats.total += 1
    if zone then
        fdeg.zones[zone] = { d = math.clamp((tonumber(p.FieldDeg) or 0) + fdeg.bump, 0, 0.9), t = os.time(), harvested = true }
        fdeg_save(true)
    end
    write_json(PLANTER_STATS_FILE, planter_stats)
    collect_planter_drops(p.Pos, drops_seen)
    if watch then watch:Disconnect() end
    if nec then
        local ptype = p.Type
        task.spawn(function()
            local after = nectar_hours(nec)
            local tw = os.clock()
            while alive() and nec_before < 23.5 and after <= nec_before + 0.01 and os.clock() - tw < 45 do
                task.wait(0.5)
                after = nectar_hours(nec)
            end
            local line = ("harvested %s at %d%%: %s %.2fh -> %.2fh (+%.2f, predicted +%.2f)"):format(ptype, grown_pct,
                nec, nec_before, after, after - nec_before, pred)
            if after <= nec_before + 0.01 and nec_before < 23.5 then line ..= " (not landed after 45s)" end
            local raw = pred / NEC.gain
            local farmed = zone ~= nil and zone == NEC.farm_zone()
            if farmed then line ..= " (farmed field: bees sipped it)" end
            if not farmed and nec_before < 23 and after < 23.8 and raw >= 0.3 and after > nec_before + 0.01 then
                local ratio = (after - nec_before) / raw
                if ratio > 0.3 and ratio < 3 then
                    NEC.gain = math.clamp(NEC.gain * 0.6 + ratio * 0.4, 0.3, 3)
                    planter_stats.nectar_gain = NEC.gain
                    write_json(PLANTER_STATS_FILE, planter_stats)
                    line ..= (", gain now x%.2f"):format(NEC.gain)
                end
            end
            NEC.write(line)
        end)
    end
    return "done"
end

local function place_planter(ptype, zone, nectar)
    local info = zone_info(zone)
    if not info then return "no field info" end
    local part = info.part
    local offset = Vector3.new((math.random() - 0.5) * part.Size.X * 0.3, 0, (math.random() - 0.5) * part.Size.Z * 0.3)
    local spot = (part.CFrame * CFrame.new(offset)).Position + Vector3.new(0, 3, 0)
    if not tween_to_position(spot) then return busy_elsewhere() and "busy" or "couldn't get to the field" end
    if busy_elsewhere() then return "busy" end

    local display = PlanterTypesMod.Get(ptype).DisplayName or (ptype .. " Planter")
    for attempt = 1, 2 do
        local _, _, h = get_char()
        local tl = os.clock()
        while h and h.Parent and h.FloorMaterial == Enum.Material.Air and os.clock() - tl < 3 do task.wait(0.05) end
        task.wait(0.15)
        if busy_elsewhere() then return "busy" end
        pcall(function() ReplicatedStorage.Events.PlayerActivesCommand:FireServer({ Name = display }) end)
        local t0 = os.clock()
        while os.clock() - t0 < 4 do
            for _, q in ipairs(my_planters()) do
                if q.Type == ptype then
                    planter_log[ptype] = { field = zone, placed_at = os.time() }
                    save_planter_log()
                    return "done"
                end
            end
            task.wait(0.1)
        end
        if attempt == 1 then tween_to_position(spot) end
    end
    planter_failed[ptype .. "|" .. zone] = os.clock()
    planting_paused_until = os.clock() + 300
    return "the game didn't place it (tried twice)"
end

local function record_planters()
    local list = {}
    for ptype, rec in pairs(planter_log) do
        if type(rec) == "table" and rec.placed_at and rec.field then
            local info = zone_info(rec.field)
            table.insert(list, { Type = ptype, Pos = info and info.part.Position or Vector3.zero, FromRecord = true,
                PlacedAt = rec.placed_at })
        end
    end
    return list
end

local function current_planters()
    local live = my_planters()
    if #live > 0 then
        planter_list_trusted = true
        local live_types, changed = {}, false
        for _, p in ipairs(live) do live_types[p.Type] = true end
        for _, p in ipairs(live) do
            local rec = planter_log[p.Type]
            if type(rec) ~= "table" or not rec.placed_at then
                local base = PlanterTypesMod.Get(p.Type).MaxGrowth or 3600
                planter_log[p.Type] = { field = field_at(p.Pos), placed_at = os.time() - math.floor(p.GrowthPercent * base) }
                changed = true
            end
        end
        for ptype, rec in pairs(planter_log) do
            if type(rec) == "table" and rec.placed_at and not live_types[ptype] then
                planter_log[ptype] = { field = rec.field }
                changed = true
            end
        end
        if changed then save_planter_log() end
        return live
    end
    if not planter_list_trusted and planter_char_since and os.clock() - planter_char_since >= 8 then
        planter_list_trusted = true
        local changed = false
        for ptype, rec in pairs(planter_log) do
            if type(rec) == "table" and rec.placed_at then planter_log[ptype] = { field = rec.field }; changed = true end
        end
        if changed then save_planter_log() end
    end
    if planter_list_trusted then return live end
    return record_planters()
end

local function short_field(zone)
    return (tostring(zone or "?"):gsub(" Field$", ""):gsub(" Patch$", ""):gsub(" Forest$", ""))
end

SPROUT.planters_due_now = function()
    local P = CONFIG.planters
    if not P.auto then return false end
    if NEC.due_at and os.clock() - NEC.due_at < 2 then return NEC.due_v end
    local ok, v = pcall(function()
        if not planter_modules() then return nil end
        planter_char_since = planter_char_since or os.clock()
        local placed = current_planters()
        if not planter_list_trusted then return nil end
        for _, p in ipairs(placed) do
            if not p.FromRecord and should_harvest(p) and not NEC.blocked("h|" .. tostring(p.ActorID or p.Type)) then return true end
        end
        if #placed < MAX_PLANTERS then return os.time() >= (tonumber(errands.plant_skip_until) or 0) end
        return rebalance_target(placed) ~= nil
    end)
    if ok and v ~= nil then
        NEC.due_at, NEC.due_v = os.clock(), v
        return v
    end
    return record_due_now()
end

task.spawn(function()
    while alive() do
        if UI.current_tab ~= "Planters" or UI.minimized then
            SPROUT.idle(60)
            continue
        end
        if planter_ui.harvested then
            planter_ui.harvested(("%d (all time %d)"):format(planters_harvested_session, planter_stats.total))
        end
        if planter_ui.slots then
            local list = {}
            if planter_modules() then
                local ok, got = pcall(current_planters)
                if ok then list = got end
            end
            table.sort(list, function(a, b) return a.Type < b.Type end)
            for i = 1, 3 do
                local p = list[i]
                local text = "-"
                if p then
                    local zone = p.FromRecord and (planter_log[p.Type] and planter_log[p.Type].field) or field_at(p.Pos)
                    local pct
                    if p.FromRecord then
                        local base = PlanterTypesMod.Get(p.Type).MaxGrowth or 3600
                        pct = math.min(1, (os.time() - p.PlacedAt) / base)
                    else
                        pct = p.GrowthPercent
                    end
                    text = ("%s, %s, %d%%"):format(p.Type, short_field(zone), math.floor(pct * 100))
                    if is_monthly(p) then text ..= " (monthly)" end
                end
                planter_ui.slots[i](text)
            end
        end
        task.wait(1)
    end
end)

task.spawn(function()
    XS.planters_pending = CONFIG.planters.auto and (not SPROUT.planters_due_now or SPROUT.planters_due_now())
    while alive() do
        if not (CONFIG.planters.auto and XS.script_enabled) then
            XS.planters_pending = false
            SPROUT.idle(60)
            continue
        end
        task.wait(XS.planters_pending and 0.2 or 2)
        local P = CONFIG.planters
        if P.auto and XS.script_enabled and not XS.planter_busy and not busy_elsewhere() and get_char() and planter_modules() then
            planter_char_since = planter_char_since or os.clock()
            local placed = current_planters()
            pcall(observe_planters, placed)
            for _, p in ipairs(placed) do
                local rec = not p.FromRecord and planter_log[p.Type]
                if type(rec) == "table" and rec.placed_at then
                    local okg, gh = pcall(grown_hours, p)
                    if okg then
                        rec.grown_h, rec.seen_at = gh, os.time()
                        if os.time() - (rec.saved_at or 0) >= 60 then
                            rec.saved_at = os.time()
                            save_planter_log()
                        end
                    end
                end
            end

            local due, record_due, due_why = nil, false, nil
            for _, p in ipairs(placed) do
                if p.FromRecord then
                    local rec = planter_log[p.Type]
                    if P.harvest_after_time and rec and not rec.monthly and est_grown_hours(rec) >= P.harvest_hours then record_due = true end
                else
                    local okh, sh, why = pcall(should_harvest, p)
                    if not okh then
                        NEC.write("should_harvest error: " .. tostring(sh))
                    elseif sh and not NEC.blocked("h|" .. tostring(p.ActorID or p.Type)) then
                        due, due_why = p, why
                        break
                    end
                end
            end
            local ok, err = true, nil
            local did = false
            if not due and #placed >= MAX_PLANTERS then
                local okr, extra, why = pcall(rebalance_target, placed)
                if okr and extra and not NEC.blocked("h|" .. tostring(extra.ActorID or extra.Type)) then due, due_why = extra, "early: " .. tostring(why) end
            end
            if due then
                local oks, st = pcall(NEC.state, placed)
                NEC.write(("harvest %s in %s (%s) | %s"):format(due.Type, short_field(field_at(due.Pos)), tostring(due_why),
                    oks and NEC.summary(st) or "?"))
                XS.planter_busy = true
                local res
                ok, res = pcall(harvest_planter, due)
                XS.planter_busy = false
                did = NEC.attempt("h|" .. tostring(due.ActorID or due.Type), ok and res or ("error: " .. tostring(res)),
                    ("harvest %s in %s"):format(due.Type, short_field(field_at(due.Pos))))
                if did then last_planter_harvest = os.clock() end
            elseif #placed < MAX_PLANTERS and os.clock() >= planting_paused_until then
                local m = monthly_pick(placed)
                local ptype, zone, nectar
                if m and NEC.blocked("p|" .. m.p .. "|" .. m.z) then
                    m = { skip = true }
                elseif m then
                    NEC.write(("plant %s in %s (monthly %s)"):format(m.p, short_field(m.z), m.k))
                    XS.planter_busy = true
                    local res
                    ok, res = pcall(place_planter, m.p, m.z, nil)
                    XS.planter_busy = false
                    did = NEC.attempt("p|" .. m.p .. "|" .. m.z, ok and res or ("error: " .. tostring(res)),
                        ("plant %s in %s"):format(m.p, short_field(m.z)))
                    local rec = planter_log[m.p]
                    if type(rec) == "table" and rec.placed_at and rec.field == m.z then
                        rec.monthly = m.k
                        save_planter_log()
                    end
                else
                    local okc
                    okc, ptype, zone, nectar = pcall(choose_planting, placed)
                    if not okc then
                        NEC.write("choose_planting error: " .. tostring(ptype))
                        ptype = nil
                    end
                end
                local oks, st = pcall(NEC.state, placed)
                local levels = oks and NEC.summary(st) or "?"
                if m then
                elseif ptype and NEC.blocked("p|" .. ptype .. "|" .. tostring(zone)) then
                elseif ptype then
                    local why = "?"
                    for _, e in ipairs(NEC.picked or {}) do
                        if e.n == nectar then why = ("tier %d, need %.2f"):format(e.tier, e.need) break end
                    end
                    NEC.write(("plant %s in %s for %s (%s) | %s"):format(ptype, short_field(zone), tostring(nectar), why, levels))
                    XS.planter_busy = true
                    local res
                    ok, res = pcall(place_planter, ptype, zone, nectar)
                    XS.planter_busy = false
                    did = NEC.attempt("p|" .. ptype .. "|" .. tostring(zone), ok and res or ("error: " .. tostring(res)),
                        ("plant %s in %s"):format(ptype, short_field(zone)))
                elseif planter_list_trusted then
                    local wanted = {}
                    for _, e in ipairs(oks and NEC.entries(st) or {}) do table.insert(wanted, e.n) end
                    NEC.write((#wanted == 0 and "nothing to plant: every farmed nectar is full or has its planters"
                        or ("nothing to plant: no allowed planter + field free for " .. table.concat(wanted, ", "))) .. " | " .. levels)
                    SPROUT.note_nothing_to_plant()
                end
            end
            local refill_window = #placed < MAX_PLANTERS and os.clock() - last_planter_harvest < 15
                and os.clock() >= planting_paused_until
            XS.planters_pending = did or record_due or refill_window
            NEC.due_at = nil
            if not ok  then end
        elseif not P.auto or not XS.script_enabled then
            XS.planters_pending = false
        end
    end
end)
end)()

task.wait()

local DISPENSER_RETRY = 600
local dispenser_retry_at = {}
local DISPENSER_ITEM_CAP = {
    ["Free Ant Pass Dispenser"] = { item = "AntPass", cap = 10 },
    ["Free Robo Pass Dispenser"] = { item = "RoboPass", cap = 10 },
}

local function coconut_gate_open()
    local ok, open = pcall(function()
        local stats = require(ReplicatedStorage.ClientStatCache):Get()
        local killed = tonumber(stats.MonsterTimes and stats.MonsterTimes.CoconutCrab)
        return killed ~= nil and os.time() - killed <= (36 * 3600)
    end)
    return ok and open == true
end

local function dispenser_ready(toy_name)
    local toys = workspace:FindFirstChild("Toys")
    local toy = toys and toys:FindFirstChild(toy_name)
    local cd = toy and toy:FindFirstChild("Cooldown")
    if not toy or not cd or not toy:FindFirstChild("Platform") then return nil end
    if (dispenser_retry_at[toy_name] or 0) > os.clock() then return nil end
    if toy_name == "Coconut Dispenser" and not coconut_gate_open() then return nil end
    local ok, stats = pcall(function() return require(ReplicatedStorage.ClientStatCache):Get() end)
    if not ok or type(stats) ~= "table" then return nil end
    local capped = DISPENSER_ITEM_CAP[toy_name]
    if capped and (tonumber(stats.Eggs and stats.Eggs[capped.item]) or 0) >= capped.cap then return nil end
    local last = tonumber(stats.ToyTimes and stats.ToyTimes[toy_name]) or 0
    if os.time() - last < cd.Value then return nil end
    return toy, last
end

local LAIR_HEIGHT = 20000

SPROUT.dispensers_due_now = function()
    for _, d in ipairs(DISPENSERS) do
        if CONFIG.dispensers[d[2]] and dispenser_ready(d[2]) then return true end
    end
    return SPROUT.printer_ready ~= nil and SPROUT.printer_ready() ~= nil
end

local function in_lair()
    local _, r = get_char()
    return r ~= nil and r.Position.Y > LAIR_HEIGHT
end

local function gumdrops_owned()
    local ok, n = pcall(function() return require(ReplicatedStorage.ClientStatCache):Get().Eggs.Gumdrops end)
    return (ok and tonumber(n)) or 0
end

local function go_to_gummy_lair()
    if in_lair() then return true end
    local claimer = workspace.Toys:FindFirstChild("Gummy Bee Claimer")
    local statue = claimer and claimer:FindFirstChild("GummyModel")
    if not statue then
        return false
    end
    if gumdrops_owned() < 1 then
        return false
    end
    if not tween_to_position(statue.Position + Vector3.new(0, statue.Size.Y / 2 + 3, 0)) or busy_elsewhere() then return false end
    local _, r = get_char()
    if not r then return false end
    pcall(firetouchinterest, r, statue, 0)
    task.wait()
    pcall(firetouchinterest, r, statue, 1)
    task.wait(0.3)
    pcall(function() ReplicatedStorage.Events.PlayerActivesCommand:FireServer({ Name = "Gumdrops" }) end)
    local t0 = os.clock()
    while os.clock() - t0 < 4 and not in_lair() do task.wait(0.05) end
    if not in_lair()  then end
    return in_lair()
end

local function leave_gummy_lair()
    if not in_lair() then return end
    local c, _, h = get_char()
    if h then h.Health = 0 end
    if c then pcall(function() c:BreakJoints() end) end
    local t0 = os.clock()
    while alive() and os.clock() - t0 < 15 do
        local nc = local_player.Character
        if nc and nc ~= c and get_char() then break end
        task.wait(0.2)
    end
end

local function use_dispenser(toy_name, toy, last)
    local lair = toy.Platform.Position.Y > LAIR_HEIGHT
    if lair then
        if not go_to_gummy_lair() then
            dispenser_retry_at[toy_name] = os.clock() + DISPENSER_RETRY
            return
        end
    end
    local function finish() if lair then leave_gummy_lair() end end
    local plat = toy.Platform
    local pcf, psz = plat.CFrame, plat.Size
    local half_up = math.abs(pcf.RightVector.Y) * psz.X / 2 + math.abs(pcf.UpVector.Y) * psz.Y / 2 + math.abs(pcf.LookVector.Y) * psz.Z / 2
    local stand = Vector3.new(plat.Position.X, plat.Position.Y + half_up + 3, plat.Position.Z)
    local _, r = get_char()
    if r and r.Position.Y > stand.Y + 1 then
        if not tween_to_position(Vector3.new(stand.X, r.Position.Y, stand.Z)) or busy_elsewhere() then return finish() end
    end
    if not tween_to_position(stand) or busy_elsewhere() then return finish() end
    pcall(function() ReplicatedStorage.Events.ToyEvent:FireServer(toy_name) end)
    local t0 = os.clock()
    while os.clock() - t0 < 3 do
        local ok, now_last = pcall(function() return require(ReplicatedStorage.ClientStatCache):Get().ToyTimes[toy_name] end)
        if ok and tonumber(now_last) and tonumber(now_last) ~= last then return finish() end
        task.wait(0.1)
    end
    dispenser_retry_at[toy_name] = os.clock() + DISPENSER_RETRY
    finish()
end

SPROUT.printer_ready = function()
    local S = CONFIG.sprout
    if not S.sticker_printer or os.clock() < (SPROUT.printer_retry_at or 0) then return nil end
    local toys = workspace:FindFirstChild("Toys")
    local toy = toys and toys:FindFirstChild("Sticker Printer")
    if not toy or not toy:FindFirstChild("Platform") then return nil end
    local ok, egg, last = pcall(function()
        local off, last = require(ReplicatedStorage.ClientStatTools).CheckCooldown("StickerPrinter", 3600)
        if not off then return nil end
        local eggs = require(ReplicatedStorage.ClientStatCache):Get().Eggs or {}
        local pools = require(ReplicatedStorage.Stickers.StickerPrinters.StickerPrinterPools)
        for _, name in ipairs(SPROUT.PRINTER_EGGS) do
            if S.printer_eggs[name] then
                local pool = pools.Get(name)
                local cost = pool and pool.Cost
                if cost and (tonumber(eggs[cost.Type]) or 0) >= (tonumber(cost.Amount) or 1) then return name, last end
            end
        end
        return nil
    end)
    if ok and egg then return toy, egg, last end
    return nil
end

SPROUT.use_printer = function(toy, egg, last)
    set_status("Sticker Printer (" .. egg .. ")")
    local plat = toy.Platform
    local pcf, psz = plat.CFrame, plat.Size
    local half_up = math.abs(pcf.RightVector.Y) * psz.X / 2 + math.abs(pcf.UpVector.Y) * psz.Y / 2 + math.abs(pcf.LookVector.Y) * psz.Z / 2
    local stand = Vector3.new(plat.Position.X, plat.Position.Y + half_up + 3, plat.Position.Z)
    local _, r = get_char()
    if r and r.Position.Y > stand.Y + 1 then
        if not tween_to_position(Vector3.new(stand.X, r.Position.Y, stand.Z)) or busy_elsewhere() then return end
    end
    if not tween_to_position(stand) or busy_elsewhere() then return end
    local t0 = os.clock()
    while os.clock() - t0 < 12 and not busy_elsewhere() do
        local ok, anim = pcall(function() return require(ReplicatedStorage.Stickers.StickerPrinters.StickerPrinterAnimator).IsAnimating end)
        if not ok or not anim then break end
        task.wait(0.25)
    end
    if busy_elsewhere() then return end
    pcall(function() require(ReplicatedStorage.Events).ClientCall("StickerPrinterActivate", egg) end)
    t0 = os.clock()
    while os.clock() - t0 < 5 do
        local ok, off, now_last = pcall(function() return require(ReplicatedStorage.ClientStatTools).CheckCooldown("StickerPrinter", 3600) end)
        if ok and (not off or (tonumber(now_last) and tonumber(now_last) ~= tonumber(last))) then return end
        task.wait(0.1)
    end
    SPROUT.printer_retry_at = os.clock() + DISPENSER_RETRY
end

SPROUT.blender_trip = function(fn)
    if XS.engaging or XS.relay_hopping or normal_hopping or XS.planter_busy or not alive() then return false end
    local toys = workspace:FindFirstChild("Toys")
    local toy = toys and toys:FindFirstChild("Blender")
    local plat = toy and toy:FindFirstChild("Platform")
    if not plat or not get_char() then return false end
    XS.planter_busy = true
    local done = false
    local ok, err = pcall(function()
        local pcf, psz = plat.CFrame, plat.Size
        local half_up = math.abs(pcf.RightVector.Y) * psz.X / 2 + math.abs(pcf.UpVector.Y) * psz.Y / 2 + math.abs(pcf.LookVector.Y) * psz.Z / 2
        local stand = Vector3.new(plat.Position.X, plat.Position.Y + half_up + 3, plat.Position.Z)
        local _, r = get_char()
        local back = (not XS.script_enabled and r) and r.Position or nil
        if r and r.Position.Y > stand.Y + 1 then
            if not tween_to_position(Vector3.new(stand.X, r.Position.Y, stand.Z), true) then return end
        end
        if not tween_to_position(stand, true) then return end
        task.wait(0.3)
        fn()
        done = true
        if back and not XS.script_enabled then tween_to_position(back, true) end
    end)
    XS.planter_busy = false
    if not ok and SPROUT.log_error then SPROUT.log_error("blender trip: " .. tostring(err)) end
    return done
end

task.spawn(function()
    local used_one = false
    local any = CONFIG.sprout.sticker_printer
    for _, on in pairs(CONFIG.dispensers) do if on then any = true end end
    if any then
        local ok, due = pcall(function() return not SPROUT.dispensers_due_now or SPROUT.dispensers_due_now() end)
        XS.dispensers_pending = not ok or due == true
    end
    while alive() do
        if not XS.script_enabled then
            XS.dispensers_pending, used_one = false, false
            SPROUT.idle(60)
            continue
        end
        task.wait((used_one or XS.dispensers_pending) and 0.1 or 3)
        used_one = false
        if not XS.script_enabled then XS.dispensers_pending = false end
        if XS.script_enabled and not XS.planter_busy and not busy_elsewhere() and in_lair() then
            XS.planter_busy = true
            pcall(leave_gummy_lair)
            XS.planter_busy = false
        elseif XS.script_enabled and not XS.planter_busy and not busy_elsewhere() and get_char() then
            for _, d in ipairs(DISPENSERS) do
                local toy_name = d[2]
                if CONFIG.dispensers[toy_name] then
                    local toy, last = dispenser_ready(toy_name)
                    if toy then
                        XS.planter_busy = true
                        local ok, err = pcall(use_dispenser, toy_name, toy, last)
                        XS.planter_busy = false
                        if not ok  then end
                        used_one = true
                        break
                    end
                end
            end
            if not used_one and not busy_elsewhere() then
                local toy, egg, last = SPROUT.printer_ready()
                if toy then
                    XS.planter_busy = true
                    pcall(SPROUT.use_printer, toy, egg, last)
                    XS.planter_busy = false
                    used_one = true
                end
            end
            XS.dispensers_pending = used_one
        end
    end
end)

task.wait()

XS.preclaim_running = false

local function preclaim_hive()
    if XS.preclaim_running or not CONFIG.claim_hive_each_target then return end
    XS.preclaim_running = true
    task.spawn(function()
        local ok, err = pcall(function()
            local t0 = os.clock()
            while alive() and XS.script_enabled and not get_char() and os.clock() - t0 < 20 do task.wait(0.05) end
            if in_lair() then leave_gummy_lair() end
            if alive() and XS.script_enabled and get_char() and not find_own_hive() then
                local claimed = claim_hive()
            end
        end)
        if not ok  then end
        XS.preclaim_running = false
    end)
end

local function hunt_target(target)
    while XS.preclaim_running and alive() and XS.script_enabled do task.wait() end
    if in_lair() then leave_gummy_lair() end

    if CONFIG.claim_hive_each_target and not find_own_hive() then
        set_status("Claiming Hive")
        local claimed = claim_hive()
    end

    if not get_char() or not XS.script_enabled then return end
    if not target.model.Parent or target.hum.Health <= 0 then
        return
    end

    set_status("Attacking Vicious Bee")

    if CONFIG.use_stingers and (target.gifted or not CONFIG.stingers_gifted_only) then
        task.spawn(function()
            local t0 = os.clock()
            while alive() and os.clock() - t0 < 15 do
                local _, r = get_char()
                if r and target.root.Parent and (r.Position - target.root.Position).Magnitude <= 30 then break end
                task.wait(0.1)
            end
            if not alive() or not target.model.Parent or target.hum.Health <= 0 then return end
            local ok, count = pcall(function() return require(ReplicatedStorage.ClientStatCache):Get().Eggs.Stinger end)
            if ok and (tonumber(count) or 0) > 0 then
                pcall(function() ReplicatedStorage.Events.PlayerActivesCommand:FireServer({ Name = "Stinger" }) end)
            end
        end)
    end

    local vic_field = SPROUT.field_at and SPROUT.field_at(target.root.Position)
    local fight = CONFIG.collect_tokens and ground_and_collect or hover_and_follow
    SPROUT.vic_leaving = nil
    SPROUT.vic_fight_gifted = target.gifted == true
    if not target.stop_when then target.stop_when = function() return SPROUT.vic_leaving == true end end
    if CONFIG.collect_tokens then target.avoid_mobs = true end
    pcall(cloud_send_status, false)
    local function vic_stingers()
        local ok, n = pcall(function()
            local e = require(ReplicatedStorage.ClientStatCache):Get().Totals.EggsBySource.Stinger
            local s = 0
            for src, v in pairs(e) do
                if tostring(src):find("Vicious Bee", 1, true) then s += tonumber(v) or 0 end
            end
            return s
        end)
        return ok and n or nil
    end
    local stingers_before = vic_stingers()
    local won = fight(target)
    SPROUT.vic_fight_gifted = nil
    if won then
        session_kills += 1
        XS.alltime_kills += 1
        write_json(ALLTIME_FILE, { alltime_kills = XS.alltime_kills, alltime_sprouts = SPROUT.alltime })

        local gained = get_stinger_reward(target.level, target.gifted)
        if stingers_before then
            local t0, seen = os.clock(), nil
            while os.clock() - t0 < 4 do
                local now_n = vic_stingers()
                if now_n and now_n > stingers_before then seen = os.clock() break end
                task.wait(0.1)
            end
            if seen then
                task.wait(0.5)
                local after = vic_stingers()
                if after and after > stingers_before then gained = after - stingers_before end
            end
        end
        session_stingers += gained
        refresh_count_labels()
        save_settings_now()
        if SPROUT.webhook_vic then SPROUT.webhook_vic(target.level, target.gifted, gained, vic_field) end
    end
end

SPROUT.trace = function(e)
    local tb = debug and debug.traceback and debug.traceback("", 2) or ""
    return tostring(e) .. " | " .. tb:gsub("\n%s*", " < "):sub(1, 600)
end

;(function()
    local was_alive, dead_at, active = false, -1e9, false
    local token_born = setmetatable({}, { __mode = "k" })
    task.spawn(function()
        local col = workspace:WaitForChild("Collectibles", 60)
        if not col or not alive() then return end
        track(col.ChildAdded:Connect(function(t)
            if not CONFIG.mondo_chick or not t:IsA("BasePart") then return end
            local zones = workspace:FindFirstChild("FlowerZones")
            local z = zones and zones:FindFirstChild("Mountain Top Field")
            if not z then return end
            local lp = z.CFrame:PointToObjectSpace(t.Position)
            if math.abs(lp.X) <= z.Size.X / 2 + 15 and math.abs(lp.Z) <= z.Size.Z / 2 + 15 then token_born[t] = os.clock() end
        end))
    end)
    local function loot_left()
        local out = {}
        for t, born in pairs(token_born) do
            if t.Parent and born >= dead_at - 3 and born <= dead_at + 15 then out[t] = true end
        end
        return next(out) and out or nil
    end
    local function mondo_alive()
        local monsters = workspace:FindFirstChild("Monsters")
        for _, m in ipairs(monsters and monsters:GetChildren() or {}) do
            if m.Name:find("Mondo Chick", 1, true) then
                local hum = m:FindFirstChildOfClass("Humanoid")
                if not hum or hum.Health > 0 then return true end
            end
        end
        return false
    end
    local HOP_FILE = "vbhgr_mondohop_" .. user_id .. ".txt"
    local chain_hour = nil
    pcall(function() if isfile(HOP_FILE) then chain_hour = tonumber(readfile(HOP_FILE)) end end)
    local joined_at = os.clock()
    local function hop_ok()
        return CONFIG.mondo_hop and CONFIG.mondo_chick and XS.script_enabled
            and (CONFIG.hop_mode == "vic" or CONFIG.hop_mode == "sprout" or CONFIG.hop_mode == "pepper") and os.time() % 3600 < 780
    end
    SPROUT.mondo_hop_due = function()
        if not hop_ok() or chain_hour ~= os.time() // 3600 then return false end
        if mondo_alive() or os.clock() - joined_at < 8 then return false end
        local since = os.clock() - dead_at
        if CONFIG.mondo_loot and since < 150 and (since < 5 or loot_left() ~= nil) then return false end
        return true
    end
    SPROUT.mondo_chain_wait = function()
        return hop_ok() and chain_hour == os.time() // 3600 and os.clock() - joined_at < 8 and not mondo_alive()
    end
    SPROUT.mondo_hop = function()
        set_status("Mondo Hop: to the next server")
        SPROUT.skip_errands = true
        local ok, err = pcall(hop_server)
        SPROUT.skip_errands = false
        if not ok and SPROUT.log_error then SPROUT.log_error("mondo hop: " .. tostring(err)) end
    end
    SPROUT.mondo_due = function()
        if not CONFIG.mondo_chick then
            if active then active = false XS.engaging = false end
            return false
        end
        local alive_now = mondo_alive()
        if was_alive and not alive_now then
            dead_at = os.clock()
            if hop_ok() then
                chain_hour = os.time() // 3600
                pcall(writefile, HOP_FILE, tostring(chain_hour))
            end
        end
        was_alive = alive_now
        local t = os.time() % 3600
        local since = os.clock() - dead_at
        local looting = CONFIG.mondo_loot and since < 150 and (since < 5 or loot_left() ~= nil)
        local due = alive_now or looting or (CONFIG.prep_mondo and (t >= 3540 or (t < 45 and since > 60)))
        if due and CONFIG.hop_mode == "rbc" and XS.script_enabled then
            local ok, ac = pcall(function()
                local st = require(ReplicatedStorage.ClientStatCache):Get()
                return st.RoboChallenges and st.RoboChallenges.ActiveChallenge
            end)
            if ok and ac and ac.RoundState ~= "Complete" and ac.RoundState ~= "Lost" and not active then due = false end
        end
        if not due and active then
            active = false
            XS.engaging = false
            SPROUT.swing = false
            local _, r, h = get_char()
            if r and h and SPROUT.drive then SPROUT.drive(r, h, nil) end
        end
        return due
    end
    SPROUT.mondo_wander = function(z, boss)
        local _, r, h = get_char()
        if not r or not h then return end
        local st = SPROUT.mondo_st
        local pos = r.Position
        local rad = CONFIG.mondo_avoid_radius or 30
        local far = rad + 18
        local function flat(v) return Vector3.new(v.X, 0, v.Z) end
        local from_boss = flat(pos - boss).Magnitude
        local function clearance(goal)
            local line = flat(goal - pos)
            local len2 = line.X * line.X + line.Z * line.Z
            local t = len2 > 0 and math.clamp(flat(boss - pos):Dot(line) / len2, 0, 1) or 0
            return flat(pos + line * t - boss).Magnitude
        end
        local function in_field(point)
            local lp = z.CFrame:PointToObjectSpace(point)
            local hx, hz = math.max(0, z.Size.X / 2 - 6), math.max(0, z.Size.Z / 2 - 6)
            local w = z.CFrame:PointToWorldSpace(Vector3.new(math.clamp(lp.X, -hx, hx), 0, math.clamp(lp.Z, -hz, hz)))
            return Vector3.new(w.X, pos.Y, w.Z)
        end
        local goal = st.goal
        local safe = math.min(rad, from_boss - 1)
        local function toward(point)
            st.goal = nil
            local to = flat(point - pos)
            SPROUT.drive(r, h, to.Magnitude > 0.5 and to.Unit or nil, to.Magnitude)
        end
        local target = (CONFIG.walk_targets and not SPROUT.blue()) and next_tp_target(pos, {}) or nil
        if target and in_field(target.pos) and flat(target.pos - boss).Magnitude >= rad + 1
            and flat(target.pos - boss).Magnitude <= far + 12 and clearance(target.pos) >= safe then
            if flat(target.pos - pos).Magnitude <= TP_INSIDE_RADIUS then
                target.touched = true
            else
                toward(target.pos)
                return
            end
        end
        local folder = workspace:FindFirstChild("Collectibles")
        if folder and SPROUT.tok then
            st.passes = st.passes or setmetatable({}, { __mode = "k" })
            local token, nearest = nil, math.huge
            for _, t in ipairs(folder:GetChildren()) do
                if t:IsA("BasePart") and not SPROUT.tok.skip(st.passes, t) and not SPROUT.tok.taken(t)
                    and SPROUT.tok.in_zone(z, t.Position, 1.5) and not (SPROUT.is_smiley and SPROUT.is_smiley(t))
                    and (not SPROUT.blue() or SPROUT.wanted_token(t)) then
                    local out = flat(t.Position - boss).Magnitude
                    local d = flat(t.Position - pos).Magnitude
                    if d < nearest and out >= rad + 1 and out <= far + 4 and clearance(t.Position) >= safe then
                        token, nearest = t, d
                    end
                end
            end
            if token then
                if st.token ~= token then st.token, st.token_since = token, os.clock() end
                if nearest <= 3.5 then
                    st.passes[token] = { n = 1, at = os.clock() }
                elseif os.clock() - st.token_since > 3 then
                    st.passes[token] = { n = 99, at = os.clock() }
                end
                toward(token.Position)
                return
            end
        end
        if goal and (flat(goal - pos).Magnitude < 4 or clearance(goal) < safe or flat(goal - boss).Magnitude > far + 10
            or os.clock() - (st.since or 0) > 6) then
            goal = nil
        end
        if not goal then
            local best, longest = nil, 8
            for _ = 1, 60 do
                local a, d = math.random() * math.pi * 2, rad + 4 + math.random() * (far - rad - 4)
                local point = in_field(Vector3.new(boss.X + math.cos(a) * d, pos.Y, boss.Z + math.sin(a) * d))
                local out = flat(point - boss).Magnitude
                if out >= rad + 3 and out <= far + 2 and clearance(point) >= rad + 1 then
                    local len = flat(point - pos).Magnitude
                    if len > longest then best, longest = point, len end
                end
            end
            if not best then
                local score = -math.huge
                for _ = 1, 80 do
                    local point = in_field(z.CFrame:PointToWorldSpace(Vector3.new((math.random() - 0.5) * z.Size.X, 0,
                        (math.random() - 0.5) * z.Size.Z)))
                    local out = flat(point - boss).Magnitude
                    if flat(point - pos).Magnitude > 8 then
                        local value = math.min(clearance(point), rad + 6) * 10 + math.min(out, far) - math.max(0, out - far)
                        if value > score then best, score = point, value end
                    end
                end
            end
            goal = best
            st.goal, st.since = goal, os.clock()
        end
        if not goal then return end
        local to = flat(goal - pos)
        SPROUT.drive(r, h, to.Magnitude > 0.5 and to.Unit or nil, to.Magnitude)
    end

    SPROUT.mondo_run = function()
        local zones = workspace:FindFirstChild("FlowerZones")
        local z = zones and zones:FindFirstChild("Mountain Top Field")
        local _, r = get_char()
        if not z or not r then task.wait(0.5) return end
        if not active then
            active = true
            SPROUT.mondo_st = {}
            pcall(SPROUT.stop_field_fight)
        end
        XS.engaging = true
        while XS.preclaim_running and alive() and XS.script_enabled do task.wait() end
        if not find_own_hive() then
            set_status("Mondo Chick: claiming a hive")
            if in_lair() then pcall(leave_gummy_lair) end
            if not claim_hive() and alive() and XS.script_enabled then
                if SPROUT.log_error then SPROUT.log_error("mondo: hive claim failed, trying again") end
                task.wait(1)
            end
            return
        end
        local t = os.time() % 3600
        local lpos = z.CFrame:PointToObjectSpace(r.Position)
        if math.abs(lpos.X) > z.Size.X / 2 - 3 or math.abs(lpos.Z) > z.Size.Z / 2 - 3 then
            set_status("Prep Mondo: going to Mountain Top")
            tween_to_position(Vector3.new(z.Position.X, z.Position.Y + 3, z.Position.Z), true)
            return
        end
        if not SPROUT.mondo_st.sprinkled then
            SPROUT.mondo_st.sprinkled = true
            if not was_alive and SPROUT.place_field_sprinklers then
                pcall(SPROUT.place_field_sprinklers, z)
            else
                set_status("Placing Sprinkler")
                pcall(SPROUT.drop_sprinkler)
            end
            if rawget(SPROUT, "forget_pepper_sprinkler") then SPROUT.forget_pepper_sprinkler() end
            if rawget(SPROUT, "forget_rbc_sprinkler") then SPROUT.forget_rbc_sprinkler() end
            return
        end
        if was_alive then
            set_status("Mondo Chick: fighting")
        elseif t >= 3540 then
            set_status(("Prep Mondo: building buffs (spawns in %ds)"):format(3600 - t))
        else
            set_status("Mondo Chick: collecting the loot")
            local loot = loot_left()
            if loot and SPROUT.sweep_planter_drops then
                SPROUT.swing = true
                XS.engaging = false
                pcall(SPROUT.sweep_planter_drops, loot, os.clock() + 4, 0.25)
                XS.engaging = true
                return
            end
        end
        SPROUT.swing = true
        if was_alive and SPROUT.drive then
            local monsters = workspace:FindFirstChild("Monsters")
            for _, m in ipairs(monsters and monsters:GetChildren() or {}) do
                local root = m.Name:find("Mondo Chick", 1, true) and (m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart)
                if root then
                    SPROUT.mondo_wander(z, root.Position)
                    return
                end
            end
        end
        SPROUT.farm_tick(z, z.Position, SPROUT.mondo_st, { radius = 18, plain = true, avoid_mobs = true })
    end
end)()

SPROUT.log_error = SPROUT.log_error or function() end
SPROUT.any_boss_on = function()
    if rawget(SPROUT, "boss_due") then return true end
    for _, on in pairs(CONFIG.bosses or {}) do if on then return true end end
    return false
end
local function main()
    while alive() do
        if CONFIG.combo.farm and CONFIG.combo.alt and SPROUT.combo_alt_run and SPROUT.main_farming and SPROUT.main_farming()
            and (not XS.script_enabled or (CONFIG.relay_role == "alt" and SPROUT.combo_live and SPROUT.combo_live())) then
            if setthreadidentity then pcall(setthreadidentity, 8) end
            local ok, err = xpcall(SPROUT.combo_alt_run, SPROUT.trace)
            if not ok and SPROUT.log_error then SPROUT.log_error(err) end
            task.wait(0.03)
            continue
        end
        if not XS.script_enabled then
            if CONFIG.combo.farm and CONFIG.combo.alt then task.wait(0.5) else SPROUT.idle(60) end
            continue
        end

        if XS.relay_hopping then
            set_status(relay_join_status)
            if not XS.relay_committed and CONFIG.relay_role ~= "alt" and found_here() then
                relay_cancel = true
                while alive() and XS.relay_hopping do task.wait(0.05) end
            else
                task.wait(0.1)
            end
            continue
        end

        if SPROUT.mondo_due() then
            if setthreadidentity then pcall(setthreadidentity, 8) end
            local ok, err = xpcall(SPROUT.mondo_run, SPROUT.trace)
            if not ok and SPROUT.log_error then SPROUT.log_error(err) task.wait(0.5) end
            task.wait(0.03)
            continue
        end

        if SPROUT.mondo_chain_wait and SPROUT.mondo_chain_wait() then
            set_status("Mondo Hop: looking for the Mondo")
            task.wait(0.25)
            continue
        end
        if SPROUT.mondo_hop_due and SPROUT.mondo_hop_due() then
            if setthreadidentity then pcall(setthreadidentity, 8) end
            SPROUT.mondo_hop()
            task.wait(0.5)
            continue
        end

        if SPROUT.any_boss_on() and SPROUT.boss_due() then
            if setthreadidentity then pcall(setthreadidentity, 8) end
            local ok, err = xpcall(SPROUT.boss_run, SPROUT.trace)
            if not ok and SPROUT.log_error then SPROUT.log_error(err) task.wait(0.5) end
            task.wait(0.03)
            continue
        end

        if setthreadidentity then pcall(setthreadidentity, 8) end

        if CONFIG.hop_mode == "rbc" then
            local ok, err = xpcall(SPROUT.rbc_run, SPROUT.trace)
            if not ok then SPROUT.log_error(err) task.wait(0.5) end
            task.wait(0.03)
            continue
        end

        if CONFIG.hop_mode == "pepper" then
            local ok, err = xpcall(SPROUT.pepper_run, SPROUT.trace)
            if not ok then SPROUT.log_error(err) task.wait(0.5) end
            task.wait(0.03)
            continue
        end

        if CONFIG.hop_mode == "sprout" then
            local ok, err = xpcall(SPROUT.run, SPROUT.trace)
            if not ok then SPROUT.log_error(err) task.wait(0.5) end
            task.wait(0.1)
            continue
        end

        set_status("Scanning")
        local bees, raw_count = scan()
        if SPROUT.friend_report_here then pcall(SPROUT.friend_report_here) end

        if #bees == 0 then
            set_status("Waiting")
            local deadline = os.clock() + CONFIG.hop_delay
            while alive() and XS.script_enabled and os.clock() < deadline do
                task.wait(0.1)
                bees, raw_count = scan()
                if #bees > 0 then break end
            end
            if not alive() or not XS.script_enabled then continue end

            if #bees == 0 then
                if SPROUT.friend_report_here then pcall(SPROUT.friend_report_here) end
                if CONFIG.dont_hop and CONFIG.relay_role == "main" then
                    set_status("Don't Hop: waiting for a report")
                    task.wait(0.5)
                    continue
                end
                hop_server()
                continue
            end
        end

        if CONFIG.relay_role == "alt" and relay_topic() then
            report_and_leave(bees[1])
            if alive() and XS.script_enabled then
                set_status("Hopping (scout)")
                hop_server()
            end
            continue
        end

        if XS.relay_hopping then continue end

        XS.engaging = true
        if not find_own_hive() then preclaim_hive() end

        local _, root = get_char()
        while alive() and XS.script_enabled and not root do
            task.wait(0.05)
            _, root = get_char()
        end

        local target = root and closest_bee(bees, root.Position)
        local job = game.JobId
        cloud.coming[job] = nil
        local shared = target and CONFIG.relay_role == "main" and CONFIG.multi_main and cloud.connected
            and cloud_send({ kind = "report", jobId = job, placeId = game.PlaceId, level = target.level, gifted = target.gifted })
        if shared then
            local t0 = os.clock()
            while alive() and XS.script_enabled and not cloud.coming[job] and os.clock() - t0 < 5 do task.wait(0.05) end
            local first = cloud.coming[job]
            local why = first == nil and "no answer from the relay in 5s" or (#first == 0 and "relay: no other main was sent (busy, hopping or filtered)" or nil)
            local seen = first and table.concat(first, ", ") or ""
            while alive() and XS.script_enabled and os.clock() - t0 < math.max(CONFIG.multi_wait_max, 45)
                and target.model.Parent and target.hum.Health > 0 do
                local names = cloud.coming[job]
                if not names or #names == 0 then
                    why = why or "everyone coming got here (or turned it down / failed to join)"
                    break
                end
                set_status("Waiting for " .. table.concat(names, ", "))
                task.wait(0.2)
            end
            if not why then
                why = (not target.model.Parent or target.hum.Health <= 0) and "the bee died or left" or "waited the most there is"
            end
        end
        if target and alive() and XS.script_enabled then
            local ok, err = xpcall(hunt_target, SPROUT.trace, target)
            if not ok then SPROUT.log_error(err) XS.engaging = false task.wait(0.5) end
            if shared then cloud_send({ kind = "report_done", jobId = game.JobId }) end
            if alive() then set_status(XS.script_enabled and "Idle" or "Off") end
        end
        XS.engaging = false

        task.wait(0.1)
    end
end

task.wait()
XS.piece_of = {
    BEAR_ICONS = "farm",
    BLUE_TOKENS = "farm",
    BOOST_ICONS = "farm",
    RANK = "farm",
    STUMP_DISC = "farm",
    aphid_drop = "farm",
    aura_label = "farm",
    back_on_field = "farm",
    balloon_tracker = "farm",
    best_bloom = "farm",
    bloom_color = "farm",
    bloom_in = "farm",
    blue_stacks = "farm",
    blue_token_value = "farm",
    boosts_before_round = "rbc",
    boss_due = "bosses",
    boss_in_field = "farm",
    boss_platform = "bosses",
    boss_pre = "bosses",
    boss_run = "bosses",
    boss_steer = "farm",
    buff_left = "farm",
    buff_token = "farm",
    build_precision_first = "rbc",
    build_precision_reset = "rbc",
    chase_seen = "farm",
    cloud_area = "farm",
    coco_helper_here = "farm",
    combo_alt_run = "farm",
    combo_alt_zone = "farm",
    combo_landing = "farm",
    combo_landings_now = "farm",
    combo_last_fall = "farm",
    combo_live = "farm",
    combo_remote_sync = "farm",
    combo_remote_tag = "farm",
    combo_spot = "farm",
    combo_step = "farm",
    convert_fail = "rbc",
    drive = "farm",
    drop_born = "farm",
    drop_expire = "farm",
    drop_lasty = "farm",
    drop_settled = "farm",
    drop_sprinkler = "farm",
    drop_tracker = "farm",
    dupe_target = "farm",
    dupe_worth_it = "farm",
    dupes_out = "farm",
    farm_tick = "farm",
    field_fight = "farm",
    field_has_sprinkler = "pepper",
    filter = "farm",
    flame_run_dir = "farm",
    forget_pepper_sprinkler = "pepper",
    forget_rbc_sprinkler = "rbc",
    goo_owed = "rbc",
    has_scorching_star = "farm",
    has_tide_popper = "farm",
    hive_balloon_pollen = "farm",
    hive_convert = "farm",
    hold_bear_dupe = "farm",
    in_scorch = "farm",
    inspire_dupe = "farm",
    is_boost_token = "farm",
    is_cog_token = "farm",
    is_gold_balloon = "farm",
    is_gold_bubble = "farm",
    is_item_token = "farm",
    is_smiley = "farm",
    last_drive_bought = "rbc",
    limit_turn = "farm",
    lost_shopped = "rbc",
    main_combo_field = "farm",
    main_farming = "farm",
    mark_area = "farm",
    mondo_here = "farm",
    new_bear_target = "farm",
    new_bear_token = "farm",
    no_dash = "farm",
    own_field_balloon = "farm",
    own_field_balloons = "farm",
    pep_sprinkle_z = "pepper",
    pepper_boost_hold = "pepper",
    pepper_boost_info = "pepper",
    pepper_first_due = "pepper",
    pepper_items = "pepper",
    pepper_run = "pepper",
    pepper_st = "pepper",
    pepper_stop = "pepper",
    petal_name = "farm",
    petal_stack = "farm",
    petal_target = "farm",
    petal_weight = "farm",
    pink_airborne = "farm",
    place_field_sprinklers = "pepper",
    precision_trip_hold = "rbc",
    rbc_blue_picks = "rbc",
    rbc_help = "rbc",
    rbc_is_cog_upgrade = "rbc",
    rbc_keep_precision = "rbc",
    rbc_monster_target = "rbc",
    rbc_run = "rbc",
    rbc_stop = "rbc",
    rbc_time_left = "rbc",
    rbc_upgrade_value = "rbc",
    red_flames = "farm",
    refresh_token = "farm",
    reset_empty = "farm",
    robo_bear_pos = "rbc",
    run = "farm",
    scan = "farm",
    scorch_hold = "farm",
    scorch_soon = "farm",
    scorch_stacks = "farm",
    scorch_tp = "farm",
    sh_at = "farm",
    shrine_last = "pepper",
    smiley_any = "farm",
    smiley_dupe = "farm",
    smiley_target = "farm",
    sp_collect_step = "farm",
    sp_token_name = "farm",
    star_cache = "farm",
    star_info = "farm",
    stop_field_fight = "farm",
    sweep_planter_drops = "farm",
    tide_geom = "farm",
    tok = "farm",
    total_now = "farm",
    turn_t = "farm",
    turn_zone = "farm",
    wall_steer = "farm",
    xf_cache = "farm",
    xflame_info = "farm",
    xflame_soon = "farm"
}
XS.load_piece = function(name)
    local st = XS.parts[name]
    if st ~= nil then return st == true end
    local me = coroutine.running()
    if not XS.ready and me == XS.main_thread then return false end
    local busy = XS.loading[name]
    if busy then
        if busy == me then return false end
        local t0 = os.clock()
        while XS.loading[name] and os.clock() - t0 < 60 do task.wait(0.05) end
        return XS.parts[name] == true
    end
    XS.loading[name] = me
    local t0 = os.clock()
    while not XS.ready and os.clock() - t0 < 30 do task.wait(0.1) end
    local ok, err = pcall(function()
        local genv = getgenv and getgenv() or {}
        local path = "XHop_parts/" .. name .. ".lua"
        local src
        if not genv.XHOP_REMOTE_PARTS and isfile and isfile(path) then
            src = readfile(path)
        else
            local base = genv.XHOP_BASE or "https://raw.githubusercontent.com/Xoticz1/XHop/refs/heads/main/"
            src = game:HttpGet(base .. "XHop_" .. name .. ".lua?v=" .. XS.BUILD)
        end
        local f, cerr = loadstring(src)
        if not f then error(cerr) end
        f(XS)
    end)
    XS.parts[name] = ok
    XS.loading[name] = nil
    if not ok then
        XS.part_errors = XS.part_errors or {}
        XS.part_errors[name] = tostring(err)
        pcall(set_status, "Couldn't load the " .. name .. " part")
    end
    return ok
end
setmetatable(SPROUT, { __index = function(t, k)
    local p = XS.piece_of[k]
    if p and XS.parts[p] == nil and XS.load_piece(p) then return rawget(t, k) end
    if p and XS.loading[p] and XS.loading[p] ~= coroutine.running() and XS.load_piece(p) then return rawget(t, k) end
    return nil
end })
XS.imp = {
    Players = Players,
    RunService = RunService,
    TeleportService = TeleportService,
    ReplicatedStorage = ReplicatedStorage,
    require = require,
    local_player = local_player,
    place_id = place_id,
    user_id = user_id,
    joined_at = joined_at,
    CONFIG = CONFIG,
    SPROUT_RARES_OPTIONS = SPROUT_RARES_OPTIONS,
    SPROUT = SPROUT,
    BASE_DIVISOR = BASE_DIVISOR,
    gui = gui,
    alive = alive,
    track = track,
    ALLTIME_FILE = ALLTIME_FILE,
    read_json = read_json,
    write_json = write_json,
    save_settings_now = save_settings_now,
    get_char = get_char,
    set_status = set_status,
    move_speed = move_speed,
    flat = flat,
    flat_dist = flat_dist,
    tween_to_position = tween_to_position,
    find_own_hive = find_own_hive,
    hive_circle = hive_circle,
    claim_hive = claim_hive,
    penetration_at = penetration_at,
    find_flame = find_flame,
    tp_targets = tp_targets,
    TP_INSIDE_RADIUS = TP_INSIDE_RADIUS,
    next_tp_target = next_tp_target,
    ground_and_collect = ground_and_collect,
    roster = roster,
    relay_topic = relay_topic,
    cloud = cloud,
    cloud_url = cloud_url,
    ws_lib = ws_lib,
    cloud_send = cloud_send,
    wait_min_server_time = wait_min_server_time,
    hop_server = hop_server,
    busy_elsewhere = busy_elsewhere,
    dispenser_retry_at = dispenser_retry_at,
    coconut_gate_open = coconut_gate_open,
    dispenser_ready = dispenser_ready,
    in_lair = in_lair,
    leave_gummy_lair = leave_gummy_lair,
    preclaim_hive = preclaim_hive
}
if getgenv then getgenv().XHOP_XS = XS end
XS.ready = true

task.spawn(main)
