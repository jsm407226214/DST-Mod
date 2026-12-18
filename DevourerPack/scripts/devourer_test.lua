-- 吞噬者背包 - 测试模块
-- 使用方式：按 ~ 打开控制台，输入以下命令：
--   c_piglevel    猪人升1级
--   c_pack2       背包升到2级(吞噬所有1级所需物品)
--   c_pack3       背包升到3级(吞噬所有1级+2级所需物品)
--   c_packall     背包吞噬全部可吞噬物品

local add_utils = require("utils/add_utils")
local add_configs = require("configs/add_configs")
local pig_config = require("configs/pig_config")

-- Boss 击杀测试池(真实的史诗生物 prefab)
local BOSS_PREFABS = { "moose", "dragonfly", "bearger", "deerclops", "minotaur", "toadstool",
    "antlion", "beequeen", "klaus", "stalker_atrium", "alterguardian_phase3", "daywalker",
    "crabking", "malbatross", "eyeofterror", "twinofterror1", "twinofterror2",
    "shadow_rook", "shadow_knight", "shadow_bishop", "lordfruitfly" }

-- 获取玩家装备的吞噬者背包
local function get_pack()
    local player = ConsoleCommandPlayer()
    if not player then return nil, "找不到玩家" end
    local pack = add_utils.GetDevourerPack(player)
    if not pack or not pack.components.devourer then
        return nil, "未装备吞噬者背包"
    end
    return pack.components.devourer, nil, pack
end

-- 猪人设置等级(用法: c_piglevel() → 升1级, c_piglevel(15) → 直接到15级)
GLOBAL.c_piglevel = function(target_lv)
    local dev, err = get_pack()
    if err then add_utils.debug_print(err) return end

    local ps = dev.pig_state
    local pig = ps.pig
    local cur_lv = dev:GetPigLevel(ps.total_exp)
    local new_lv = target_lv or (cur_lv + 1)
    new_lv = math.max(1, math.min(new_lv, 30))

    ps.total_exp = pig_config._cum_exp[new_lv] or 0
    ps.level_exp = ps.total_exp - (pig_config._cum_exp[new_lv] or 0)

    -- 自动满足所有突破条件
    -- ps.total_kills = 500
    -- ps.kill_elite = 50
    -- ps.kill_large = 30
    -- ps.boss_assist = 10
    -- ps.boss_kill = 5
    -- for i = 1, 5 do
    --     ps.boss_kill_list[BOSS_PREFABS[i] or "deerclops"] = true
    -- end
    -- ps.planar_boss = 2
    -- ps.eat_count = 50
    -- ps.eat_favorite_count = 10
    -- ps.work_count = 100
    -- ps.survival_days = 20
    -- for i = 1, new_lv do
    --     ps.level_up_monsters[BOSS_PREFABS[i] or "deerclops"] = 1
    -- end

    if pig and pig:IsValid() then
        pig:ProcessKill(false, ps.total_exp)
        add_utils.debug_print(string.format("[测试] 猪人 LV%d → LV%d，经验=%d，攻=%.1f 血=%d 连击=%d",
            cur_lv, dev:GetPigLevel(ps.total_exp), ps.total_exp,
            pig.components.combat.defaultdamage, pig.components.health.maxhealth,
            pig._combo_count or 2))
    else
        add_utils.debug_print(string.format("[测试] 猪人未召唤，经验已设为 LV%d(经验=%d)，召唤后自动应用",
            dev:GetPigLevel(ps.total_exp), ps.total_exp))
    end
end

