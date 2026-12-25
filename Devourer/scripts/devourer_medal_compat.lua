-- [[ 能力勋章(Functional Medal, workshop-1909182187) 联动 ]]
-- 对应能力勋章里四件月光玻璃工具的特殊能力：
--   月光玻璃铲 -> 铲形态附加 月光移植动作 + MEDALTRANSPLANT_tool / owner.medal_has_moon_shovel / owner.medal_transplantman
--   月光玻璃锤 -> 锤形态附加 月光破坏动作 + MEDALHAMMER_tool / owner.medal_has_moon_hammer（右键特殊破坏由勋章组件动作自动识别）
--   月光玻璃网 -> 网形态附加 owner.spore_moon_catcher（勋章的 spore_moon 钩子会产出 medal_spore_moon）
--   玻璃钓竿   -> 钓竿形态附加 owner 标签 medal_fishingrod + inst.GetLossPouch（岩浆池 / 遗失塑料袋）
-- 勋章侧所有钩子都只读这些标签和字段，不需要改勋章源码。
--
-- 本模块在客户端也会被 require，所有逻辑都放在函数里、且只在服务端真正执行。

local devourer_utils = require("devourer_utils")

local M = {}

local MEDAL_WORKSHOP_ID = "workshop-1909182187"

local has_medal_cache = nil

-- 是否启用了能力勋章（按工坊 id 或 modinfo 名称判断，兼容本地文件夹安装）
function M.HasMedalMod()
    if has_medal_cache ~= nil then
        return has_medal_cache
    end
    local ok, res = pcall(function()
        if KnownModIndex == nil then
            return false
        end
        if KnownModIndex.IsModEnabled ~= nil and KnownModIndex:IsModEnabled(MEDAL_WORKSHOP_ID) then
            return true
        end
        if KnownModIndex.GetModsToLoad ~= nil then
            for _, dir in pairs(KnownModIndex:GetModsToLoad(true)) do
                if dir == MEDAL_WORKSHOP_ID then
                    return true
                end
                local info = KnownModIndex.GetModInfo ~= nil and KnownModIndex:GetModInfo(dir) or nil
                if info ~= nil and (info.name == "能力勋章" or info.name == "Functional Medal") then
                    return true
                end
            end
        end
        return false
    end)
    has_medal_cache = ok and res == true
    return has_medal_cache
end