-- 给猪人加经验(用法: c_pigexp(50) → +50经验，正常判定升级/突破条件)
GLOBAL.c_pigexp = function(add_exp)
    local dev, err = get_pack()
    if err then add_utils.debug_print(err) return end

    local ps = dev.pig_state
    local pig = ps.pig
    local addExp = tonumber(add_exp) or 50
    if addExp <= 0 then add_utils.debug_print("[测试] 经验值必须大于0") return end

    local oldLevel = dev:GetPigLevel(ps.total_exp)
    ps.total_exp = ps.total_exp + addExp
    local newLevel = dev:GetPigLevel(ps.total_exp)
    ps.level_exp = ps.total_exp - (pig_config._cum_exp[newLevel] or 0)

    -- 突破条件检查
    if newLevel > oldLevel then
        for lv = oldLevel + 1, newLevel do
            if not dev:CheckBreakthrough(lv) then
                ps.total_exp = pig_config._cum_exp[oldLevel + 1] or pig_config._cum_exp[pig_config.growth.max_level]
                ps.level_exp = ps.total_exp - (pig_config._cum_exp[oldLevel] or 0)
                add_utils.debug_print(string.format("[测试] LV%d突破条件未满足，经验封顶于%d", lv, ps.total_exp))
                break
            end
        end
    end

    if pig and pig:IsValid() then
        pig:ProcessKill(false, ps.total_exp)
        add_utils.debug_print(string.format("[测试] +%d经验，总经验=%d，LV%d → LV%d",
            addExp, ps.total_exp, oldLevel, dev:GetPigLevel(ps.total_exp)))
    else
        add_utils.debug_print(string.format("[测试] 猪人未召唤，经验已加(总经验=%d，LV%d)",
            ps.total_exp, dev:GetPigLevel(ps.total_exp)))
    end
end

-- 吞噬指定列表中的物品
local function devour_items(dev, item_list)
    local count = 0
    for prefab, _ in pairs(item_list) do
        local effect = dev.upgrade_effects[prefab]
        if effect and not effect.enab then
            effect.enab = true
            if effect.max then effect.cur = effect.max end
            count = count + 1
        end
    end
    return count
end

-- 背包升到2级
GLOBAL.c_pack2 = function()
    local dev, err = get_pack()
    if err then add_utils.debug_print(err) return end

    local count = devour_items(dev, add_configs.level_up.lv1.item)
    dev.packlv.level = 2
    dev:Upgrade()
    dev:SetPackState()
    dev:_SyncUpgradeEffects()

    local name = STRINGS.NAMES.DEVOURER_PACK_NAMES[2] or "LV2"
    add_utils.debug_print(string.format("[测试] 背包已升到 %s，吞噬了 %d 个物品", name, count))
    TheNet:Announce(string.format("[测试] 背包已升到 %s", name))
end

-- 背包升到3级
GLOBAL.c_pack3 = function()
    local dev, err = get_pack()
    if err then add_utils.debug_print(err) return end

    local count1 = devour_items(dev, add_configs.level_up.lv1.item)
    local count2 = devour_items(dev, add_configs.level_up.lv2.item)
    dev.packlv.level = 3
    dev:Upgrade()
    dev:SetPackState()
    dev:_SyncUpgradeEffects()

    local name = STRINGS.NAMES.DEVOURER_PACK_NAMES[3] or "LV3"
    add_utils.debug_print(string.format("[测试] 背包已升到 %s，吞噬了 %d 个物品", name, count1 + count2))
    TheNet:Announce(string.format("[测试] 背包已升到 %s", name))
end

-- 炮塔强化物品虽然在 upgrade_effects 里(占位键 turret_feed)，但数值挂在炮塔自己的
-- devourer_turret_data 组件上，c_packall 的 enab 循环不会喂到它，所以要单独拉满。
-- 前提：背包已经绑定炮塔(包里放着炮塔道具，或场上部署了本背包的炮塔)。
local function max_turret(dev)
    local data = dev:GetTurretData()
    if data == nil and dev.upgrade_effects.eyeturret_item ~= nil
        and dev.upgrade_effects.eyeturret_item.enab then
        -- 上面的循环只是把 enab 翻成 true，炮塔道具得真造一台出来才绑得上
        if dev:_CreateTurretItem() then
            data = dev:GetTurretData()
        end
    end
    if data == nil then
        add_utils.debug_print("[c_packall] 背包没有绑定炮塔，跳过炮塔强化(先吞官方眼球炮塔拿到道具)")
        return nil
    end
    for prefab in pairs(add_configs.turret_modules or {}) do
        while data:FeedModule(prefab) do end       -- 火力/装甲/位面/避雷/灭火/防震/酸雨/农活/光环：按各自上限喂满
    end
    for _, field in ipairs({ "has_crystaleye", "has_heat" }) do
        data[field] = true                         -- 降温 + 升温(两者都有 = 恒温)
    end
    for prefab in pairs(add_configs.turret_range_items or {}) do
        data:AddRange(prefab)                          -- 领域扩距(每种一层，封顶 9 层)
    end
    if data.inst ~= nil and data.inst.ApplyTurretData ~= nil then
        data.inst:ApplyTurretData()                    -- 部署中的炮塔：补挂标签/特效/领域
    end
    return data