-- 复制自能力勋章 scripts/medal_fns/medal_fishingrod_fn.lua 的 pond_loot（未改数值）
local pond_loot = {
    pond = { -- 池塘
        oceanfishinglure_spoon_red = { chance = 0.1, consume = 1, product = "medal_losswetpouch1" },
        oceanfishinglure_spinner_red = { chance = 0.15, consume = 0.8, product = "medal_losswetpouch1" },
    },
    pond_mos = { -- 沼泽池塘
        oceanfishinglure_spoon_green = { chance = 0.1, consume = 1, product = "medal_losswetpouch2" },
        oceanfishinglure_spinner_green = { chance = 0.15, consume = 0.8, product = "medal_losswetpouch2" },
    },
    pond_cave = { -- 洞穴池塘
        oceanfishinglure_spoon_blue = { chance = 0.1, consume = 1, product = "medal_losswetpouch3" },
        oceanfishinglure_spinner_blue = { chance = 0.15, consume = 0.8, product = "medal_losswetpouch3" },
    },
    lava_pond = { -- 岩浆池
        oceanfishinglure_hermit_heavy = { chance = 0.1, consume = 0.5, product = "medal_losswetpouch5" },
    },
    medal_seapond = { -- 船上钓鱼池
        oceanfishinglure_spoon_red = { chance = 0.12, consume = 0.9, product = "medal_losswetpouch4" },
        oceanfishinglure_spoon_green = { chance = 0.12, consume = 0.9, product = "medal_losswetpouch4" },
        oceanfishinglure_spoon_blue = { chance = 0.12, consume = 0.9, product = "medal_losswetpouch4" },
        oceanfishinglure_spinner_red = { chance = 0.14, consume = 0.7, product = "medal_losswetpouch4" },
        oceanfishinglure_spinner_green = { chance = 0.14, consume = 0.7, product = "medal_losswetpouch4" },
        oceanfishinglure_spinner_blue = { chance = 0.14, consume = 0.7, product = "medal_losswetpouch4" },
        oceanfishinglure_hermit_rain = { chance = 0.16, consume = 0.5, product = "medal_losswetpouch4" },
        oceanfishinglure_hermit_snow = { chance = 0.16, consume = 0.5, product = "medal_losswetpouch4" },
        oceanfishinglure_hermit_drowsy = { chance = 0.16, consume = 0.5, product = "medal_losswetpouch4" },
        oceanfishinglure_hermit_heavy = { chance = 0.16, consume = 0.5, product = "medal_losswetpouch4" },
    },
    oasislake = { -- 湖泊
        oceanfishinglure_spoon_red = { chance = 0.14, consume = 0.9, product = "medal_losswetpouch6" },
        oceanfishinglure_spoon_green = { chance = 0.14, consume = 0.9, product = "medal_losswetpouch6" },
        oceanfishinglure_spoon_blue = { chance = 0.14, consume = 0.9, product = "medal_losswetpouch6" },
        oceanfishinglure_spinner_red = { chance = 0.16, consume = 0.7, product = "medal_losswetpouch6" },
        oceanfishinglure_spinner_green = { chance = 0.16, consume = 0.7, product = "medal_losswetpouch6" },
        oceanfishinglure_spinner_blue = { chance = 0.16, consume = 0.7, product = "medal_losswetpouch6" },
        oceanfishinglure_hermit_rain = { chance = 0.2, consume = 0.5, product = "medal_losswetpouch6" },
        oceanfishinglure_hermit_snow = { chance = 0.2, consume = 0.5, product = "medal_losswetpouch6" },
        oceanfishinglure_hermit_drowsy = { chance = 0.2, consume = 0.5, product = "medal_losswetpouch6" },
        oceanfishinglure_hermit_heavy = { chance = 0.2, consume = 0.5, product = "medal_losswetpouch6" },
        trinket_17 = { chance = 0.08, consume = 1, product = "medal_losswetpouch7" },
    },
    medal_spacetime_pond = { -- 虚空钓鱼池
        oceanfishinglure_spoon_red = { chance = 0.15, consume = 1, product = "medal_losswetpouch1" },
        oceanfishinglure_spoon_green = { chance = 0.15, consume = 1, product = "medal_losswetpouch2" },
        oceanfishinglure_spoon_blue = { chance = 0.15, consume = 1, product = "medal_losswetpouch3" },
        oceanfishinglure_spinner_red = { chance = 0.2, consume = 0.8, product = "medal_losswetpouch1" },
        oceanfishinglure_spinner_green = { chance = 0.2, consume = 0.8, product = "medal_losswetpouch2" },
        oceanfishinglure_spinner_blue = { chance = 0.2, consume = 0.8, product = "medal_losswetpouch3" },
        oceanfishinglure_hermit_rain = { chance = 0.2, consume = 0.7, product = "medal_losswetpouch6" },
        oceanfishinglure_hermit_snow = { chance = 0.2, consume = 0.7, product = "medal_losswetpouch4" },
        oceanfishinglure_hermit_drowsy = { chance = 0.2, consume = 0.7, product = "medal_losswetpouch6" },
        oceanfishinglure_hermit_heavy = { chance = 0.2, consume = 0.7, product = "medal_losswetpouch5" },
        trinket_17 = { chance = 0.08, consume = 1, product = "medal_losswetpouch7" },
    },
}

local SeasonFishes = { "oceanfish_small_7_inv", "oceanfish_small_8_inv", "oceanfish_small_6_inv", "oceanfish_medium_8_inv" }
local seasonidx = { spring = 1, summer = 2, autumn = 3, winter = 4 }

-- 找容器里的鱼饵：手杖合并了海钓竿后容器里可能同时有浮标(1格)和鱼饵(2格)，
-- 所以不能像勋章玻璃钓竿那样写死 slots[1]，改成逐格找
local function find_lure(container)
    local fallback = nil
    for _, item in pairs(container.slots) do
        if item ~= nil and item:IsValid() then
            if item:HasTag("oceanfishing_lure") then
                return item
            elseif fallback == nil and item.components.oceanfishingtackle ~= nil
                and not item:HasTag("oceanfishing_bobber") then
                fallback = item
            end
        end
    end
    return fallback
end

-- 钓取遗失塑料袋/时令鱼（逻辑与勋章玻璃钓竿一致，鱼饵改为扫描容器所有格）
local function GetLossPouch(inst, pond, fisher)
    if pond == nil or fisher == nil then
        return nil
    end
    local container = inst ~= nil and inst.components.container or nil
    if container == nil then
        return nil
    end
    local lure = find_lure(container)
    if lure == nil then
        devourer_utils.debug_print(string.format("[DevourerRod][Pouch] pond=%s no lure in rod container", tostring(pond.prefab)))
        return nil
    end

    -- 食饵（单次使用的季节鱼饵）：只有船上钓鱼池/虚空钓鱼池有时令鱼
    if lure.components.oceanfishingtackle ~= nil and lure.components.oceanfishingtackle.lure_setup ~= nil
        and lure.components.oceanfishingtackle.lure_setup.single_use then
        if pond.prefab == "medal_seapond" or pond.prefab == "medal_spacetime_pond" then
            local medal_tuning = rawget(GLOBAL, "TUNING_MEDAL")
            local season_chance = (medal_tuning ~= nil and medal_tuning.SEAPOND_SEASON_FISH_CHANCE) or 0.05
            local chance_mult = fisher.medal_fishing_chance_mult or 1
            local chance = season_chance * chance_mult
            container:RemoveItem(lure):Remove()
            if math.random() < chance then
                if pond.prefab == "medal_spacetime_pond" then
                    return GetRandomItem(SeasonFishes)
                end
                return SeasonFishes[seasonidx[TheWorld.state.season] or 1]
            end
        end
        return nil
    end

    local lure_loot = pond_loot[pond.prefab]
    local cfg = lure_loot ~= nil and lure_loot[lure.prefab] or nil
    if cfg == nil then
        devourer_utils.debug_print(string.format("[DevourerRod][Pouch] pond=%s lure=%s no matching lure config", tostring(pond.prefab), tostring(lure.prefab)))
        return nil
    end

    local chance = cfg.chance
    local reward_chance = chance * 0.3 -- 天道酬勤概率
    local chance_mult = fisher.medal_fishing_chance_mult or 1
    local consume_mult = fisher.medal_fishing_consume_mult or 1
    chance = chance * chance_mult
    reward_chance = reward_chance * chance_mult

    local hit
    if GuaranteedRandom ~= nil then
        hit = GuaranteedRandom(fisher, chance, cfg.product) and true or false
    else
        hit = math.random() < chance
    end

    devourer_utils.debug_print(string.format("[DevourerRod][Pouch] pond=%s lure=%s chance=%.3f hit=%s product=%s",
        tostring(pond.prefab), tostring(lure.prefab), chance, tostring(hit == true), tostring(cfg.product)))
    if hit then
        if math.random() < cfg.consume * consume_mult then
            container:RemoveItem(lure):Remove()
        end
        return cfg.product
    elseif RewardToiler ~= nil then
        RewardToiler(fisher, reward_chance) -- 天道酬勤
    end
    return nil
end

M.GetLossPouch = GetLossPouch