end

-- 吞噬全部可吞噬物品
GLOBAL.c_packall = function()
    local dev, err = get_pack()
    if err then add_utils.debug_print(err) return end

    local total = 0
    for _ in pairs(dev.upgrade_effects) do total = total + 1 end
    add_utils.debug_print(string.format("[c_packall] upgrade_effects 总key数=%d", total))
    local skipped_enab = 0
    local count = 0
    for prefab, effect in pairs(dev.upgrade_effects) do
        if effect.enab then
            skipped_enab = skipped_enab + 1
        else
            effect.enab = true
            if effect.max then effect.cur = effect.max end
            count = count + 1
            add_utils.debug_print(string.format("[c_packall] 启用: %s max=%s cur=%s",
                prefab, tostring(effect.max), tostring(effect.cur)))
        end
    end
    add_utils.debug_print(string.format("[c_packall] 新启用=%d 已启用跳过=%d packlv前=%d",
        count, skipped_enab, dev.packlv.level))

    dev.packlv.level = 3
    add_utils.debug_print(string.format("[c_packall] packlv设为3, 调用Upgrade..."))
    dev:Upgrade()
    add_utils.debug_print(string.format("[c_packall] Upgrade完成, 调用SetPackState..."))
    dev:SetPackState()
    add_utils.debug_print(string.format("[c_packall] SetPackState完成, 调用_SyncUpgradeEffects..."))
    dev:_SyncUpgradeEffects()
    local turret = max_turret(dev)
    if turret ~= nil then
        add_utils.debug_print(string.format("[c_packall] 炮塔强化拉满：%s", turret:GetLevelsText()))
    end
    add_utils.debug_print(string.format("[c_packall] 全部完成, 共吞噬%d个物品", count))

    TheNet:Announce(string.format("[测试] 已吞噬全部物品(%d个)，背包升至满级%s", count,
        turret ~= nil and ("，" .. turret:GetLevelsText()) or "(未绑定炮塔)"))
end

-- 装备状态快照：c_packwho(排查"包在物品栏却生效属性"的读档 bug)
GLOBAL.c_packwho = function()
    local player = ConsoleCommandPlayer()
    if not player then print("[c_packwho] 找不到玩家") return end
    local body = player.components.inventory and player.components.inventory:GetEquippedItem(EQUIPSLOTS.BODY)
    print(string.format("[c_packwho] 身体槽=%s 玩家生命上限=%.1f",
        tostring(body and body.prefab), player.components.health:maxHealth()))
    for _, v in pairs(Ents) do
        if v.prefab == "devourer_pack" and v.components.equippable ~= nil then
            local ii = v.components.inventoryitem
            local dev = v.components.devourer
            print(string.format("[c_packwho] pack guid=%s owner=%s 已装备=%s equipped_by=%s 等级=%s 生命stat=%s",
                tostring(v.GUID), tostring(ii and ii.owner and ii.owner.prefab),
                tostring(v.components.equippable:IsEquipped()),
                tostring(v.components.equippable.equipped_by and v.components.equippable.equipped_by.prefab),
                tostring(dev and dev.packlv and dev.packlv.level),
                tostring(dev and dev.stats and dev.stats.health)))
        end
    end
end