------------------------------------------------------------------------------------------
-- 手杖形态与勋章标签/字段的同步
------------------------------------------------------------------------------------------

-- 计算当前形态下本模块需要挂载的勋章能力集合（只在服务端读取 inst.tool_type 与 devourerhand.stats）
-- 返回 nil 或 { shovel=?, hammer=?, bugnet=?, rod=? }（可能同时多个：四合一同时承担铲和锤）
local function get_features(inst)
    if inst == nil or inst:HasTag("broken") then
        return nil
    end
    local dh = inst.components.devourerhand
    local stats = dh ~= nil and dh.stats or nil
    if stats == nil then
        return nil
    end
    local tool_type = inst.tool_type
    if tool_type == "shovel" then
        if stats.moon_shovel then
            return { shovel = true }
        end
    elseif tool_type == "hammer" then
        if stats.moon_hammer then
            return { hammer = true }
        end
    elseif tool_type == "mult_four" then
        -- 四合一：解锁后单独的铲/锤形态会被隐藏，月光能力要在这里一并接上
        local shovel = stats.moon_shovel and true or false
        local hammer = stats.moon_hammer and true or false
        if shovel or hammer then
            return { shovel = shovel, hammer = hammer }
        end
    elseif tool_type == "bugnet" then
        if stats.moon_bugnet then
            return { bugnet = true }
        end
    elseif tool_type == "fishingrod" then
        if stats.glass_rod then
            return { rod = true }
        end
    end
    return nil
end

local function get_equipped_owner(inst)
    local eq = inst.components.equippable
    if eq == nil or not eq.isequipped then
        return nil
    end
    local inv = inst.components.inventoryitem
    local owner = inv ~= nil and inv:GetGrandOwner() or nil
    if owner ~= nil and owner:HasTag("player") then
        return owner
    end
    return nil
end

local function is_moonlight(owner)
    if TheWorld ~= nil and TheWorld.state ~= nil and TheWorld.state.isfullmoon then
        return true
    end
    return owner ~= nil and owner:HasTag("inmoonlight")
end

-- 按当前月光状态刷新铲/锤的月光标签与 owner.medal_transplantman
local function refresh_moon_state(inst)
    local features = inst._devourer_medal_features
    if features == nil or (not features.shovel and not features.hammer) then
        return
    end
    local owner = inst._devourer_medal_owner
    local moon = is_moonlight(owner)
    if inst._devourer_medal_moon_log ~= moon then
        inst._devourer_medal_moon_log = moon
        devourer_utils.debug_print(string.format("[DevourerMedal] moonlight=%s (isfullmoon=%s inmoonlight=%s) features: shovel=%s hammer=%s owner=%s",
            tostring(moon),
            tostring(TheWorld ~= nil and TheWorld.state ~= nil and TheWorld.state.isfullmoon == true),
            tostring(owner ~= nil and owner:HasTag("inmoonlight")),
            tostring(features.shovel == true), tostring(features.hammer == true), tostring(owner ~= nil)))
    end
    if features.shovel then
        if moon then
            inst:AddTag("MEDALTRANSPLANT_tool")
        else
            inst:RemoveTag("MEDALTRANSPLANT_tool")
        end
        if owner ~= nil then
            owner.medal_transplantman = moon and true or nil
        end
    end
    if features.hammer then
        if moon then
            inst:AddTag("MEDALHAMMER_tool")
        else
            inst:RemoveTag("MEDALHAMMER_tool")
        end
    end
end

-- 清掉所有已挂载的勋章侧状态（标签 / owner 字段 / 监听 / GetLossPouch）
local function teardown(inst)
    local features = inst._devourer_medal_features
    if features == nil then
        return
    end
    local owner = inst._devourer_medal_owner

    if features.bugnet and owner ~= nil then
        owner.spore_moon_catcher = nil
    end
    if features.rod then
        inst.GetLossPouch = nil
        if owner ~= nil then
            owner:RemoveTag("medal_fishingrod")
        end
    end
    if features.shovel or features.hammer then
        if features.shovel then
            inst:RemoveTag("MEDALTRANSPLANT_tool")
        end
        if features.hammer then
            inst:RemoveTag("MEDALHAMMER_tool")
        end
        local fn = inst._devourer_medal_moon_fn
        if fn ~= nil then
            inst:StopWatchingWorldState("isfullmoon", fn)
            if owner ~= nil then
                inst:RemoveEventCallback("change_medal_moonlinght", fn, owner)
            end
            inst._devourer_medal_moon_fn = nil
        end
        if owner ~= nil then
            if features.shovel then
                owner.medal_has_moon_shovel = nil
                owner.medal_transplantman = nil
            end
            if features.hammer then
                owner.medal_has_moon_hammer = nil
            end
        end
    end
    inst._devourer_medal_features = nil
    inst._devourer_medal_owner = nil
end

-- 根据当前形态（tool_type + stats）和装备者重建勋章侧状态
function M.Update(inst)
    if inst == nil or not inst:IsValid() then
        return
    end
    if not TheWorld.ismastersim then
        return
    end
    teardown(inst)

    local features = get_features(inst)
    if inst.net_medal_hammer_ok ~= nil then
        inst.net_medal_hammer_ok:set(features ~= nil and features.hammer == true or false)
    end
    if features == nil then
        return
    end
    local owner = get_equipped_owner(inst)
    inst._devourer_medal_features = features
    inst._devourer_medal_owner = owner
    inst._devourer_medal_moon_log = nil -- 重建后重新打印一次月光状态
    local log_key = string.format("%s|%s|%s|%s|%s|%s", tostring(inst.tool_type),
        tostring(features.shovel == true), tostring(features.hammer == true),
        tostring(features.bugnet == true), tostring(features.rod == true),
        tostring(owner ~= nil and owner.userid or owner ~= nil))
    if inst._devourer_medal_log_key ~= log_key then
        inst._devourer_medal_log_key = log_key
        devourer_utils.debug_print(string.format("[DevourerMedal] update tool_type=%s shovel=%s hammer=%s bugnet=%s rod=%s equipped_owner=%s",
            tostring(inst.tool_type), tostring(features.shovel == true), tostring(features.hammer == true),
            tostring(features.bugnet == true), tostring(features.rod == true), tostring(owner ~= nil)))
    end

    if features.bugnet then
        -- 月亮孢子捕手：勋章 spore_moon 钩子读这个字段
        if owner ~= nil then
            owner.spore_moon_catcher = true
        end
    end
    if features.rod then
        -- 玻璃钓竿：FISH 动作读 owner 标签，fishable:HookFish 钩子读 rod.GetLossPouch
        inst.GetLossPouch = M.GetLossPouch
        if owner ~= nil then
            owner:AddTag("medal_fishingrod")
        end
    end
    if features.shovel or features.hammer then
        if owner ~= nil then
            if features.shovel then
                owner.medal_has_moon_shovel = true
            end
            if features.hammer then
                owner.medal_has_moon_hammer = true
            end
        end
        local fn = function()
            if inst:IsValid() then
                refresh_moon_state(inst)
            end
        end
        inst._devourer_medal_moon_fn = fn
        inst:WatchWorldState("isfullmoon", fn)
        if owner ~= nil then
            inst:ListenForEvent("change_medal_moonlinght", fn, owner)
        end
        refresh_moon_state(inst)
    end
end

-- 完全清除（手杖被移除/摧毁时调用）
function M.Clear(inst)
    if inst == nil then
        return
    end
    if not TheWorld.ismastersim then
        return
    end
    if inst.net_medal_hammer_ok ~= nil then
        inst.net_medal_hammer_ok:set(false)
    end
    teardown(inst)
end

return M