-- 领域/避雷诊断：区分"组件没生效"和"你看的温度表是世界温度 / 你站在范围外"
GLOBAL.c_turretfield = function()
    local player = ConsoleCommandPlayer()
    if not player then add_utils.debug_print("找不到玩家") return end
    local px, _, pz = player.Transform:GetWorldPosition()
    local found = 0
    for _, v in pairs(Ents) do
        local d = v.components and v.components.devourer_turret_data or nil
        if d ~= nil and v.components.combat ~= nil and v:IsValid() then
            found = found + 1
            local x, _, z = v.Transform:GetWorldPosition()
            local r = d:GetFieldRadius()
            local o = v.components.temperatureoverrider
            local b = v.components.lightningblocker
            local dome = v.components.raindome
            add_utils.debug_print(string.format(
                "[TURRETFIELD] 模式=%s 半径=%d 覆盖组件=%s enabled=%s 活动半径=%s 设定温度=%s 避雷范围=%s 酸雨罩=%s",
                tostring(d:GetFieldMode()), r, o ~= nil and "有" or "无",
                tostring(o ~= nil and o.enabled), tostring(o ~= nil and o:GetActiveRadius()),
                tostring(o ~= nil and o:GetTemperature()),
                tostring(b ~= nil and math.sqrt(b.block_rsq or 0) or "无"),
                tostring(dome ~= nil and dome.enabled)))
            add_utils.debug_print(string.format(
                "[TURRETFIELD] 攻加成=%d 血加成=%d 位面攻防=%d/%d 避雷=%d 灭火=%d 防陷坑=%d 防震=%d 抗震=%d 防流星=%d 防结冰=%d 酸雨=%d 农活=%d 回血=%s 回精神=%s",
                d.dmg_bonus, d.hp_bonus, d.planar_atk, d.planar_def, d.rod_lv, d.firefight_lv,
                d.quake_lv, d.cavequake_lv, d.bigquake_lv, d.meteor_lv, d.ice_lv, d.acid_lv, d.farm_lv, d.hp_regen, d.san_regen))
            add_utils.debug_print(string.format(
                "[TURRETFIELD] 环境温度采样 炮塔处=%.1f 半径内(%d)=%.1f 半径外(%d)=%.1f 世界=%.1f",
                GetTemperatureAtXZ(x, z), r - 1, GetTemperatureAtXZ(x + r - 1, z),
                r + 3, GetTemperatureAtXZ(x + r + 3, z), TheWorld.state.temperature))
            -- 站在领域里时，玩家身上应该被 raindome 挂上 rainimmunity(官方 moisture 就认这个)
            local inside = math.sqrt((px - x) * (px - x) + (pz - z) * (pz - z)) <= r
            add_utils.debug_print(string.format(
                "[TURRETFIELD] 我在范围内=%s 我有rainimmunity=%s 我潮湿=%.1f",
                tostring(inside), tostring(player.components.rainimmunity ~= nil),
                player.components.moisture ~= nil and player.components.moisture:GetCurrentWetness() or -1))
            add_utils.debug_print(string.format(
                "[TURRETFIELD] 玩家距离=%.1f 玩家体温=%.1f",
                math.sqrt((px - x) * (px - x) + (pz - z) * (pz - z)),
                player.components.temperature ~= nil and player.components.temperature:GetCurrent() or -999))
        end
    end
    if found == 0 then
        add_utils.debug_print("[TURRETFIELD] 场上没有已部署的炮塔(道具形态没有领域组件)")
    end
end

-- ============================================================
-- 开关门控
-- 调试日志有两个入口：modinfo 的「调试设置 → 调试日志（初始值）」决定进游戏时开不开，
-- 背包面板「设置」页可以进游戏后再临时改。所以这份文件必须常驻加载
-- （启动时还没进世界，读不到面板上的选择）。
-- 命令还留着，但没开调试就只提示一句：否则命令照样跑，内部却全是 debug_print，
-- 开关没开时一个字节都不输出，看起来就像"命令坏了"。
-- ============================================================
local DEBUG_ONLY_COMMANDS = {
    "c_piglevel", "c_pigexp", "c_pack2", "c_pack3",
    "c_packall", "c_packwho", "c_turretfield",
}
for _, name in ipairs(DEBUG_ONLY_COMMANDS) do
    local fn = GLOBAL[name]
    if type(fn) == "function" then
        GLOBAL[name] = function(...)
            if not TUNING.DEVOURER_DEBUG then
                print("[DevourerPack] 调试日志没开：模组设置 → 调试设置 → 调试日志（初始值），"
                    .. "或背包面板 → 设置 → 调试日志")
                return
            end
            return fn(...)
        end
    end
end

add_utils.debug_print("[DevourerPack] 测试模块已加载：c_piglevel / c_pack2 / c_pack3 / c_packall / c_turretfield")
