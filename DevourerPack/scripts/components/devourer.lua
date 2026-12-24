local containers = require("containers")
local add_configs = require('configs/add_configs')
local add_utils = require('utils/add_utils')
local SuitUtil = require('utils/suitutil')
local shared = require("components/devourer/shared")
local queen_torch_aura = require("components/devourer/queen_torch_aura")
local pig_config = require("configs/pig_config")
local DevourerSwap = require("utils/devourer_swap")
local TurretData = require("components/devourer_turret_data")
local ModCompatUtil = require("utils/mod_compat") -- 永不妥协(UM)是否加载：羽毛扇的炮塔用途(防烟)只在 UM 里有意义
require("stategraphs/commonstates") -- 提供 CommonHandlers 全局：官方触电僵直入口(可传 noburn)
local RESISTANCES =
{
    "_combat",
    "explosive",
    "quakedebris",
    "lunarhaildebris",
    "caveindebris",
    "trapdamage",
}
local treadwater_hungerrate = 7   -- 踏水：仅水面/海冰上生效
local voidwalk_hungerrate = 12    -- 洞穴虚空行走：维持原倍率
local glide_hungerrate = 7        -- 滑行：仅真正滑行时生效
local TREAD_WATER_TICK = 0.25
local GLIDE_TICK = 0.25
local TREAD_WATER_WAKE_INTERVAL = 0.35
local WINTERFEAST_SCARE_COOLDOWN = 0 -- 官方恐慌无冷却；需要减频率时改这里(秒)
-- 会喂炮塔的物品(材料/能力建筑/扩距建筑)及其炮塔效果，见 add_configs.turret_feed_items
local TURRET_FEED_ITEMS = add_configs.turret_feed_items or {}

local function HasComponentCanAdd(inst, compname)
    -- 先检查已添加
    if inst.components[compname] then return true end

    -- 尝试添加(临时的)，并检测
    local ok = pcall(function()
        inst:AddComponent(compname)
    end)
    -- 无论成败都删掉
    if ok then
        -- -- 如果没抛错，说明组件有效，立即移除，避免带来副作用
        inst:RemoveComponent(compname)
        return true
    else
        -- 添加失败
        return false
    end
end
-- 二分递减法，逐级递减
local function Get_Reduce(n)
    return 2 - 0.5^(n-1)
end
local function CheckCooldown(self, type)
    local now = GetStaticTime() or GetTime()  -- 优先使用静态时间
    local cooldown_timer = self._cooldown_timers[type]
    local last_time = cooldown_timer.last_time or 0
    local cooldown = cooldown_timer.cooldown or 10
    
    -- 精确到小数点后2位比较
    return now - last_time >= cooldown - 0.01, now
end

-- 隐藏背包护甲的耐久条/百分比：利用原版标签 hide_percentage。
-- ItemTile:SetPercent 整个函数体被 `if not self.item:HasTag("hide_percentage")` 守卫，
-- 加此标签后主机端 Refresh 调 SetPercent 不再执行 percent*100(修复 nil 崩溃)，
-- 客户端也不会显示百分比文字。
-- 注意：不要用覆盖 armor.GetPercent 返回 nil 的方式，否则主机端
-- itemtile.lua:Refresh 的 ismastersim 分支会拿到 nil → SetPercent(nil) → nil*100 崩溃。
local function HideDevourerArmorBar(inst)
    if inst.components.armor then
        inst:AddTag("hide_percentage")
    end
end

-- 铥矿头免疫伤害功能(原版5秒冷却，这里增加，因为有骨头盔甲配合的)
local function CreatePseudoInvincibilitySystem(self, owner)
    local inst = self.inst
    -- 参数说明：
    -- inst: 装备实体
    -- owner: 装备持有者(玩家)

    -- 默认配置(可覆盖)
    local config = {
        proc_chance = 0.2,                  -- 触发概率 (20%)
        duration = 3,                       -- 免伤持续时间 (秒)
        cooldown = 25,                      -- 冷却时间 (秒)
        fx_prefab = "devourer_forcefield",  -- 力场特效Prefab名(深灰半透明克隆)
        fx_offset = Vector3(0, 0.2, 0),     -- 特效位置偏移
        sanity_cost_ratio = 0.5,            -- 伤害转精神值扣除的比例 (50%)
    }

    -- 内部状态
    local _state = {
        fx = nil,       -- 特效实例
        task = nil,     -- 计时器任务
        is_active = false,
    }
    inst._dev_forcefield_active = false  -- 力场护盾激活标志(初始未激活，供防御清理逻辑判断)
    
    -- 关闭伪免疫
    local function Deactivate()
        if not _state.is_active then return end
        _state.is_active = false
        -- 1. 移除特效
        if _state.fx ~= nil then
            _state.fx:Remove()
            _state.fx = nil
        end
        -- 2. 恢复默认护甲(强制恢复无耐久状态，防止组件状态丢失变成有耐久护甲)
        inst._dev_forcefield_active = false
        if inst.components.armor ~= nil then
            local defense = math.min(self.stats.defense or 0, TUNING.DEVOURER_PACK_EFFECT.DEFENSE)
            if defense > 0 then
                inst.components.armor:InitIndestructible(defense)
                inst.components.armor.ontakedamage = nil
            else
                -- 防御关闭时移除护甲组件：避免残留组件被攻击扣耐久、归零后背包消失
                inst:RemoveComponent("armor")
                inst:RemoveTag("hide_percentage")
            end
        end
        -- 3. 进入冷却
        _state.task = inst:DoTaskInTime(config.cooldown, function()
            _state.task = nil
        end)
    end

    -- 激活伪免疫
    local function Activate()
        -- add_utils.debug_print("Activate")
        if _state.is_active then return end
        if owner == nil or (owner.components.health and owner.components.health:IsDead()) then return end
        _state.is_active = true

        -- 1. 生成力场特效
        if _state.fx ~= nil then
            _state.fx:Remove()
        end
        _state.fx = SpawnPrefab(config.fx_prefab)
        _state.fx.entity:SetParent(owner.entity)
        _state.fx.Transform:SetPosition(config.fx_offset:Get())

        -- 2. 设置100%免伤(无耐久)
        if inst.components.armor == nil then
            inst:AddComponent("armor")
        end
        inst.components.armor:InitIndestructible(1.0)  -- 100%吸收且不掉耐久(官方无耐久护甲语义)
        HideDevourerArmorBar(inst)
        inst._dev_forcefield_active = true

        -- 3. 伤害转精神值扣除：默认按伤害 10%；铥矿 2 件套时免伤盾不再消耗精神(forcefield_free)
        inst.components.armor.ontakedamage = function(_, damage_amount)
            if owner == nil or (owner.components.health and owner.components.health:IsDead()) then return end
            local cost_ratio = (self.stats ~= nil and (self.stats.forcefield_free or 0) > 0) and 0 or 0.10
            if cost_ratio > 0 and owner.components.sanity ~= nil then
                owner.components.sanity:DoDelta(-damage_amount * cost_ratio)
            end
        end

        -- 4. 定时结束
        _state.task = inst:DoTaskInTime(config.duration, Deactivate)
    end

    -- 外部调用接口
    return {
        TryActivate = function(attack_data)
            if _state.task == nil and not attack_data.redirected then
                -- 触发概率吃幸运(正幸运才提升；无幸运=原 20%)
                local proc
                if TryLuckRoll ~= nil and LuckFormulas ~= nil and owner ~= nil then
                    proc = TryLuckRoll(owner, config.proc_chance, LuckFormulas.CriticalStrike)
                else
                    proc = math.random() < config.proc_chance
                end
                if proc then
                    Activate()
                end
            end
        end,
        ForceDeactivate = Deactivate,
        IsActive = function() return _state.is_active end,
    }
end

-- 骨头头盔免疫伤害功能
local function SetupResistanceSystem(inst, shield_cd_reduce)
    -- add_utils.debug_print("SetupResistanceSystem")
    
    -- 确保组件存在
    if not inst.components.resistance then
        inst:AddComponent("resistance")
    end
    if not inst.components.cooldown then
        inst:AddComponent("cooldown")
    end
    -- 默认配置(可覆盖)
    local config = {
        duration = 10 * FRAMES,             -- 护盾持续时间
        cooldown = math.max(1, 20 - (shield_cd_reduce or 0)), -- 冷却时间 (秒)；骸骨套最多 -15 = 官方 5 秒
        variations = 3,                      -- 护盾变体数量
        shield_cd = 1.2                     -- 主护盾冷却(秒)
    }
    -- 设置全局冷却时间
    inst.components.cooldown.cooldown_duration = config.cooldown

    -- 选择护盾类型的本地函数
    local function PickShield()
        local t = GetTime()
        local flipoffset = math.random() < .5 and config.variations or 0

        -- 类型3是主护盾
        local dt = t - inst.lastmainshield
        if dt >= config.shield_cd then
            inst.lastmainshield = t
            return flipoffset + 3
        end

        local rnd = math.random()
        if rnd < dt / config.shield_cd then
            inst.lastmainshield = t
            return flipoffset + 3
        end

        return flipoffset + (rnd < dt / (config.shield_cd * 2) + .5 and 2 or 1)
    end

    -- 护盾结束时的处理
    local function OnShieldOver(originalCallback)
        -- add_utils.debug_print("OnShieldOver")
        if inst and inst.task then
            inst.task:Cancel()
            inst.task = nil
        end
        
        -- 移除所有抵抗类型
        for _, resistanceType in ipairs(RESISTANCES) do
            inst.components.resistance:RemoveResistance(resistanceType)
        end
        
        -- 恢复原来的伤害抵抗回调
        if originalCallback then
            inst.components.resistance:SetOnResistDamageFn(originalCallback)
        end
    end

    -- 当抵抗伤害时生成特效
    local function OnResistDamage(inst)
        -- 冷却状态检查
        if inst.components.cooldown:IsCharging() then
            return
        end
        
        local owner = inst.components.inventoryitem:GetGrandOwner() or inst.components.inventoryitem.owner or inst
        local shieldType = PickShield()
        local fx = SpawnPrefab("shadow_shield"..tostring(shieldType))
        fx.entity:SetParent(owner.entity)

        if inst and inst.task then
            inst.task:Cancel()
            inst.task = nil
        end
        inst.task = inst:DoTaskInTime(config.duration, OnShieldOver, OnResistDamage)
        inst.components.resistance:SetOnResistDamageFn(nil)
        
        -- 启动冷却
        inst.components.cooldown:StartCharging()
    end

    -- 判断是否应该抵抗伤害(没日志)
    local function ShouldResistFn(inst)
        if not inst.components.equippable then
            inst:AddComponent("equippable")
        end
        if not (inst.components.equippable and inst.components.equippable.IsEquipped and inst.components.equippable:IsEquipped()) then
            return false
        end
        
        local owner = inst.components.inventoryitem.owner
        return owner ~= nil and not (owner.components.inventory and owner.components.inventory:EquipHasTag("forcefield"))
    end

    -- 充能完成时的回调
    local function OnChargedFn(inst)
        if inst and inst.task then
            inst.task:Cancel()
            inst.task = nil
        end
        
        -- 设置抵抗伤害回调
        inst.components.resistance:SetOnResistDamageFn(OnResistDamage)
        
        -- 添加所有抵抗类型
        for _, resistanceType in ipairs(RESISTANCES) do
            inst.components.resistance:AddResistance(resistanceType)
        end
    end

     -- 初始化
     inst.lastmainshield = 0
     inst.components.resistance:SetShouldResistFn(ShouldResistFn)
     inst.components.resistance:SetOnResistDamageFn(OnResistDamage)
 
     return {
         OnChargedFn = OnChargedFn,
         OnResistDamage = OnResistDamage,
         ShouldResistFn = ShouldResistFn
     }
end

-- 虚灵跟随攻击
local function activate_alterguardian(inst, owner)
    if inst._is_active then return end
    inst._is_active = true
end

local function deactivate_alterguardian(inst, owner)
    if not inst._is_active then return end
    inst._is_active = false
end

local function on_sanity_change(inst, owner)
    local sanity = owner.components.sanity ~= nil and owner.components.sanity:GetPercentWithPenalty() or 0
    if sanity > TUNING.SANITY_BECOME_ENLIGHTENED_THRESH then
        activate_alterguardian(inst, owner) -- 高精神值激活
    else
        deactivate_alterguardian(inst, owner) -- 低精神值停用
    end
end

local function spawn_gestalt(self, owner, target)
    local inst = self and self.inst
    if not self or not inst or not inst._is_active then return end
    if owner == nil or (owner.components.health and owner.components.health:IsDead()) then return end
    if not target or target == owner or not target:IsValid() or 
       (target.components.health and target.components.health:IsDead()) or
       target:HasTag("structure") or target:HasTag("wall") then
        return
    end
    -- 设置冷却
    inst._is_active = false
    inst:DoTaskInTime(1, function() 
        inst._is_active = true
    end)
    -- 生成虚灵
    local gestalt = SpawnPrefab("alterguardianhat_projectile")
    local x, y, z = target.Transform:GetWorldPosition()
    local r = GetRandomMinMax(3, 5)
    local delta_angle = GetRandomMinMax(-90, 90)
    local angle = (owner:GetAngleToPoint(x, y, z) + delta_angle) * DEGREES
    gestalt.Transform:SetPosition(x + r * math.cos(angle), y, z + r * -math.sin(angle))
    gestalt:ForceFacePoint(x, y, z)
    gestalt:SetTargetPosition(Vector3(x, y, z))
    
    -- 设置跟随
    if gestalt.components.follower then
        gestalt.components.follower:SetLeader(owner)
    end
    -- 月灵伤害计算(完全保留官方公式，仅替换格子相关参数)
    local lunarseedscount = self.stats and self.stats.lunar or 0
    if lunarseedscount > 0 then
        local conversioncount = TUNING.ALTERGUARDIANHAT_SEEDCOUNT_FOR_FULL_PLANAR_CONVERSION or 3
        local max_slots = self.upgrade_effects.lunar_seed.max or 5
        
        -- 完全保留官方计算公式
        local lunarseedplanarconversionmult = (math.min(lunarseedscount, conversioncount) / conversioncount) * (TUNING.ALTERGUARDIANHAT_MAX_PLANAR_CONVERSION or 0.25)
        local lunarseedbonusbasephysicaldamage = (math.max(lunarseedscount - conversioncount, 0) / (max_slots - conversioncount)) * TUNING.ALTERGUARDIANHAT_SEEDCOUNT_EXTRA_DAMAGE_MAX

        local physicaldamage = gestalt.components.combat.defaultdamage + lunarseedbonusbasephysicaldamage
        local planardamage = physicaldamage * lunarseedplanarconversionmult
        physicaldamage = physicaldamage * (1 - lunarseedplanarconversionmult)
        
        gestalt.components.combat:SetDefaultDamage(physicaldamage)
        if planardamage > 0 then
            if not gestalt.components.planardamage then
                gestalt:AddComponent("planardamage")
            end
            gestalt.components.planardamage:SetBaseDamage(planardamage)
        end
    end

    -- 消耗Sanity
    if owner.components.sanity then
        owner.components.sanity:DoDelta(-1, true)
    end
end

-- 荆棘 AOE 反伤的官方参数(bramblefx.lua：半径 3、每目标一次)
local AOE_REFLECT_RADIUS = 3
local AOE_REFLECT_MUST_TAGS = { "_combat" }
local AOE_REFLECT_CANT_TAGS_NO_PLAYERS = { "bramble_resistant", "INLIMBO", "notarget", "noattack", "flight", "invisible", "wall", "player", "companion" }
local AOE_REFLECT_CANT_TAGS_PVP = { "bramble_resistant", "INLIMBO", "notarget", "noattack", "flight", "invisible", "wall", "playerghost" }

local function AoeReflect(owner, data, self)
    local inst = self and self.inst
    if not inst.aoe_refl and data ~= nil and not data.redirected and owner ~= nil and owner:IsValid() then
        local aoe_refl = (self._cooldown_timers.aoereflect or 4) - self.stats.aoereflect
        inst.aoe_refl = true -- 立即标记冷却状态
        inst:DoTaskInTime(aoe_refl, function()
            inst.aoe_refl = nil
        end) -- 延迟重置
        local fx = SpawnPrefab("bramblefx_armor")
        if fx ~= nil then
            fx:SetFXOwner(owner)
            -- 官方 FX 只留视觉；它的 updatelooper 会以玩家名义结算荆棘伤害，
            -- 这里关掉，改由下面自己结算并打来源标记。
            if fx.components.updatelooper ~= nil then
                fx:RemoveComponent("updatelooper")
            end
        end
        if owner.SoundEmitter ~= nil then   -- 播放音效
            owner.SoundEmitter:PlaySound("dontstarve/common/together/armor/cactus")
        end
        -- 延后一帧结算：AoeReflect 是在 Boss 的 DoAttack 回调里触发的，
        -- 同步结算会让电击链在 Boss 的 slam 回调里改状态(官方 phase4 的 nil 崩溃)。
        owner:DoTaskInTime(0, function()
            if not TheWorld.ismastersim or not owner:IsValid() then return end
            local x, y, z = owner.Transform:GetWorldPosition()
            local cantags = TheNet:GetPVPEnabled() and AOE_REFLECT_CANT_TAGS_PVP or AOE_REFLECT_CANT_TAGS_NO_PLAYERS
            local ents = TheSim:FindEntities(x, y, z, AOE_REFLECT_RADIUS + 3, AOE_REFLECT_MUST_TAGS, cantags)
            owner:DoTaskInTime(0, function()
                if owner:IsValid() then owner._devourer_src_aoe_reflect = nil end
            end)
            -- 同一 tick 里装备反伤若没产生 onhit(被挡/0 伤害)，标记会留到下一帧；
            -- 这里清掉，避免 AOE 伤害被误判成装备反伤。
            owner._devourer_src_reflect = nil
            owner._devourer_src_aoe_reflect = true
            for _, v in ipairs(ents) do
                if v ~= owner and v:IsValid() and v.entity:IsVisible()
                    and v.components.combat ~= nil
                    and owner.components.combat ~= nil
                    and not (v.components.inventory ~= nil and v.components.inventory:EquipHasTag("bramble_resistant"))
                    and owner.components.combat:CanTarget(v)
                    and not owner.components.combat:IsAlly(v) then
                    local range = AOE_REFLECT_RADIUS + v:GetPhysicsRadius(0)
                    if v:GetDistanceSqToPoint(x, y, z) < range * range then
                        v.components.combat:GetAttacked(owner, TUNING.ARMORBRAMBLE_DMG, nil, nil, nil)
                    end
                end
            end
            owner._devourer_src_aoe_reflect = nil
        end)
    end
end

-- 发光
local function create_light(self, owner)
    local inst = self.inst
    if not owner then return end
    if not inst._light then
        inst._light = SpawnPrefab("alterguardianhatlight") -- 使用游戏内预设光源
        inst._light.entity:SetParent(owner.entity)
        inst._light.Light:SetColour(180/255, 195/255, 150/255) -- 固定为矿工帽颜色
        -- 光衰减：让光斑边缘软下去，不再是一个硬边圆盘。
        -- 1 = 正常衰减（社区实测 0.9 以下会"hack 世界光照"，边缘反而糊得更开），
        -- 和 WeaponMaster 微光、NPC 萤火虫手杖用的是同一个值。
        inst._light.Light:SetFalloff(1)
    end
    -- 半径必须每次都重设：吞噬发光物品只是让 stats.light 累加(0→1→2)，
    -- 光源实体不会重建。旧写法把 SetRadius 放在 "not inst._light" 分支里，
    -- 第一次创建后半径就锁死，之后再吞发光物品数值涨了、光照范围却不变。
    local radius = math.max(0, (self.stats and self.stats.light) or 0)
    inst._light.Light:SetRadius(radius)
end
local function remove_light(inst, owner)
    if inst and inst._light ~= nil then
        inst._light:Remove()
        inst._light = nil
    end
end

-- ============================================================
-- 自动发光（夜视开关第 5 档）
--
-- 只负责"该不该有一盏灯"：夜里/洞穴里亮、天亮出洞灭，
-- 其余逻辑（半径=累计发光点数、固定矿工帽色、卸载即灭、夜视套装）一行都不动。
-- 用 0.5 秒轮询而不是监听世界状态事件：洞穴/夜晚切换、读档、
-- 中途吞噬发光物品都能顺便对齐，少一堆事件回调要维护。
-- ============================================================
local function auto_light_wanted()
    if TheWorld == nil then return false end
    if TheWorld:HasTag("cave") then return true end
    return TheWorld.state ~= nil and TheWorld.state.isnight == true
end

local function apply_auto_light(self, owner)
    local inst = self.inst
    if owner == nil or not owner:IsValid() then
        remove_light(inst, owner)
        return
    end
    if auto_light_wanted() then
        create_light(self, owner)   -- 内部会按 stats.light 重设半径
    else
        remove_light(inst, owner)
    end
end

local function stop_auto_light(inst)
    if inst ~= nil and inst._light_auto_task ~= nil then
        inst._light_auto_task:Cancel()
        inst._light_auto_task = nil
    end
end

local function start_auto_light(self, owner)
    local inst = self.inst
    -- 已经跑着就别再叠一个（属性重算/换绑都会反复走 ChangeLight）
    if inst._light_auto_task == nil then
        inst._light_auto_task = inst:DoPeriodicTask(0.5, function()
            local o = inst.components.inventoryitem ~= nil and inst.components.inventoryitem.owner or nil
            local equipped = inst.components.equippable ~= nil and inst.components.equippable:IsEquipped()
            -- 卸下/丢在地上就撤灯停表，和"关闭"档表现一致
            if o == nil or not equipped or self.control_switch.NightVision ~= 5 then
                remove_light(inst, o)
                stop_auto_light(inst)
                return
            end
            apply_auto_light(self, o)
        end)
    end
    apply_auto_light(self, owner)   -- 切过来立刻判断一次，不用等 0.5 秒
end
local function add_nightvision(inst, owner)
    if not inst:HasTag("nightvision") then
        inst:AddTag("nightvision")
    end
    -- 刷新装备,不执行这个会导致显示有问题
    local slot = inst.components.equippable.equipslot
    owner:PushEvent("unequip", {item=inst,eslot=slot})
    owner:PushEvent('equip', {item=inst,eslot=slot,no_animation=true})
end

local function remove_nightvision(inst, owner, push)
    if inst:HasTag("nightvision") then
        inst:RemoveTag("nightvision")
    end
    if push then -- 卸下装备也会执行这个，但是这时候就不需要推送事件了
        -- 刷新装备
        local slot = inst.components.equippable.equipslot
        if owner == nil then return end
        owner:PushEvent("unequip", {item=inst,eslot=slot})
        owner:PushEvent('equip', {item=inst,eslot=slot,no_animation=true})
    end
end

local function RemoveMonkeyCurse(owner)
    -- 1. 强制解除诅咒状态(服务端执行)
    if owner.components.cursable and TheWorld.ismastersim then
        owner.components.cursable:RemoveCurse("MONKEY", 999) -- 超大数字，用来强制恢复
    end
end

local function BuildEffectMessage(self, numeric_totals, boolean_effects, current_lv, suit_lines)
    local effects_by_level = { [1] = {}, [2] = {}, [3] = {} }
    
    -- 合并处理数值和布尔效果
    local function ProcessEffect(stat, formatted_str)
        local effect_level
        if add_configs.level_up.lv1.effect[stat] then
            effect_level = 1
        elseif add_configs.level_up.lv2.effect[stat] then
            effect_level = 2
        else
            effect_level = 3
        end
        table.insert(effects_by_level[effect_level], formatted_str)
    end

    -- 处理数值效果
    for stat, total in pairs(numeric_totals) do
        if STRINGS.DP_DevourerPack.EFFECTS[stat] and total > 0 then
            local display_value = add_configs.percent_effects[stat] and (total * 100) or total
            if stat == "aoereflect" then
                display_value = self._cooldown_timers.aoereflect - total
            end
            local formatted_str
            
            -- 套装效果特殊处理
            if add_configs.suits[stat] then
                local suit_cur = self.stats[stat] or 0
                local suitCfg = add_configs.suits[stat]
                local suit_max = suitCfg.max
                if not suit_max and suitCfg.tiers then
                    for tierCount, _ in pairs(suitCfg.tiers) do
                        if not suit_max or tierCount > suit_max then
                            suit_max = tierCount
                        end
                    end
                end
                if suit_cur > 0 and suit_max then
                    formatted_str = string.format("%s%d/%d", STRINGS.DP_DevourerPack.EFFECTS[stat], suit_cur, suit_max)
                else
                    formatted_str = STRINGS.DP_DevourerPack.EFFECTS[stat]..STRINGS.DP_DevourerPack.LEVEL_UP_MSG.SUIT_UNLOCK
                end
            else
                formatted_str = string.format(STRINGS.DP_DevourerPack.EFFECTS[stat], display_value)
            end
            
            ProcessEffect(stat, formatted_str)
        end
    end

    -- 处理布尔效果
    for stat, effect_str in pairs(boolean_effects) do
        ProcessEffect(stat, effect_str)
    end

    -- 构建分组消息
    local lines = {}
    
    -- 1级效果(始终显示)
    if #effects_by_level[1] > 0 then
        table.insert(lines, STRINGS.DP_DevourerPack.LEVEL_UP_MSG.LV1_ACTIVE)
        table.insert(lines, table.concat(effects_by_level[1], ", "))
    end
    
    -- 2级效果(动态标题)
    if #effects_by_level[2] > 0 then
        local header = (current_lv >= 2) and STRINGS.DP_DevourerPack.LEVEL_UP_MSG.LV2_ACTIVE or STRINGS.DP_DevourerPack.LEVEL_UP_MSG.LV2_LOCKED
        table.insert(lines, header)
        table.insert(lines, table.concat(effects_by_level[2], ", "))
    end
    
    -- 3级效果(动态标题)
    if #effects_by_level[3] > 0 then
        local header = (current_lv >= 3) and STRINGS.DP_DevourerPack.LEVEL_UP_MSG.LV3_ACTIVE or STRINGS.DP_DevourerPack.LEVEL_UP_MSG.LV3_LOCKED
        table.insert(lines, header)
        table.insert(lines, table.concat(effects_by_level[3], ", "))
    end

    -- 套装按当前层数单独展示，一行
    if suit_lines and #suit_lines > 0 then
        table.insert(lines, table.concat(suit_lines, "；"))
    end

    -- 处理无效果情况
    return #lines > 0 and 
        STRINGS.DP_DevourerPack.MOONROCK_CHECK.."\n"..table.concat(lines, "\n") or
        STRINGS.DP_DevourerPack.MOONROCK_CHECK.."\n"..STRINGS.DP_DevourerPack.LEVEL_UP_MSG.NO_ACTIVE_EFFECTS
end

local function ModCompat(container, widget, lv_x, lv_y, lv_fire, lv_ice, lv_repair)
	--remove them from read only so that we can update them
	removesetter(container, "widget")
	removesetter(container, "numslots")

	container.widget = widget
	container.numslots = widget.slotpos ~= nil and #widget.slotpos or 0
    add_utils.debug_print("Devourer ModCompat next replica UpdateWidget")
    container.inst.replica.devourer:UpdateWidget(lv_x, lv_y, lv_fire, lv_ice, lv_repair)

	--make them read only again after update
	makereadonly(container, "widget")
	makereadonly(container, "numslots")
end

local function MakeAncientBroken(item, owner)
    -- 特殊处理：将完整的远古伪科学站变成损坏状态
    local pos = item:GetPosition()
    local broken = SpawnPrefab("ancient_altar_broken")
    broken.Transform:SetPosition(pos:Get())
    broken.components.workable:SetWorkLeft(TUNING.ANCIENT_ALTAR_BROKEN_WORK)
    TheWorld:PushEvent("ms_sendlightningstrike", pos)
    SpawnPrefab("collapse_small").Transform:SetPosition(pos:Get())
    
    -- 触发随机事件，和官方锤子破坏时一样
    local spawns = {
        tentacle_pillar_arm = { weight = 1 },
        monkey = { weight = 1 },
        bat = { weight = 1 },
        trinket = { weight = 1 },
        spider_hider = { weight = 1 },
        spider_spitter = { weight = 1 },
        stafflight = { weight = 1 },
    }
    local SPAWNS_TOTAL_WEIGHT = 7  -- 预计算：7个物品各weight=1
    
    local actions = {
        tentacle_pillar_arm = { amt = 6, var = 1, radius = 3 },
        monkey = { amt = 3, var = 1 },
        bat = { amt = 5 },
        trinket = { amt = 4 },
        spider_hider = { amt = 2 },
        spider_spitter = { amt = 2 },
        stafflight = { amt = 1 },
    }
    
    local function weighted_random_choice(t) 
        local r = math.random() * SPAWNS_TOTAL_WEIGHT
        local count = 0
        for k, v in pairs(t) do
            count = count + v.weight
            if r <= count then
                return k
            end
        end
        return next(t)
    end
    
    local function SpawnCritter(critter, pos, player)
        player:DoTaskInTime(math.random() * 0.8 + 1, function()
            TheWorld:PushEvent("ms_sendlightningstrike", pos)
            SpawnPrefab("collapse_small").Transform:SetPosition(pos:Get())
            local spawn = SpawnPrefab(critter)
            if spawn ~= nil then
                spawn.Transform:SetPosition(pos:Get())
                if spawn.components.combat ~= nil then
                    spawn.components.combat:SetTarget(player)
                end
            end
        end)
    end
    
    local function NoHoles(pt) return not TheWorld.Map:IsPointNearHole(pt) end
    
    local function PickRandomTrinket()
        local trinkets = {}
        for i = 1, 45 do
            if math.random() < 0.3 then -- 30% chance to include each trinket
                table.insert(trinkets, "trinket_"..i)
            end
        end
        return #trinkets > 0 and trinkets[math.random(#trinkets)] or "trinket_1"
    end
    
    local function DoRandomThing(inst, pos, count, target)
        count = count or 1
        pos = pos or inst:GetPosition()
        
        for doit = 1, count do
            local item_type = weighted_random_choice(spawns)
            local doaction = actions[item_type]
            
            local amt = doaction ~= nil and doaction.amt or 1
            local radius = doaction ~= nil and doaction.radius or 4
            
            for i = 1, amt do
                local offset = FindWalkableOffset(pos, math.random() * 6.28, radius, 8, true, false, NoHoles)
                if offset ~= nil then
                    offset.x = offset.x + pos.x
                    offset.z = offset.z + pos.z
                    if item_type == "trinket" then
                        local trinket_prefab = PickRandomTrinket()
                        if trinket_prefab ~= nil then
                            SpawnCritter(trinket_prefab, offset, owner)
                        end
                    else
                        SpawnCritter(item_type, offset, owner)
                    end
                end
            end
        end
    end
    
    -- 调用随机事件函数
    DoRandomThing(item, pos, 1, owner)
    
    item:PushEvent("onprefabswaped", {newobj = broken})
    item:Remove()
end

-- ============================================
-- 附魔格子：宝石元素效果配置
-- ============================================
local ENCHANT_GEM_EFFECTS = {
    redgem = "bloodboil",         -- 红宝石·血沸
    bluegem = "frostbite",        -- 蓝宝石·霜噬
    purplegem = "teleport",       -- 紫宝石·传送(只免传送紫宝石并减 15%，增幅 30%，无命中效果)
    yellowgem = "crit",          -- 黄宝石·暴击(普通 25% 概率 ×2；彩变 25% ×3；国王彩 50% ×3)
    greengem = "poison",          -- 绿宝石·虹吸毒(按目标最大生命持续掉血，同量回血)
    orangegem = "planar10",       -- 橙宝石：位面伤害 = max(15, 攻击力25%)(无冷却)
    opalpreciousgem = "morph",    -- 彩宝石·万象：随机变身为其余五种之一(不含紫宝石，见 MORPH_POOL)
}

-- 黄宝石·暴击：武器基础伤害(玩家总攻击力)+ 背包 damage/spdamage/predamage 有概率暴击，
-- 位面/百分比/真伤/持续伤等宝石效果不参与(宝石格互斥)
local CRIT_CHANCE = 0.25   -- 普通黄宝石暴击概率 25%(国王权杖 50%)
local CRIT_MULT = 2        -- 普通黄宝石暴击伤害 2 倍(国王权杖不改变)
local MORPH_CRIT_MULT = 3  -- 彩宝石变身成暴击时固定 3 倍(国王权杖只翻倍率)
local ABYSS_SUMMON_BASE_CHANCE = 0.10 -- 深渊召唤(铥矿棒小触手)基础概率 10%(吃幸运加成)
local CRIT_FX_COLOR = { 1, 0.85, 0.2 }  -- 暴击金色特效

-- 红宝石·血沸：消耗 1% 最大生命(固定扣血，低血也能持续消耗)，造成 5% 最大生命的真实伤害
-- (无视护甲，1:5)；消耗不翻倍，生命低于30%时伤害翻倍
local BLOODBOIL_COST_PCT = 0.01
local BLOODBOIL_DMG_MULT = 5
local BLOODBOIL_LOWHP = 0.30
local BLOODBOIL_LOWHP_MULT = 2

-- 蓝宝石·霜噬：每击叠1层，8层冻结敌人，冻结一击造成1.5倍玩家总攻击力伤害；
-- 有层数时目标减速50%，减速和层数固定持续5秒(到期清空，不续)
-- 国王权杖：减速到25%，冻结一击3倍；彩宝石变身时再按彩宝石倍率
local FROSTBITE_STACKS = 8
local FROSTBITE_DMG_MULT = 1.5
local FROSTBITE_SLOW = 0.5          -- 减速到50%移速
local FROSTBITE_SLOW_BOOST = 0.25   -- 国王权杖增幅后减速到25%移速
local FROSTBITE_SLOW_DURATION = 5   -- 减速/层数持续秒数


-- 电击攻击(electricattack_nigth/day，自实现闪电链，不用官方 buff)：
-- 武器攻击力50%的电系伤害，连锁 ELECTRIC_CHAIN_COUNT 个附近敌人；
-- 伤害带 stimuli="electric"，所以官方触电流程(僵直+特效+电羊充能)照常生效；
-- 只有没有 electrocute 状态的目标才由我们补挂一个染色缩小的 electrocute_fx，链间 shock_arc_fx 画弧
local ELECTRIC_DMG_MULT = 0.5
local ELECTRIC_CHAIN_COUNT = 3     -- 额外连锁人数
local ELECTRIC_CHAIN_RANGE = 8     -- 连锁搜索半径(8米)
local ELECTRIC_FX_DURATION = 0.8   -- 补挂触电特效时长(秒)
-- 黑色电流 = 设计原意：面板文案（strings_cn/en 电击能力那一段）也写「黑色小电弧」，两边一致。
-- 官方 electrocute_fx 本身是亮青白，乘上这组值会压到约 10% 亮度，暗地面/夜里偏淡 ——
-- 这是刻意做的"黑色电击"观感，不是漏了 bloom。嫌淡就整体调高这三个通道，
-- 别只改一个（会偏色）。
local ELECTRIC_FX_COLOR = { 0.1, 0.09, 0.12 }  -- 我们电击攻击的电流特效：黑色(官方全局触电特效不改)
local ELECTRIC_FX_SCALE = 0.6      -- 补挂特效缩到 60%(官方本体按目标体型取 small/med/large，偏大)
-- 连锁排除标签：companion=切斯特/霍奇/格罗姆/阿比盖尔/牛/无人机等跟随物，
-- wall+structure=墙与建筑，避免闪电链拆掉自家基地和打死移动箱子，
-- moonstorm_static=能量静电(瓦格斯塔夫实验目标，被打死会直接判定实验失败)
-- 连锁排除标签：直接复用范围伤害的 add_configs.ignoreList(companion 跟随物、glommer 格罗姆、
-- abigail 阿比盖尔、INLIMBO/notarget/noattack/flight/invisible/playerghost/player/wall/structure/
-- moonstorm_static)，再补一个 FX。以前这里单独维护过一份，结果漏了格罗姆(跟随状态不带头 companion 标签)，
-- 现在两处共用同一份名单。
local ELECTRIC_CHAIN_EXCLUDE_TAGS = { "FX" }
if add_configs.ignoreList ~= nil then
    for _, tag in ipairs(add_configs.ignoreList) do
        table.insert(ELECTRIC_CHAIN_EXCLUDE_TAGS, tag)
    end
end

-- 月灵助攻召唤出来的虚灵(启迪之冠同款 prefab)是友方，范围伤害/闪电链都不该碰
local function IsOurSummon(ent)
    return ent ~= nil and ent.prefab == "alterguardianhat_projectile"
end

-- 官方 SGdaywalker.lua:1902 少了一处 nil 保护：疲劳(tired)阶段的梦魇疯猪一旦被电击进入 electrocute 状态
-- (该状态会沿用 lasttags 的 tired 标签)，且此时它已是敌对(inst.hostile)，动画结束就会拿被
-- loop_onexit(:1879) 清成 nil 的 sg.mem.tired_start 做算术 → 服务端 Lua 报错崩溃。
-- 所以对这个窗口只结算伤害、不再电倒它(范围伤害/持续伤害走的是 GetAttacked 且 stimuli 不是 electric，
-- 不会把目标推进 electrocute 状态，因此不需要跳过，否则白白少打伤害)。
local function IsTiredDaywalker(inst)
    return inst ~= nil and inst.prefab == "daywalker"
        and inst.sg ~= nil and inst.sg:HasStateTag("tired")
end

-- 绿宝石·虹吸毒：每秒造成 1%目标最大生命 的普通伤害(受护甲减免)，
-- 并把实际造成伤害的一半回复给玩家(大 Boss 血量高，全额会过强)；固定持续3秒，不叠加
local POISON_PCT = 0.01
local POISON_LIFESTEAL = 0.5
local POISON_DURATION = 3

-- 橙宝石：每击位面伤害(无视护甲)，取 max(15, 物理攻击力×25%)，随武器和背包加成成长；
-- 吃国王权杖(×2)和彩宝石倍率
local ORANGE_PLANAR = 15
local ORANGE_PLANAR_PCT = 0.25

-- 彩宝石·万象：进入战斗(命中)时首次随机变身为六种之一，之后每 MORPH_DURATION 秒换一个(无限循环)；
-- 倍率 1.5(吞噬国王权杖后总倍率 3)，不可手动切换
local MORPH_DURATION = 60
local MORPH_MULT = 1.5
local MORPH_BOOSTED_MULT = 3        -- 吞噬国王权杖后彩宝石其他效果总倍率3倍(暴击固定3，见 MORPH_CRIT_MULT)
-- 彩宝石变身池：紫宝石不参与(紫的效果只挂在传送消耗上)
local MORPH_POOL = { "bloodboil", "frostbite", "crit", "poison", "planar10" }

-- 彩宝石变身效果中文名(日志用)
local MORPH_EFFECT_NAMES = {
    bloodboil = "血沸",
    frostbite = "霜噬",
    crit = "暴击",
    poison = "毒",
    planar10 = "位面",
}

-- 给目标染色(colouradder 官方组件，无则自动添加)
local function TintTarget(inst, target, r, g, b, a)
    if not (target and target:IsValid()) then return end
    if target.components.colouradder == nil then
        target:AddComponent("colouradder")
    end
    target.components.colouradder:PushColour(inst, r, g, b, a)
end

-- 清除目标染色
local function UntintTarget(inst, target)
    if target and target:IsValid() and target.components.colouradder then
        target.components.colouradder:PopColour(inst)
    end
end

-- 绿宝石·毒的每秒 tick(DoPeriodicTask 回调，inst 即目标)
local function PoisonTick(inst)
    local stacks = inst._devourer_poison or 0
    if stacks <= 0 or not inst:IsValid() or not inst.components.combat then
        return
    end
    -- 目标已死亡：立即清除毒，避免尸体上持续掉血
    if inst.components.health and inst.components.health:IsDead() then
        UntintTarget(inst, inst)  -- 清除绿色毒染
        if inst._devourer_poison_end_task then
            inst._devourer_poison_end_task:Cancel()
            inst._devourer_poison_end_task = nil
        end
        if inst._devourer_poison_task then
            inst._devourer_poison_task:Cancel()
            inst._devourer_poison_task = nil
        end
        inst._devourer_poison = nil
        inst._devourer_poison_attacker = nil
        inst._devourer_poison_mult = nil
        add_utils.debug_print(string.format("[毒] 目标死亡，毒已清除: %s", tostring(inst)))
        return
    end
    local maxhp = inst.components.health and inst.components.health.maxhealth or 0
    local dmg = maxhp * POISON_PCT * stacks * (inst._devourer_poison_mult or 1)
    if dmg > 0 then
        local attacker = inst._devourer_poison_attacker
        if attacker and not attacker:IsValid() then attacker = nil end
        local hp_before = inst.components.health and inst.components.health.currenthealth or 0
        -- 毒 tick 不是武器命中：打标记，On_Hit 直接跳过(毒自己的虹吸在下面单独结算)
        if attacker ~= nil and attacker:HasTag("player") then
            attacker._devourer_src_dot = true
            attacker:DoTaskInTime(0, function()
                if attacker:IsValid() then attacker._devourer_src_dot = nil end
            end)
        end
        inst.components.combat:GetAttacked(attacker, dmg, nil, nil, nil)
        if attacker ~= nil then
            attacker._devourer_src_dot = nil
        end
        -- 虹吸：把实际造成的伤害按比例回复给攻击者(护甲减免后按真实扣血算)
        if attacker and attacker:IsValid() and attacker.components.health
            and not attacker.components.health:IsDead() and inst.components.health then
            local dealt = hp_before - inst.components.health.currenthealth
            if dealt > 0 then
                attacker.components.health:DoDelta(dealt * POISON_LIFESTEAL)
            end
        end
    end
    add_utils.debug_print(string.format("[毒] tick: 层数=%d, 伤害=%.1f, 目标=%s", stacks, dmg, tostring(inst)))
end

-- 取「这一击的攻击力」。原版 CalcDamage 返回 (物理伤害, 特殊伤害表)；
-- 部分模组(如「我的饥荒-像素入侵」)把物理值整体搬进特殊通道，返回 (0, {mc_pixel = 全部伤害})，
-- 只读第一个返回值会恒为 0 —— 电击/棋圣/霜噬/橙位面都踩这个坑，统一走这里取真实值。
-- 回退用的 data.damage 由调用方处理(它已含目标减伤，量纲和这里不同)。
local function GetAttackDamage(combat, target, weapon, mult)
    local dmg, spdmg = combat:CalcDamage(target, weapon, mult)
    if (dmg or 0) <= 0 and spdmg ~= nil then
        local total = 0
        for _, v in pairs(spdmg) do
            if type(v) == "number" and v > 0 then
                total = total + v
            end
        end
        dmg = total
    end
    return dmg or 0, spdmg
end

-- 装备电击·闪电链：主目标+连锁目标各受 武器攻击力50% 电系伤害；
-- 僵直走官方 electrocute 事件入口并显式 noburn(不让 burn_on_electrocute 的生物着火)，
-- 伤害本身不带 electric stimuli，避免目标状态机再自动触发一次会着火的触电；
-- extra_count / extra_range 来自奔雷之契套装(每多一件 +1 目标、+2 米)；
-- chess_noresist 来自棋圣 9 层：对发条生物(chess 标签)无视官方 2~4 秒触电防抖，可连续电倒；
-- 从主目标向每个连锁目标画官方蓝白电弧(链接特效；和黑色命中电光区分开)
local function ChainLightning(player, target, weapon, atk, extra_count, extra_range, chess_noresist)
    local function Zap(ent, from_pos)
        local dmg = atk * ELECTRIC_DMG_MULT
        if ent.components.combat then
            ent.components.combat:GetAttacked(player, dmg, weapon, nil, nil)
        end
        -- 电羊(Volt Goat)充电：官方入口就是实体事件 lightningstrike(lightninggoat.lua:286 → setcharged)
        -- 注意别带事件数据，setcharged 第二个参数是 instant(强制立即充电)
        if ent:IsValid() and ent:HasTag("lightninggoat") and not ent:HasTag("charged") then
            ent:PushEvent("lightningstrike")
            add_utils.debug_print("[电击] 已为电羊充电")
        end
        -- 官方僵直+官方触电事件入口：attacker 参与电抗递增判定，noburn 明确不着火
        local stunned = false
        local tired_pig = IsTiredDaywalker(ent)
        if not tired_pig and ent:IsValid() and ent.sg and ent.components.health and not ent.components.health:IsDead() then
            local electrocute_data = { attacker = player, noburn = true }
            if chess_noresist and chess_noresist > 0 and ent:HasTag("chess") then
                electrocute_data.noresist = true -- 棋圣 9 层：跳过 electrocute_recovery_delay 的 2~4 秒免疫窗
            end
            stunned = CommonHandlers.TryElectrocuteOnEvent(ent, electrocute_data) == true
            add_utils.debug_print(string.format("[电击] 僵直 %s: %s",
                stunned and "成功" or "被拒", tostring(ent)))
        elseif tired_pig then
            add_utils.debug_print("[电击] 目标处于疲劳阶段，跳过僵直(官方 SGdaywalker 的 nil 漏洞)")
        end
        -- 电流特效统一用我们这套(黑色、缩小)：僵直成功时改状态自己挂的那份，失败时自己挂一份
        local fx = nil
        if stunned then
            fx = ent.sg.statemem and ent.sg.statemem.fx
        elseif not tired_pig then
            fx = SpawnPrefab("electrocute_fx")
            if fx then
                fx:SetFxTarget(ent, ELECTRIC_FX_DURATION, nil)
            end
        end
        if fx ~= nil and fx:IsValid() and fx.AnimState then
            fx.AnimState:SetMultColour(ELECTRIC_FX_COLOR[1], ELECTRIC_FX_COLOR[2], ELECTRIC_FX_COLOR[3], 1)
            -- SetFxTarget 内部用 SetScale(-1,1) 做随机镜像，这里连镜像一起重设
            fx.AnimState:SetScale(math.random() < 0.5 and -ELECTRIC_FX_SCALE or ELECTRIC_FX_SCALE, ELECTRIC_FX_SCALE)
        end
        -- 链接特效：从来源位置到目标画官方蓝白电弧(和黑色命中电光区分开)
        if from_pos and ent.Transform then
            local x, y, z = ent.Transform:GetWorldPosition()
            local arc = SpawnPrefab("shock_arc_fx")
            if arc then
                arc.Transform:SetPosition((x + from_pos[1]) / 2, from_pos[2], (z + from_pos[3]) / 2)
                arc:ForceFacePoint(x, y, z)
            end
        end
    end

    local tx, ty, tz = target.Transform:GetWorldPosition()
    Zap(target, nil)

    -- 连锁：附近敌对目标，按距离最近的优先(距离/人数由奔雷之契套装加长加多)
    local chain_count = ELECTRIC_CHAIN_COUNT + (extra_count or 0)
    local chain_range = ELECTRIC_CHAIN_RANGE + (extra_range or 0)
    if chain_count > 0 and player and player.components.combat then
        local ents = TheSim:FindEntities(tx, ty, tz, chain_range, nil, ELECTRIC_CHAIN_EXCLUDE_TAGS)
        local chain_targets = {}
        for _, ent in ipairs(ents) do
            if ent ~= target and ent ~= player and ent.components.combat
                and ent.components.health and not ent.components.health:IsDead()
                and not IsTiredDaywalker(ent) -- 疲劳阶段的梦魇疯猪不占用连锁名额(见上)
                and not IsOurSummon(ent)      -- 自己的月灵助攻
                and player.components.combat:IsValidTarget(ent) then
                table.insert(chain_targets, ent)
            end
        end
        table.sort(chain_targets, function(a, b)
            return a:GetDistanceSqToInst(target) < b:GetDistanceSqToInst(target)
        end)
        for i = 1, math.min(chain_count, #chain_targets) do
            Zap(chain_targets[i], { tx, ty, tz })
        end
    end
end

-- 周期性检查特殊升温降温格子
local function CheckSpecialSlots(inst, ticks)
    if not inst.components.container then return end
    
    -- 获取当前格子总数
    local num_slots = inst.components.container:GetNumSlots()
    
    -- 获取吞噬者组件和 stats
    local devourer = inst.components.devourer
    local stats = devourer and devourer.stats or {}

    -- 1. 处理修理格子(倒数第1个格子)
    if stats.repair_slot and stats.repair_slot > 0 and ticks % 6 == 0 then
        local repair_slot = num_slots
        local repair_item = inst.components.container:GetItemInSlot(repair_slot)
        if repair_item and repair_item:IsValid() then
            local repair_rate = stats.repair_slot * 0.01  -- 每级+1%修理效果
            -- 超修规则分两段：
            --   ① 恢复耐久：按「当前(已放大)上限」算，每分钟 + cur_max × repair_rate，补满即止；
            --   ② 突破上限：只有已经满耐久、继续放才抬上限，增量固定按「原上限」× repair_rate 线性加，绝不复利。
            -- 判断一律用绝对耐久值算，不拿 GetPercent 做 pct+rate 判溢出。
            local function OverRepair(comp_name, max_field)
                local comp = repair_item.components[comp_name]
                if not comp then return end
                if comp_name == "armor" and comp.indestructible then return end -- 无敌护甲不吃超修
                local cur_max = comp[max_field]
                if not cur_max or cur_max <= 0 then return end

                -- 原上限：首次超修前当前上限就是原上限；已放大的物品必须取 _dp_base_max
                -- (由读档 hook 恢复)，否则拿放大后的上限当基准 = 又变回复利。
                local bases = repair_item._dp_base_max
                local base = bases and bases[comp_name]
                if not base or base <= 0 then
                    base = cur_max
                    repair_item._dp_base_max = bases or {}
                    repair_item._dp_base_max[comp_name] = base
                end

                local cur = comp:GetPercent() * cur_max        -- 当前耐久(绝对值)
                if cur < cur_max - 1e-6 then
                    -- 没满：只恢复，按当前(新)上限算恢复量；本轮最多补满，不顺手抬上限
                    local target = math.min(cur + cur_max * repair_rate, cur_max)
                    comp:SetPercent(target / cur_max)
                else
                    -- 已满：只有这时才突破上限，增量固定按原上限 × repair_rate(线性，不复利)
                    comp[max_field] = cur_max + base * repair_rate
                    comp:SetPercent(1)
                    -- 打标记：官方 armor/finiteuses/fueled 的 OnSave 只存当前值、不存上限，
                    -- 且满耐久(current==max)时连当前值都不存；跨世界/重启后上限打回 prefab 默认值、
                    -- 当前值被夹成 100%。标记由 init/other_patches.lua 的组件 hook 读走写进存档。
                    repair_item._dp_overrepair_max = repair_item._dp_overrepair_max or {}
                    repair_item._dp_overrepair_max[comp_name] = comp[max_field]
                end
            end

            OverRepair("armor", "maxcondition")                -- 护甲
            OverRepair("fueled", "maxfuel")                    -- 燃料(提灯等)
            OverRepair("finiteuses", "total")                  -- 有耐久工具
            -- 新鲜度不超修(没有可扩展上限)
            if repair_item.components.perishable then
                local pct = repair_item.components.perishable:GetPercent()
                repair_item.components.perishable:SetPercent(math.min(pct + repair_rate, 1))
            end
        end
    end

    -- 2. 处理升温格子(倒数第2个格子)
    if stats.fire_slot then
        local heating_slot = num_slots - 1
        local heating_item = inst.components.container:GetItemInSlot(heating_slot)
        if heating_item and heating_item:IsValid() then
            -- 检查是否是食物且可以烤
            if heating_item.components.edible and heating_item.components.cookable then
                -- 自动烤熟食物
                local cooked_food = heating_item.components.cookable.product
                if cooked_food then
                    -- 获取原食物的堆叠数量(如果没有堆叠组件，默认1)
                    local stack_num = heating_item.components.stackable and heating_item.components.stackable:StackSize() or 1
                    -- 生成烤好的食物预制件
                    local cooked = SpawnPrefab(cooked_food)
                    if cooked then
                        -- 设置烤好食物的堆叠数量为原数量
                        if cooked.components.stackable then
                            cooked.components.stackable:SetStackSize(stack_num)
                        end
                        -- 移除原食物(整个堆叠)
                        inst.components.container:RemoveItemBySlot(heating_slot)
                        -- 放入对应数量的烤好食物
                        inst.components.container:GiveItem(cooked, heating_slot)
                        if inst.SoundEmitter then
                            inst.SoundEmitter:PlaySound("dontstarve/common/cookingpot_finish")
                        end
                    end
                end
            -- 检查是否是木头
            elseif heating_item.prefab == "log" then
                -- 获取原木头的堆叠数量(如果没有堆叠组件，默认1)
                local stack_num = heating_item.components.stackable and heating_item.components.stackable:StackSize() or 1
                -- 木头变成木炭
                local charcoal = SpawnPrefab("charcoal")
                if charcoal then
                    -- 设置木炭的堆叠数量为原木头数量
                    if charcoal.components.stackable then
                        charcoal.components.stackable:SetStackSize(stack_num)
                    end
                    -- 移除原木头(整个堆叠)
                    inst.components.container:RemoveItemBySlot(heating_slot)
                    -- 放入对应数量的木炭
                    inst.components.container:GiveItem(charcoal, heating_slot)
                    if inst.SoundEmitter then
                        inst.SoundEmitter:PlaySound("dontstarve/common/fireAddFuel")
                    end
                end
            -- 检查是否是冰块，是的话，每隔10s降低20%新鲜度
            elseif heating_item.prefab == "ice" then
                if heating_item.components.perishable then
                    local old_percent = heating_item.components.perishable:GetPercent()
                    local new_percent = math.max(0, old_percent-0.2)
                    heating_item.components.perishable:SetPercent(new_percent)
                end
            -- 处理温度物品(如暖石)
            elseif heating_item.components.temperature then
                local current_temp = heating_item.components.temperature:GetCurrent()
                local max_temp = heating_item.components.temperature.maxtemp or 100
                if current_temp < max_temp then
                    heating_item.components.temperature:SetTemperature(math.min(current_temp + 30, max_temp))
                end
            end
        end
    end
    
    -- 3. 处理降温格子(倒数第3个格子)
    if stats.snow_slot then
        local cooling_slot = num_slots - 2
        local cooling_item = inst.components.container:GetItemInSlot(cooling_slot)
        
        -- 检查是否需要产生冰 (every 60 seconds)
        if ticks % 6 == 0 then
            if not cooling_item or (cooling_item and cooling_item.prefab == "ice") then
                -- 制冷格最多存这么多冰块，数量够就不再生成(取走这一堆才会重新产)
                local cap = add_configs.ice_slot_cap or 100
                -- 优先处理已有冰块的情况
                if cooling_item and cooling_item.prefab == "ice" then
                    -- 1. 恢复冰块的新鲜度到满
                    if cooling_item.components.perishable then
                        cooling_item.components.perishable:SetPercent(1) -- 新鲜度设为100%
                    end

                    -- 2. 未到上限则+1，到上限则不处理
                    if cooling_item.components.stackable then
                        local stack_size = cooling_item.components.stackable:StackSize()
                        if stack_size < cap then
                            -- 未达上限，增加1个
                            cooling_item.components.stackable:SetStackSize(stack_size + 1)
                        else
                            add_utils.verbose_print(string.format("[制冷格] 冰块 %d 已达上限 %d，暂停生成", stack_size, cap))
                        end
                        -- 已达上限则什么都不做，跳过后续放置逻辑
                    end
                else
                    -- 格子空着，生成冰并放到指定格子
                    local ice = SpawnPrefab("ice")
                    if ice ~= nil then
                        inst.components.container:GiveItem(ice, cooling_slot)
                    end
                end
            end
        end
        
        -- 处理温度物品(如暖石)
        if cooling_item and cooling_item:IsValid() and cooling_item.components.temperature then
            local current_temp = cooling_item.components.temperature:GetCurrent()
            local min_temp = cooling_item.components.temperature.mintemp or -20
            if current_temp > min_temp then
                cooling_item.components.temperature:SetTemperature(math.max(current_temp - 30, min_temp))
            end
        end
    end
    
end

-- 定时轮询任务总方法
local function MainPeriodicTask(inst)
    if not inst.components.devourer then return end
    
    local self = inst.components.devourer
    local stats = self.stats
    local owner = inst.components.inventoryitem and inst.components.inventoryitem.owner

    if not owner or not owner:IsValid() or (owner.components.health and owner.components.health:IsDead()) then return end

    -- 风之力标签自愈：装备/读档/吞噬的时序都可能漏掉那一次判定，这里每 10 秒对齐一次(幂等)
    self:UpdateWindForceTag()
    self:UpdateShadowLureTag()

    -- 三维上限自愈：官方/别的 mod 绝对覆盖过 max 之后，把我们的加成重新贴回去
    self:ReconcileStats(owner)
    
    -- Track time in 10-second ticks
    if not inst._task_ticks then
        inst._task_ticks = 0
    end
    inst._task_ticks = inst._task_ticks + 1
    local ticks = inst._task_ticks
    
    -- 1. 自动照顾农作物(10s)
    if stats.tend and owner and owner:IsValid() then
        local x, y, z = owner.Transform:GetWorldPosition()
        local ents = TheSim:FindEntities(x, y, z, TUNING.ONEMANBAND_RANGE, nil, {"INLIMBO"}, {"farm_plant"})
        for _, v in ipairs(ents) do
            if v.components.farmplanttendable ~= nil then
                v.components.farmplanttendable:TendTo(owner)
            end
        end
    end
    
    -- 2. 加热格子(10s)
    -- 3. 冷冻格子(10s)
    -- 4. 自动修复格子(60s)
    CheckSpecialSlots(inst, ticks)
    
    -- 5. Random talk (every 60 seconds)
    if TUNING.DEVOURER_PACK_SAY > 0 and ticks % 6 == 0 then
        if inst.components.talker then
            local msg = ""
            -- 10% chance for special message
            if math.random() <= 0.1 then
                if inst.components.devourer then
                    local devourer = inst.components.devourer
                    local disabled_items = {}
                    local current_lv = devourer.packlv.level
                    if current_lv == 3 then
                        -- If level 3, suggest random unconsumed item
                        for prefab, data in pairs(devourer.upgrade_effects) do
                            if not data.mod and (data.enab == false or (data.max and data.max > data.cur)) and not add_configs.NotShowUnItems[prefab] then
                                table.insert(disabled_items, prefab)
                            end
                        end
                    else
                        -- If not level 3, suggest upgrade materials
                        local items = add_configs.level_up["lv"..current_lv].item
                        for prefab,_ in pairs(items) do
                            if devourer.upgrade_effects[prefab] and devourer.upgrade_effects[prefab].enab == false then
                                table.insert(disabled_items, prefab)
                            end
                        end
                    end
                    -- If there are eligible items, choose one randomly
                    if #disabled_items > 0 then
                        local random_prefab = disabled_items[math.random(#disabled_items)]
                        local item_name = STRINGS.NAMES[string.upper(random_prefab)] or random_prefab
                        msg = string.format(STRINGS.DP_DevourerPack.UI.UPGRADE_SAY, item_name)
                    end
                end
            end
            if msg == "" then -- Normal message
                msg = STRINGS.DP_DEVOURERPACK_SAYS[math.random(#STRINGS.DP_DEVOURERPACK_SAYS)]
            end
            
            inst.components.talker:Say(msg)
            
            if TUNING.DEVOURER_PACK_SAY > 1 then
                inst.SoundEmitter:PlaySound("dontstarve_DLC001/common/firesupressor_warningbell")
            end
        end
    end
    
    -- 6. 强心针(背包被动)：背包装着就给玩家恢复生命上限(惩罚血量)，每 60 秒结算一次最省
    if stats.penalty_regen and stats.penalty_regen > 0 and owner and owner.components.health and ticks % 6 == 0 then
        local health = owner.components.health
        if health and not health:IsDead() and health.penalty > 0 then
            local penalized_health = health.maxhealth * health.penalty
            local recovery_amount = math.max(1, health.maxhealth * stats.penalty_regen)
            local new_penalized_health = math.max(0, penalized_health - recovery_amount)
            health:SetPenalty(new_penalized_health / health.maxhealth)
            health:ForceUpdateHUD(true)
        end
    end

    -- 7. 自动恢复生命(每60秒)
    if stats.health and stats.health > 0 and owner and owner.components.health and ticks % 6 == 0 
        and owner.components.health:GetPercentWithPenalty() < 1 then
        owner.components.health:DoDelta(stats.health)
    end
end

local function StartMainTask(inst)
    if inst._main_task then
        inst._main_task:Cancel()
    end
    inst._main_task = inst:DoPeriodicTask(10, MainPeriodicTask) -- 10秒检查一次
end

local function StopMainTask(inst)
    if inst._main_task then
        inst._main_task:Cancel()
        inst._main_task = nil
    end
    inst._task_ticks = nil
end

-- 官方 Health:SetMaxHealth / Sanity:SetMax / Hunger:SetMax 都不是"只改上限"，
-- 它们会顺手把当前值填满(current = amount)→ 带上/卸下背包会白回一次属性。
-- 所以改之前记下当前值，改完用官方那条"只赋值不结算"的通道放回去。
-- 不能用 DoDelta：负落差会触发 sanitydelta/hungerdelta 的掉落事件(大落差还会刷暗影怪)。

local function SetStatMaxOnly(comp, comp_name, new_max)
    local field = comp_name == "health" and "currenthealth" or "current"
    local old_current = comp[field]
    if comp_name == "health" then
        comp:SetMaxHealth(new_max)
    else
        comp:SetMax(new_max)
    end
    local want = math.min(old_current, new_max)
    if comp[field] == want then
        return
    end
    if comp_name == "health" then
        comp:SetCurrentHealth(want)
        comp:ForceUpdateHUD(true)
    else
        comp:SetCurrent(want)
    end
end

local function GetStatCurrent(comp, comp_name)
    return comp_name == "health" and comp.currenthealth or comp.current
end

local function SetStatCurrentOnly(comp, comp_name, value)
    if comp_name == "health" then
        comp:SetCurrentHealth(value)
        comp:ForceUpdateHUD(true)
    else
        comp:SetCurrent(value)
    end
end

local function GetStatMax(comp, comp_name)
    return comp_name == "health" and comp.maxhealth or comp.max
end

local STAT_LIST = {
    { key = "hp", comp = "health" },
    { key = "sanity", comp = "sanity" },
    { key = "hunger", comp = "hunger" },
}

-- 玩家三维基础上限的下限哨兵：没有任何角色基础低于这个量级，算出来比它还小就说明
-- 这份推算不可信(旧逻辑把 200-191=9 写进存档就是这么来的)。
local MIN_STAT_BASE = 20

-- 三维上限判定(实测教训：WX78 生命芯片是裸字段赋值 `health.maxhealth = maxhealth + amount`
-- (wx78_moduledefs.lua:184)，setter 钩子拦不到；只看"往上/往下"会把拆芯片的 −200 误判成
-- "我们的 add 被抹掉了"，于是重复贴一份 → 2644 变 3068 就是这么来的)。
-- 正确的判据是水平线：add 若真在里面，max 不会跌破 written − add(那等于把我们那份整个拿走)，
-- 且 max − add 得是个合理正数。
--   满足   → add 仍在里面(别人加或减都算)→ base = max − add，target 正好等于 max，不写任何东西
--   不满足 → add 确实被绝对覆盖抹掉 → base = max，重贴 target = max + add
local function ResolveStatBase(player_data, stat_key, max, old_add)
    local written = player_data["written_" .. stat_key]
    if written == nil or old_add == nil or old_add <= 0 then
        return max, "rebuild"
    end
    if max - old_add >= MIN_STAT_BASE and max >= written - old_add then
        return max - old_add, "relative"
    end
    return max, "rebuild"
end

-- 旧版反推可能把 base 写成荒谬值并落盘；读到就丢弃，下一次按当前上限重建(救已经坏掉的档)
local function SanitizeStatRecord(player_data)
    if player_data == nil then
        return
    end
    for _, info in ipairs(STAT_LIST) do
        local base = player_data["base_" .. info.key]
        if base ~= nil and base < MIN_STAT_BASE then
            add_utils.debug_print(string.format("[三维记录] %s 的 base=%s 不可信，丢弃后按当前上限重建",
                info.key, tostring(base)))
            player_data["base_" .. info.key] = nil
            player_data["add_" .. info.key] = nil
            player_data["written_" .. info.key] = nil
        end
    end
end

-- 玩家身份键：GUID 每次进游戏都会变，只有 userid 跨会话稳定；拿不到 userid 才退回 GUID
local function GetStatOwnerId(owner)
    local userid = owner.userid
    if userid ~= nil and userid ~= "" then
        return userid
    end
    return owner.GUID
end

-- 取玩家记录；userid 比首次记录晚拿到时，把按 GUID 临时存的记录挪到稳定键下
local function GetStatPlayerData(self, owner, create)
    local id = GetStatOwnerId(owner)
    local player_data = self.PLAYER[id]
    if player_data == nil and id ~= owner.GUID then
        player_data = self.PLAYER[owner.GUID]
        if player_data ~= nil then
            self.PLAYER[owner.GUID] = nil
            self.PLAYER[id] = player_data
        end
    end
    if player_data == nil and create then
        player_data = {}
        self.PLAYER[id] = player_data
    end
    SanitizeStatRecord(player_data)
    return player_data
end

-- 本次会话里这三维加成是否真的加在玩家身上了(只存内存：官方存档只恢复基础上限)
local function IsStatApplied(player_data, stat_key)
    return player_data["applied_" .. stat_key] == true
end

-- 装备着存档时记一份基础值/当前值/上限：官方三维存档只存当前值不存上限，
-- 重启/切世界后上限会回到角色基础值、当前值被夹到基础上限，重新装备时靠这份记录补回来。
local function RecordStatState(self, owner)
    local player_data = self.PLAYER and GetStatPlayerData(self, owner, false)
    if player_data == nil then return end
    for _, info in ipairs(STAT_LIST) do
        local add = player_data["add_" .. info.key]
        if add and add > 0 and IsStatApplied(player_data, info.key) then
            local comp = owner.components[info.comp]
            if comp ~= nil then
                local max = GetStatMax(comp, info.comp)
                -- add 仍在里面时才更新 base；判不出来就保留原记录，
                -- 免得把别人刚加的一截当成"我们的基础"吸收进去(存档里就永久错了)
                local base_now, mode = ResolveStatBase(player_data, info.key, max, add)
                if mode == "relative" then
                    player_data["base_" .. info.key] = base_now
                end
                player_data["max_" .. info.key] = max
                player_data["cur_" .. info.key] = GetStatCurrent(comp, info.comp)
            end
        end
    end
end

-- 三维记录跟背包存档走(按玩家 userid 分开)：base=基础值，add=背包加成，cur/max=装备时的当前值/上限
local STAT_SAVE_FIELDS = {
    "base_hp", "add_hp", "cur_hp", "max_hp",
    "base_sanity", "add_sanity", "cur_sanity", "max_sanity",
    "base_hunger", "add_hunger", "cur_hunger", "max_hunger",
}

local STAT_COMP_MAP = { hp = "health", sanity = "sanity", hunger = "hunger" }

-- 值对不上时，很可能正卡在官方一对 ±(先 deactivate 减、再 activate 加)的中间态上，
-- 例如 WX78 换升级模块。这种时刻不写 max，延后一拍用稳定下来的数重算，
-- 否则我们会把别人刚加上的量当成"不存在"覆盖掉(实测就是这样把电路的 +100 永久吃掉)。
local function ScheduleStatSettle(self, owner)
    if self._stat_settle_task ~= nil then
        return
    end
    self._stat_settle_task = self.inst:DoTaskInTime(0, function()
        self._stat_settle_task = nil
        if owner == nil or not owner:IsValid() then
            return
        end
        -- 只有还穿着时才重贴，否则已经卸下的背包会把加成分配回玩家身上
        -- allow_defer=false：这一趟是延期后的最终判定，必须真的落定，不能再往后推
        if add_utils.GetDevourerPack(owner) == self.inst then
            self:ReconcileStats(owner, false)
        end
    end)
end

-- 三维上限修改辅助函数
local function AddStatMax(self, owner, stat_key, new_add, allow_defer)
    local comp_name = STAT_COMP_MAP[stat_key]
    local comp = owner.components[comp_name]
    if not comp or not new_add or new_add <= 0 then return end

    local player_data = GetStatPlayerData(self, owner, true)
    local add_key = "add_" .. stat_key
    local base_key = "base_" .. stat_key
    local cur_key = "cur_" .. stat_key
    local max_key = "max_" .. stat_key
    local written_key = "written_" .. stat_key
    local applied_key = "applied_" .. stat_key
    local old_add = player_data[add_key] or 0
    local max = GetStatMax(comp, comp_name)

    if player_data[base_key] == nil then
        -- 旧存档没有 base/add 记录：当前上限如果已经 >= 本次加成，认为它已经算进去了，
        -- 只补记录、不再叠加(修复跨世界/重启后上限被重复加或当前值被压回基础)。
        if self._stat_legacy and max >= new_add then
            player_data[base_key] = max - new_add
            player_data[add_key] = new_add
            player_data[written_key] = max
            player_data[applied_key] = true
            return
        end
    end

    local base_now, mode = ResolveStatBase(player_data, stat_key, max, old_add)
    local target = base_now + new_add

    -- 已经是我们想要的值：只刷新记录，不碰官方组件，避免无谓的 current 抖动
    if max == target and player_data[applied_key] then
        player_data[base_key] = base_now
        player_data[add_key] = new_add
        player_data[written_key] = target
        player_data[max_key] = max
        player_data[cur_key] = GetStatCurrent(comp, comp_name)
        return
    end

    -- 判成 rebuild 但又穿着在身上的 add 记录还在：很可能是官方一对 ± 的中间态，延后一拍重算。
    -- 延期只允许一次(settle 那一趟带 allow_defer=false)，否则会每 tick 都延期、永远不重贴。
    if mode == "rebuild" and allow_defer ~= false and player_data[applied_key] then
        ScheduleStatSettle(self, owner)
        return
    end

    local saved_cur = player_data[cur_key]
    local saved_base = player_data[base_key]
    -- 只有"还没贴过"的这一趟才算重新装备(含读档后首次)；本会话已经贴着、只是 add 变大，
    -- 不补当前值 —— 否则吞一个涨上限的物品就等于白吃一次回血/喂饱/加精神。
    local re_equip = not player_data[applied_key]

    -- 先落 written 再写 max：钩子要靠 post == written 认出"这次是我们自己写的"
    player_data[written_key] = target
    SetStatMaxOnly(comp, comp_name, target)
    player_data[base_key] = base_now
    player_data[add_key] = new_add
    player_data[applied_key] = true
    player_data[max_key] = GetStatMax(comp, comp_name)

    -- 重新装备：把记录里"超过基础的那一截"当前值补回来(cur < base 时补 0，不回血)，
    -- 再用当前实际值封顶，防止角色基础值变过时重复补。
    if re_equip and saved_cur ~= nil and saved_base ~= nil then
        local cur_now = GetStatCurrent(comp, comp_name)
        local extra = math.min(math.max(0, saved_cur - saved_base), math.max(0, target - cur_now))
        if extra > 0 then
            SetStatCurrentOnly(comp, comp_name, math.min(cur_now + extra, player_data[max_key]))
        end
    end
    player_data[cur_key] = GetStatCurrent(comp, comp_name)
end

local function RemoveStatMax(self, owner, stat_key)
    local comp_name = STAT_COMP_MAP[stat_key]
    local comp = owner.components[comp_name]
    local player_data = GetStatPlayerData(self, owner, false)
    if not comp or not player_data or not player_data["add_" .. stat_key] then return end

    local old_add = player_data["add_" .. stat_key]
    local max = GetStatMax(comp, comp_name)
    local base_key = "base_" .. stat_key
    local written = player_data["written_" .. stat_key]
    player_data["max_" .. stat_key] = max
    player_data["cur_" .. stat_key] = GetStatCurrent(comp, comp_name)

    -- proven / increment：我们的 add 确实在 max 里，减回去是精确的；
    -- rebuild：max 比上次写入的目标还低，说明我们的 add 多半已经被绝对覆盖抹掉了，
    --          这时减下去就会算出 200-191=9 那种砍穿值 —— 不动 max，只把 base 认成当前 max。
    local base_now, mode = ResolveStatBase(player_data, stat_key, max, old_add)
    if mode == "relative" then
        player_data[base_key] = base_now
        SetStatMaxOnly(comp, comp_name, base_now)
    else
        player_data[base_key] = max
        add_utils.debug_print(string.format("[三维护栏] %s 卸下时 max=%s 低于上次写入目标=%s(add=%s)→ 判定加成已被外部覆盖，保持上限不动",
            stat_key, tostring(max), tostring(written), tostring(old_add)))
    end

    player_data["add_" .. stat_key] = nil
    player_data["applied_" .. stat_key] = nil
    player_data["written_" .. stat_key] = nil
end

-- 工作效率修改辅助函数
local function ApplyWorkBonus(owner, inst, value, action, equipping)
    if not value or value <= 0 or not owner.components.workmultiplier then return end
    if equipping then
        owner.components.workmultiplier:AddMultiplier(action, 1 + value, inst)
    else
        owner.components.workmultiplier:RemoveMultiplier(action, inst)
    end
end

local Devourer = Class(function(self, inst) 
    self.inst = inst
    self:OnInit()
end, nil, {})

-- 装备期间的三维上限对账(幂等)：官方和别的 mod 改玩家三维上限不需要经过我们，盖掉一次
-- 我们的 add 就没了，而 Upgrade 只在吞噬/升级/读档时跑，中间那段就是缺的。
-- AddStatMax 在"已经是目标值"时直接返回，所以稳定态不会产生额外写入。
function Devourer:ReconcileStats(owner, allow_defer)
    local stats = self.stats
    if not (owner and owner:IsValid() and stats) then
        return
    end
    for _, info in ipairs(STAT_LIST) do
        local value = stats[info.key]
        if value and value > 0 then
            AddStatMax(self, owner, info.key, value, allow_defer)
        end
    end
end

-- 由 init/stat_write_watch 回调：告诉我们"刚才有人把这条属性的上限从 pre 改成了 post"。
-- 轮询只看得到终点，看不到 pre，而 pre 才是区分两类写法的关键：
--   pre == written → 对方读的是我们写完的值再 ±(WX78 升级模块就是这种)→ 我们的 add 仍在里面，
--                    只跟着更新记录、绝不写 max，于是也不会插进官方 deactivate→activate 的中间态；
--   其它 → 绝对覆盖或我们的 add 已被抹掉，交给对账/延后一拍按安全侧处理。
function Devourer:NoteExternalStatMax(owner, stat_key, pre, post)
    local player_data = self.PLAYER and GetStatPlayerData(self, owner, false)
    if player_data == nil or stat_key == nil then
        return
    end
    local written = player_data["written_" .. stat_key]
    local add = player_data["add_" .. stat_key]
    if written == nil or post == written then
        return -- 没有我们的记录，或者这一次就是我们自己写的
    end
    if add ~= nil and add > 0 and pre == written and post - add >= MIN_STAT_BASE then
        player_data["written_" .. stat_key] = post
        player_data["base_" .. stat_key] = post - add
        player_data["max_" .. stat_key] = post
    end
end

-- 加载猪人管理模块(Mixin)
require("components/devourer/pig")(Devourer)

-- 加载控制功能模块(Mixin)
require("components/devourer/control")(Devourer)

-- 初始化方法
function Devourer:OnInit()
    self.stats = { }
	self.packlv = {
        level = TUNING.DEVOURER_PACK_DEFAULT_LEVEL,
        extra_rows = 0,
        fire = 0,
        ice = 0,
        repair = 0
    }
    self.upgrade_effects = add_utils.deepcopy(add_configs.upgrade_effects)
    self.devour_order = {}
    self._allowed_effects = {
        [1] = add_utils.ShallowCopy(add_configs.level_up.lv1.effect),
        [2] = add_utils.MergeTables(add_configs.level_up.lv1.effect, add_configs.level_up.lv2.effect)
    }
    self._cooldown_timers = {
        gold = {
            last_time = 0,
            cooldown = 10,
        },
        moonrock = {
            last_time = 0,
            cooldown = 10,
        },
        aoereflect = 4, -- AOE反射冷却时间(秒,实际使用应该是这个数字-stats.aoereflect秒)
        extradamage = {
            all = 0.3,
            pre = 5
        },
    }
    -- 判断Mod是否开启
    self.mod = {
        medal = HasComponentCanAdd(self.inst, "medal_chaosdamage"),
        legion = HasComponentCanAdd(self.inst, "lifebender"),
        bwb = ModCompatUtil.HasBWB(), -- 深埋之下：净化护符联动(毒蕈免疫)
        random_blueprint = TUNING.RANDOM_BLUEPRINT_CHECK, -- 无科技随机蓝图
    }
    -- IsModEnabledAny("modname") 也可以用来判断是否启用某个模组，modname是workshop-创意工坊id，不确定steam和wegame是否一致，所以不用这个方法
    self.event = {
        YOTP = IsSpecialEventActive(SPECIAL_EVENTS.YOTP),  -- 是否开启猪王年
        YOTR = IsSpecialEventActive(SPECIAL_EVENTS.YOTR),  -- 是否开启兔人年
        CARNIVAL = IsSpecialEventActive(SPECIAL_EVENTS.CARNIVAL),  -- 是否开启盛夏鸦年华
        HALLOWED_NIGHTS = IsSpecialEventActive(SPECIAL_EVENTS.HALLOWED_NIGHTS),  -- 是否开启万圣节
        WINTERS_FEAST = IsSpecialEventActive(SPECIAL_EVENTS.WINTERS_FEAST),  -- 是否开启冬季盛宴
        YOTH = IsSpecialEventActive(SPECIAL_EVENTS.YOTH),  -- 是否开启发条骑士年
    }
    -- 模组物品是否展示
    for prefab, effect in pairs(self.upgrade_effects) do
        if (effect.mod and not self.mod[effect.mod]) or (effect.event and not self.event[effect.event]) then -- 活动或模组未开启，则隐藏
            effect.show = false
        end
        if effect.base_science and self.mod.random_blueprint then -- 无科技随机蓝图开启，则基础科技隐藏
            effect.show = false
        end
    end
    self.tags = {}

    self.PLAYER = {}

    -- 猪人状态(统一管理)
    self.pig_state = {
        pig = nil,                  -- 猪人实体引用
        total_exp = 0,              -- 累计经验值
        level_exp = 0,              -- 当前等级段经验值
        health = nil,               -- 召回时保存的血量
        max_health = 300,           -- 与 pig_config.growth.base_health 保持一致
        health_regen_task = nil,    -- 血量恢复定时器
        hat_data = nil,             -- 头盔保存数据
        name = nil,                 -- 猪人名字(持久化，首次召唤后不变)
        variation = nil,            -- 猪人变体/颜色(持久化，首次召唤后不变)
        alive = nil,                -- nil=未召唤过, true=活着, false=已死亡(需消耗猪鼻铸币复活)
        spawn_task = nil,           -- 生成定时器
        survival_task = nil,        -- 生存计时器
        level_up_monsters = {},     -- Boss击杀追踪
        -- 宠物统计数据(突破条件用)
        total_kills = 0,
        kill_elite = 0,
        kill_large = 0,
        boss_assist = 0,
        boss_kill = 0,
        boss_kill_list = {},
        planar_boss = 0,
        eat_count = 0,
        eat_favorite_count = 0,
        eat_favorite_types = {},   -- 最爱料理种类(去重)
        work_count = 0,
        survival_days = 0,
    }
    self._onpigdeath = function(pig, data) self:PigDeath() end
    self._onpigkilled = function(pig, data) self:PigKilled(pig, data) end
    self._onpighit = function(pig, data)
        if data and data.target and data.target:HasTag("epic") then
            if not self.pig_state._boss_hit_set then self.pig_state._boss_hit_set = {} end
            if not self.pig_state._boss_hit_set[data.target.GUID] then
                self.pig_state._boss_hit_set[data.target.GUID] = true
                self.pig_state.boss_assist = (self.pig_state.boss_assist or 0) + 1
            end
        end
    end
    
    -- 初始化配置数据(写死，无需外部传入)
    local config_control_data = STRINGS.DEVOURER_CONTROLS or {}
    
    -- 存储当前值(基于default初始化)
    self.control_switch = {}
    for key, cfg in pairs(config_control_data) do
        self.control_switch[key] = cfg.default
    end
    -- 调试日志的初始值跟 modinfo 走：那边是"进游戏时开不开"，
    -- 面板只是运行期临时覆盖，所以这里不能用 cfg.default 写死。
    self.control_switch.DebugLog = TUNING.DEVOURER_DEBUG and 2 or 1
    
    -- 当前绑定的功能键(用于快捷键执行，需要持久化)
    self.current_bound_function = "AreaAttack"  -- 默认绑定范围攻击
    
    -- 同步event和mod状态到客户端
    if TheWorld.ismastersim then
        self:_SyncModsndEventsShow()
    end
end



function Devourer:CheckControlSwitch(switch_name, check_value)
    local switch = self.control_switch[switch_name]
    if switch == nil then
        add_utils.debug_print("CheckControlSwitch: 无效的开关名称", switch_name)
        return false
    end
    
    return switch >= check_value  -- 数字值大于等于检查值则视为开启
end

function Devourer:ChangeExtraDamage()
    local stats = self.stats
    local owner = self.inst.components.inventoryitem and self.inst.components.inventoryitem.owner
    local inst = self.inst
    if not owner or not owner.components.combat then
        return STRINGS.DEVOURER_CONTROLS.ExtraDamage.reason.owner_no_combat
    end
    add_utils.debug_print("ChangeExtraDamage extra_damage:", self.control_switch.ExtraDamage)
    if stats and stats.externaldamage and stats.externaldamage > 0 then
        if self:CheckControlSwitch("ExtraDamage", 2) then 
            owner.components.combat.externaldamagemultipliers:SetModifier(inst, 1 + stats.externaldamage)
        else
            owner.components.combat.externaldamagemultipliers:RemoveModifier(inst)
        end
    end
    return nil
end

function Devourer:ChangeLight(new_status)
    local inst = self.inst
    local owner = inst.components.inventoryitem.owner
    if new_status == nil then
        new_status = self.control_switch.NightVision or 2
    end
    if (new_status == 2 or new_status == 4 or new_status == 5)
        and not(self.stats and self.stats.light and self.stats.light > 0) then
        return STRINGS.DP_DevourerPack.Light.disabled
    end
    -- 只有"夜视/全开"才看夜视套装；自动档(5)只管灯，不能跟着降级成 1/2
    if (new_status == 3 or new_status == 4) and not self:CheckSuit("nightvision") then
        new_status = self.control_switch.NightVision == 2 and 1 or 2
    end
    -- 切出自动档就先停表，否则老任务会在切到别的档位后继续开关灯
    if new_status ~= 5 then
        stop_auto_light(inst)
    end
    self.control_switch.NightVision = new_status
    add_utils.debug_print("切换光照状态:", new_status)
    if new_status == 1 then
        remove_light(inst, owner)
        remove_nightvision(inst, owner, true)
        -- self.inst.components.talker:Say(STRINGS.DP_DevourerPack.Light.close)
    elseif new_status == 2 then
        create_light(self, owner)
        remove_nightvision(inst, owner, true)
        -- self.inst.components.talker:Say(STRINGS.DP_DevourerPack.Light.light)
    elseif new_status == 3 then
        remove_light(inst, owner)
        add_nightvision(inst, owner)
        -- self.inst.components.talker:Say(STRINGS.DP_DevourerPack.Light.nightvision)
    elseif new_status == 4 then
        create_light(self, owner)
        add_nightvision(inst, owner)
    elseif new_status == 5 then
        -- 自动：夜/洞穴亮，白天灭。夜视套装不参与，避免和"全开"语义打架
        remove_nightvision(inst, owner, true)
        start_auto_light(self, owner)
    end
end

function Devourer:CheckEnable(prefab)
    return self and self.upgrade_effects and self.upgrade_effects[prefab] and self.upgrade_effects[prefab].enab or false
end

function Devourer:Check(item)
    -- 悬停、右键、动作校验都会调这个函数，一次检查只留一行结果
    local function reject(reason)
        add_utils.debug_print(string.format("[Devourer Check] %s → 否(%s)",
            tostring(item and item.prefab or "nil"), reason))
        return false
    end

    add_utils.verbose_print("[Devourer Check] 开始检查物品是否可吞噬", tostring(item and item.prefab or "nil"))

    -- 吞噬者炮塔：吞官方眼球炮塔得到炮塔；背包已有炮塔时，材料改成喂炮塔
    if item ~= nil and item.prefab ~= nil then
        if item.prefab == "eyeturret_item" then
            if not PrefabExists("devourer_turret_item") then
                return reject("炮塔 prefab 尚未注册(需要重启游戏)")
            end
            if self:HasTurret() then
                return reject("本背包已有炮塔")
            end
            -- 背包满了也没关系，会给炮塔挤一件出来
            return true
        end
        -- 其余炮塔物品(材料/能力建筑/扩距建筑)已在 upgrade_effects 里登记，走下面的普通判定
    end

    -- 检查物品和升级效果表是否存在
    if item and item.prefab and self.upgrade_effects and self.upgrade_effects[item.prefab] then
        local tempcheck = self.upgrade_effects[item.prefab]
        add_utils.verbose_print(string.format(" [Devourer Check] %s: max=%s, current=%s, enab=%s, show=%s", item.prefab,
            tostring(tempcheck.max),
            tostring(tempcheck.cur),
            tostring(tempcheck.enab),
            tostring(tempcheck.show)))

        if item.prefab == "nightmarefuel" then
            local current_lv = self.packlv.level >= 3
            local lunar_open = current_lv and self.upgrade_effects.alterguardianhat and self.upgrade_effects.alterguardianhat.enab 
                and self.upgrade_effects.lunar_seed and self.upgrade_effects.lunar_seed.enab and self.upgrade_effects.lunar_seed.cur >= 5 or false
            local zero_open = self:CheckEnable("purpleamulet")
            if not lunar_open and not zero_open then
                return reject("需要3级+月岩或零精神")
            end
        end

        if tempcheck.except then
            local except_open = self:CheckEnable(tempcheck.except)
            if except_open then
                return reject("与" .. tostring(tempcheck.except) .. "互斥")
            end
        end

        -- 声明式前置吞噬：要先吞掉 pre_devour 这件(比如炮塔材料要先有炮塔)
        if tempcheck.pre_devour then
            local pre = self.upgrade_effects[tempcheck.pre_devour]
            if pre == nil or pre.enab ~= true then
                return reject("前置 " .. tostring(tempcheck.pre_devour) .. " 还没吞噬")
            end
        end

        if item.prefab == "pigskin" then
            local pig_open = self:CheckEnable("pig_coin")
            if not pig_open then
                return reject("未吞噬金币")
            end
        end

        local result
        if tempcheck.max ~= nil then
            -- 有数量限制的升级材料检查
            result = tempcheck.max > tempcheck.cur
        else
            -- 无数量限制的检查
            result = tempcheck.enab ~= true
        end
        add_utils.debug_print(string.format("[Devourer Check] %s → %s(max=%s cur=%s enab=%s)", item.prefab,
            result and "是" or "否", tostring(tempcheck.max), tostring(tempcheck.cur), tostring(tempcheck.enab)))
        return result
    end

    -- 默认情况日志
    if not item then
        return reject("物品对象为nil")
    elseif not item.prefab then
        return reject("物品prefab为nil")
    elseif not self.upgrade_effects then
        return reject("upgrade_effects表为nil")
    elseif not self.upgrade_effects[item.prefab] then
        return reject("不在升级效果表中")
    elseif not self.upgrade_effects[item.prefab].show then
        return reject("Show字段为false")
    end

    return false
end
-- 额外伤害，物理，位面，百分比物理
function Devourer:ExtraDamage(owner, target)
    if self and target and target.components.combat then
        local stats = self.stats
        local inst = self.inst
        -- 暴击(黄宝石)：背包固定伤害/位面/百分比伤害同步吃暴击
        -- (宝石格互斥：放黄宝石时无其他宝石效果，不会误伤宝石效果)
        local crit_mult = 1
        if inst._devourer_crit then
            crit_mult = inst._devourer_crit_mult or CRIT_MULT
        end
        local damage = (stats.damage or 0) * crit_mult
        local spdamage = { planar = (stats.spdamage or 0) * crit_mult }
        local predamage = stats.predamage or 0
        
        if predamage > 0 and not inst.etd_pre_cooldown then
            local etd_pre_cooldown = self._cooldown_timers.extradamage.pre or 5
            inst.etd_pre_cooldown = true
            inst:DoTaskInTime(etd_pre_cooldown, function()
                inst.etd_pre_cooldown = nil
            end)
            local pre_damage = math.max(target.components.health.maxhealth * predamage, 1) * crit_mult
            damage = damage + pre_damage
        end
        target.components.combat:GetAttacked(owner, damage, nil, nil, spdamage)
    end
end
-- 百分比吸血(scale：反伤/荆棘 AOE 只吸一半)
function Devourer:BloodSucking(player, data, scale)
    scale = scale or 1
    local result
    if self and self.stats and self.stats.bloodsucking and self.stats.bloodsucking > 0 
        and player and player.components.health and not player.components.health:IsDead() then
        local damage = data and data.damage
        if damage and damage > 0 then
            local heal = damage * self.stats.bloodsucking * (self.stats.bloodsucking_mult or 1) * scale
            player.components.health:DoDelta(heal)
            result = string.format("吸血 %.2f 点 (伤害 %.2f × %.2f%% × %.2f)", heal, damage, self.stats.bloodsucking * 100, scale)
        else
            result = "未吸血: data.damage 为 nil 或 <= 0"
        end
    else
        result = string.format("未触发: bloodsucking=%s, player=%s, 已死亡=%s",
            tostring(self and self.stats and self.stats.bloodsucking),
            tostring(player),
            tostring(player and player.components.health and player.components.health:IsDead()))
    end
    add_utils.debug_print(string.format("[吸血] %s | bloodsucking=%.2f%%, data.damage=%s, 目标=%s",
        result,
        ((self and self.stats and self.stats.bloodsucking) or 0) * 100,
        tostring(data and data.damage),
        tostring(data and data.target)))
end
local AREAATTACK_MUST_TAGS = { "_combat" }
-- 范围攻击
function Devourer:AreaAttack(player, data)
    local weapon = data.weapon
    -- player.components.combat:DoAreaAttack(
    --     data.target, 
    --     3,  -- 攻击范围
    --     weapon,  -- 武器
    --     nil,             -- 可选：自定义目标筛选函数
    --     "shadow",             -- 可选：攻击特效(stimuli)
    --     add_configs.ignoreList  -- 排除Aoe伤害的标签
    -- )
    local x, y, z = data.target.Transform:GetWorldPosition()
    local ents = TheSim:FindEntities(x, y, z, 3, AREAATTACK_MUST_TAGS, add_configs.ignoreList)
    local hit_any = false
    for i, ent in ipairs(ents) do
        if ent ~= data.target and ent ~= self.inst and ent.components.combat
            and not IsOurSummon(ent)
            and player.components.combat:IsValidTarget(ent) then
            hit_any = true
            player:PushEvent("onareaattackother", { target = ent, weapon = weapon, stimuli = "shadow" })
            local tierEffects = self:GetSuitTiers("shadow")
            local area_mult = (tierEffects and tierEffects.shadow_aoe) or 0.25
            local dmg, spdmg = player.components.combat:CalcDamage(ent, weapon, area_mult)
            ent.components.combat:GetAttacked(player, dmg, weapon, "shadow", spdmg)
        end
    end
    -- 生成特效(官方黑色暗影爆散)
    local fx = SpawnPrefab("shadow_merm_smacked_poof_fx")
    if fx ~= nil then
        fx.Transform:SetPosition(x, y, z)
    end
    -- 只有范围伤害真的命中(至少一个额外目标)才扣精神
    if hit_any then
        player.components.sanity:DoDelta(-1, true)
    end
end
-- 攻击事件监听(这时候还没击中，只是攻击动作起手)
function Devourer:On_Attack(player, data)
    -- 暴击(黄宝石)：攻击起手(onattackother，伤害结算前)判定，
    -- 通过 externaldamagemultipliers 放大本次攻击(combat.lua CalcDamage 读取)：
    -- 武器基础伤害、背包额外伤害(damage/spdamage/predamage，见 ExtraDamage)、范围伤害与闪电链都吃暴击；
    -- 宝石自身特效(血沸/霜噬/毒/橙位面)和反伤不吃
    local inst = self.inst
    local owner = inst.components.inventoryitem and inst.components.inventoryitem.owner
    -- 空手攻击的 onhitother 同样带 weapon=nil；用攻击事件显式标记，
    -- 这样反伤/毒 tick 等其他无武器伤害仍会被 On_Hit 挡掉，空手却能正常触发。
    if player ~= nil and data ~= nil and data.weapon == nil and not data.redirected then
        player._devourer_unarmed_hit = true
        player:DoTaskInTime(0, function()
            if player:IsValid() then player._devourer_unarmed_hit = nil end
        end)
    end
    -- 复位本次暴击标记(覆盖上次攻击 miss 时的残留)
    inst._devourer_crit = nil
    inst._devourer_crit_morph = nil
    inst._devourer_crit_mult = nil
    if owner and owner.components.combat and owner.components.combat.externaldamagemultipliers then
        -- 先复位倍率(覆盖上次攻击 miss 时残留的暴击倍率)
        local base_mult = 1 + ((self.stats and self.stats.externaldamage) or 0)
        local mult = base_mult
        local gem_boost = (self.stats and self.stats.gem_boost) or 0
        -- 国王权杖只翻倍暴击率，不改变暴击伤害
        local crit_chance = CRIT_CHANCE * (gem_boost > 0 and 2 or 1)
        if self._enchant_gem == "yellowgem" or inst._morph_effect == "crit" then
            if math.random() < crit_chance then
                inst._devourer_crit = true
                inst._devourer_crit_morph = inst._morph_effect == "crit"
                local crit_mult = inst._devourer_crit_morph and MORPH_CRIT_MULT or CRIT_MULT
                inst._devourer_crit_mult = crit_mult
                mult = base_mult * crit_mult
                add_utils.debug_print(string.format("[暴击] 触发! 基础伤害 x%.1f，背包damage/位面/百分比同步翻倍", crit_mult))
                -- 金色暴击特效(命中目标身上闪光，增强感知)
                local t = data and data.target
                if t and t:IsValid() then
                    local fx = SpawnPrefab("electrocute_fx")
                    if fx then
                        fx:SetFxTarget(t, 0.5, nil)
                        fx.AnimState:SetMultColour(CRIT_FX_COLOR[1], CRIT_FX_COLOR[2], CRIT_FX_COLOR[3], 1)
                    end
                end
            end
        end
        owner.components.combat.externaldamagemultipliers:SetModifier(inst, mult)
    end
    -- 铥矿棒·深渊召唤：吞过铥矿棒后，攻击时按官方概率(吃幸运)召唤 shadowtentacle
    -- 控制面板「深渊召唤」关掉时整段跳过(连幸运判定都不掷)：后期一次两条、攻击频次高会明显拖服务器
    if self.stats and self.stats.abyss_summon and self.stats.abyss_summon > 0 and owner ~= nil and owner:IsValid()
        and self:CheckControlSwitch("SpecialAttack", 2)
        and self:CheckControlSwitch("AbyssSummon", 2)
        and TryLuckRoll ~= nil and LuckFormulas ~= nil
        and TryLuckRoll(owner, ABYSS_SUMMON_BASE_CHANCE, LuckFormulas.ShadowTentacleSpawn) then
        local target = data and data.target
        local pt
        if target ~= nil and target:IsValid() then
            pt = target:GetPosition()
        else
            pt = player:GetPosition()
            target = nil
        end
        -- 触手数量 = 1 + 铥矿套2件套加成(深渊强化：触手+1)
        local count = 1 + ((self.stats and self.stats.tentacle_bonus) or 0)
        local se = self.inst.SoundEmitter or (player and player.SoundEmitter)
        if se ~= nil then
            se:PlaySound("dontstarve/common/shadowTentacleAttack_1")
            se:PlaySound("dontstarve/common/shadowTentacleAttack_2")
        end
        for _ = 1, count do
            local offset = FindWalkableOffset(pt, math.random() * TWOPI, 2, 3, false, true,
                function(p) return not TheWorld.Map:IsPointNearHole(p) end, false, true, true)
            if offset ~= nil then
                local tentacle = SpawnPrefab("shadowtentacle")
                if tentacle ~= nil then
                    tentacle.owner = owner
                    tentacle.Transform:SetPosition(pt.x + offset.x, 0, pt.z + offset.z)
                    if target ~= nil and tentacle.components.combat ~= nil then
                        tentacle.components.combat:SetTarget(target)
                    end
                end
            end
        end
    end
    -- add_utils.debug_print("[Devourer OnHit] 触发攻击事件")
    if self and data and data.target ~= nil and data.target:IsValid() and not data.redirected then
        local stats = self.stats
        if stats then
            if stats.gestaltattack and self:CheckControlSwitch("SpecialAttack", 2) and self:CheckControlSwitch("GestaltAttack", 2) then
                spawn_gestalt(self, player, data.target)
            end
        end
    end
    -- add_utils.debug_print("[Devourer OnHit] 触发攻击事件结束")
end

-- 附魔格子：读取倒数第4个格子的宝石作为"当前附魔"(物品进出背包时由
-- devourer_pack 的 ItemGained/ItemLost 调用，以及升级/读档时调用，无轮询延迟)
function Devourer:RefreshEnchantGem()
    if not (self and self.inst and self.inst.components.container) then
        return
    end
    if not self.max_level then
        self._enchant_gem = nil
        return
    end
    local num_slots = self.inst.components.container:GetNumSlots()
    local enchant_slot = num_slots - 3
    local enchant_item = self.inst.components.container:GetItemInSlot(enchant_slot)
    self._enchant_gem = (enchant_item and enchant_item:IsValid()
        and ENCHANT_GEM_EFFECTS[enchant_item.prefab] ~= nil
        and enchant_item.prefab) or nil
end
-- 击中事件监听
function Devourer:On_Hit(player, data)
    -- 来源分类：真实武器命中优先；无武器伤害只认我们显式标记的来源，
    -- 其他 mod 的 DoT/反伤(weapon=nil)一律不触发本背包的命中效果。
    if not (self and data and data.target ~= nil and data.target:IsValid() and not data.redirected and not self._attack_hit) then
        return
    end

    local source
    if data.weapon ~= nil then
        source = "normal"
    elseif player ~= nil and player._devourer_src_dot then
        return -- 毒 tick：不触发任何命中效果
    elseif player ~= nil and player._devourer_src_reflect then
        source = "reflect"
        player._devourer_src_reflect = nil
    elseif player ~= nil and player._devourer_src_aoe_reflect then
        source = "aoe_reflect"
    elseif player ~= nil and player._devourer_unarmed_hit then
        source = "normal"
        player._devourer_unarmed_hit = nil
    else
        return -- 未知的无武器伤害
    end

    self._attack_hit = true
    local stats = self.stats
    local inst = self.inst
    if stats then
        -- 吸血：普通/空手/装备反伤/荆棘 AOE 都保留；毒已在上方返回。
        -- 反伤 / 荆棘 AOE 只吸一半(百分比和固定值都减半)。
        local lifesteal_scale = (source == "reflect" or source == "aoe_reflect") and 0.5 or 1
        if stats.bloodsucking and stats.bloodsucking > 0 then
            self:BloodSucking(player, data, lifesteal_scale)
        end
        if stats.fixed_bloodsucking and stats.fixed_bloodsucking > 0
            and player ~= nil and player.components.health and not player.components.health:IsDead() then
            player.components.health:DoDelta(stats.fixed_bloodsucking * (stats.bloodsucking_mult or 1) * lifesteal_scale)
        end
        -- 精神吸取(暗影心房/附身暗影心房)：只吸有生命值的目标(建筑/假人不算)，吃攻击特效开关；
        -- 反伤/荆棘 AOE 也能触发，和吸血一样只吸一半
        if stats.sanitysucking and stats.sanitysucking > 0
            and self:CheckControlSwitch("SpecialAttack", 2)
            and data.target ~= nil and data.target.components ~= nil
            and data.target.components.health ~= nil
            and player ~= nil and player.components.sanity then
            player.components.sanity:DoDelta(stats.sanitysucking * lifesteal_scale)
        end

        -- 装备反伤 / 荆棘 AOE 都只保留吸血，其余全部跳过
        if source == "reflect" or source == "aoe_reflect" then
            self._attack_hit = false
            return
        end

        if self:CheckSuit("shadow") and self:CheckControlSwitch("AreaAttack", 2) then
            self:AreaAttack(player, data)
        end

        -- ExtraDamage + 棋圣追加：只在普通/空手命中结算
        if source == "normal" then
            -- [调试] ExtraDamage 触发条件检查(位面伤害不生效时看这里)
            add_utils.debug_print(string.format("[ExtraDamage] damage=%s, spdamage=%s, predamage=%s, cooldown=%s, 开关ExtraDamage=%s",
                tostring(stats.damage), tostring(stats.spdamage), tostring(stats.predamage),
                tostring(inst.damage_cooldown), tostring(self:CheckControlSwitch("ExtraDamage", 2))))
            if not inst.damage_cooldown and ((stats.damage and stats.damage > 0) or (stats.spdamage and stats.spdamage > 0) or (stats.predamage and stats.predamage > 0))
                and self:CheckControlSwitch("ExtraDamage", 2) then
                inst.damage_cooldown = true -- 增加额外伤害冷却，避免有些mod导致的无限伤害循环
                inst:DoTaskInTime(0.3, function()
                    inst.damage_cooldown = nil
                end)
                self:ExtraDamage(player, data.target)
            end
            -- 棋圣 6 层：对发条生物(官方 chess 标签)追加一次 15% 武器伤害，
            -- 走 ExtraDamage 开关，和 damage/predamage 同一道关闭口
            if (stats.chess_damage_bonus or 0) > 0 and player.components.combat
                and self:CheckControlSwitch("ExtraDamage", 2)
                and data.target:IsValid() and data.target:HasTag("chess")
                and data.target.components.combat and data.target.components.health
                and not data.target.components.health:IsDead() then
                local extra = GetAttackDamage(player.components.combat, data.target, data.weapon, stats.chess_damage_bonus)
                if extra <= 0 then
                    -- 和电击同一道坑：武器 damage=0 / data.weapon=nil 时重算是 0，
                    -- 但这一击的伤害是真的，退回事件值再乘棋圣倍率
                    extra = (data.damage or 0) * stats.chess_damage_bonus
                end
                if extra > 0 then
                    data.target.components.combat:GetAttacked(player, extra, data.weapon, nil, nil)
                end
            end
        end

        -- 附魔格子：宝石效果(血沸/霜噬每击触发，紫/黄/绿/橙共享3秒冷却，彩宝石为状态机，规则见 ApplyEnchant)
        if self._enchant_gem then
            self:ApplyEnchant(player, data.target, data.weapon)
        end
        -- 电击攻击(自实现，不用官方 buff)：昼夜判断 + 控制开关，触发闪电链
        -- [调试] 门控自检：每次普通命中打一行，便于判断"电击没反应"是哪一道没过。
        -- 放在 if 外面，条件是真的是假都能看到；只在面板「设置 → 调试日志」开启时输出。
        add_utils.debug_print(string.format("[电击] 门控 night=%s day=%s 开关=%s 时段=%s",
            tostring(stats.electricattack_nigth), tostring(stats.electricattack_day),
            tostring(self.control_switch.Electric), tostring(TheWorld.state.phase)))
        if (stats.electricattack_nigth or stats.electricattack_day) and self.control_switch.Electric == 2
            and self:CheckControlSwitch("SpecialAttack", 2) then
            local phase = TheWorld.state.phase
            local elec_ok = false
            if stats.electricattack_nigth and stats.electricattack_day then
                elec_ok = true  -- 昼夜都有 → 全天持续生效，无需判断时间
            elseif stats.electricattack_nigth and (phase == "dusk" or phase == "night") then
                elec_ok = true  -- 夜间(黄昏+夜晚)
            elseif stats.electricattack_day and phase == "day" then
                elec_ok = true  -- 白昼
            end
            if elec_ok and player and player.components.combat then
                local atk, spdmg = GetAttackDamage(player.components.combat, data.target, data.weapon, 1)
                if atk <= 0 then
                    -- 走到这里只剩两种情况（日志实测 beefalo 每次都是 0）：
                    --   1) data.weapon 为 nil（空手 / 范围伤害 / 附伤来源），
                    --      此时 CalcDamage 取 combat.defaultdamage，可能被别的模组压成 0；
                    --   2) 武器 damage 本身为 0，伤害全靠外部乘数提供。
                    -- 这一击明明打出了 data.damage 的伤害，所以退回事件里的真实值，
                    -- 不再因为"重算不出来"就把整个电击丢掉。
                    atk = data.damage or 0
                    add_utils.debug_print(string.format(
                        "[电击] CalcDamage=0（weapon=%s 有武器组件=%s 特殊伤害=%s），改用本次命中伤害 %.1f",
                        tostring(data.weapon ~= nil and data.weapon.prefab or "nil"),
                        tostring(data.weapon ~= nil and data.weapon.components.weapon ~= nil),
                        spdmg ~= nil and "有" or "无",
                        atk))
                end
                if atk > 0 then
                    add_utils.debug_print(string.format("[电击] 触发闪电链: 攻击力=%.1f 主伤害=%.1f 连锁上限=%d 半径=%d",
                        atk, atk * ELECTRIC_DMG_MULT,
                        ELECTRIC_CHAIN_COUNT + (stats.chain_count_add or 0),
                        ELECTRIC_CHAIN_RANGE + (stats.chain_range_add or 0)))
                    ChainLightning(player, data.target, data.weapon, atk,
                        stats.chain_count_add, stats.chain_range_add, stats.chess_noresist)
                else
                    add_utils.debug_print("[电击] 跳过：CalcDamage 与 data.damage 都是 0")
                end
            end
        end
    end
    self._attack_hit = false  -- 标记攻击状态，避免重复触发
end
-- 附魔格子：对命中目标施加宝石效果(由 On_Hit 调用；全部每击触发，无冷却，
-- 彩宝石·万象为独立状态机：变身优先、无冷却，随机池不含紫宝石；紫宝石·传送无命中效果)
function Devourer:ApplyEnchant(player, target, weapon)
    if not (self and target and target:IsValid()) then
        return
    end
    local inst = self.inst
    local gem_boost = (self.stats and self.stats.gem_boost) or 0
    local is_boosted = gem_boost > 0
    local is_morph = inst._morph_effect ~= nil
    -- 普通宝石吃国王权杖的增益×2；彩宝石的倍率已包含国王权杖(1.5→3)，不再额外×2
    local effect_boost = (not is_morph and is_boosted) and 2 or 1

    -- 彩宝石·万象：变身中优先使用变身效果(不可手动切换；其他效果 1.5→国王 3，暴击固定 3)
    local effect
    local multiplier = 1
    if is_morph then
        effect = inst._morph_effect
        multiplier = is_boosted and MORPH_BOOSTED_MULT or MORPH_MULT
    else
        effect = ENCHANT_GEM_EFFECTS[self._enchant_gem]
    end

    -- teleport：紫宝石只影响传送消耗；crit：黄宝石暴击在 On_Attack 处理——命中均无直接效果
    if effect == nil or effect == "teleport" or effect == "crit" then
        return
    end

    -- 彩宝石触发：进入战斗(命中)时首次随机变身，之后每 MORPH_DURATION 秒自动换一个新效果(无限循环，无冷却)
    if effect == "morph" then
        if inst._morph_effect == nil then
            inst._morph_effect = MORPH_POOL[math.random(#MORPH_POOL)]
            add_utils.debug_print(string.format("[万象] 变身! 效果: %s", MORPH_EFFECT_NAMES[inst._morph_effect] or inst._morph_effect))
        end
        if inst._morph_task == nil then
            local function MorphTick()
                inst._morph_task = nil
                inst._morph_effect = MORPH_POOL[math.random(#MORPH_POOL)]
                add_utils.debug_print(string.format("[万象] 切换! 新效果: %s", MORPH_EFFECT_NAMES[inst._morph_effect] or inst._morph_effect))
                inst._morph_task = inst:DoTaskInTime(MORPH_DURATION, MorphTick)
            end
            inst._morph_task = inst:DoTaskInTime(MORPH_DURATION, MorphTick)
        end
        return
    end

    -- 全部效果每击触发(无冷却)

    local target_combat = target.components.combat
    if effect == "bloodboil" then
        -- 消耗1%最大生命(固定扣血，低血也能持续消耗)，造成5%最大生命的真实伤害；
        -- 消耗不翻倍，生命低于30%时伤害翻倍
        local health = player and player.components.health
        if not health then return end
        local maxhp = health.maxhealth or 100
        if maxhp <= 0 then return end
        local lowhp = health:GetPercent() < BLOODBOIL_LOWHP
        -- 国王权杖增幅：耗血(负面)减半，真伤(增益)翻倍
        local cost = maxhp * BLOODBOIL_COST_PCT * (is_boosted and 0.5 or 1)
        health:DoDelta(-cost)
        local dmg = maxhp * BLOODBOIL_COST_PCT * BLOODBOIL_DMG_MULT * effect_boost * multiplier
        if lowhp then
            dmg = dmg * BLOODBOIL_LOWHP_MULT
        end
        if target_combat then
            -- 先触发正常的攻击事件(用于动画/音效/仇恨等)
            target_combat:GetAttacked(player, 0.1, weapon, nil, nil)
            -- 然后直接扣真实伤害
            if target_combat.inst.components.health then
                target_combat.inst.components.health:DoDelta(-dmg)
            end
        end
    elseif effect == "frostbite" then
        -- 叠1层(最多8层)，有层数时目标减速50%；8层冻结+1.5倍攻击力伤害；
        -- 减速和层数固定持续5秒(到期清空，不续)
        -- (不吃冻结的目标：无 freezable 组件时跳过冻结、仅保留伤害)
        target._devourer_frost = math.min((target._devourer_frost or 0) + 1, FROSTBITE_STACKS)
        local frost_slow = is_boosted and FROSTBITE_SLOW_BOOST or FROSTBITE_SLOW
        if target.components.locomotor then
            target.components.locomotor:SetExternalSpeedMultiplier(self.inst, "devourer_frostbite", frost_slow)
        end
        -- 减速特效：目标染淡蓝色(colouradder 官方组件，减速解除自动恢复)
        if target.components.colouradder then
            target.components.colouradder:PushColour(self.inst, 0.35, 0.6, 1, 0.35)
        end
        if target._devourer_frost_end_task == nil then
            target._devourer_frost_end_task = target:DoTaskInTime(FROSTBITE_SLOW_DURATION, function()
                target._devourer_frost = nil
                if target.components.locomotor then
                    target.components.locomotor:RemoveExternalSpeedMultiplier(self.inst, "devourer_frostbite")
                end
                if target.components.colouradder then
                    target.components.colouradder:PopColour(self.inst)
                end
                target._devourer_frost_end_task = nil
            end)
        end
        if target._devourer_frost >= FROSTBITE_STACKS then
            -- 第8层：冻结 + 伤害，清空层数并恢复速度
            target._devourer_frost = nil
            if target._devourer_frost_end_task then
                target._devourer_frost_end_task:Cancel()
                target._devourer_frost_end_task = nil
            end
            if target.components.locomotor then
                target.components.locomotor:RemoveExternalSpeedMultiplier(self.inst, "devourer_frostbite")
            end
            if target.components.colouradder then
                target.components.colouradder:PopColour(self.inst)
            end
            if target.components.freezable then
                target.components.freezable:AddColdness(100, 3)
            end
            if target_combat and player and player.components.combat then
                -- 取完整攻击力(含武器+加成)并乘倍率；像素武器走特殊伤害通道，见 GetAttackDamage
                local atk = GetAttackDamage(player.components.combat, target, weapon, FROSTBITE_DMG_MULT * effect_boost * multiplier)
                if atk > 0 then
                    target_combat:GetAttacked(player, atk, weapon, nil, nil)
                end
            end
        end
    elseif effect == "poison" then
        -- 虹吸毒：固定1层，每秒造成 1%目标最大生命 的普通伤害(受护甲/减免克制)，并回复其中一半
        -- 固定持续3秒(从第一次命中起算，不续毒，避免一直掉血)
        target._devourer_poison = 1
        target._devourer_poison_attacker = player
        target._devourer_poison_mult = multiplier * effect_boost
        TintTarget(self.inst, target, 0.2, 0.8, 0.3, 0.3)  -- 绿色毒特效(目标染绿)
        if target._devourer_poison_task == nil then
            target._devourer_poison_task = target:DoPeriodicTask(1, PoisonTick)
        end
        if target._devourer_poison_end_task == nil then
            target._devourer_poison_end_task = target:DoTaskInTime(POISON_DURATION, function()
                add_utils.debug_print(string.format("[毒] 3秒结束: 层数清零, 目标=%s", tostring(target)))
                UntintTarget(self.inst, target)  -- 清除绿色毒染
                target._devourer_poison = nil
                target._devourer_poison_attacker = nil
                target._devourer_poison_mult = nil
                if target._devourer_poison_task then
                    target._devourer_poison_task:Cancel()
                    target._devourer_poison_task = nil
                end
                target._devourer_poison_end_task = nil
            end)
        end
        add_utils.debug_print(string.format("[毒] 命中: 层数=%d, 目标=%s", target._devourer_poison, tostring(target)))
    elseif effect == "planar10" then
        -- 橙宝石：位面伤害(无视护甲)，取 max(15, 物理攻击力×25%)，随装备成长
        local planar = ORANGE_PLANAR
        if player and player.components.combat then
            -- 取完整攻击力(含武器、externaldamage 等加成)；像素武器见 GetAttackDamage
            local atk = GetAttackDamage(player.components.combat, target, weapon, 1)
            if atk and atk * ORANGE_PLANAR_PCT > planar then
                planar = atk * ORANGE_PLANAR_PCT
            end
        end
        if target_combat then
            target_combat:GetAttacked(player, 0, weapon, nil, { planar = planar * multiplier * effect_boost })
        end
    end
end
-- 被击中事件监听
function Devourer:On_Attacked(player, data)
    -- add_utils.debug_print("[Devourer OnHit] 触发被击中事件")
    if self and data and not data.redirected and player and player.components.health and not player.components.health:IsDead() then
        local stats = self.stats
        local inst = self.inst
        if stats and inst then
            if stats.aoereflect and stats.aoereflect > 0 and self.control_switch.Reflect >= 3 then   -- aoe反伤
                AoeReflect(player, data, self)
            end
            if stats.forcefield and inst._pseudo_invincible then    -- 铥矿头无敌
                inst._pseudo_invincible.TryActivate(data)
            end
            if stats.rocky_block_sound then
                player.SoundEmitter:PlaySound("dontstarve/wilson/hit_rockyboss")
            end
            if stats.wintersfeast_scare then
                self:DoWinterFeastScare(player)
            end
        end
    end
    -- add_utils.debug_print("[Devourer OnHit] 触发被击中事件结束")
end

-- 叮当盔甲：格挡(护甲/盾挡住伤害)时触发
function Devourer:On_Blocked(player, data)
    if self and player and player.components.health and not player.components.health:IsDead() then
        local stats = self.stats
        if stats and stats.wintersfeast_scare then
            self:DoWinterFeastScare(player)
        end
    end
end

-- 叮当盔甲：受击/格挡时恐慌周围普通生物(官方 armor_wintersfeastbug 同款逻辑：
-- 半径 5.5+角色碰撞半径、恐慌 8 秒、只对可恐慌的普通生物生效、排除 epic/wintersfeastbug)。
-- 官方没有冷却，这里留了 WINTERFEAST_SCARE_COOLDOWN 常量可按需加。
function Devourer:DoWinterFeastScare(owner)
    if owner == nil or not owner:IsValid() or owner.Transform == nil then return end
    local now = GetTime()
    if WINTERFEAST_SCARE_COOLDOWN > 0 and now - (self._last_scare_time or -9999) < WINTERFEAST_SCARE_COOLDOWN then
        return
    end
    self._last_scare_time = now

    local x, y, z = owner.Transform:GetWorldPosition()
    if PrefabExists ~= nil and PrefabExists("armor_wintersfeastbug_hit") then
        local fx = SpawnPrefab("armor_wintersfeastbug_hit")
        if fx ~= nil then
            fx.Transform:SetPosition(x, y, z)
        end
    end
    if owner.SoundEmitter ~= nil then
        owner.SoundEmitter:PlaySound("dontstarve/wilson/hit_bell")
    end

    local panickedanyone = false
    local rad = (TUNING.ARMORWINTERSFEASTBUG_SCARERADIUS or 5.5)
        + (owner.GetPhysicsRadius ~= nil and owner:GetPhysicsRadius(0) or 0)
    for _, v in ipairs(TheSim:FindEntities(x, y, z, rad, { "_combat", "_health" }, { "INLIMBO", "epic", "wintersfeastbug" })) do
        if v ~= owner and not (IsEntityDead(v) or v:IsInLimbo()) then
            if v.components.hauntable ~= nil and v.components.hauntable.panicable then
                if v.components.sleeper ~= nil then
                    v:DoTaskInTime(math.random(), function(target)
                        if target:IsValid() and target.components.sleeper ~= nil then
                            target.components.sleeper:WakeUp()
                        end
                    end)
                end
                v.components.hauntable:Panic(TUNING.ARMORWINTERSFEASTBUG_PANICTIME or 8)
                if v.brain ~= nil then
                    v.brain:ForceUpdate()
                end
                panickedanyone = true
            end
        end
    end
    if panickedanyone then
        owner:PushEvent("ms_wintersfeastbugarmorring")
    end
end
-- 复活
function Devourer:Rebirth(player)
    if player and player:HasTag("player") and player:HasTag("playerghost") then    
        player:PushEvent("respawnfromghost")  -- 强制复活
        self.inst.components.talker:Say(STRINGS.DP_DevourerPack.OTHERS.REBIRTH)
        if self.inst.components.hauntable then
            self.inst:RemoveComponent("hauntable")
        end
        self:SetEnabFalse("amulet", true)
    end
end

function Devourer:CheckSuit(suitKey, stats) -- 检查套装是否启用
    -- 检查 self 和 self.stats 是否存在
    if not self or not suitKey then
        return false
    end
    if not stats then
        stats = self.stats or {}
    end
    -- 检查套装配置是否存在
    local suitConfig = add_configs.suits[suitKey]
    if not suitConfig then
        return false
    end
    -- 检查当前套装数量
    local currentCount = stats[suitKey] or 0
    -- 检查是否满足等级或允许效果
    local allowed = false
    if self.packlv.level == 3 then
        allowed = true
    elseif self._allowed_effects and self._allowed_effects[self.packlv.level] then
        allowed = self._allowed_effects[self.packlv.level][suitKey] or false
    end
    -- 最终判断
    local result = false
    if suitConfig.max then
        -- 简单格式：{ max = N }
        result = (currentCount >= suitConfig.max) and allowed
    elseif suitConfig.tiers then
        -- 分段格式：{ type = "stack"/"max", tiers = {...} }
        -- 只要有任意分段满足就算激活
        for tierCount, _ in pairs(suitConfig.tiers) do
            if currentCount >= tierCount then
                result = true
                break
            end
        end
        result = result and allowed
    end
    -- add_utils.debug_print(string.format("[Devourer CheckSuit] 套装检查: %s, 当前数量: %d, 配置: %s, 允许效果: %s, 结果: %s",
    --     suitKey, currentCount, suitConfig.max and ("max="..suitConfig.max) or "tiers", tostring(allowed), tostring(result)))

    return result
end

-- 分段套装效果取值：数值原样，boolean 标记位按 1/0 归一(分段配置里 `husk_guard = true` 这类只做能力标记)
local function TierValue(value)
    if type(value) == "number" then
        return value
    end
    return value and 1 or 0
end

-- 获取套装分段效果
function Devourer:GetSuitTiers(suitKey, stats)
    if not self or not suitKey then
        return nil
    end
    if not stats then
        stats = self.stats or {}
    end
    local suitConfig = add_configs.suits[suitKey]
    if not suitConfig or not suitConfig.tiers then
        return nil
    end
    local currentCount = stats[suitKey] or 0
    local suitType = suitConfig.type or "max" -- 默认最大模式
    local result = {}
    if suitType == "stack" then
        -- 叠加模式：累加所有满足的分段
        for tierCount, tierEffects in pairs(suitConfig.tiers) do
            if currentCount >= tierCount then
                for statKey, statValue in pairs(tierEffects) do
                    -- 分段效果里允许写"纯标记位"(husk_guard 这类能力开关，suitutil.FormatEffects 也是按 boolean 处理)。
                    -- 标记位不是背包属性，统一归一到 0/1 再累加；否则 += boolean 会把整个 Upgrade 打断。
                    result[statKey] = (result[statKey] or 0) + TierValue(statValue)
                end
            end
        end
    else -- "max"
        -- 最大模式：只取最高满足的分段
        local maxTier = 0
        local maxEffects = nil
        for tierCount, tierEffects in pairs(suitConfig.tiers) do
            if currentCount >= tierCount and tierCount > maxTier then
                maxTier = tierCount
                maxEffects = tierEffects
            end
        end
        if maxEffects then
            for statKey, statValue in pairs(maxEffects) do
                result[statKey] = TierValue(statValue)
            end
        end
    end
    return result
end

-- 棋圣：发条跟随上限加值。source 用背包实体，和机器人棋圣电路的 SetBonus(wx, ...) 是不同来源，
-- SourceModifierList 按来源相加，所以两边叠加而互不覆盖；
-- 玩家身上没有 clockworktracker 时按需添加(官方结交路径同样是这么加的，clockwork_common.lua:248)
function Devourer:UpdateChessBonus(owner, stats)
    if not (owner and owner:IsValid() and owner.components) then return end
    local bonus = stats and stats.chess_bonus or 0
    local tracker = owner.components.clockworktracker
    if bonus <= 0 then
        if tracker then
            tracker:SetBonus(self.inst, nil, "devourerpack_chess") -- 官方清额度也是传 nil(chess_deactivate)
        end
        return
    end
    if tracker == nil then
        owner:AddComponent("clockworktracker")
        tracker = owner.components.clockworktracker
        if tracker == nil then return end
    end
    tracker:SetBonus(self.inst, bonus, "devourerpack_chess")
end

-- 解绑武器加成
local function UnbindWeaponBonus(owner, inst)
    if owner._dev_equip_weapon and owner._dev_equip_weapon:IsValid() then
        if owner._dev_equip_weapon.components.damagetypebonus then
            owner._dev_equip_weapon.components.damagetypebonus:RemoveBonus("shadow_aligned", inst, TUNING.DEVOURER_PACK_WEAPON_BONUS.KEY)
            owner._dev_equip_weapon.components.damagetypebonus:RemoveBonus("lunar_aligned", inst, TUNING.DEVOURER_PACK_WEAPON_BONUS.KEY)
        end
    end
    owner._dev_equip_weapon = nil
end
-- 解绑空手加成
local function UnbindOwnerBonus(owner, inst)
    if owner.components.damagetypebonus then
        owner.components.damagetypebonus:RemoveBonus("shadow_aligned", inst, TUNING.DEVOURER_PACK_WEAPON_BONUS.KEY)
        owner.components.damagetypebonus:RemoveBonus("lunar_aligned", inst, TUNING.DEVOURER_PACK_WEAPON_BONUS.KEY)
    end
end
local function AddDevourerBouns(self, weapon)
    local stats = self.stats
    local inst = self.inst
    if self:CheckSuit("dreadstone", stats) then
        if not weapon.components.damagetypebonus then
            weapon:AddComponent("damagetypebonus")
        end
        weapon.components.damagetypebonus:AddBonus("lunar_aligned", inst, TUNING.DEVOURER_PACK_WEAPON_BONUS.VS_LUNAR, TUNING.DEVOURER_PACK_WEAPON_BONUS.KEY)
    end
    if self:CheckSuit("lunarplant", stats) then
        if not weapon.components.damagetypebonus then
            weapon:AddComponent("damagetypebonus")
        end
        weapon.components.damagetypebonus:AddBonus("shadow_aligned", inst, TUNING.DEVOURER_PACK_WEAPON_BONUS.VS_SHADOW, TUNING.DEVOURER_PACK_WEAPON_BONUS.KEY)
    end
end
-- 装备物品时：绑定武器加成、保护帽子耐久
function Devourer:OnEquipItem(owner, inst, data)
    if not (self and self.stats) then return end

    if data and data.eslot == EQUIPSLOTS.HANDS then
        add_utils.debug_print("[OnEquipItem] HANDS equip, item=" .. tostring(data.item))
        UnbindWeaponBonus(owner, inst)
        UnbindOwnerBonus(owner, inst)
        local weapon = owner.components.inventory and owner.components.inventory:GetEquippedItem(EQUIPSLOTS.HANDS)
        if weapon then
            AddDevourerBouns(self, weapon)
        else
            AddDevourerBouns(self, owner)
        end
        owner._dev_equip_weapon = weapon
    end

    if data and data.eslot == EQUIPSLOTS.HEAD then
        add_utils.debug_print("[OnEquipItem] HEAD equip, item=" .. tostring(data.item) .. ", stronghead=" .. tostring(self:CheckSuit("stronghead")))
        if self:CheckSuit("stronghead") then
            local hat = data.item
            if hat then
                self:ProtectHatDurability(hat)
                owner._dev_protected_hat = hat
            end
        end
    end
end

-- 卸下物品时：解绑武器加成、恢复帽子耐久
function Devourer:OnUnequipItem(owner, inst, data)
    if not (self and self.stats) then return end

    if data and data.eslot == EQUIPSLOTS.HANDS then
        add_utils.debug_print("[OnUnequipItem] HANDS unequip, item=" .. tostring(data.item))
        UnbindWeaponBonus(owner, inst)
        UnbindOwnerBonus(owner, inst)
        local weapon = owner.components.inventory and owner.components.inventory:GetEquippedItem(EQUIPSLOTS.HANDS)
        if weapon then
            AddDevourerBouns(self, weapon)
        else
            AddDevourerBouns(self, owner)
        end
        owner._dev_equip_weapon = weapon
    end

    if data and data.eslot == EQUIPSLOTS.HEAD then
        add_utils.debug_print("[OnUnequipItem] HEAD unequip, item=" .. tostring(data.item))
        local hat = owner._dev_protected_hat
        if hat and (hat._dev_original_maxfuel or hat._dev_original_totaluses
            or hat._dev_original_perish_time or hat._dev_original_armor_max) then
            add_utils.debug_print("[OnUnequipItem] restoring hat durability for " .. tostring(hat))
            self:RestoreHatDurability(hat)
        end
        owner._dev_protected_hat = nil
    end
end

local MaxDurability = 999999999999999-- 超过 2^53 才可能丢失精度，所以最多15个9
-- 保护帽子耐久度：装备时放大耐久上限
function Devourer:ProtectHatDurability(hat)
    add_utils.debug_print("[ProtectHatDurability] called, hat=" .. tostring(hat) .. ", prefab=" .. tostring(hat and hat.prefab)
        .. ", already_protected=" .. tostring(hat and (hat._dev_original_maxfuel or hat._dev_original_totaluses or hat._dev_original_perish_time or hat._dev_original_armor_max)))
    -- 如果已经修改过，不覆盖原始值(避免 EquipUpdate 多次调用时把 math.huge 存成"原始值")
    if hat._dev_original_maxfuel or hat._dev_original_totaluses or hat._dev_original_perish_time or hat._dev_original_armor_max then
        add_utils.debug_print("[ProtectHatDurability] already protected, skip")
        return
    end

    if hat.components.fueled and hat.components.fueled.maxfuel and hat.components.fueled.maxfuel > 0 then
        add_utils.debug_print("[ProtectHatDurability] fueled: saving maxfuel=" .. tostring(hat.components.fueled.maxfuel) .. ", percent=" .. tostring(hat.components.fueled:GetPercent()))
        hat._dev_original_maxfuel = hat.components.fueled.maxfuel
        hat._dev_original_fuel_percent = hat.components.fueled:GetPercent()
        hat.components.fueled.maxfuel = MaxDurability
        hat.components.fueled:SetPercent(hat._dev_original_fuel_percent)
    end

    if hat.components.finiteuses and hat.components.finiteuses.total and hat.components.finiteuses.total > 0 then
        add_utils.debug_print("[ProtectHatDurability] finiteuses: saving total=" .. tostring(hat.components.finiteuses.total) .. ", percent=" .. tostring(hat.components.finiteuses:GetPercent()))
        hat._dev_original_totaluses = hat.components.finiteuses.total
        hat._dev_original_uses_percent = hat.components.finiteuses:GetPercent()
        hat.components.finiteuses:SetMaxUses(MaxDurability)
        hat.components.finiteuses:SetPercent(hat._dev_original_uses_percent)
    end

    if hat.components.perishable and hat.components.perishable.perishtime and hat.components.perishable.perishtime > 0 then
        add_utils.debug_print("[ProtectHatDurability] perishable: saving perishtime=" .. tostring(hat.components.perishable.perishtime) .. ", percent=" .. tostring(hat.components.perishable:GetPercent()))
        hat._dev_original_perish_time = hat.components.perishable.perishtime
        hat._dev_original_perish_percent = hat.components.perishable:GetPercent()
        hat.components.perishable:SetPerishTime(MaxDurability)
        hat.components.perishable:SetPercent(hat._dev_original_perish_percent)
    end

    if hat.components.armor and hat.components.armor.maxcondition and hat.components.armor.maxcondition > 0 then
        add_utils.debug_print("[ProtectHatDurability] armor: saving maxcondition=" .. tostring(hat.components.armor.maxcondition) .. ", condition=" .. tostring(hat.components.armor.condition))
        hat._dev_original_armor_max = hat.components.armor.maxcondition
        hat._dev_original_armor_percent = hat.components.armor.condition / hat.components.armor.maxcondition
        hat.components.armor.maxcondition = MaxDurability
        hat.components.armor.condition = MaxDurability
    end
    add_utils.debug_print("[ProtectHatDurability] done, saved flags: maxfuel=" .. tostring(hat._dev_original_maxfuel) .. ", totaluses=" .. tostring(hat._dev_original_totaluses) .. ", perish=" .. tostring(hat._dev_original_perish_time) .. ", armor=" .. tostring(hat._dev_original_armor_max))
end

-- 恢复帽子原始耐久度：卸下时恢复
function Devourer:RestoreHatDurability(hat)
    add_utils.debug_print("[RestoreHatDurability] called, hat=" .. tostring(hat) .. ", prefab=" .. tostring(hat and hat.prefab)
        .. ", saved_maxfuel=" .. tostring(hat and hat._dev_original_maxfuel)
        .. ", saved_totaluses=" .. tostring(hat and hat._dev_original_totaluses)
        .. ", saved_perish=" .. tostring(hat and hat._dev_original_perish_time)
        .. ", saved_armor=" .. tostring(hat and hat._dev_original_armor_max))
    if hat.components.fueled and hat._dev_original_maxfuel then
        add_utils.debug_print("[RestoreHatDurability] restoring fueled: maxfuel=" .. tostring(hat._dev_original_maxfuel) .. ", percent=" .. tostring(hat._dev_original_fuel_percent))
        hat.components.fueled.maxfuel = hat._dev_original_maxfuel
        hat.components.fueled:SetPercent(hat._dev_original_fuel_percent)
        hat._dev_original_maxfuel = nil
        hat._dev_original_fuel_percent = nil
    end

    if hat.components.finiteuses and hat._dev_original_totaluses then
        add_utils.debug_print("[RestoreHatDurability] restoring finiteuses: total=" .. tostring(hat._dev_original_totaluses) .. ", percent=" .. tostring(hat._dev_original_uses_percent))
        hat.components.finiteuses:SetMaxUses(hat._dev_original_totaluses)
        hat.components.finiteuses:SetPercent(hat._dev_original_uses_percent)
        hat._dev_original_totaluses = nil
        hat._dev_original_uses_percent = nil
    end

    if hat.components.perishable and hat._dev_original_perish_time then
        add_utils.debug_print("[RestoreHatDurability] restoring perishable: perishtime=" .. tostring(hat._dev_original_perish_time) .. ", percent=" .. tostring(hat._dev_original_perish_percent))
        -- 恢复到原始腐烂时间
        hat.components.perishable:SetPerishTime(hat._dev_original_perish_time)
        hat.components.perishable:SetPercent(hat._dev_original_perish_percent)
        hat._dev_original_perish_time = nil
        hat._dev_original_perish_percent = nil
    end

    -- 恢复护甲类头部装备
    if hat.components.armor and hat._dev_original_armor_max then
        add_utils.debug_print("[RestoreHatDurability] restoring armor: maxcondition=" .. tostring(hat._dev_original_armor_max) .. ", percent=" .. tostring(hat._dev_original_armor_percent))
        hat.components.armor.maxcondition = hat._dev_original_armor_max
        hat.components.armor.condition = hat._dev_original_armor_max * hat._dev_original_armor_percent
        hat._dev_original_armor_max = nil
        hat._dev_original_armor_percent = nil
    end
    add_utils.debug_print("[RestoreHatDurability] done")
end
-- 新增：定义存储多来源修改值的表结构
local function InitSourceTables(owner)
    if not owner.slipperyfeet_sources then
        owner.slipperyfeet_sources = {
            decay_accel = {},  -- 存储各来源的decay_accel值
            threshold = {}     -- 存储各来源的threshold值
        }
    end
end


-- 开启特殊效果
-- 角色标签统一入口：只有"我们加的"才登记到 self.tags，卸下时只摘自己给的，
-- 避免误删其它系统/模组授予的同名标签。EquipUpdate / UnEquipUpdate / 风之力等共用。
function Devourer:AddPlayerTag(owner, tag, desc)
    if owner == nil or not owner:IsValid() or tag == nil then return end
    local stats = self.stats
    if stats == nil or not stats[tag] then return end
    if owner:HasTag(tag) then return end
    self.tags = self.tags or {}
    self.tags[tag] = true
    owner:AddTag(tag)
    add_utils.debug_print(string.format("[角色标签] 已添加: %s (%s)", tag, tostring(desc)))
end

function Devourer:RemovePlayerTag(owner, tag)
    if tag == nil or self.tags == nil or not self.tags[tag] then return end
    self.tags[tag] = nil
    if owner ~= nil and owner:IsValid() and owner:HasTag(tag) then
        owner:RemoveTag(tag)
        add_utils.debug_print(string.format("[角色标签] 已移除: %s", tag))
    end
end

function Devourer:EquipUpdate(inst, owner)
    local stats = self and self.stats
    if stats then
        local attackother = false
        local hitother = false
        local attacked = false
        local equip = false
        local phasechange = false
        if not inst then 
            inst = self.inst
        end
        if inst and not owner then 
            owner = inst.components.inventoryitem.owner
        end
        if not (inst and owner and owner:HasTag("player")) then
            return
        end
        add_utils.debug_print("EquipUpdate owner:",owner.GUID,",player:",owner:HasTag("player"),",prefab:",owner.prefab or "nil")
        if not self.PLAYER[GetStatOwnerId(owner)] then
            self.PLAYER[GetStatOwnerId(owner)] = {}
        end

        if stats.planardefense and stats.planardefense > 0 then
            if not owner.components.planardefense then
                owner:AddComponent("planardefense")
            end
            owner.components.planardefense:AddBonus(inst, stats.planardefense, "devourer_pack")
        end

        if stats.externaldamage and stats.externaldamage > 0 and owner and owner.components.combat then
            owner.components.combat.externaldamagemultipliers:SetModifier(inst, 1 + stats.externaldamage)
        end

        -- 发光
        if stats.light and stats.light > 0 then
            self:ChangeLight()  -- 开启光照
        end

        -- 饥饿速度
        if stats.hunger_rate and stats.hunger_rate > 0 and owner.components.hunger then
            local hunger_rate = stats.hunger_rate
            hunger_rate = math.max(1 - hunger_rate, 0.1)
            owner.components.hunger.burnratemodifiers:SetModifier(inst, hunger_rate, "devourer_pack")
        end

        -- 保暖/隔热
        if ((stats.kw and stats.kw > 0) or (stats.kc and stats.kc > 0)) and owner.components.temperature then
            shared.monitor_temperature(self, owner)
        end

        -- 85%以上精神值，攻击有虚影跟随攻击，onattackother表示攻击开始时(动画阶段)
        if stats.gestaltattack then
            attackother = true
            if inst._onsanity then
                inst:RemoveEventCallback("sanitydelta", inst._onsanity, owner)
                inst._onsanity = nil
            end
            if owner.components.sanity then
                inst._onsanity = function() on_sanity_change(inst, owner) end
                inst:ListenForEvent("sanitydelta", inst._onsanity, owner)
                -- 初始检查精神值状态
                local sanity = owner.components.sanity:GetPercent() or 0
                if sanity > TUNING.SANITY_BECOME_ENLIGHTENED_THRESH then
                    activate_alterguardian(inst, owner)
                end
            end
        end

        -- 力场护盾(铥矿头)，attacked表示被攻击
        if stats.forcefield then
            attacked = true
            if inst._pseudo_invincible then
                inst._pseudo_invincible = nil
            end
            -- 初始化铥矿头功能
            inst._pseudo_invincible = CreatePseudoInvincibilitySystem(self, owner)
        end

        -- 叮当盔甲：被攻击/格挡时恐慌周围普通生物(同时需要 attacked + blocked 事件)
        if stats.wintersfeast_scare then
            attacked = true
        end
        
        -- 骨头盔甲免伤
        if stats.resistance then
            local resistanceSystem = SetupResistanceSystem(inst, stats.shield_cd_reduce)
            inst.components.cooldown.onchargedfn = resistanceSystem.OnChargedFn
            
            -- 卸下再装备上5秒冷却，正常使用20秒冷却
            inst.components.cooldown:StartCharging(5)
        end

        -- 增加视野距离
        if stats.extraview and stats.extraview > 0 and owner.isplayer and TUNING.DEVOURER_PACK_EFFECT.EXTRAVIEW > 0 then
            local max_extraview = stats.extraview
            if TUNING.DEVOURER_PACK_EFFECT.EXTRAVIEW >= 0 then
                max_extraview = math.min(TUNING.DEVOURER_PACK_EFFECT.EXTRAVIEW, stats.extraview)
            end
            owner:AddCameraExtraDistance(inst, max_extraview, "devourer_pack")
        end

        -- 理智下降抗性
        if stats.saresistance and stats.saresistance > 0 and owner.components.sanity then
            local saresistance = math.max(1 - stats.saresistance, 0) -- 这里的值是百分比，0-1之间，0.1即是只受到10%影响，譬如原本每分钟下降10，现在下降1
            owner.components.sanity.neg_aura_modifiers:SetModifier(inst, saresistance)
        end

        -- 蜘蛛巢不减速
        if stats.creep and owner.components.locomotor then
            owner.components.locomotor:SetTriggersCreep(false)
        end

        -- 吸血,onhitother表示攻击命中后(伤害计算完成)
        if stats.bloodsucking and stats.bloodsucking > 0 then
            hitother = true
        end
        if stats.fixed_bloodsucking and stats.fixed_bloodsucking > 0 then
            hitother = true
        end

        -- 食物限制解除
        if stats.vegetarian or stats.carnivore or stats.cookperson then
            -- 保存原始饮食设置
            if not self.PLAYER[GetStatOwnerId(owner)].original_diet then
                self.PLAYER[GetStatOwnerId(owner)].original_diet = {
                    caneat = owner.components.eater and owner.components.eater.caneat or nil,
                    preferseating = owner.components.eater and owner.components.eater.preferseating or nil
                }
            end
            
            -- 临时修改饮食设置
            if owner.components.eater then
                -- 根据角色类型和背包属性来修改饮食设置
                local original_caneat = self.PLAYER[GetStatOwnerId(owner)].original_diet.caneat or {}
                local original_preferseating = self.PLAYER[GetStatOwnerId(owner)].original_diet.preferseating or {}
                
                -- 创建新的饮食设置，包含原始类型
                local new_caneat = {}
                local new_preferseating = {}
                
                -- 添加原始类型
                for _, v in ipairs(original_caneat) do
                    table.insert(new_caneat, v)
                end
                for _, v in ipairs(original_preferseating) do
                    table.insert(new_preferseating, v)
                end
                
                -- 根据角色类型和背包属性添加相应的食物类型
                local player_prefab = owner.prefab
                
                -- 薇格弗德：添加素食
                if player_prefab == "wigfrid" and stats.vegetarian then
                    local has_vegetarian = false
                    for _, v in ipairs(new_caneat) do
                        if v == FOODGROUP.VEGETARIAN then
                            has_vegetarian = true
                            break
                        end
                    end
                    if not has_vegetarian then
                        table.insert(new_caneat, FOODGROUP.VEGETARIAN)
                    end
                    
                    has_vegetarian = false
                    for _, v in ipairs(new_preferseating) do
                        if v == FOODGROUP.VEGETARIAN then
                            has_vegetarian = true
                            break
                        end
                    end
                    if not has_vegetarian then
                        table.insert(new_preferseating, FOODGROUP.VEGETARIAN)
                    end
                end
                
                -- 沃特：添加肉食
                if player_prefab == "wurt" and stats.carnivore then
                    local has_meat = false
                    for _, v in ipairs(new_caneat) do
                        if v == FOODGROUP.MEAT then
                            has_meat = true
                            break
                        end
                    end
                    if not has_meat then
                        table.insert(new_caneat, FOODGROUP.MEAT)
                    end
                    
                    has_meat = false
                    for _, v in ipairs(new_preferseating) do
                        if v == FOODGROUP.MEAT then
                            has_meat = true
                            break
                        end
                    end
                    if not has_meat then
                        table.insert(new_preferseating, FOODGROUP.MEAT)
                    end
                end
                
                -- 不挑食：允许所有食物
                if stats.cookperson then
                    owner.components.eater:SetDiet({ FOODGROUP.OMNI }, { FOODGROUP.OMNI })
                else
                    -- 应用修改后的饮食设置
                    owner.components.eater:SetDiet(new_caneat, new_preferseating)
                end
            end
        end

        -- 添加三维上限
        AddStatMax(self, owner, "hp", stats.hp)
        AddStatMax(self, owner, "sanity", stats.sanity)
        AddStatMax(self, owner, "hunger", stats.hunger)
        -- 首次装备已处理完三项；之后新增三维加成按正常路径叠加
        self._stat_legacy = nil

        -- 火焰伤害减免
        if stats.firedreduction and stats.firedreduction > 0 and owner.components.health ~= nil and owner.components.health.externalfiredamagemultipliers then
            local firedrate = math.max(1 - stats.firedreduction, 0)
            owner.components.health.externalfiredamagemultipliers:SetModifier(inst, firedrate)
        end

        -- 昏睡抗性
        if stats.sleep_res and stats.sleep_res > 0 and owner.components.grogginess then
            owner.components.grogginess:AddResistanceSource("devourer_pack", stats.sleep_res)
        end
        
        -- 冰冻抗性
        if stats.freeze_res and stats.freeze_res > 0 and owner.components.freezable then
            if not inst._original_freeze_res then
                inst._original_freeze_res = owner.components.freezable.resistance or 1
            end
            owner.components.freezable:SetResistance(inst._original_freeze_res + stats.freeze_res) 
        end

        -- 诅咒解析
        if self:CheckSuit("monkey_token") then
            -- 设置诅咒物品清除，初始化检查物品栏
            local function DestroyCursedTokens()
                if not owner or not owner.components.inventory then return end
                local has_monkey_token = false
                for k, item in pairs(owner.components.inventory.itemslots) do
                    if item:HasTag("monkey_token") then
                        has_monkey_token = true
                        break
                    end
                end
                if has_monkey_token or owner:HasTag("wonkey") then
                    RemoveMonkeyCurse(owner)
                end
            end
            -- 首次检查
            DestroyCursedTokens()
            -- 监听后续进入物品栏的物品
            if not inst._token_destroy_listener then
                inst._token_destroy_listener = function(owner, data)
                    if data and data.item and data.item:HasTag("monkey_token") then
                        RemoveMonkeyCurse(owner)
                    end
                end
                owner:ListenForEvent("itemget", inst._token_destroy_listener)
            end
        end
        
        -- aoe反伤
        if stats.aoereflect and stats.aoereflect > 0 then
            attacked = true
        end

        if stats.rocky_block_sound then
            attacked = true
        end

        if owner.components.combat and 
        ((stats.damage and stats.damage > 0) or (stats.spdamage and stats.spdamage > 0) or (stats.predamage and stats.predamage > 0))  then
            -- attackother = true
            hitother = true
        end

        -- 工作效率提升
        ApplyWorkBonus(owner, inst, stats.chopwork, ACTIONS.CHOP, true)
        ApplyWorkBonus(owner, inst, stats.minework, ACTIONS.MINE, true)
        ApplyWorkBonus(owner, inst, stats.hammerwork, ACTIONS.HAMMER, true)
        -- 沃尔夫冈力量流失
        if stats.mightiness and stats.mightiness > 0 and owner.components.mightiness then
            local mightiness_rate = math.max(1-stats.mightiness, 0)
            owner.components.mightiness.ratemodifiers:SetModifier(inst, mightiness_rate, "devourer_pack")
        end
        -- 建造消耗减少
        if stats.ingredientmod and stats.ingredientmod > 0 and owner.components.builder then
            local ingredientmod_rate = math.max(1-stats.ingredientmod, 0)
            -- 确保值合法，取最接近的预设值(因为官方的这个建造消耗减少固定是0,0.25,0.5,0.75,1，不是这几个会报错)
            if ingredientmod_rate > 0.75 then
                ingredientmod_rate = INGREDIENT_MOD_LOOKUP[4]
            elseif ingredientmod_rate > 0.5 then
                ingredientmod_rate = INGREDIENT_MOD_LOOKUP[3]
            elseif ingredientmod_rate > 0.25 then
                ingredientmod_rate = INGREDIENT_MOD_LOOKUP[2]
            elseif ingredientmod_rate > 0 then
                ingredientmod_rate = INGREDIENT_MOD_LOOKUP[1]
            else
                ingredientmod_rate = INGREDIENT_MOD_LOOKUP[0]
            end
            owner.components.builder.ingredientmod = ingredientmod_rate
        end
        -- 如履平地(蚁狮陷坑不减速)
        if stats.walksinkhole and owner.components.carefulwalker then
            if not inst.original_careful_speed then-- 记录原始值
                inst.original_careful_speed = owner.components.carefulwalker.carefulwalkingspeedmult
            end
            -- 设置速度为1(无减速)
            owner.components.carefulwalker:SetCarefulWalkingSpeedMultiplier(1)
        end
        -- 赋值逻辑：添加来源并取最大值
        -- 踏雪无痕(冰面不打滑)
        if stats.walkice and owner.components.slipperyfeet then
            InitSourceTables(owner)
            local sourceKey = "devourerpack"  -- 当前来源标识，可根据实际来源命名
            
            -- 处理decay_accel
            if not owner.original_sf_decay_accel then
                -- 首次记录原始值
                owner.original_sf_decay_accel = owner.components.slipperyfeet.decay_accel
            end
            -- 记录当前来源的值(这里0是该来源要设置的值)
            owner.slipperyfeet_sources.decay_accel[sourceKey] = 0
            -- 计算所有来源中的最大值并应用
            local max_decay = owner.original_sf_decay_accel
            for _, v in pairs(owner.slipperyfeet_sources.decay_accel) do
                if v > max_decay then
                    max_decay = v
                end
            end
            owner.components.slipperyfeet.decay_accel = max_decay

            -- 处理threshold
            if not owner.original_sf_threshold then
                -- 首次记录原始值
                owner.original_sf_threshold = owner.components.slipperyfeet.threshold
            end
            -- 记录当前来源的值(这里10000是该来源要设置的值)
            owner.slipperyfeet_sources.threshold[sourceKey] = 10000
            -- 计算所有来源中的最大值并应用
            local max_threshold = owner.original_sf_threshold
            for _, v in pairs(owner.slipperyfeet_sources.threshold) do
                if v > max_threshold then
                    max_threshold = v
                end
            end
            owner.components.slipperyfeet.threshold = max_threshold
        end
        -- ================================================
        -- 灵魂罐功能配置(仅对小恶魔角色有效)
        -- ================================================
        -- 说明：灵魂罐标签和canonlygoinpocket属性允许灵魂物品放入背包
        -- 这部分必须在装备方法中处理，因为非小恶魔角色使用会导致背包无法打开
        if owner.prefab == "wortox" and stats.souljar and not inst:HasTag("souljar") then
            -- 添加灵魂罐标签，允许灵魂放入
            -- inst:AddTag("souljar")
            inst.components.inventoryitem.canonlygoinpocket = true -- 灵魂物品会检查此属性
            
        elseif owner.prefab ~= "wortox" then
            -- 非小恶魔角色，移除灵魂罐功能
            inst:RemoveTag("souljar")
            inst.components.inventoryitem.canonlygoinpocket = false
        end

        -- 进食恢复 
        if owner.components.eater and stats.food_add and stats.food_add > 0 then
            if owner._devourer_set_food_add then    -- 如果是已经设置过的，则恢复原函数，因为这里会设置多次，如果不先恢复，会导致无限循环报错
                owner.components.eater.custom_stats_mod_fn = owner._original_eater_fn_devourer
                owner._original_eater_fn_devourer = nil
            end
            owner._devourer_set_food_add = true
            -- 保存原始函数
            if not owner._original_eater_fn_devourer and owner.components.eater.custom_stats_mod_fn then
                owner._original_eater_fn_devourer = owner.components.eater.custom_stats_mod_fn
            end
            -- 设置新的食物效果修改函数
            owner.components.eater.custom_stats_mod_fn = function(owner, health, hunger, sanity, food, feeder)
                -- 如果有原始函数且不是我们自己，防止无限循环报错
                if owner._original_eater_fn_devourer ~= nil then
                    health, hunger, sanity = owner._original_eater_fn_devourer(owner, health, hunger, sanity, food, feeder)
                end
                local food_add = 1 + stats.food_add
                -- 仅对正值应用加成
                return 
                    health and health > 0 and health * food_add or health,
                    hunger and hunger > 0 and hunger * food_add or hunger,
                    sanity and sanity > 0 and sanity * food_add or sanity
            end
        end

        if self:CheckSuit("shadow") then
            hitother = true
        end
        
        if self:CheckSuit("lunarplant") or self:CheckSuit("dreadstone") or self:CheckSuit("stronghead") then
            equip = true
        end
        
        -- 受伤减免：走 externalabsorbmodifiers(按来源key叠加，不覆盖其它装备/mod 设置的 absorb)
        if owner.components.health then
            local ext = owner.components.health.externalabsorbmodifiers
            local our_old = self._add_health_absor or 0
            -- ext 是加法列表，先扣掉自己上次的值，得到其它来源的份额
            local others = ext:Get() - our_old
            local value = 0
            if stats.health_absor and stats.health_absor > 0 then
                -- 总减伤上限 95%，只占用剩余份额
                value = math.max(0, math.min(stats.health_absor, 0.95 - others))
            end
            if value > 0 then
                ext:SetModifier(inst, value, "devourer_health_absor")
                self._add_health_absor = value
            else
                ext:RemoveModifier(inst, "devourer_health_absor")
                self._add_health_absor = nil
            end
        end
        
        -- 终止恐惧buff
        if stats.bravery_buff then
            phasechange = true
            -- 初始检查当前时间阶段
            if TheWorld.state.isday and not owner:HasDebuff("halloweenpotion_bravery_buff") then
                owner:AddDebuff("halloweenpotion_bravery_buff", "halloweenpotion_bravery_large_buff")
            end
        end

        if stats.steal then
            hitother = true
        end

        -- 精神状态恢复
        if self.control_switch.SanityChange and self.control_switch.SanityChange ~= 1 then -- 退出重进的时候才有用，因为脱掉的时候会直接重置为关闭，但是退出重进不会重置
            self:ChangeSanityStatus(self.control_switch.SanityChange)
        end

        -- 勋章兼容
        if stats.chaos_damage and stats.chaos_damage > 0 and stats.chaos_bonus and stats.chaos_bonus > 0 and self.mod.medal then
            if not owner.components.medal_chaosdamage then
                owner:AddComponent("medal_chaosdamage")
            end
            local medal_damage = stats.chaos_damage * stats.chaos_bonus * TUNING.DEVOURER_PACK_WEAPON_BONUS.MEDAL_DAMAGE_MULT
            inst.medal_CalcChaosDamage = function()
                return medal_damage
            end
            owner.components.medal_chaosdamage:SetCalcBonusDamageFn(inst.medal_CalcChaosDamage, TUNING.DEVOURER_PACK_WEAPON_BONUS.KEY)
        end

        -- 窃血抵抗：和棱镜mod兼容，叠加生效
        if stats.siv_blood_l_reducer and stats.siv_blood_l_reducer > 0 and self.mod.legion then
            local resist_value = stats.siv_blood_l_reducer -- 你的固定抵抗值，比如0.3
            local source_key = "devourer_pack" -- 你的装备唯一标识，避免和原mod冲突

            -- 1. 初始化窃血抵抗表(和原mod结构保持一致)
            if owner.siv_blood_l_reducer == nil then
                owner.siv_blood_l_reducer = {}
            end

            -- 2. 记录当前装备的抵抗值(独立来源，不覆盖原mod数据)
            owner.siv_blood_l_reducer[source_key] = resist_value

            -- 3. 计算叠加后的总抵抗值(模仿原mod加法逻辑)
            local total_resist = 0
            for _, v in pairs(owner.siv_blood_l_reducer) do
                total_resist = total_resist + v
            end

            -- 4. 赋值给总和字段，供原mod窃血逻辑读取
            owner.siv_blood_l_reducer_v = total_resist > 0 and total_resist or nil

            add_utils.debug_print(string.format("[窃血抵抗] 装备添加：来源=%s，固定值=%.2f，当前叠加总和=%.2f", 
                source_key, resist_value, total_resist))
        end
        
        -- 添加特殊标签(统一走 Devourer:AddPlayerTag)
        self:AddPlayerTag(owner, "moonstormevent_detector", "显示瓦格斯特夫")
        if self:CheckSuit("overlord") then
            -- 霸者神威：受击无硬直(SG 读取玩家字段，不占用角色标签名额)
            owner._devourer_overlord = true
        end
        self:AddPlayerTag(owner, "beefalo" ,"牛牛伪装")
        self:AddPlayerTag(owner, "batdisguise", "蝙蝠伪装")
        self:AddPlayerTag(owner, "spiderdisguise" ,"蜘蛛伪装")
        self:AddPlayerTag(owner, "rabbitdisguise" ,"兔子伪装")
        -- 鲨鱼伪装(霜鳍帽/小精灵帽)：官方同时挂 scarytooceanprey(海鱼逃跑) + sharkdisguise(鲨鱼不索敌)
        if stats.scarytooceanprey then
            self:AddPlayerTag(owner, "scarytooceanprey", "鲨鱼伪装")
            if not owner:HasTag("sharkdisguise") then
                self.tags = self.tags or {}
                self.tags.sharkdisguise = true
                owner:AddTag("sharkdisguise")
                add_utils.debug_print("[角色标签] 已添加: sharkdisguise (鲨鱼伪装)")
            end
        end
        self:AddPlayerTag(owner, "ghost_ally", "幽灵盟友")
        self:AddPlayerTag(owner, "master_crewman", "海盗水手")
        self:AddPlayerTag(owner, "boat_health_buffer", "海盗船长")   
        if self:CheckSuit("stronggrip") then
            self:AddPlayerTag(owner, "stronggrip", "强握")
        end
        if self:CheckSuit("fastbuilder") then
            self:AddPlayerTag(owner, "fastbuilder", "快速制作")
        end
        self:AddPlayerTag(owner, "houndfriend", "狗狗朋友") 
        -- 蜜蜂/杀人蜂的索敌 cantags 里有 insect，必须挂真实标签才会被无视(FindEntities 看不到 net_bool)
        self:AddPlayerTag(owner, "insect", "蜜蜂之友")
        self:AddPlayerTag(owner, "shadowdominance", "影怪无仇恨") 
        -- 风之力(羽毛扇+天气风向标)：套装齐 + 开关开 → 挂 notraptrigger；装备瞬间同步，不等 10 秒自愈
        self:UpdateWindForceTag()
        self:UpdateShadowLureTag()
        if self:CheckSuit("mightiness_mighty") then
            self:AddPlayerTag(owner, "mightiness_mighty", "强壮") 
        end
        if self:CheckSuit("princess_suit") then
            self:AddPlayerTag(owner, "chessfriend", "发条生物远距离不攻击") 
        end
        -- 棋圣：chessbff 在发条的索敌 cantags 里(clockwork_common.lua:91)，完全不进候选；
        -- stats 键和标签不同名，所以不走 AddPlayerTag 的 stats[tag] 判定
        if (stats.chess_noaggro or 0) > 0 and not owner:HasTag("chessbff") then
            self.tags.chessbff = true
            owner:AddTag("chessbff")
            add_utils.debug_print("[角色标签] 已添加: chessbff (棋圣·发条之友)")
        end
        -- 深埋之下联动：吞噬净化护符 → 挂毒蕈免疫标签(scripts/init/other_patches.lua 里的钩子读这个标签生效)
        if stats.bwb_fungus_immune then
            self:AddPlayerTag(owner, "bwb_fungus_immune", "毒蕈免疫")
        end
        -- 为爽而虐联动：吞噬暗影心房/附身暗影心房 → 挂恶魔植物免疫标签(other_patches 里的钩子读这个标签生效)
        if stats.devilplant_immune then
            self:AddPlayerTag(owner, "devilplant_immune", "恶魔植物免疫")
        end
        self:UpdateChessBonus(owner, stats)
        
        if attackother then -- 攻击事件监听
            if inst._onattack then -- 安全移除之前的回调(如果存在)
                inst:RemoveEventCallback("onattackother", inst._onattack, owner)
                inst._onattack = nil
            end
            inst._onattack = function(_, data) self:On_Attack(owner, data) end
            inst:ListenForEvent("onattackother", inst._onattack, owner)
        end
        
        if hitother then    -- 击中事件监听
            if inst._onhit then -- 每次加载的时候去掉之前的，因为这个可以重复，避免多个一起导致数据异常
                owner:RemoveEventCallback("onhitother", inst._onhit)
                inst._onhit = nil
            end
            inst._onhit = function(owner, data) 
                self:On_Hit(owner, data) 
            end
            owner:ListenForEvent("onhitother", inst._onhit)
        end

        if attacked then    -- 被击中事件监听
            if inst._on_attacked then
                inst:RemoveEventCallback("attacked", inst._on_attacked, owner)
                inst._on_attacked = nil
            end
            inst._on_attacked = function(owner, data)
                self:On_Attacked(owner, data)
            end
            inst:ListenForEvent("attacked", inst._on_attacked, owner)
            -- 叮当盔甲：格挡时也触发恐慌(官方 armor_wintersfeastbug 同款双事件)
            if stats.wintersfeast_scare then
                if inst._on_blocked then
                    inst:RemoveEventCallback("blocked", inst._on_blocked, owner)
                    inst._on_blocked = nil
                end
                inst._on_blocked = function(owner, data)
                    self:On_Blocked(owner, data)
                end
                inst:ListenForEvent("blocked", inst._on_blocked, owner)
            elseif inst._on_blocked then
                inst:RemoveEventCallback("blocked", inst._on_blocked, owner)
                inst._on_blocked = nil
            end
        end

        if equip then    -- 切换装备监听
            add_utils.debug_print("[EquipUpdate] equip=true, setting up equip/unequip listeners, inst=" .. tostring(inst))
            -- 清理旧的装备监听
            if inst._on_equip then
                add_utils.debug_print("[EquipUpdate] old _on_equip exists, removing first")
                inst:RemoveEventCallback("equip", inst._on_equip, owner)
                inst._on_equip = nil
            end
            if inst._on_unequip then
                add_utils.debug_print("[EquipUpdate] old _on_unequip exists, removing first")
                inst:RemoveEventCallback("unequip", inst._on_unequip, owner)
                inst._on_unequip = nil
            end
            -- 注册装备回调
            inst._on_equip = function(owner, data)
                self:OnEquipItem(owner, inst, data)
            end
            inst:ListenForEvent("equip", inst._on_equip, owner)
            -- 注册卸下回调
            inst._on_unequip = function(owner, data)
                self:OnUnequipItem(owner, inst, data)
            end
            inst:ListenForEvent("unequip", inst._on_unequip, owner)
            local current_hat = owner.components.inventory and owner.components.inventory:GetEquippedItem(EQUIPSLOTS.HEAD)
            add_utils.debug_print("[EquipUpdate] current_hat=" .. tostring(current_hat) .. ", stronghead=" .. tostring(self:CheckSuit("stronghead")))
            if current_hat and self:CheckSuit("stronghead") then
                -- 套装启用，保护帽子
                add_utils.debug_print("[EquipUpdate] calling ProtectHatDurability for " .. tostring(current_hat))
                self:ProtectHatDurability(current_hat)
                owner._dev_protected_hat = current_hat
            elseif current_hat and (current_hat._dev_original_maxfuel or current_hat._dev_original_totaluses
                or current_hat._dev_original_perish_time or current_hat._dev_original_armor_max) then
                -- 套装禁用，恢复帽子
                add_utils.debug_print("[EquipUpdate] stronghead disabled, restoring hat " .. tostring(current_hat))
                self:RestoreHatDurability(current_hat)
                owner._dev_protected_hat = nil
            end

            -- 初始化武器加成：装备背包时立即应用当前手部武器的加成
            UnbindWeaponBonus(owner, inst)
            UnbindOwnerBonus(owner, inst)
            local current_weapon = owner.components.inventory and owner.components.inventory:GetEquippedItem(EQUIPSLOTS.HANDS)
            if current_weapon then
                add_utils.debug_print("[EquipUpdate] initial weapon bonus on " .. tostring(current_weapon))
                AddDevourerBouns(self, current_weapon)
            else
                add_utils.debug_print("[EquipUpdate] initial weapon bonus on owner (empty hand)")
                AddDevourerBouns(self, owner)
            end
            owner._dev_equip_weapon = current_weapon
        else
            add_utils.debug_print("[EquipUpdate] equip=false, _on_equip listener NOT set up")
        end

        if phasechange then
            -- 移除可能存在的旧监听器
            if inst._on_phase_changed then
                inst:RemoveEventCallback("phasechanged", inst._on_phase_changed, TheWorld)
                inst._on_phase_changed = nil
            end
            -- 定义时间阶段变化回调
            inst._on_phase_changed = function(src, phase)
                add_utils.debug_print("[PhaseChanged] 当前阶段:", phase)
                if phase == "day" then
                    if stats.bravery_buff then
                        owner:AddDebuff("halloweenpotion_bravery_buff", "halloweenpotion_bravery_large_buff")
                    end
                end
            end
            inst:ListenForEvent("phasechanged", inst._on_phase_changed, TheWorld)
        end
        
        -- 解锁科技，使用官方builder组件的原生属性
        if TUNING.DEVOURER_TECH and owner.components.builder then
            local builder = owner.components.builder
            
            -- 记录原始加成值，以便卸下时恢复
            if not self._original_tech_bonuses then
                self._original_tech_bonuses = {
                    science_bonus = builder.science_bonus or 0,
                    magic_bonus = builder.magic_bonus or 0,
                    seafaring_bonus = builder.seafaring_bonus or 0,
                    ancient_bonus = builder.ancient_bonus or 0,
                    celestial_bonus = builder.celestial_bonus or 0,
                    shadowforging_bonus = builder.shadowforging_bonus or 0,
                    lunarforging_bonus = builder.lunarforging_bonus or 0
                }
            end
            
            -- 科学机器和炼金引擎 - 科学科技加成
            if stats.recipe1 then
                builder.science_bonus = math.max(builder.science_bonus or 0, 1)
            end
            if stats.recipe2 then
                builder.science_bonus = math.max(builder.science_bonus or 0, 2)
            end
            
            -- 智囊团 - 航海科技加成
            if stats.recipe1_boat then
                builder.seafaring_bonus = math.max(builder.seafaring_bonus or 0, 2)
            end
            
            -- 灵子分解器和暗影操控器 - 魔法科技加成
            if stats.recipe1_magic then
                builder.magic_bonus = math.max(builder.magic_bonus or 0, 2)
            end
            if stats.recipe2_magic then
                builder.magic_bonus = math.max(builder.magic_bonus or 0, 3)
            end
            
            -- 远古伪科学站 - 古代科技加成
            if stats.recipe_ancient then
                builder.ancient_bonus = math.max(builder.ancient_bonus or 0, 4)
            end
            
            -- 天体宝珠、天体圣殿/天体祭坛 - 天体科技加成
            if stats.recipe1_moon then
                builder.celestial_bonus = math.max(builder.celestial_bonus or 0, 1)
            end
            if stats.recipe2_moon then
                builder.celestial_bonus = math.max(builder.celestial_bonus or 0, 3)
            end
            
            -- 辉煌铁匠铺 - 月面锻造科技加成
            if stats.recipe_lunar then
                builder.lunarforging_bonus = math.max(builder.lunarforging_bonus or 0, 2)
            end
            
            -- 暗影术基座 - 暗影锻造科技加成
            if stats.recipe_shadow then
                builder.shadowforging_bonus = math.max(builder.shadowforging_bonus or 0, 2)
            end
            
            -- 触发科技树变化事件，更新制作栏
            owner:PushEvent("refreshcrafting")

            add_utils.debug_print(string.format("[科技解锁] 科技加成 - 科学: %d, 魔法: %d, 航海: %d, 远古: %d, 天体: %d, 月面锻造: %d, 暗影锻造: %d",
                builder.science_bonus or 0,
                builder.magic_bonus or 0,
                builder.seafaring_bonus or 0,
                builder.ancient_bonus or 0,
                builder.celestial_bonus or 0,
                builder.lunarforging_bonus or 0,
                builder.shadowforging_bonus or 0
            ))
        end

        self:UpdateLeader(owner)

        self:UpdateTorchAura()

        self:CheckTurretBinding()

        -- 水面行走：装备/属性刷新时按当前开关和来源重算(踏水优先，滑行次之)
        self:UpdateWaterWalkState(owner)

        StartMainTask(inst)
    end
end

-- 关闭特殊效果
function Devourer:UnEquipUpdate(inst, owner)
    local stats = self and self.stats
    if stats then
        local attackother = false
        local hitother = false
        local attacked = false
        if not inst then 
            inst = self.inst
        end
        if inst and not owner then 
            owner = inst.components.inventoryitem and inst.components.inventoryitem.owner
        end
        if not (inst and owner and owner:HasTag("player")) then
            return
        end

        if stats.planardefense and stats.planardefense > 0 then
            if not owner.components.planardefense then
                owner:AddComponent("planardefense")
            end
            owner.components.planardefense:RemoveBonus(inst, "devourer_pack")
        end

        -- 额外伤害
        if stats.externaldamage and stats.externaldamage > 0 and owner and owner.components.combat then
            owner.components.combat.externaldamagemultipliers:RemoveModifier(inst)
        end
        
        -- 停止发光（自动档的轮询表也要停，否则卸下后还会往回开灯）
        stop_auto_light(inst)
        remove_light(inst, owner)
        remove_nightvision(inst, owner)
    
        -- 饥饿速度恢复正常
        if owner.components.hunger ~= nil then 
            owner.components.hunger.burnratemodifiers:RemoveModifier(inst, "devourer_pack")
        end
    
        -- 保暖/隔热
        if (stats.kw and stats.kw > 0) or (stats.kc and stats.kc > 0) then
            shared.stop_monitor_temperature(inst)
        end

        -- 虚灵攻击
        if stats.gestaltattack then
            attackother = true
            if inst._onsanity then
                inst:RemoveEventCallback("sanitydelta", inst._onsanity, owner)
                inst._onsanity = nil
            end
        end
    
        -- 力场护盾
        if stats.forcefield and inst._pseudo_invincible ~= nil then
            inst._pseudo_invincible.ForceDeactivate()
            attacked = true
        end
        
        -- 骨头盔甲免伤
        if stats.resistance then
            if not inst.components.cooldown then
                inst:AddComponent("cooldown")
            end
            if not inst.components.resistance then
                inst:AddComponent("resistance")
            end
            inst.components.cooldown.onchargedfn = nil
            
            local resistanceSystem = SetupResistanceSystem(inst, stats.shield_cd_reduce)
            if inst and inst.task ~= nil then
                inst.task:Cancel()
                inst.task = nil
                inst.components.resistance:SetOnResistDamageFn(resistanceSystem.OnResistDamage)
            end
            for i, v in ipairs(RESISTANCES) do
                inst.components.resistance:RemoveResistance(v)
            end
        end

        -- 增加视野距离
        if owner.isplayer then
            owner:RemoveCameraExtraDistance(inst, "devourer_pack")
        end

        -- 理智下降抗性
        if owner.components.sanity then
            owner.components.sanity.neg_aura_modifiers:RemoveModifier(inst)
        end
        
        -- 移除科技解锁，恢复原始科技加成值
        if TUNING.DEVOURER_TECH and owner.components.builder then
            local builder = owner.components.builder
            
            -- 恢复原始的科技加成值
            if self._original_tech_bonuses then
                for bonus_name, original_value in pairs(self._original_tech_bonuses) do
                    builder[bonus_name] = original_value
                end
                -- 清空原始加成记录
                self._original_tech_bonuses = nil
            end
            
            -- 触发科技树变化事件，更新制作栏
            owner:PushEvent("refreshcrafting")
        end

        -- 蜘蛛巢不减速
        if stats.creep and owner.components.locomotor then
            owner.components.locomotor:SetTriggersCreep(true)
        end

        -- 吸血
        if stats.bloodsucking and stats.bloodsucking > 0 then
            hitother = true
        end
        
        -- 移除三维上限：RemoveStatMax 会先记录 {base, cur} 快照，重新装备时恢复加成部分的当前值
        RemoveStatMax(self, owner, "hp")
        RemoveStatMax(self, owner, "sanity")
        RemoveStatMax(self, owner, "hunger")
        
        -- 火焰伤害减免
        if stats.firedreduction and stats.firedreduction > 0 and owner.components.health ~= nil and owner.components.health.externalfiredamagemultipliers then
            owner.components.health.externalfiredamagemultipliers:RemoveModifier(inst)
        end

        -- 昏睡抗性
        if stats.sleep_res and stats.sleep_res > 0 and owner.components.grogginess then
            owner.components.grogginess:RemoveResistanceSource("devourer_pack")
        end

        -- 冰冻抗性
        if stats.freeze_res and stats.freeze_res > 0 and owner.components.freezable and inst._original_freeze_res then
            owner.components.freezable:SetResistance(inst._original_freeze_res) 
            inst._original_freeze_res = nil
        end

        -- 踏水/滑行关闭(统一清理，饥饿修正/物理/溺水判定/滑行组件一起收)
        self:ClearWaterWalk(owner)
        
        -- 诅咒解析,移除诅咒物品监听器
        if stats.monkey_token and stats.monkey_token >= 5 and inst._token_destroy_listener then
            owner:RemoveEventCallback("itemget", inst._token_destroy_listener)
            inst._token_destroy_listener = nil
        end

        -- aoe反伤
        if stats.aoereflect and stats.aoereflect > 0 and inst._on_aoe_devour_reflect then
            attacked = true
        end

        -- 恢复原始饮食设置
        if self.PLAYER[GetStatOwnerId(owner)] and self.PLAYER[GetStatOwnerId(owner)].original_diet then
            if owner.components.eater then
                local original_diet = self.PLAYER[GetStatOwnerId(owner)].original_diet
                if original_diet.caneat and original_diet.preferseating then
                    owner.components.eater:SetDiet(original_diet.caneat, original_diet.preferseating)
                end
            end
            self.PLAYER[GetStatOwnerId(owner)].original_diet = nil
        end
        
        if owner.components.combat and 
        ((stats.damage and stats.damage > 0) or (stats.spdamage and stats.spdamage > 0) or (stats.predamage and stats.predamage > 0))  then
            -- attackother = true
            hitother = true
        end

        -- 工作效率移除
        ApplyWorkBonus(owner, inst, stats.chopwork, ACTIONS.CHOP, false)
        ApplyWorkBonus(owner, inst, stats.minework, ACTIONS.MINE, false)
        ApplyWorkBonus(owner, inst, stats.hammerwork, ACTIONS.HAMMER, false)

        if stats.mightiness and stats.mightiness > 0 and owner.components.mightiness then
            owner.components.mightiness.ratemodifiers:RemoveModifier(inst, "devourer_pack")
        end

        if stats.ingredientmod and stats.ingredientmod > 0 and owner.components.builder then
            owner.components.builder.ingredientmod = 1
        end
        -- 如履平地(蚁狮陷坑不减速)
        if stats.walksinkhole and owner.components.carefulwalker then
            local original_careful_speed = inst.original_careful_speed or TUNING.CAREFUL_SPEED_MOD or 0.3
            owner.components.carefulwalker:SetCarefulWalkingSpeedMultiplier(original_careful_speed)
            inst.original_careful_speed = nil
        end
        -- 移除逻辑：移除指定来源并重新计算最大值
        -- 踏雪无痕(冰面不打滑)
        if stats.walkice and owner.components.slipperyfeet and owner.slipperyfeet_sources then
            local sourceKey = "devourerpack"  -- 要移除的来源标识，需与添加时一致
            
            -- 处理decay_accel
            owner.slipperyfeet_sources.decay_accel[sourceKey] = nil  -- 移除当前来源
            -- 重新计算最大值
            local max_decay = owner.original_sf_decay_accel or TUNING.WILSON_RUN_SPEED * 2 or 12
            for _, v in pairs(owner.slipperyfeet_sources.decay_accel) do
                if v > max_decay then
                    max_decay = v
                end
            end
            owner.components.slipperyfeet.decay_accel = max_decay
            -- 如果没有任何来源了，清除原始值记录
            if next(owner.slipperyfeet_sources.decay_accel) == nil then
                owner.original_sf_decay_accel = nil
            end

            -- 处理threshold
            owner.slipperyfeet_sources.threshold[sourceKey] = nil  -- 移除当前来源
            -- 重新计算最大值
            local max_threshold = owner.original_sf_threshold or TUNING.WILSON_RUN_SPEED * 4 or 24
            for _, v in pairs(owner.slipperyfeet_sources.threshold) do
                if v > max_threshold then
                    max_threshold = v
                end
            end
            owner.components.slipperyfeet.threshold = max_threshold
            -- 如果没有任何来源了，清除原始值记录
            if next(owner.slipperyfeet_sources.threshold) == nil then
                owner.original_sf_threshold = nil
            end
        end

        -- 精神状态恢复
        if self.control_switch.SanityChange and self.control_switch.SanityChange ~= 1 then
            self:ChangeSanityStatus(1)
        end

        -- 进食恢复 
        if owner.components.eater and stats.food_add and stats.food_add > 0 then
            owner.components.eater.custom_stats_mod_fn = owner._original_eater_fn_devourer
            owner._original_eater_fn_devourer = nil
            owner._devourer_set_food_add = false
        end
        
        if self:CheckSuit("shadow") then
            hitother = true
        end

        if owner.components.health then
            owner.components.health.externalabsorbmodifiers:RemoveModifier(inst, "devourer_health_absor")
            self._add_health_absor = nil
        end

        -- 勋章兼容
        if stats.chaos_damage and stats.chaos_damage > 0 and stats.chaos_bonus and stats.chaos_bonus > 0 and self.mod.medal and owner.components.medal_chaosdamage then
            owner.components.medal_chaosdamage:SetCalcBonusDamageFn(nil, TUNING.DEVOURER_PACK_WEAPON_BONUS.KEY)
        end

        -- 移除窃血抵抗(和棱镜mod兼容)
        if stats.siv_blood_l_reducer and stats.siv_blood_l_reducer > 0 and self.mod.legion then
            local source_key = "devourer_pack" -- 必须和装备时的标识一致

            -- 1. 存在抵抗表才处理
            if owner.siv_blood_l_reducer ~= nil then
                -- 2. 移除当前装备的抵抗值
                owner.siv_blood_l_reducer[source_key] = nil

                -- 3. 重新计算叠加后的总抵抗值
                local total_resist = 0
                local has_other = false -- 标记是否还有其他来源的抵抗值
                for _, v in pairs(owner.siv_blood_l_reducer) do
                    total_resist = total_resist + v
                    has_other = true
                end

                -- 4. 更新总和字段(无其他抵抗时置空，和原mod逻辑一致)
                if has_other and total_resist > 0 then
                    owner.siv_blood_l_reducer_v = total_resist
                else
                    owner.siv_blood_l_reducer_v = nil
                    -- 无任何抵抗时清空表，避免冗余
                    owner.siv_blood_l_reducer = nil
                end

                add_utils.debug_print(string.format("[窃血抵抗] 装备移除：来源=%s，剩余叠加总和=%.2f", 
                    source_key, total_resist))
            end
        end
        
        -- 移除特殊标签(统一走 Devourer:RemovePlayerTag)
        self:RemovePlayerTag(owner, "moonstormevent_detector")
        owner._devourer_overlord = nil
        self:RemovePlayerTag(owner, "beefalo")
        self:RemovePlayerTag(owner, "batdisguise")
        self:RemovePlayerTag(owner, "spiderdisguise")
        self:RemovePlayerTag(owner, "rabbitdisguise")
        self:RemovePlayerTag(owner, "scarytooceanprey")
        self:RemovePlayerTag(owner, "sharkdisguise")
        self:RemovePlayerTag(owner, "ghost_ally")
        self:RemovePlayerTag(owner, "master_crewman")
        self:RemovePlayerTag(owner, "boat_health_buffer")
        self:RemovePlayerTag(owner, "stronggrip")
        self:RemovePlayerTag(owner, "fastbuilder")
        owner._dp_tp_armed = nil -- 卸下背包后限时传送模式一并作废
        self:RemovePlayerTag(owner, "houndfriend")
        self:RemovePlayerTag(owner, "insect")
        self:RemovePlayerTag(owner, "shadowdominance")
        self:RemovePlayerTag(owner, "notraptrigger")   -- 风之力(羽毛扇+天气风向标)
        self:RemovePlayerTag(owner, "shadowlure")      -- 吸引影怪(若曾给玩家挂过，清理掉)
        self._shadowlure_tagged = nil                   -- 背包上的 shadowlure 也一并摘掉
        if self.inst and self.inst:HasTag("shadowlure") then
            self.inst:RemoveTag("shadowlure")
        end
        self:_StopWindHover()
        self:RemovePlayerTag(owner, "mightiness_mighty")
        self:RemovePlayerTag(owner, "chessfriend")
        self:RemovePlayerTag(owner, "chessbff")
        -- 深埋之下联动：卸下后摘掉毒蕈免疫标签(other_patches 的钩子会自动释放强制净化)
        self:RemovePlayerTag(owner, "bwb_fungus_immune")
        -- 为爽而虐联动：卸下后摘掉恶魔植物免疫标签
        self:RemovePlayerTag(owner, "devilplant_immune")
        self:UpdateChessBonus(owner, nil) -- 棋圣：清掉背包在 clockworktracker 上的那份额度

        if inst._onattack then -- 安全移除之前的回调(如果存在)
            inst:RemoveEventCallback("onattackother", inst._onattack, owner)
            inst._onattack = nil
        end
    
        if inst._onhit then -- 每次加载的时候去掉之前的，因为这个可以重复，避免多个一起导致数据异常
            owner:RemoveEventCallback("onhitother", inst._onhit)
            inst._onhit = nil
        end

        if inst._on_attacked then
            inst:RemoveEventCallback("attacked", inst._on_attacked, owner)
            inst._on_attacked = nil
        end

        if inst._on_blocked then
            inst:RemoveEventCallback("blocked", inst._on_blocked, owner)
            inst._on_blocked = nil
        end

        add_utils.debug_print("[UnEquipUpdate] checking listeners, _on_equip=" .. tostring(inst._on_equip ~= nil) .. ", _on_unequip=" .. tostring(inst._on_unequip ~= nil) .. ", inst=" .. tostring(inst))
        if inst._on_equip then
            add_utils.debug_print("[UnEquipUpdate] removing _on_equip listener")
            inst:RemoveEventCallback("equip", inst._on_equip, owner)
            inst._on_equip = nil
        end
        if inst._on_unequip then
            add_utils.debug_print("[UnEquipUpdate] removing _on_unequip listener")
            inst:RemoveEventCallback("unequip", inst._on_unequip, owner)
            inst._on_unequip = nil
        end
        -- 始终解绑武器加成和帽子恢复(不依赖监听器是否存在)
        UnbindWeaponBonus(owner, inst)
        UnbindOwnerBonus(owner, inst)

        -- 恢复被保护的帽子耐久度(使用缓存引用，不依赖 _on_equip)
        local hat_to_restore = owner._dev_protected_hat
        if not (hat_to_restore and hat_to_restore:IsValid()) then
            -- 缓存引用失效时，尝试从当前头部装备查找
            hat_to_restore = owner.components.inventory and owner.components.inventory:GetEquippedItem(EQUIPSLOTS.HEAD)
        end
        add_utils.debug_print("[UnEquipUpdate] hat_to_restore=" .. tostring(hat_to_restore)
            .. ", has_maxfuel=" .. tostring(hat_to_restore and hat_to_restore._dev_original_maxfuel ~= nil)
            .. ", has_totaluses=" .. tostring(hat_to_restore and hat_to_restore._dev_original_totaluses ~= nil)
            .. ", has_perish=" .. tostring(hat_to_restore and hat_to_restore._dev_original_perish_time ~= nil)
            .. ", has_armor=" .. tostring(hat_to_restore and hat_to_restore._dev_original_armor_max ~= nil))
        if hat_to_restore and (hat_to_restore._dev_original_maxfuel or hat_to_restore._dev_original_totaluses
            or hat_to_restore._dev_original_perish_time or hat_to_restore._dev_original_armor_max) then
            add_utils.debug_print("[UnEquipUpdate] restoring hat durability via cached reference")
            self:RestoreHatDurability(hat_to_restore)
        else
            add_utils.debug_print("[UnEquipUpdate] no hat with saved durability data found")
        end
        owner._dev_protected_hat = nil

        if inst._on_phase_changed then
            inst:RemoveEventCallback("phasechanged", inst._on_phase_changed, TheWorld)
            inst._on_phase_changed = nil
            if stats.bravery_buff and owner:HasDebuff("halloweenpotion_bravery_buff") then
                owner:RemoveDebuff("halloweenpotion_bravery_buff")
            end
        end

        self:UpdateLeader()
        
        self:UpdateTorchAura()

        StopMainTask(inst)
    end
end

-- 检查某个效果是否应该被应用
function Devourer:CheckEffect(effectKey)
    -- 获取配置值(大写键名)
    local tuning_value
    if effectKey == "hp" or effectKey == "hunger" or effectKey == "sanity" then
        tuning_value = TUNING.DEVOURER_PACK_FOOD_MAX
    else  
        local tuning_key = string.upper(effectKey)
        tuning_value = TUNING.DEVOURER_PACK_EFFECT[tuning_key]
    end
    
    -- 记录调试信息(每个效果都会走一遍，只在 verbose 下输出)
    add_utils.verbose_print(string.format("[CheckEffect] 检查效果: %s (配置值: %s)", 
        effectKey, 
        tostring(tuning_value)
    ))
    
    -- 判断逻辑：
    -- 1. 如果配置不存在 → 正常处理(返回 true)
    -- 2. 如果配置存在且为 true → 正常处理(返回 true)
    -- 3. 如果配置存在且为非零数值 → 正常处理(返回 true)
    -- 4. 如果配置存在且为 false 或 0 → 跳过(返回 false)
    if tuning_value == nil then
        add_utils.verbose_print(string.format("[CheckEffect] 效果 %s 未被配置，默认允许", effectKey))
        return true  -- 配置不存在，正常处理
    elseif tuning_value == true then
        add_utils.verbose_print(string.format("[CheckEffect] 效果 %s 配置为 true，允许", effectKey))
        return true  -- 配置为 true，正常处理
    elseif type(tuning_value) == "number" and tuning_value ~= 0 then
        add_utils.verbose_print(string.format("[CheckEffect] 效果 %s 配置为数值 %s，允许", effectKey, tostring(tuning_value)))
        return true  -- 配置为非零数值，正常处理
    else
        add_utils.debug_print(string.format("[CheckEffect] 效果 %s 配置为 %s，跳过", effectKey, tostring(tuning_value)))
        return false -- 其他情况(false 或 0)，跳过
    end
end

function Devourer:ChangeSingleReflect(change)
    local inst = self.inst
    if not change then
        if inst.components.damagereflect then
            inst:RemoveComponent("damagereflect")
        end
        return
    end
    -- 添加反弹伤害组件
    if not inst.components.damagereflect then
        inst:AddComponent("damagereflect")
    end
    inst.components.damagereflect:SetDefaultDamage(0)  -- 默认为0
    -- 清理旧的反伤特效函数
    if inst._on_reflect_damage then
        inst:RemoveEventCallback("onreflectdamage", inst._on_reflect_damage)
        inst._on_reflect_damage = nil
    end
    -- 在inst或组件中添加冷却时间变量
    if not inst.last_special_reflect_time then
        inst.last_special_reflect_time = 0  -- 初始化冷却时间
    end
    if not inst.special_reflect_cooldown then
        inst.special_reflect_cooldown = 5  -- 5秒冷却
    end
    -- 设置反弹伤害函数
    local function ReflectDamageFn(inst, attacker, damage, weapon, stimuli, spdamage)
        -- 检查反射开关是否开启(1为单体反射，2为AOE反射)
        local devourer = inst.components.devourer
        add_utils.debug_print("[Devourer] CheckControlSwitch Reflect:", devourer and devourer:CheckControlSwitch("Reflect", 2) or "nil")
        if not (devourer and (devourer.control_switch.Reflect == 2 or devourer.control_switch.Reflect == 4)) then
            -- add_utils.debug_print("[Devourer] 反射未开启，返回0伤害")
            return 0, {planar = 0}  -- 反射未开启
        end
        -- add_utils.debug_print("[Devourer] 反射开启，计算伤害")
        -- 计算反弹伤害
        local stats = devourer.stats or {}
        local reflect_damage = stats.basereflect or 0
        local planar_reflect = stats.planarreflect or 0
        local special_reflect = stats.specialreflect or 0
        
        -- 如果有百分比反弹伤害，检查冷却时间，增加到物理反伤上
        if special_reflect > 0 then
            local current_time = GetTime()
            local last_time = inst.last_special_reflect_time or 0
            local cooldown = inst.special_reflect_cooldown or 5
            
            if current_time - last_time < cooldown then
                -- 冷却中，不应用特殊反弹
                special_reflect = 0
            else
                -- 应用特殊反弹并更新冷却时间
                local health = attacker and attacker.components.health and attacker.components.health.maxhealth or 0
                local spreflect = math.max(health * special_reflect, 1)
                reflect_damage = reflect_damage + spreflect
                inst.last_special_reflect_time = current_time
            end
        end
        -- 装备反伤的来源标记：On_Hit 只放行吸血，其余效果跳过
        local player = inst.components.inventoryitem and inst.components.inventoryitem.owner
        if player ~= nil and player:HasTag("player") and (reflect_damage > 0 or planar_reflect > 0) then
            player._devourer_src_reflect = true
            player:DoTaskInTime(0, function()
                if player:IsValid() then player._devourer_src_reflect = nil end
            end)
        end
        -- 返回反弹伤害和位面反弹伤害
        return reflect_damage, {planar = planar_reflect}
    end
    
    inst._on_reflect_damage = function(inst, data)
        if data ~= nil and data.attacker ~= nil and data.attacker:IsValid() then
            SpawnPrefab("hitsparks_reflect_fx"):Setup(inst.components.inventoryitem.owner or inst, data.attacker)
        end
    end
    
    inst.components.damagereflect:SetReflectDamageFn(ReflectDamageFn)
    inst:ListenForEvent("onreflectdamage", inst._on_reflect_damage)
end

-- 地图传送的当前消耗(teleport_discount 按百分点直接扣；宝石格放紫宝石时免扣宝石并再减一档)
function Devourer:GetMapTeleportCost()
    local cfg = add_configs.map_teleport
    local discount = (self.stats and self.stats.teleport_discount) or 0
    local gem_amount = cfg.gem_amount
    if self._enchant_gem == cfg.gem_prefab then
        local boosted = (self.stats and self.stats.gem_boost or 0) > 0
        gem_amount = cfg.enchant_gem_amount
        discount = discount + (boosted and cfg.enchant_discount_boosted or cfg.enchant_discount)
    end
    return cfg.gem_prefab, gem_amount,
        math.max(0, cfg.sanity_pct - discount),
        math.max(0, cfg.hunger_pct - discount)
end

-- ================================================
-- 无限堆叠功能(弹性空间制作器)
-- ================================================
-- 容器级开关，唯一真源是 stats.stacksize。
-- prefab 创建时会先无条件开启(读档时容器按 maxsize 截断会丢东西)，
-- 读档路径由 OnLoad → Upgrade 收回；新造的空背包没有存档、不跑 OnLoad，
-- 所以 prefab 里补了一次延时同步，见 devourer_pack.lua。
-- 问题1：EnableInfiniteStackSize 只设置 maxsize = math.huge，但 originalmaxsize 仍为20
--        IsOverStacked() 检查的是 originalmaxsize，导致超出的灵魂会被强制缩减
-- 问题2：灵魂的 originalmaxsize 是只读属性，不能直接赋值
-- 解决方案：使用 rawget 获取 Stackable 内部表，直接修改 _[.originalmaxsize[1]]
function Devourer:SyncStackSize()
    local container = self.inst.components.container
    if container == nil then return end
    local stats = self.stats
    if stats ~= nil and stats.stacksize then
        container:EnableInfiniteStackSize(true)
        local container_ = rawget(container, "_")
        if container_ then
            for i = 1, container.numslots do
                local item = container.slots[i]
                if item and item.components.stackable and item.components.inventoryitem and
                   item.components.inventoryitem.canonlygoinpocketorpocketcontainers then
                    local stackable = item.components.stackable
                    local stackable_ = rawget(stackable, "_")
                    if stackable_ then
                        local current_max = stackable_.maxsize[1]
                        if current_max and current_max < math.huge then
                            -- 使用 rawget 直接修改内部存储的 originalmaxsize
                            stackable_.originalmaxsize[1] = math.huge
                        end
                    end
                end
            end
        end
        add_utils.debug_print("[功能] 已启用无限堆叠")
    else
        container:EnableInfiniteStackSize(false)
    end
end

-- 更新数据
function Devourer:Upgrade()
    if not self.upgrade_effects then
        add_utils.debug_print("[警告] 无升级效果数据")
        return 
    end
    local current_lv = self.packlv.level
    local allowed_effects = self._allowed_effects[current_lv] or{} 
    local inst = self.inst
    local owner = inst.components.inventoryitem and inst.components.inventoryitem.owner
    local stats = {
        defense = 0,               -- 基础防御力(百分比)
        planardefense = 0,         -- 位面防御(固定值)
        resistance = false,        -- 骨甲免伤
        waterproof = 0,            -- 防水
        speed = 0,                 -- 移动速度加成
        preserver = 0,             -- 减缓食物腐烂速度
        insulated = false,         -- 是否绝缘(防电击)
        dapperness = 0,            -- 精神值恢复
        stacksize = false,         -- 是否影响堆叠数量(弹性空间制造器)
        heavyarmor = false,        -- 免疫击退
        goggles = false,           -- 防风沙
        gestaltprotection = false, -- 免疫月灵攻击
        shadowdominance = false,   -- 影怪无仇恨
        acidrainimmune = false,    -- 是否免疫酸雨伤害
        bramble_resistant = false, -- 免疫荆棘伤害
        hunger_rate = 0,           -- 饥饿速率调整
        kw = 0,                    -- 保暖值(对抗寒冷环境)
        kc = 0,                    -- 隔热值(对抗炎热环境)
        light = 0,                 -- 光照范围(提供光源的强度)
        gestaltattack = false,     -- 月灵跟随攻击
        externaldamage = 0,        -- 额外伤害加成
        forcefield = false,        -- 力场护盾(铥矿头)
        forcefield_free = 0,       -- 铥矿2件套：免伤盾不消耗精神(0/1)
        junk = false,              -- 免疫垃圾堆伤害(拾荒疯猪丢的垃圾)
        health = 0,                -- 自动回复血量
        penalty_regen = 0,         -- 生命上限(惩罚血量)恢复比例，每分钟(强心针)
        extraview = 0,             -- 增加视野距离
        saresistance = 0,          -- 理智下降抗性
        beefalo = false,           -- 发情牛不攻击
        moonstormevent_detector = false, -- 显示瓦格斯塔夫
        creep = false,          -- 蜘蛛巢不减速
        bloodsucking = 0,       -- 吸血
        fixed_bloodsucking = 0, -- 固定吸血(不限制远近)
        sanitysucking = 0,      -- 精神吸取(命中带生命值目标回精神)
        bloodsucking_suit = 0,  -- 吸血套件数
        bloodsucking_mult = 1,  -- 吸血倍率(默认1，吸血套3件时覆写为2)
        rebirth = false,        -- 复活
        firedreduction = 0,     -- 火焰伤害减免
        sleep_res = 0,          -- 催眠抗性
        manrabbitscarer = false,-- 兔人恐惧
        spiderdisguise = false, -- 蜘蛛伪装
        electricattack_nigth = false, -- 夜间电击攻击(晨星锤)
        electricattack_day = false,   -- 白昼电击攻击(羊角冻/充能奔雷矛)
        freeze_res = 0,         -- 冰冻抗性
        rabbitdisguise = false, -- 兔子伪装
        treadwater = 0,         -- 水面行走
        voidwalk = 0,           -- 虚空行走
        glide = 0,              -- 滑行点数(霜鳍帽/小精灵帽)
        scarytooceanprey = false, -- 鲨鱼伪装(海鱼/鲨鱼不追)
        wintersfeast_scare = false, -- 叮当盔甲：受击恐慌周围普通生物(2级解锁)
        monkey_token = 0,       -- 诅咒解析
        add_slot_cols = 0,       -- 背包格子行数，默认1，也就是2*2，如果0的话就是2*1
        basereflect = 0,        -- 物理反弹伤害
        planarreflect = 0,      -- 位面反弹伤害
        specialreflect = 0,     -- 百分比当前生命值反弹伤害(最低1)
        aoereflect = 0,         -- aoe反伤
        damage = 0,             -- 额外固定伤害
        spdamage = 0,           -- 额外位面伤害
        predamage = 0,          -- 额外百分比生命值伤害(最低1)
        chopwork = 0,           -- 砍树工作效率
        minework = 0,           -- 挖矿工作效率
        hammerwork = 0,         -- 锤击工作效率
        souljar = false,        -- 灵魂罐
        mightiness = 0,         -- 力量流失减缓
        ghost_ally = false,     -- 幽灵朋友
        ingredientmod = 0,      -- 建造消耗减少
        walksinkhole = false,   -- 如履平地
        walkice = false,        -- 踏雪无痕
        notraptrigger = 0,      -- 风之力套装(羽毛扇+天气风向标，2 件；件数计数器)
        lunar = 0,              -- 启迪加成(5则为强制启迪状态，可以用噩梦燃料开关)
        zerosanity = false,     -- 0精神状态
        food_add = 0,           -- 进食恢复
        shadowlevel = 0,        -- 暗影等级
        shadowlure = 0,         -- 暗影香炉：是否已吞噬(开启"吸引影怪"开关的资格)
        abyss_summon = 0,       -- 铥矿棒：深渊召唤(攻击概率召小触手)
        tentacle_bonus = 0,     -- 铥矿套2件套：每次召唤触手+1
        master_crewman = false, -- 海盗水手 
        boat_health_buffer = false, -- 海盗船长
        tend = false,           -- 自动照顾农作物
        hidesmeats = false,     -- 肉类隐藏
        bravery_buff = false,   -- 勇气Buff
        houndfriend = false,    -- 狗狗朋友
        devourer_bee = false,   -- 蜜蜂之友
        insect = false,
        fire_slot = false,      -- 加热格子
        snow_slot = false,      -- 制冷格子
        repair_slot = 0,        -- 修理格子
        luck = 0,               -- 幸运值
        badluck = 0,            -- 霉运值
        health_absor = 0,       -- 伤害吸收(不同于背包的防御，这个是作用于玩家身上的)
        mightiness_mighty = 0,  -- 强壮(重物不减移速)
        -- vegetarian = false,        -- 素食主义者(可以吃素)
        -- carnivore = false,          -- 肉食主义者(可以吃肉)
        -- cookperson = false,           -- 大厨(不挑食)
        dp_spore_immunity = false,   -- 孢子腐烂免疫
        bwb_fungus_immune = false,   -- 深埋之下：毒蕈孢子与饥饿上限惩罚免疫(吞噬净化护符)
        devilplant_immune = false,   -- 为爽而虐：恶魔植物诱捕与恶魔果实负面免疫(吞噬暗影心房/附身暗影心房)
        devourer_pack_willow_ember = false, -- 余烬背包
        batdisguise = false,         -- 蝙蝠伪装
        rocky_block_sound = false,   -- 格挡音效
        gem_boost = 0,               -- 附魔宝石效果翻倍
        queen_torch = false,         -- 女王火炬(暗影退避领域)
        
        
        hp = 0,                 -- 血量
        sanity = 0,             -- 精神
        hunger = 0,             -- 饱食度

        -- 套装效果
        season = 0,             -- 四季套装，保温隔热翻倍
        shadow = 0,             -- 暗影套装，范围伤害
        lunarplant = 0,         -- 亮茄套装(暗影敌对)
        lunarplant_tool = 0,    -- 亮茄工具套装(粉碎者+锄铲，2 件给炮塔亮茄寄生免疫)
        dreadstone = 0,         -- 绝望石套装(月亮敌对)
        ruins = 0,              -- 铥矿套装件数
        skeleton = 0,           -- 骸骨套件数(骨头盔甲/头盔/暗影香炉)
        shield_cd_reduce = 0,   -- 骨头盔甲盾冷却减少(秒，骸骨套叠加)
        miasmaimmune = 0,       -- 虚空套装(瘴气免疫)
        overlord = 0,           -- 受击无僵直(上面五个套装)
        warbis = 0,             -- W.A.R.B.I.S套装
        terraria = 0,           -- 泰拉瑞亚联动套装
        season_fish = 0,        -- 四季鱼套装
        stronggrip = 0,         -- 武器套装(强握，武器不脱手)
        stronghead = 0,         -- 头盔套装(强头，头盔不掉落)
        snail = 0,              -- 蜗牛套装(减伤+5%)
        nightvision = 0,        -- 夜视
        fastbuilder = 0,        -- 快速建造套装(建造护符+分解魔杖)
        runepower = 0,          -- 符文之力套装(六种护符的种类数，按种类不叠加)
        magic_suit = 0,         -- 魔法无边套装(魔杖系列件数)
        electric_suit = 0,      -- 奔雷之契(电击系件数)
        chain_range_add = 0,    -- 电击连锁距离加值(米)
        chain_count_add = 0,    -- 电击连锁目标加值(个)
        pig_guard_suit = 0,     -- 猪人守护(猪皮制品件数)
        football_suit = 0,      -- 橄榄球套装(橄榄球头盔+木甲+火腿棒件数)
        pighouse_regen = false, -- 猪屋：吞噬者猪人回血翻倍
        pig_level_cap = 0,      -- 猪人等级上限(0 表示不设限)
        chess_suit = 0,         -- 棋圣(发条棋子件数，棋圣电路顶 3 件)
        chess_noaggro = 0,      -- 发条之友(>0 时给主人挂 chessbff 标签，完全不索敌)
        chess_bonus = 0,        -- 发条跟随上限加值(写入 clockworktracker 的 bonus)
        chess_damage_bonus = 0, -- 对发条生物的追加伤害比例
        chess_noresist = 0,     -- 电击发条时无视官方触电防抖
        teleport_discount = 0,  -- 传送消耗降低(按百分点)
        mapteleport = false,    -- 全图传送(吞噬传送魔杖)
        repair_suit = 0,        -- 修理套装(修理效率+100%)
        princess_suit = 0,      -- 公主套装(幸运翻倍，移速+5%)
        knight_suit = 0,        -- 骑士套装(幸运翻倍，免伤+5%)
        princessandknight = 0,  -- 公主与骑士套装(幸运翻倍，移速+5%，免伤+5%)

        -- 勋章兼容
        chaos_damage = 0,            -- 混沌伤害开关
        chaos_defense = 0,           -- 混沌防御开关
        chaos_bonus = 0,            -- 混沌伤害/防御倍率

        -- 棱镜兼容
        siv_blood_l_reducer = 0,     -- 窃血抵抗

        recipe1 = false,          -- 科学机器
        recipe1_boat = false,          -- 智囊团
        recipe1_magic = false,          -- 灵子分解器
        recipe2 = false,          -- 炼金引擎
        recipe2_magic = false,          -- 暗影操控器
        recipe1_moon = false,          -- 天体宝球
        recipe_ancient = false,          -- 远古伪科学站
        recipe_lunar = false,          -- 辉煌铁匠铺
        recipe_shadow = false,          -- 暗影术基座
        recipe2_moon = false,          -- 天体2级


        night_sleep = false,          -- 夜晚睡觉
        daytime_sleep = false,        -- 白天睡觉
        sleep_health = 0,             -- 睡觉回血
        sleep_sanity = 0,             -- 睡觉恢复精神
        sleep_hunger_cost = 0,         -- 睡觉饥饿消耗
    }
    add_utils.debug_print("[背包升级] 已初始化属性统计表")

    -- 遍历升级效果
    local enab_effects = 0
    for prefab, effect in pairs(self.upgrade_effects) do
        if effect.enab and (not effect.max or effect.cur > 0) then
            enab_effects = enab_effects + 1
            local current = effect.cur or 0
            add_utils.verbose_print(string.format("[详细] 处理物品 %s (数量: %d)", prefab, current))
            if effect.except and self:CheckEnable(effect.except) then
                add_utils.verbose_print(string.format("排除物品 %s 因为 %s 已启用，两者互斥", prefab, effect.except))
            else
                for attr, value in pairs(effect) do
                    if self:CheckEffect(attr) and not add_configs.excluded_attrs[attr] then
                        -- suit_once：这件物品在套装件数上永远只算 1(不管吞了几次)；其它属性照旧按次数叠加
                        local stack = (add_configs.suits[attr] and effect.suit_once) and 1 or current
                        if current_lv == 3 or allowed_effects[attr] then
                            --- 处理普通属性
                            if stats[attr] ~= nil then
                                local old_value = stats[attr]
                                if type(value) == "boolean" then
                                    stats[attr] = stats[attr] or value
                                    add_utils.verbose_print(string.format("[属性] %s: %s → %s (布尔或)", 
                                        attr, tostring(old_value), tostring(stats[attr])))
                                else
                                    local delta = stack > 0 and (value or 0) * stack or (value or 0)
                                    stats[attr] = stats[attr] + delta
                                    add_utils.verbose_print(string.format("[属性] %s: %.2f + %.2f = %.2f", 
                                        attr, old_value, delta, stats[attr]))
                                end
                            end
                        elseif add_configs.suits[attr] then -- 这段代码是为了在等级没解锁也能显示套装的进度，不然套装不+1，对应的stats的属性为0，GetEff方法就是0/4这样
                            local delta = stack > 0 and (value or 0) * stack or (value or 0)
                            stats[attr] = stats[attr] + delta
                        end
                    end
                end
            end
        end
    end
    add_utils.debug_print(string.format("[背包升级] 已处理 %d 个生效的升级效果", enab_effects))

    -- 符文之力：按当前生效的护符“种类”计数(同一种吞多件只算一种)
    local rune_types = 0
    for rune_prefab in pairs(add_configs.rune_amulets) do
        local rune_effect = self.upgrade_effects[rune_prefab]
        if rune_effect and rune_effect.enab and (not rune_effect.max or (rune_effect.cur or 0) > 0) then
            rune_types = rune_types + 1
        end
    end
    stats.runepower = rune_types
    if rune_types > 0 then
        add_utils.debug_print(string.format("[属性] runepower: 护符种类 %d/6", rune_types))
    end

    -- 读取并应用套装属性(必须在组件应用和界限突破之前)
    -- 有 tiers 的套装(type = stack/max)按规则取值；只有 max 计数的套装(如 stronggrip)不额外读取属性
    for suitKey, suitConfig in pairs(add_configs.suits) do
        if suitConfig.tiers and self:CheckSuit(suitKey, stats) then
            local tierEffects = self:GetSuitTiers(suitKey, stats)
            if tierEffects then
                for statKey, statValue in pairs(tierEffects) do
                    -- 只写数值属性；标记位(husk_guard 这类不存 stats 的能力开关)由使用方现算，这里跳过
                    if type(stats[statKey]) == "number" then
                        local old_value = stats[statKey]
                        if statKey == "bloodsucking_mult" then
                            -- 倍率参数：有值直接覆盖默认的1
                            stats[statKey] = statValue
                        else
                            stats[statKey] = stats[statKey] + statValue
                        end
                        add_utils.verbose_print(string.format("[分段套装] %s: %s %.2f → %.2f", suitKey, statKey, old_value, stats[statKey]))
                    end
                end
            end
        end
    end

    -- 应用防御属性
    if stats.defense and stats.defense > 0 then
        local defense = math.min(stats.defense, TUNING.DEVOURER_PACK_EFFECT.DEFENSE)
        if not inst.components.armor then
            inst:AddComponent("armor")
            add_utils.debug_print("[组件] 添加护甲组件")
        end
        inst.components.armor:InitIndestructible(defense)
        HideDevourerArmorBar(inst)
        add_utils.debug_print(string.format("[防御] 设置伤害减免: %.0f%% (无耐久)", defense * 100))
    elseif inst.components.armor and not inst._dev_forcefield_active then
        -- 防御为0且力场护盾未激活时，移除残留护甲组件：避免残留组件被攻击扣耐久、归零后背包消失
        inst:RemoveComponent("armor")
        inst:RemoveTag("hide_percentage")
        add_utils.debug_print("[防御] 防御为0，移除残留护甲组件")
    end

    -- 界限突破，每2点超出的防御，都会增加1%其他效果
    local extra_defense = stats.defense - 1
    if extra_defense > 0 then
        local boost_multiplier = 1 + (math.floor(extra_defense * 100 / 2) * 0.01) -- 每2点增加1%
        add_utils.debug_print(string.format("[界限突破] 额外防御: %.2f, 属性加成系数: %.2f", extra_defense, boost_multiplier))
        -- 遍历所有数值型属性进行加成
        for attr, value in pairs(stats) do
            if type(value) == "number" and value > 0 and not add_configs.excluded_extra_defense[attr] then
                -- 计算加成后的值并限制到小数点后两位
                local boosted_value = math.floor((value * boost_multiplier) * 100 + 0.5) / 100
                stats[attr] = boosted_value
                add_utils.debug_print(string.format("[属性加成] %s: %.4f → %.4f", attr, value, boosted_value))
            end
        end
    end
    -- 单独处理三维属性(取整，因为有些显示mod，不取整的话，会导致显示多出1点，即使卸下背包数据正常也多出1点)
    if stats.hp and stats.hp > 0 then
        stats.hp = math.floor(stats.hp)
    end
    if stats.sanity and stats.sanity > 0 then
        stats.sanity = math.floor(stats.sanity)
    end
    if stats.hunger and stats.hunger > 0 then
        stats.hunger = math.floor(stats.hunger)
    end
    -- 套装效果不吃界限突破的加成
    if self:CheckSuit("warbis", stats) then
        stats.speed = stats.speed + 0.05
        stats.externaldamage = stats.externaldamage + 0.05
        add_utils.debug_print("[Warbis套装] 移速+5% 攻击倍率+5%")
    end
    if self:CheckSuit("season_fish", stats) then
        stats.preserver = stats.preserver + 0.4 -- 四季鱼套装+40%
        add_utils.debug_print("[四季鱼套装] 腐败率-40%")
    end
    if self:CheckSuit("terraria", stats) then
        stats.hunger_rate = stats.hunger_rate + 0.2
    end
    if self:CheckSuit("repair_suit", stats) then
        stats.repair_slot = stats.repair_slot * 2
    end
    if self:CheckSuit("knight_suit", stats) then
        stats.luck = stats.luck * 2
    end
    if self:CheckSuit("princessandknight", stats) then
        stats.luck = stats.luck * 2
        stats.speed = stats.speed + 0.05
        stats.health_absor = stats.health_absor + 0.05
    end
    if self:CheckSuit("snail") then 
        stats.health_absor = stats.health_absor + 0.05
    end
    if self:CheckSuit("skeleton") then
        stats.health_absor = stats.health_absor + 0.05
    end
    if self:CheckSuit("stronghead") then 
        stats.health_absor = stats.health_absor + 0.05
    end

    -- 应用位面防御，因为饥荒联机版本身有bug，如果同时存在三个位面防御装备，被位面伤害打会导致无限循环卡死的bug
    -- 所以背包不能直接加，直接给背包携带者增加，弄成携带buff

    -- 应用防水(受防雨控制开关控制)
    -- 这几个字段是"写进组件就一直生效"的，而 stats 确实会变少：
    -- 互斥物品(珍珠/开裂珍珠、恶液箱/套件)会让前一方的效果被 except 排除，
    -- 所以归零时必须显式复位，否则旧数值会一直留在组件上，直到脱下背包才清。
    if stats.waterproof and stats.waterproof > 0 then
        if not inst.components.waterproofer then
            inst:AddComponent("waterproofer")
            add_utils.debug_print("[组件] 添加防水组件")
        end
        local rain_enabled = self.control_switch and self.control_switch.RainProtect == 2
        inst.components.waterproofer:SetEffectiveness(rain_enabled and stats.waterproof or 0)
        add_utils.debug_print(string.format("[防水] 设置效果: %.0f%% (开关: %s)", rain_enabled and stats.waterproof * 100 or 0, rain_enabled and "开" or "关"))
    elseif inst.components.waterproofer then
        inst.components.waterproofer:SetEffectiveness(0)
    end

    -- 应用移速
    if stats.speed and stats.speed > 0 then
        if not inst.components.equippable then
            inst:AddComponent("equippable")
            add_utils.debug_print("[Devourer] 可装备组件被其他Mod移除，重新添加避免报错")
        end
        local maxSpeed = TUNING.DEVOURER_PACK_EFFECT.SPEED or -1
        local speed = 1 + (maxSpeed < 0 and stats.speed or math.min(stats.speed, maxSpeed))
        inst.components.equippable.walkspeedmult = speed
        add_utils.debug_print(string.format("[移速] 设置加成: %.0f%%", (speed - 1) * 100))
    elseif inst.components.equippable then
        inst.components.equippable.walkspeedmult = 1
    end

    -- 应用保鲜
    if stats.preserver and stats.preserver > 0 then
        if not inst.components.preserver then
            inst:AddComponent("preserver")
            add_utils.debug_print("[组件] 添加保鲜组件")
        end
        local rate = 1 - stats.preserver -- 转换为腐败率
        inst.components.preserver:SetPerishRateMultiplier(rate)
        add_utils.debug_print(string.format("[保鲜] 设置腐败率: %.0f%%", rate * 100))
    elseif inst.components.preserver then
        inst.components.preserver:SetPerishRateMultiplier(1)
    end

    -- 应用防雷
    if stats.insulated then
        if not inst.components.equippable then
            inst:AddComponent("equippable")
            add_utils.debug_print("[Devourer] 可装备组件被其他Mod移除，重新添加避免报错")
        end
        inst.components.equippable.insulated = true
        add_utils.debug_print("已启用防雷效果")
    end

    -- 应用精神恢复
    if stats.dapperness and stats.dapperness > 0 then
        if not inst.components.equippable then
            inst:AddComponent("equippable")
            add_utils.debug_print("[Devourer] 可装备组件被其他Mod移除，重新添加避免报错")
        end
        local rate = stats.dapperness / 0.9 / 60
        inst.components.equippable.dapperness = rate
        add_utils.debug_print(string.format("[精神] 每分钟恢复: %.1f", stats.dapperness))
    elseif inst.components.equippable then
        inst.components.equippable.dapperness = 0
    end

    -- 作祟复活
    if stats.rebirth then
        if not inst.components.hauntable then
            inst:AddComponent("hauntable")
        end
        inst.components.hauntable.onhaunt = function(inst, doer)
            if TheWorld.ismastersim then
                self:Rebirth(doer) -- 触发复活
            end
        end
    elseif inst.components.hauntable then
        inst:RemoveComponent("hauntable")
    end

    if (stats.basereflect and stats.basereflect > 0) or (stats.planarreflect and stats.planarreflect > 0) or (stats.specialreflect and stats.specialreflect > 0) then
        self:ChangeSingleReflect(self.control_switch.Reflect == 2 or self.control_switch.Reflect == 4)
    end

    if stats.shadowlevel and stats.shadowlevel > 0 then 
        if not inst.components.shadowlevel then
            inst:AddComponent("shadowlevel")
        end
        inst.components.shadowlevel:SetDefaultLevel(stats.shadowlevel)
    end
    if (stats.luck and stats.luck > 0) or (stats.badluck and stats.badluck > 0) or self:CheckSuit("princessandknight") or self:CheckSuit("knight_suit") then
        add_utils.debug_print(string.format("[幸运/霉运] 幸运值: %s, 霉运值: %s", tostring(stats.luck), tostring(stats.badluck)))
        if not inst.components.luckitem then
            inst:AddComponent("luckitem")
        end
        self:ChangeLuck(stats)
    end

    -- 添加特殊标签
    local function AddTagWithLog(tag, desc)
        if stats[tag] and not inst:HasTag(tag) then
            inst:AddTag(tag)
            add_utils.debug_print(string.format("[标签] 已添加: %s (%s)", tag, desc))
        end
    end
    AddTagWithLog("goggles", "防沙尘暴/星象风暴")
    AddTagWithLog("shadowdominance", "影怪无仇恨")
    AddTagWithLog("gestaltprotection", "免疫月灵攻击")
    AddTagWithLog("heavyarmor", "免疫击飞")
    AddTagWithLog("acidrainimmune", "免疫酸雨")
    AddTagWithLog("bramble_resistant", "免疫荆棘伤害")
    AddTagWithLog("junk", "免疫垃圾堆伤害")
    AddTagWithLog("manrabbitscarer", "兔人恐惧")
    AddTagWithLog("rabbitdisguise", "兔子伪装")
    AddTagWithLog("hidesmeats", "肉类隐藏")
    AddTagWithLog("dp_spore_immunity", "孢子腐烂免疫")
    AddTagWithLog("devourer_pack_willow_ember", "余烬背包")
    if self:CheckSuit("miasmaimmune", stats) then
        AddTagWithLog("miasmaimmune", "黑暗瘴气免疫")
    end
    AddTagWithLog("devourer_bee", "蜜蜂之友")
    -- 食物限制解除标签
    if stats.vegetarian then
        AddTagWithLog("devourer_vegetarian", "素食解除")
    end
    if stats.carnivore then
        AddTagWithLog("devourer_carnivore", "肉食解除")
    end
    if stats.cookperson then
        AddTagWithLog("devourer_cookperson", "不挑食解除")
    end

    -- 勋章兼容
    if stats.chaos_defense and stats.chaos_defense > 0 and stats.chaos_bonus and stats.chaos_bonus > 0 then
        if self.mod.medal then
            add_utils.debug_print("[Devourer] medal_chaosdefense组件已注册，可以用！")
            
            if not inst.components.medal_chaosdefense then
                inst:AddComponent("medal_chaosdefense")
            end
            if inst.components.medal_chaosdefense.SetBaseDefense then
                local chaos_defense = Get_Reduce(stats.chaos_defense) * stats.chaos_bonus * 2.5
                inst.components.medal_chaosdefense:SetBaseDefense(chaos_defense)
            end
        else
            add_utils.debug_print("[Devourer] medal_chaosdefense未注册！")
        end
    end

    -- [调试] Upgrade 结果(三维/位面伤害不生效时看这里)
    local enab_list = {}
    if self.upgrade_effects then
        for prefab, eff in pairs(self.upgrade_effects) do
            if eff and eff.enab then table.insert(enab_list, prefab) end
        end
    end
    add_utils.debug_print(string.format("[Upgrade] current_lv=%s, 已启用效果=%d个, stats: damage=%s, spdamage=%s, hp=%s, sanity=%s, hunger=%s, bloodsucking=%s",
        tostring(current_lv), #enab_list,
        tostring(stats.damage), tostring(stats.spdamage), tostring(stats.hp), tostring(stats.sanity), tostring(stats.hunger), tostring(stats.bloodsucking)))
    if #enab_list > 0 then
        add_utils.debug_print("[Upgrade] 启用列表: " .. table.concat(enab_list, ","))
    end

    self.stats = stats
    -- add_utils.debug_print("[背包升级] 属性统计表已保存")

    -- 无限堆叠(弹性空间制造器)：必须在 self.stats = stats 之后调，
    -- 否则 SyncStackSize 读到的是上一轮的旧 stats，吞下制造器当轮不生效。
    self:SyncStackSize()

    -- 猪人守护：等级上限变更后立刻推给在场的猪，按新上限重算属性
    if self.pig_level_cap ~= stats.pig_level_cap and self.pig_state then
        self.pig_state._cap_told = nil -- 上限变了，下次顶到新上限再提示一次
    end
    self.pig_level_cap = stats.pig_level_cap
    local pig_now = self.pig_state and self.pig_state.pig
    if pig_now and pig_now:IsValid() then
        pig_now.pig_level_cap = self.pig_level_cap
        pig_now:ProcessKill(true, self.pig_state.total_exp)
    end

    add_utils.debug_print("[Debug] stats preserver:", stats and stats.preserver or "nil")
    -- 刷新装备状态
    if inst.components.equippable and inst.components.equippable:IsEquipped() then
        if owner and inst.is_loaded then
            -- add_utils.debug_print("[装备] 正在刷新装备者状态")
            self:EquipUpdate(inst, owner)
        else
            -- add_utils.debug_print("[信息] 当前没有装备者，无法刷新装备属性")
        end
    else
        -- add_utils.debug_print("[信息] 背包未装备，跳过属性刷新")
    end

    self.packlv.extra_rows = self.stats.add_slot_cols or 0
    self.packlv.fire = self.stats.fire_slot and 1 or 0
    self.packlv.ice = self.stats.snow_slot and 1 or 0
    self.packlv.repair = self.stats.repair_slot or 0

    -- 属性重算后顺手刷新已存在光源的半径：EquipUpdate 有"已装备 + is_loaded"门禁，
    -- 不一定每次吞噬都会走到 ChangeLight，这里兜底，避免 light 涨了范围不变。
    if (stats.light or 0) <= 0 then
        -- 发光属性被关掉/互斥掉时也要撤掉光源实体，否则留一个半径 0 的空光源
        if inst._light ~= nil then
            remove_light(inst, owner)
        end
    elseif inst._light ~= nil and inst._light:IsValid() then
        inst._light.Light:SetRadius(stats.light)
    end

    -- 自动档的安全网：读档/换绑后属性重算时轮询表可能还没起来，
    -- 这里补启一次（未装备就不启，避免脱着的背包在手里发光）
    if self.control_switch and self.control_switch.NightVision == 5
        and (stats.light or 0) > 0 and inst._light_auto_task == nil
        and inst.components.equippable ~= nil and inst.components.equippable:IsEquipped() then
        start_auto_light(self, owner)
    end

    -- 踏水/滑行状态按最新 stats 重算(吞噬新来源、升级解锁、互斥都能立刻生效)
    if owner ~= nil and owner:IsValid()
        and inst.components.equippable ~= nil and inst.components.equippable:IsEquipped() then
        self:UpdateWaterWalkState(owner)
    end

    self:UpdateTorchAura()
    -- 风之力：套装可能是在穿着状态下凑齐的，属性重算后必须重新判定一次标签
    self:UpdateWindForceTag()
    self:UpdateShadowLureTag()
    -- -- 背包等级提升会增加列数和行数，除此之外的格子增加只能通过吞噬物品的额外列数self.stats.add_slot_cols这个参数提升
    -- if self.stats.add_slot_cols > self.packlv.extra_rows then
    --     -- self.packlv.extra_rows = self.stats.add_slot_cols
    --     return self.stats.add_slot_cols
    -- end

    -- add_utils.debug_print("[背包升级] 升级处理完成")
end

local function InsertLevelEffectDesc(effectKey, effects, new_desc, current_lv, allowed_effects)
    if current_lv == 3 or allowed_effects[effectKey] then
        table.insert(effects, new_desc)
    else
        if add_configs.level_up.lv2.effect[effectKey] then
            table.insert(effects, new_desc..STRINGS.DP_DevourerPack.LEVEL_UP_MSG.UP_LV2_UNLOCK)
        else
            table.insert(effects, new_desc..STRINGS.DP_DevourerPack.LEVEL_UP_MSG.UP_LV3_UNLOCK)
        end
    end
end
function Devourer:GetEffectDescription(prefab, to_consume)
    if not self or not self.upgrade_effects or not self.upgrade_effects[prefab] then
        return STRINGS.DP_DevourerPack.WAIT_UNLOCK or "等待解锁"
    end
    local effect = self.upgrade_effects[prefab]
    local current_lv = self.packlv.level
    local allowed_effects = self._allowed_effects[current_lv] or {}  -- 防御性处理

    local effects = {}

    -- 数值效果处理(添加调试日志)
    for k, v in pairs(effect) do
        if self:CheckEffect(k) and not add_configs.excluded_attrs[k] then
            local formatStr = STRINGS.DP_DevourerPack.EFFECTS[k]
            if formatStr then
                -- 数值处理
                if type(v) == "number" then
                    local displayValue = add_configs.percent_effects[k] and v * 100 or v
                    if to_consume and to_consume > 1 then
                        displayValue = displayValue * to_consume
                    end
                    if k == "aoereflect" then
                        displayValue = self._cooldown_timers.aoereflect - (self.stats.aoereflect or 0)
                    end
                    local suitCfg = add_configs.suits[k]
                    local suit_max = nil
                    if suitCfg then
                        suit_max = suitCfg.max
                        if not suit_max and suitCfg.tiers then
                            for tierCount, _ in pairs(suitCfg.tiers) do
                                if not suit_max or tierCount > suit_max then
                                    suit_max = tierCount
                                end
                            end
                        end
                    end
                    if suit_max and suit_max > 0 then
                        local suit_cur = self.stats[k] or 1
                        if suit_max > suit_cur then
                            local step_des = formatStr..tostring(suit_cur).."/"..tostring(suit_max)
                            InsertLevelEffectDesc(k, effects, step_des, current_lv, allowed_effects)
                        else
                            InsertLevelEffectDesc(k, effects, formatStr, current_lv, allowed_effects)
                        end
                    else
                        -- table.insert(effects, formatStr:format(displayValue))
                        InsertLevelEffectDesc(k, effects, formatStr:format(displayValue), current_lv, allowed_effects)
                    end
                elseif v == true then
                    -- table.insert(effects, formatStr)
                    InsertLevelEffectDesc(k, effects, formatStr, current_lv, allowed_effects)
                end
            end
        end
    end

    return #effects > 0 and table.concat(effects, "，") or STRINGS.DP_DevourerPack.WAIT_UNLOCK
end

-- 创建缓存表
local cached_roles = {}
local cached_mods = {}
-- 预定义文本格式化函数(不依赖局部变量)
local function formatItemText(base_name, extra_info, remaining)
    if extra_info and extra_info ~= "" then
        extra_info = "(" .. extra_info .. ")"
    else
        extra_info = ""
    end
    return base_name .. extra_info .. (remaining or "")
end

function Devourer:ShowUnDevouredItems()
    local cooldown_type = "gold"
    local can_use, now = CheckCooldown(self, cooldown_type)
    if not can_use then
        self.inst.components.talker:Say(STRINGS.DP_DevourerPack.COOLDOWN[cooldown_type])
        return 
    end
    self._cooldown_timers[cooldown_type].last_time = now

    local STRINGS_UI = STRINGS.DP_DevourerPack.UI
    local current_lv = self.packlv.level
    local msg_lines = {}

    -- 1. 获取当前等级所需材料
    local lv_key = "lv"..current_lv
    local required_items = add_configs.level_up[lv_key] and add_configs.level_up[lv_key].item or {}

    local owner = self.inst.components.inventoryitem:GetGrandOwner() or self.inst.components.inventoryitem.owner
    local owner_role = owner and owner.prefab
    
    -- 2. 优先收集当前等级进化材料
    local priority_items = {}
    for prefab in pairs(required_items) do
        local effect = self.upgrade_effects[prefab]
        if effect and (not effect.enab or (effect.max and (effect.cur or 0) < effect.max)) then
            local item_name = STRINGS.NAMES[string.upper(prefab)] or prefab
            local remaining = effect.max and STRINGS_UI.MORE_TIMES:format(effect.max - (effect.cur or 0)) or ""
            table.insert(priority_items, item_name .. remaining)
            if #priority_items >= 10 then break end
        end
    end

    -- 3. 随机收集其他物品
    local raw_other_items = {}
    if #priority_items < 10 then
        local candidate_keys = {}
        -- 收集候选key
        for prefab, effect in pairs(self.upgrade_effects or {}) do
            -- 排除食物(检查是否有 hp/sanity/hunger 属性)
            local is_food = (effect.hp or effect.sanity or effect.hunger) and true or false
            local is_except = effect.except and self:CheckEffect(effect.except) or false
            -- 排除模组、角色专属、食物
            if not required_items[prefab] -- 排除进化材料
            and not add_configs.NotShowUnItems[prefab] -- 排除不显示的物品
            and not effect.mod -- 排除Mod物品
            and not is_food  -- 排除食物
            and (not effect.event or self.event[effect.event]) -- 已开启活动的物品，或者非活动物品
            and (not effect.role or not owner or effect.role == owner_role)
            and not is_except -- 部分物品是互斥的，只能吞噬一个，另一个不能吞噬，譬如珍珠的珍珠 和 开裂的珍珠
                then
                if not effect.enab or (effect.max and (effect.cur or 0) < effect.max) then
                    table.insert(candidate_keys, prefab)
                end
            end
        end
        -- 随机选择
        for i = #candidate_keys, math.max(1, #candidate_keys - (10 - #priority_items) + 1), -1 do
            local rand_idx = math.random(i)
            local prefab = candidate_keys[rand_idx]
            local effect = self.upgrade_effects[prefab]
            local item_name = STRINGS.NAMES[string.upper(prefab)] or prefab
            local remaining = effect.max and STRINGS_UI.MORE_TIMES:format(effect.max - (effect.cur or 0)) or ""
            local event = effect.event and "(" .. STRINGS.DP_DevourerPack.EVENT[effect.event] .. ")" or ""
            table.insert(raw_other_items, item_name .. event .. remaining)
            candidate_keys[rand_idx] = candidate_keys[i]
        end
    end

    -- 4. 合并显示列表
    local display_items = {}
    for _, item in ipairs(priority_items) do table.insert(display_items, item) end
    for _, item in ipairs(raw_other_items) do table.insert(display_items, item) end

    -- 5. 构建消息
    if #display_items == 0 then
        table.insert(msg_lines, STRINGS_UI.FULLY_UPGRADED)
    else
        if #priority_items > 0 then
            table.insert(msg_lines, STRINGS_UI.UPGRADE_MATERIALS)
            table.insert(msg_lines, table.concat(priority_items, "，"))
        end
        if #display_items > #priority_items then
            table.insert(msg_lines, #priority_items > 0 and STRINGS_UI.OTHER_MATERIALS or STRINGS_UI.OTHER_MATERIALS)
            table.insert(msg_lines, table.concat({unpack(display_items, #priority_items + 1)}, "，"))
        end
    end

    -- 6. 补充推荐物品(优先模组→角色→食物)
    if #display_items < 10 then
        local recommended_items = {}
        local needed = math.min(5, 10 - #display_items)
        
        -- 分类收集候选
        local mod_candidates = {}   -- 模组物品
        local role_candidates = {}  -- 角色物品
        local food_candidates = {}  -- 食物物品
        for prefab, effect in pairs(self.upgrade_effects or {}) do
            -- 模组物品
            if not effect.enab or (effect.max and (effect.cur or 0) < effect.max) then
                if effect.mod and add_configs.mod_check[effect.mod] then
                    if not cached_mods[effect.mod] then
                        cached_mods[effect.mod] = self.mod[effect.mod]
                    end
                    if cached_mods[effect.mod] then
                        table.insert(mod_candidates, {
                            prefab = prefab,
                            mod_name = STRINGS.DP_DevourerPack.MOD[effect.mod] or effect.mod
                        })
                    end
                -- 其他角色物品
                elseif effect.role and owner_role and effect.role ~= owner_role then
                    table.insert(role_candidates, {
                        prefab = prefab,
                        role_name = cached_roles[effect.role] or (STRINGS.NAMES[string.upper(effect.role)] or effect.role)
                    })
                    cached_roles[effect.role] = role_candidates[#role_candidates].role_name
                -- 食物类物品，需要判断是否活动，活动未开启则不显示
                elseif (effect.hp or effect.sanity or effect.hunger) and (not effect.event or self.event[effect.event]) then
                    table.insert(food_candidates, {
                        prefab = prefab
                    })
                end
            end
        end

        -- (1) 优先模组物品
        local selected = 0
        for i = #mod_candidates, math.max(1, #mod_candidates - needed + 1), -1 do
            local rand_idx = math.random(i)
            local candidate = mod_candidates[rand_idx]
            local effect = self.upgrade_effects[candidate.prefab]
            local remaining = effect.max and STRINGS_UI.MORE_TIMES:format(effect.max - (effect.cur or 0)) or ""
            table.insert(recommended_items, formatItemText(
                STRINGS.NAMES[string.upper(candidate.prefab)] or candidate.prefab,
                candidate.mod_name, -- 模组名称
                remaining
            ))
            mod_candidates[rand_idx] = mod_candidates[i]
            selected = selected + 1
            if selected >= needed then break end
        end

        -- (2) 补充食物
        if selected < needed then
            for i = #food_candidates, math.max(1, #food_candidates - (needed - selected) + 1), -1 do
                local rand_idx = math.random(i)
                local candidate = food_candidates[rand_idx]
                local effect = self.upgrade_effects[candidate.prefab]
                local remaining = effect.max and STRINGS_UI.MORE_TIMES:format(effect.max - (effect.cur or 0)) or ""
                local event = effect.event and STRINGS.DP_DevourerPack.EVENT[effect.event] or ""
                table.insert(recommended_items, formatItemText(
                    STRINGS.NAMES[string.upper(candidate.prefab)] or candidate.prefab,
                    event, -- 部分食物可能是活动食物
                    remaining
                ))
                food_candidates[rand_idx] = food_candidates[i]
                selected = selected + 1
                if selected >= needed then break end
            end
        end

        -- (3) 补充其他角色
        if selected < needed then
            for i = #role_candidates, math.max(1, #role_candidates - (needed - selected) + 1), -1 do
                local rand_idx = math.random(i)
                local candidate = role_candidates[rand_idx]
                local effect = self.upgrade_effects[candidate.prefab]
                local remaining = effect.max and STRINGS_UI.MORE_TIMES:format(effect.max - (effect.cur or 0)) or ""
                table.insert(recommended_items, formatItemText(
                    STRINGS.NAMES[string.upper(candidate.prefab)] or candidate.prefab,
                    candidate.role_name,    -- 角色名称
                    remaining
                ))
                role_candidates[rand_idx] = role_candidates[i]
                selected = selected + 1
                if selected >= needed then break end
            end
        end

        if #recommended_items > 0 then
            table.insert(msg_lines, STRINGS_UI.OTHER_ITEMS)
            table.insert(msg_lines, table.concat(recommended_items, "，"))
        end
    end

    -- 7. 发送公告
    TheNet:Announce(table.concat(msg_lines, "\n"))
end

-- 三条同步通道各自一个版本号(不存盘，每次开服从 0 开始)。
-- 分通道计数：只有一条通道变过时，另两条通道的旧数据不该被当成“已同步”。
function Devourer:BumpSyncVersion(channel)
    self.sync_vers = self.sync_vers or { effects = 0, shows = 0, controls = 0 }
    self.sync_vers[channel] = (self.sync_vers[channel] or 0) + 1
    return self.sync_vers[channel]
end

-- 客户端开面板时上报它已应用的三个版本号，全对得上就不用再发全量
function Devourer:SyncVersionsMatch(effects, shows, controls)
    local v = self.sync_vers or {}
    return tonumber(effects) == (v.effects or 0)
        and tonumber(shows) == (v.shows or 0)
        and tonumber(controls) == (v.controls or 0)
end

-- 取走并清空还没发出去的增量，同时取消已排好的帧末任务
function Devourer:_TakePendingEffects()
    local pending = self.pending_effects
    self.pending_effects = nil
    if self.effects_flush_task ~= nil then
        self.effects_flush_task:Cancel()
        self.effects_flush_task = nil
    end
    return pending
end

-- 单键增量先攒进 pending，帧末合并成一次写。
-- net_string 是最后写赢、不是队列(同帧两次 set 只有最后一次能到客户端)，
-- 被覆盖掉的如果正好是"某件不再吞噬了"的关闭增量，客户端会一直显示已吞噬；
-- 而全量快照只发 enab==true 的条目，补不回这条关闭，所以必须在源头合并。
function Devourer:_QueueEffectsDelta(short_name, enab, cur)
    if self.pending_effects == nil then
        self.pending_effects = {}
    end
    self.pending_effects[short_name] = { e = enab, c = cur }
    if self.effects_flush_task == nil then
        self.effects_flush_task = self.inst:DoTaskInTime(0, function()
            local batch = self:_TakePendingEffects()
            if batch ~= nil then
                self.inst.replica.devourer:_SyncUpgradeEffects(batch, self:BumpSyncVersion("effects"))
            end
        end)
    end
end

function Devourer:_SyncUpgradeEffects(key, enab, cur)
    -- 单个key同步(攒到帧末合并成一次写)
    if key then
        if enab == nil then
            enab = true
        end
        local short_name = add_configs.upgrade_effects_short_names[key] or key
        add_utils.debug_print("Devourer _SyncUpgradeEffects key:",key,",short:",short_name,",enab:",enab,",cur:",cur)
        self:_QueueEffectsDelta(short_name, enab, cur)
        return
    end
    -- 全量同步
    local batch = {}
    for prefab, effect in pairs(self.upgrade_effects) do
        if effect.enab then
            -- 使用简写名称进行全量同步，避免过长的key导致超过网络消息长度限制
            local short_name = add_configs.upgrade_effects_short_names[prefab]
            if short_name then
                batch[short_name] = {
                    e = true,
                    c = effect.cur
                }
            else
                -- 万一没有简写名称，使用原始名称作为 fallback
                batch[prefab] = {
                    e = true,
                    c = effect.cur
                }
            end
        end
    end
    -- 客户端只会把收到的条目合并进本地表(全量里没有的 key 保持原样)，
    -- 所以还没发出去的增量必须显式并进这份快照，否则关闭状态传不出去。
    -- 值取服务端当前状态(不是当时排队的旧值)，避免同一帧内先禁用后又启用时发错。
    local pending = self:_TakePendingEffects()
    if pending ~= nil then
        for short_name in pairs(pending) do
            local prefab = add_configs.upgrade_effects_by_short_name[short_name] or short_name
            local effect = self.upgrade_effects[prefab]
            if effect ~= nil then
                batch[short_name] = { e = effect.enab, c = effect.cur }
            else
                batch[short_name] = pending[short_name]
            end
        end
    end
    self.inst.replica.devourer:_SyncUpgradeEffects(batch, self:BumpSyncVersion("effects"))
end

function Devourer:_SyncModsndEventsShow()
    -- 全量同步(使用短名，避免多个长 prefab 名超出网络消息长度)
    local batch = {}
    for prefab, effect in pairs(self.upgrade_effects) do
        if effect.mod or effect.event then
            local short_name = add_configs.upgrade_effects_short_names[prefab] or prefab
            batch[short_name] = {
                s = effect.show
            }
        end
    end
    self.inst.replica.devourer:_SyncUpgradeShows(batch, self:BumpSyncVersion("shows"))
end

-- ============================================
-- 水面行走：踏水 / 虚空行走 / 滑行 统一协调
-- 优先级：踏水(地表)/虚空行走(洞穴) > 滑行
-- 同时开启时踏水生效，滑行组件不挂载(避免饥饿叠乘/物理打架)
-- ============================================
local WATERWALK_TREAD = "tread"
local WATERWALK_GLIDE = "glide"
local WATERWALK_NONE = "none"

local function GetWaterWalkOwner(inst)
    local item = inst.components.inventoryitem
    if not item then return nil end
    return item:GetGrandOwner() or item.owner
end

local function IsSurfaceWaterAt(owner)
    if owner == nil or not owner:IsValid() then return false end
    if owner:GetCurrentPlatform() ~= nil then return false end
    local x, y, z = owner.Transform:GetWorldPosition()
    return IsOceanOrIceAtPoint(x, y, z) == true
end

-- 当前应该生效的水面行走模式
-- 单开关 TreadWater 档位：1 关闭 / 2 踏水(洞穴=虚空行走) / 3 滑行
-- 地表档位 2 但没解锁踏水或背包没到3级时，自动按滑行处理(只要解锁了滑行)
function Devourer:GetWaterWalkMode()
    local cs = self.control_switch or {}
    local stats = self.stats or {}
    local is_cave = TheWorld:HasTag("cave")
    local owner = GetWaterWalkOwner(self.inst)
    if owner == nil or not owner:IsValid() then
        return WATERWALK_NONE, is_cave
    end
    if owner:HasTag("playerghost") or (owner.components.health and owner.components.health:IsDead()) then
        return WATERWALK_NONE, is_cave
    end
    local value = cs.TreadWater or 1
    local lv = (self.packlv and self.packlv.level) or 1
    if value == 2 then
        if is_cave then
            if (stats.voidwalk or 0) > 0 then
                return WATERWALK_TREAD, is_cave
            end
        elseif lv >= 3 and (stats.treadwater or 0) > 0 then
            return WATERWALK_TREAD, is_cave
        elseif (stats.glide or 0) > 0 then
            return WATERWALK_GLIDE, is_cave
        end
    elseif value == 3 then
        if not is_cave and (stats.glide or 0) > 0 then
            return WATERWALK_GLIDE, is_cave
        end
    end
    return WATERWALK_NONE, is_cave
end

-- 地表把"名不副实"的档位纠正成实际档位：
-- 踏水档(2)但没解锁踏水/没到3级 → 有滑行就存成滑行档(3)，没有就关掉(1)
-- 滑行档(3)但没解锁滑行 → 关掉(1)
-- 洞穴不纠正(滑行档在洞穴里暂停，回地表自动恢复；开启档缺虚空行走来源也只是暂停)
function Devourer:_NormalizeWaterWalkSwitch()
    local cs = self.control_switch
    if cs == nil then return false end
    local v = cs.TreadWater or 1
    local new_v = v
    if not TheWorld:HasTag("cave") then
        local stats = self.stats or {}
        local lv = (self.packlv and self.packlv.level) or 1
        if v == 2 then
            if not (lv >= 3 and (stats.treadwater or 0) > 0) then
                new_v = ((stats.glide or 0) > 0) and 3 or 1
            end
        elseif v == 3 then
            if (stats.glide or 0) <= 0 then
                new_v = 1
            end
        end
    end
    if new_v ~= v then
        cs.TreadWater = new_v
        add_utils.debug_print(string.format("[水面行走] 档位纠正 %s -> %s (地表无踏水条件) guid:%s",
            tostring(v), tostring(new_v), tostring(self.inst.GUID)))
        return true
    end
    return false
end

-- 踏水物理碰撞/溺免
function Devourer:_SetTreadWaterPhysics(owner, enable)
    if owner == nil or not owner:IsValid() or owner.Physics == nil then return end
    owner.Physics:ClearCollisionMask()
    owner.Physics:CollidesWith(enable and COLLISION.GROUND or COLLISION.WORLD)
    for _, mask in ipairs({COLLISION.OBSTACLES, COLLISION.SMALLOBSTACLES, COLLISION.CHARACTERS, COLLISION.GIANTS}) do
        owner.Physics:CollidesWith(mask)
    end
    owner.Physics:Teleport(owner.Transform:GetWorldPosition())
    if owner.components.drownable then
        owner.components.drownable.enabled = not enable
    end
    -- 供 init/combat_patches.lua 在 jumpout 的 ToggleOnPhysics 之后恢复踏水碰撞掩码
    owner._is_treading_water_active = enable or nil
end

-- 踏水/虚空行走的饥饿倍率：地表只在海面/海冰上扣，洞穴虚空行走维持 12 倍基准
function Devourer:RefreshTreadWaterHungerCost(owner)
    owner = owner or GetWaterWalkOwner(self.inst)
    if owner == nil or not owner:IsValid() or not owner.components or not owner.components.hunger then return end
    local cs = self.control_switch or {}
    local stats = self.stats or {}
    local is_cave = TheWorld:HasTag("cave")
    local mult = 1
    if self._waterwalk_mode == WATERWALK_TREAD and cs.TreadWater == 2 then
        if is_cave then
            mult = math.max(voidwalk_hungerrate - (stats.voidwalk or 0), 1)
        elseif IsSurfaceWaterAt(owner) then
            mult = math.max(treadwater_hungerrate - (stats.treadwater or 0), 1)
        end
    end
    if mult > 1 then
        owner.components.hunger.burnratemodifiers:SetModifier(self.inst, mult, "devourer_pack_treadwater")
    else
        owner.components.hunger.burnratemodifiers:RemoveModifier(self.inst, "devourer_pack_treadwater")
    end
    if self._tread_hunger_written ~= mult then
        self._tread_hunger_written = mult
        add_utils.debug_print(string.format("[Devourer] 刷新踏水饥饿倍率: %.2f (洞穴:%s 模式:%s) guid:%s",
            mult, tostring(is_cave), tostring(self._waterwalk_mode), tostring(self.inst.GUID)))
    end
end

-- 滑行饥饿倍率：只在真正滑行(IsSkating)时生效
function Devourer:RefreshGlideHungerCost(owner)
    owner = owner or GetWaterWalkOwner(self.inst)
    if owner == nil or not owner:IsValid() or not owner.components or not owner.components.hunger then return end
    local ice = owner.components.iceskater
    local skating = ice ~= nil and ice:IsSkating() == true
    if self._waterwalk_mode == WATERWALK_GLIDE and skating then
        local mult = math.max(glide_hungerrate - ((self.stats or {}).glide or 0), 1)
        owner.components.hunger.burnratemodifiers:SetModifier(self.inst, mult, "devourer_pack_glide")
        if self._glide_hunger_written ~= mult then
            self._glide_hunger_written = mult
            add_utils.debug_print(string.format("[Devourer] 刷新滑行饥饿倍率: %.2f guid:%s", mult, tostring(self.inst.GUID)))
        end
    else
        owner.components.hunger.burnratemodifiers:RemoveModifier(self.inst, "devourer_pack_glide")
    end
end

-- 踏水水面水波 + 水声(官方 wake_small + 官方水面脚步声)
function Devourer:SpawnTreadWaterWake(owner)
    if owner == nil or not owner:IsValid() then return end
    local x, y, z = owner.Transform:GetWorldPosition()
    local rot = owner.Transform:GetRotation()
    local theta = rot * DEGREES
    if PrefabExists("wake_small") then
        local wake = SpawnPrefab("wake_small")
        if wake ~= nil and wake.Transform ~= nil then
            wake.Transform:SetPosition(x - 0.45 * math.cos(theta), y, z + 0.45 * math.sin(theta))
            wake.Transform:SetRotation(rot - 90)
        end
    end
    if owner.SoundEmitter ~= nil then
        owner.SoundEmitter:PlaySound("turnoftides/common/together/water/swim/walk_water_med", nil, 0.3)
    end
end

function Devourer:_TreadWaterTick(owner)
    if owner == nil or not owner:IsValid() then return end
    if self._waterwalk_mode ~= WATERWALK_TREAD then return end
    if self:GetWaterWalkMode() ~= WATERWALK_TREAD then
        self:UpdateWaterWalkState(owner)
        return
    end
    self:RefreshTreadWaterHungerCost(owner)
    if TheWorld:HasTag("cave") then return end
    if not IsSurfaceWaterAt(owner) then return end
    local sg = owner.sg
    if sg == nil or not (sg:HasStateTag("moving") or sg:HasStateTag("running")) then return end
    local now = GetTime()
    if now - (self._last_wake_time or -999) < TREAD_WATER_WAKE_INTERVAL then return end
    self._last_wake_time = now
    self:SpawnTreadWaterWake(owner)
end

function Devourer:_StopTreadWaterTask()
    if self._tread_water_task ~= nil then
        self._tread_water_task:Cancel()
        self._tread_water_task = nil
    end
end

function Devourer:_StartTreadWaterTask(owner)
    self:_StopTreadWaterTask()
    if owner == nil or not owner:IsValid() then return end
    self._tread_water_task = owner:DoPeriodicTask(TREAD_WATER_TICK, function()
        self:_TreadWaterTick(owner)
    end)
end

-- 滑行：沿用官方 iceskater 组件(冰面特效/停下落水逻辑全走官方)
function Devourer:_EnsureGlideComponent(owner)
    if owner == nil or not owner:IsValid() then return end
    if owner.components.iceskater ~= nil then return end
    owner:AddComponent("iceskater")
    self._glide_owned_ice = true
end

-- 官方 iceskater_fx 滑行时会自己挂 "iceskating" ×1.33 饥饿修正，
-- 我们统一走自己的倍率，事件触发后立刻把它摘掉
function Devourer:_StripOfficialSkatingHunger(owner)
    if owner == nil or not owner:IsValid() then return end
    local ice = owner.components.iceskater
    local fx = ice and ice.fx
    if fx ~= nil and owner.components.hunger ~= nil then
        owner.components.hunger.burnratemodifiers:RemoveModifier(fx, "iceskating")
    end
end

function Devourer:_AttachGlideHungerListeners(owner)
    if self._on_start_iceskating ~= nil or owner == nil or not owner:IsValid() then return end
    local inst = self.inst
    self._on_start_iceskating = function()
        self:_StripOfficialSkatingHunger(owner)
        self:RefreshGlideHungerCost(owner)
    end
    self._on_stop_iceskating = function()
        self:RefreshGlideHungerCost(owner)
    end
    inst:ListenForEvent("starticeskating", self._on_start_iceskating, owner)
    inst:ListenForEvent("stopiceskating", self._on_stop_iceskating, owner)
end

function Devourer:_DetachGlideHungerListeners(owner)
    local inst = self.inst
    if self._on_start_iceskating ~= nil then
        if owner ~= nil and owner:IsValid() then
            inst:RemoveEventCallback("starticeskating", self._on_start_iceskating, owner)
        end
        self._on_start_iceskating = nil
    end
    if self._on_stop_iceskating ~= nil then
        if owner ~= nil and owner:IsValid() then
            inst:RemoveEventCallback("stopiceskating", self._on_stop_iceskating, owner)
        end
        self._on_stop_iceskating = nil
    end
end

function Devourer:_StopGlideWatcher(owner)
    if self._glide_watch_task ~= nil then
        self._glide_watch_task:Cancel()
        self._glide_watch_task = nil
    end
    self:_DetachGlideHungerListeners(owner)
end

function Devourer:_StartGlideWatcher(owner)
    self:_StopGlideWatcher(owner)
    if owner == nil or not owner:IsValid() then return end
    self:_EnsureGlideComponent(owner)
    self:_AttachGlideHungerListeners(owner)
    self._glide_watch_task = owner:DoPeriodicTask(GLIDE_TICK, function()
        if not owner:IsValid() then return end
        if self._waterwalk_mode ~= WATERWALK_GLIDE then return end
        if owner.components.iceskater == nil then
            -- 真帽子卸下/其它逻辑把组件删了，恢复我们的滑行组件
            self:_EnsureGlideComponent(owner)
        end
        self:_StripOfficialSkatingHunger(owner)
        self:RefreshGlideHungerCost(owner)
        if TheWorld:HasTag("cave") then
            self:UpdateWaterWalkState(owner)
        end
    end)
end

-- 结束滑行：只移除我们自己加的 iceskater；真帽子给的组件不碰
-- keep_safe=true 时用于切回踏水：移除组件过程中屏蔽溺水判定，之后由踏水保持溺免
function Devourer:_DeactivateGlide(owner, keep_safe)
    if owner ~= nil and owner:IsValid() then
        self:_StopGlideWatcher(owner)
        if owner.components.hunger ~= nil then
            owner.components.hunger.burnratemodifiers:RemoveModifier(self.inst, "devourer_pack_glide")
        end
        local ice = owner.components.iceskater
        local drownable = owner.components.drownable
        if self._glide_owned_ice and ice ~= nil then
            local original_check
            if keep_safe and drownable ~= nil then
                original_check = drownable.CheckDrownable
                drownable.CheckDrownable = function() return false end
            end
            owner:RemoveComponent("iceskater")
            if keep_safe and drownable ~= nil then
                drownable.CheckDrownable = original_check
                drownable.enabled = false
            elseif drownable ~= nil and drownable.enabled ~= true then
                -- 完全关闭滑行：归还溺水判定(官方 Stop 只在真正滑行过时才做，这里兜底
                -- 防止"水面开滑行→原地不动→关滑行"后溺免一直没恢复)
                drownable.enabled = true
                if owner.sg == nil or not owner.sg:HasStateTag("jumping") then
                    drownable:CheckDrownable()
                end
            end
        elseif ice ~= nil and ice:IsSkating() and ice.fx ~= nil and owner.components.hunger ~= nil then
            -- 组件来自玩家自己装备的真帽子：归还官方滑行饥饿修正
            owner.components.hunger.burnratemodifiers:SetModifier(
                ice.fx, TUNING.ICESKATER_HUNGER_RATE_MULT, "iceskating")
        end
    else
        self:_StopGlideWatcher(nil)
    end
    self._glide_owned_ice = false
end

-- 统一刷新水面行走状态(开关切换/升级/装备/读档/跳跃恢复都走这里)
function Devourer:UpdateWaterWalkState(owner)
    owner = owner or GetWaterWalkOwner(self.inst)
    if owner == nil or not owner:IsValid() then return end
    if self:_NormalizeWaterWalkSwitch() and self.inst.replica ~= nil and self.inst.replica.devourer ~= nil then
        self:_SyncControlsToReplica()
    end
    local old_mode = self._waterwalk_mode or WATERWALK_NONE
    local new_mode, is_cave = self:GetWaterWalkMode()

    -- 1. 离开旧模式
    if old_mode == WATERWALK_TREAD and new_mode ~= WATERWALK_TREAD then
        self:_StopTreadWaterTask()
        if owner.components.hunger ~= nil then
            owner.components.hunger.burnratemodifiers:RemoveModifier(self.inst, "devourer_pack_treadwater")
        end
    end
    if old_mode == WATERWALK_GLIDE and new_mode ~= WATERWALK_GLIDE then
        -- 切到踏水时屏蔽溺水检查，避免停在水面时被官方 Stop() 判定落水
        self:_DeactivateGlide(owner, new_mode == WATERWALK_TREAD)
    end

    -- 2. 进入新模式
    if new_mode == WATERWALK_TREAD then
        self:_SetTreadWaterPhysics(owner, true)
        self._last_wake_time = 0
        self._waterwalk_mode = WATERWALK_TREAD
        self:_StartTreadWaterTask(owner)
        self:RefreshTreadWaterHungerCost(owner)
        add_utils.debug_print(string.format("[水面行走] 模式=踏水(洞穴:%s) guid:%s", tostring(is_cave), tostring(self.inst.GUID)))
    elseif new_mode == WATERWALK_GLIDE then
        if old_mode ~= WATERWALK_GLIDE then
            self:_SetTreadWaterPhysics(owner, false)
            -- 踏水→滑行：刚从踏水切过来时人可能正站在水面上。滑行必须先"起身跑起来"
            -- 才算开始(官方 iceskater 只在 running 时接管溺免)，这里先不判落水，
            -- 等玩家迈步进入滑行、停下时再由官方 Stop() 判定掉水。
            if old_mode == WATERWALK_TREAD and owner.components.drownable ~= nil then
                owner.components.drownable.enabled = false
            end
            self._waterwalk_mode = WATERWALK_GLIDE
            self:_StartGlideWatcher(owner)
            add_utils.debug_print(string.format("[水面行走] 模式=滑行 guid:%s", tostring(self.inst.GUID)))
        end
        self:RefreshGlideHungerCost(owner)
    else
        self:_StopTreadWaterTask()
        if owner.components.hunger ~= nil then
            owner.components.hunger.burnratemodifiers:RemoveModifier(self.inst, "devourer_pack_treadwater")
            owner.components.hunger.burnratemodifiers:RemoveModifier(self.inst, "devourer_pack_glide")
        end
        if old_mode == WATERWALK_TREAD then
            self:_SetTreadWaterPhysics(owner, false)
        end
        self._waterwalk_mode = WATERWALK_NONE
        add_utils.debug_print(string.format("[水面行走] 模式=关闭 guid:%s", tostring(self.inst.GUID)))
    end
end

-- 卸下背包时清掉全部水面行走状态
function Devourer:ClearWaterWalk(owner)
    owner = owner or GetWaterWalkOwner(self.inst)
    local old_mode = self._waterwalk_mode or WATERWALK_NONE
    self:_StopTreadWaterTask()
    if owner ~= nil and owner:IsValid() then
        if owner.components.hunger ~= nil then
            owner.components.hunger.burnratemodifiers:RemoveModifier(self.inst, "devourer_pack_treadwater")
            owner.components.hunger.burnratemodifiers:RemoveModifier(self.inst, "devourer_pack_glide")
        end
    end
    if old_mode == WATERWALK_GLIDE then
        self:_DeactivateGlide(owner, false)
    end
    if old_mode == WATERWALK_TREAD then
        self:_SetTreadWaterPhysics(owner, false)
    end
    self._waterwalk_mode = WATERWALK_NONE
    self._glide_owned_ice = false
    self._tread_hunger_written = nil
    self._glide_hunger_written = nil
    if self.control_switch ~= nil then
        self.control_switch.TreadWater = 1
    end
end

-- 兼容旧调用：true=确保水面行走处于开启档(不覆盖已有档位)，false=关闭
function Devourer:SetTreadWater(enable)
    local owner = GetWaterWalkOwner(self.inst)
    if not owner or not owner.Physics then
        return
    end
    if enable then
        if (self.control_switch.TreadWater or 1) == 1 then
            self.control_switch.TreadWater = 2
        end
    else
        self.control_switch.TreadWater = 1
    end
    self:UpdateWaterWalkState(owner)
end

-- 应用防水开关(运行时切换)
function Devourer:ApplyWaterproof(enable)
    local inst = self.inst
    if not inst.components.waterproofer then return end
    local effectiveness = enable and (self.stats.waterproof or 0) or 0
    inst.components.waterproofer:SetEffectiveness(effectiveness)
end

-- 月岩检查已生效属性
function Devourer:_HandleMoonrockCheck()
    local cooldown_type = "moonrock"
    local can_use, now = CheckCooldown(self, cooldown_type)
    if not can_use then
        self.inst.components.talker:Say(STRINGS.DP_DevourerPack.COOLDOWN[cooldown_type])
        return
    end
    self._cooldown_timers[cooldown_type].last_time = now

    local numeric_totals = {}
    local boolean_effects = {}

    -- 统一处理效果累加
    for prefab_name, effect_data in pairs(self.upgrade_effects) do
        if effect_data.enab and (not effect_data.max or effect_data.cur > 0) then
            if effect_data.except and self:CheckEnable(effect_data.except) then
                -- 排除效果，不计算
                add_utils.verbose_print(string.format("[月岩检查] 排除物品 %s 因为 %s 已启用，两者互斥", prefab_name, effect_data.except))
            else
                for stat, value in pairs(effect_data) do
                    if self:CheckEffect(stat) and not add_configs.excluded_attrs[stat] then
                        if type(value) == "number" then
                            -- 套装计数单独展示，不混进普通属性
                            if not add_configs.suits[stat] then
                                numeric_totals[stat] = (numeric_totals[stat] or 0) + (value * (effect_data.cur or 1))
                            end
                        elseif type(value) == "boolean" and value then
                            local effect_str = STRINGS.DP_DevourerPack.EFFECTS[stat]
                            if effect_str and not boolean_effects[stat] then
                                boolean_effects[stat] = effect_str
                            end
                        end
                    end
                end
            end
        end
    end

    local current_lv = self.packlv.level

    -- 套装按当前层数展示
    local suit_lines = {}
    local suit_keys = {}
    for suit_key in pairs(add_configs.suits) do
        local count = (self.stats and self.stats[suit_key]) or 0
        if count > 0 then
            table.insert(suit_keys, suit_key)
        end
    end
    table.sort(suit_keys)
    for _, suit_key in ipairs(suit_keys) do
        local inline = SuitUtil.BuildInline(suit_key, self.stats[suit_key], current_lv)
        if inline ~= "" then
            table.insert(suit_lines, inline)
        end
    end

    local msg = BuildEffectMessage(self, numeric_totals, boolean_effects, current_lv, suit_lines)
    -- self.inst.components.talker:Say(msg)
    TheNet:Announce(msg)
end

-- 处理水面行走开关：1 关闭 / 2 踏水(洞穴=开启/虚空行走) / 3 滑行
function Devourer:_HandleTreadWater(value)
    local owner = GetWaterWalkOwner(self.inst)
    if not owner then return end
    local is_cave = TheWorld:HasTag("cave")
    local lv = (self.packlv and self.packlv.level) or 1
    local stats = self.stats or {}
    local new_value = value
    if value == 2 then
        if is_cave then
            if (stats.voidwalk or 0) <= 0 then
                return STRINGS.DP_DevourerPack.NOT_TREADWATER_CAVE
            end
        elseif not (lv >= 3 and (stats.treadwater or 0) > 0) then
            -- 地表踏水档必须满足 3 级+踏水来源；不再自动降级成滑行档，
            -- 否则控制面板会在 关闭(1) 与 滑行(3) 中间卡一个必被弹回的"踏水(2)"，导致关不掉
            if lv < 3 then
                return STRINGS.DP_DevourerPack.CONTROL_LOCK.NEED_LV3
            end
            return STRINGS.DP_DevourerPack.NOT_TREADWATER
        end
    elseif value == 3 then
        if is_cave then
            return STRINGS.DP_DevourerPack.NOT_GLIDE_CAVE
        end
        if (stats.glide or 0) <= 0 then
            return STRINGS.DP_DevourerPack.NOT_GLIDE
        end
    end
    -- 关闭时不再做来源检查(否则洞穴里没虚空来源会关不掉)
    self.control_switch.TreadWater = new_value
    self:UpdateWaterWalkState(owner)
    return nil
end

-- 风之力悬浮：给玩家挂一个联网标签，客户端借官方附魔女巫扫帚的悬浮跑动动画(腿蜷起不摆动)。
-- 不动 Y 坐标/物理：官方扫帚的"悬浮感"是动画本身做的，抬坐标会被重力慢慢拉回地面。
function Devourer:_StartWindHover(owner)
    if owner == nil or not owner:IsValid() then return end
    if self._wind_hover_owner == owner then return end
    self:_StopWindHover()
    self._wind_hover_owner = owner
    owner:AddTag("dp_wind_hover")
end

function Devourer:_StopWindHover()
    local owner = self._wind_hover_owner
    self._wind_hover_owner = nil
    if owner ~= nil and owner:IsValid() then
        owner:RemoveTag("dp_wind_hover")
    end
end

function Devourer:OnRemoveFromEntity()
    self:_StopWindHover()
    self:_StopTreadWaterTask()
    local owner = GetWaterWalkOwner(self.inst)
    if owner ~= nil and owner:IsValid() then
        self:RemovePlayerTag(owner, "bwb_fungus_immune")
        self:RemovePlayerTag(owner, "devilplant_immune")
    end
    if self._waterwalk_mode == WATERWALK_GLIDE then
        self:_DeactivateGlide(owner, false)
    end
    self:_StopGlideWatcher(owner)
    self._waterwalk_mode = WATERWALK_NONE
end

-- 风之力：套装齐(羽毛扇+天气风向标)+ 控制面板开关打开 → 给携带者挂 notraptrigger
-- (官方 mine.lua / trap_starfish / shadow_trap 按这个标签排除 = 不触发地面陷阱)。
-- 单独抽成方法是因为开关是动态的：关掉要能立刻踩陷阱，不能等重新穿脱背包。
function Devourer:UpdateWindForceTag()
    local inst = self.inst
    if not (inst and inst:IsValid()) then return end
    local item = inst.components.inventoryitem
    local owner = item and (item:GetGrandOwner() or item.owner) or nil
    if owner ~= nil and not owner:IsValid() then owner = nil end
    -- 吞噬物品可以不用背着，但风之力标签/悬浮只在"背包真的穿在身上"时生效：
    -- 在物品栏/箱子里/丢在地上时 GetGrandOwner 仍可能拿到玩家，必须用 IsEquipped 区分。
    local equippable = inst.components.equippable
    local equipped = equippable ~= nil and equippable:IsEquipped()
    if equipped and owner ~= nil and owner:HasTag("player")
        and self:CheckSuit("notraptrigger") and self:CheckControlSwitch("WindForce", 2) then
        self._wind_force_owner = owner
        self:AddPlayerTag(owner, "notraptrigger", "风之力")
        self:_StartWindHover(owner)
    else
        -- 丢到地上时 owner 已经是 nil，用挂标签时记下的玩家去摘，避免标签残留在旧主人身上
        local target = self._wind_force_owner or owner
        self._wind_force_owner = nil
        self:RemovePlayerTag(target, "notraptrigger")
        self:_StopWindHover()
    end
end

-- 暗影香炉"吸引影怪"：已吞噬香炉 + 开关开 → 给**背包实体**挂 shadowlure 标签。
-- 实测用：官方的吸引/保护都是"空间里有没有 shadowlure 实体"；这里先直接给背包打标签，
-- 看装备中的背包能不能被 TheSim:FindEntities 按世界坐标搜到(搜不到就得改隐形标记实体)。
function Devourer:UpdateShadowLureTag()
    local inst = self.inst
    if not (inst and inst:IsValid()) then return end
    local item = inst.components.inventoryitem
    local owner = item and (item:GetGrandOwner() or item.owner) or nil
    local equippable = inst.components.equippable
    -- 同样只在穿着时生效：丢在地上/放物品栏里的背包不该继续吸引影怪
    local equipped = equippable ~= nil and equippable:IsEquipped()
    local enabled = equipped and owner ~= nil and owner:IsValid()
        and self.stats and self.stats.shadowlure
        and self:CheckControlSwitch("ShadowLure", 2)
    if enabled then
        if not inst:HasTag("shadowlure") then
            inst:AddTag("shadowlure")
            self._shadowlure_tagged = true
            add_utils.debug_print("[吸引影怪] 背包已挂 shadowlure 标签")
        end
    elseif self._shadowlure_tagged then
        self._shadowlure_tagged = nil
        if inst:HasTag("shadowlure") then
            inst:RemoveTag("shadowlure")
            add_utils.debug_print("[吸引影怪] 背包已摘 shadowlure 标签")
        end
    end
end

function Devourer:UpdateTorchAura()
    local inst = self.inst
    if not (inst and inst:IsValid()) then
        if inst then
            queen_torch_aura.Unregister(inst)
        end
        return
    end

    local center
    if self.stats and self.stats.queen_torch and self:CheckControlSwitch("QueenTorch", 2) then
        local equippable = inst.components.equippable
        local inventoryitem = inst.components.inventoryitem
        if equippable and equippable:IsEquipped() then
            local owner = inventoryitem and inventoryitem.owner
            if owner and owner:IsValid() and owner:HasTag("player") then
                center = owner
            end
        elseif inventoryitem and inventoryitem.owner == nil then
            center = inst
        end
    end

    if center then
        queen_torch_aura.Register(inst, center)
    else
        queen_torch_aura.Unregister(inst)
    end
end

function Devourer:GetLv()
	return self.packlv.level, self.packlv.extra_rows, self.packlv.fire, self.packlv.ice, self.packlv.repair
end

-- 满级(4×9格+特殊格全解锁)算第4阶段，平时就是当前背包等级
function Devourer:GetPackDisplayLevel()
    return self.max_level and 4 or self.packlv.level
end

function Devourer:RefreshPackName()
    if self.inst.components.named then
        self.inst.components.named:SetName(STRINGS.NAMES.DEVOURER_PACK_NAMES[self:GetPackDisplayLevel()])
    end
end

function Devourer:SetPackState(level, extra_rows, fire, ice, repair)
	local container = self.inst.components.container
	if container ~= nil then 
        self.packlv.level = level or self.packlv.level
        self.packlv.extra_rows = extra_rows or self.packlv.extra_rows
        self.packlv.fire = fire or self.packlv.fire
        self.packlv.ice = ice or self.packlv.ice
        self.packlv.repair = repair or self.packlv.repair
        self:UpdateWidget() -- 里面可能判定出满级(第四阶段)，所以名字和同步要放在它后面
        self:RefreshPackName()
        self.packlv.disp_lv = self:GetPackDisplayLevel() -- 同步给客户端面板，用来显示第4阶段名
        self:UpdateWindForceTag() -- 等级变化会影响 CheckSuit 的解锁判定，重新判定风之力标签
        self:UpdateShadowLureTag()
        self.inst.replica.devourer:SetPackState(self.packlv)
		return true
	end
	return false
end
function Devourer:GetSlot()
    local level, extra_rows, lv_fire, lv_ice, lv_repair = self:GetLv() -- level:背包等级，extra_rows:额外行数
    local slot_set = add_configs.pack_slot_set[TUNING.DEVOURER_PACK_MAX_SLOTS]
    -- 列数受到最大格子限制，总列数是 初始列数 + x + y之和，请注意饥荒官方背包格子最大数有限制，超过会报错
    local base_cols = TUNING.DEVOURER_PACK_BASE_ROWS
    local lv_y = math.min(base_cols + (level - 1) + extra_rows, slot_set.y) -- 受到最终列数限制
    -- 初始列数是2，等级2增加行数，等级3增加列数，所以需要判断是否大于2,1级2级都是2列，3级是3列
    level = math.min(level >= 3 and 3 or 2, slot_set.x) -- 行数受到最大行数限制
    add_utils.debug_print("[Devourer GetSlot]: level", level, "extra_rows", extra_rows,"base_cols", base_cols, 
        "lv_y", lv_y, "lv_fire", lv_fire, "lv_ice", lv_ice, "lv_repair", lv_repair)
    return level, lv_y, lv_fire, lv_ice, lv_repair
end
local params = {}
function Devourer:UpdateWidget()
	local container = self.inst.components.container
	if container == nil then return end

    local lv_x, lv_y, lv_fire, lv_ice, lv_repair = self:GetSlot()
    
    add_utils.debug_print("[Replica:UpdateWidget] 计算背包格子: ", lv_x, "列 x ", lv_y, "行 (等级:" .. self.packlv.level .. ",额外列数:" .. self.packlv.extra_rows .. ",初始增加:" .. TUNING.DEVOURER_PACK_BASE_ROWS .. ")")
    local widget = setmetatable({}, {__index = container.widget})

    if params[self.inst.prefab] == nil then
        params[self.inst.prefab] = {}
    end

    if widget.slotbg ~= nil and widget.slotbg[1] ~= nil then
        local generic = widget.slotbg[1]
        for k, v in pairs(widget.slotbg) do
            if v.image ~= generic.image or v.atlas ~= generic.atlas then
                generic = nil
            end
        end
        --container.widget.slotbg.generic = generic
        if generic then
            widget.slotbg = generic
            widget.slotbg.generic = true
        end
    end

    -- 我这里直接用固定的坎普斯背包的这些参数
    local sep = Vector3(75.00, 75.00, 0.00)
    
    -- 背包达到最大格子，等级达到3级，特殊格子效果全部解锁，则增加第四排格子，变成4*9格子背包
    if lv_x==3 and lv_y==9 and self.packlv.level==3 
        and lv_fire >= 1 and lv_ice >= 1 and lv_repair >= 3 then
        lv_x = 4
        if not self.max_level then
            self.max_level = true
            self.max_level_reached = true
        end
        self:RefreshEnchantGem()  -- 解锁附魔格子/格子数变化后立即刷新(无10秒轮询延迟)
    end

    widget.pos = Vector3(0, widget.pos.y, 0)
    widget.pos.x = math.floor((self.inst.baselv.x - lv_x) * 23) - 92

    local init_x = -(lv_x + 1) * math.floor(sep.x / 2)
    local init_y = -(lv_y + 1) * math.floor(sep.y / 2)
    
    local current_slots = self.inst.components.container and self.inst.components.container.GetNumSlots and self.inst.components.container:GetNumSlots()
        or self.inst.replica.container and self.inst.replica.container.GetNumSlots and self.inst.replica.container:GetNumSlots() or 4
    add_utils.debug_print("[Devourer:UpdateWidget] 当前格子数: ", current_slots, " 预期格子数: ", lv_x * lv_y)

    widget.slotpos = {}
    for y = lv_y, 1, -1 do
        for x = 1, lv_x do
            table.insert(widget.slotpos, Vector3(x * sep.x + init_x, y * sep.y + init_y + 100, 0))
        end
    end
    
	container:Close()
	ModCompat(container, widget, lv_x, lv_y, lv_fire, lv_ice, lv_repair)

    local owner = self.inst.components.inventoryitem and self.inst.components.inventoryitem:GetGrandOwner() or self.inst.components.inventoryitem and self.inst.components.inventoryitem.owner
    add_utils.debug_print("[Devourer:UpdateWidget] 更新背包格子，当前拥有者: ", owner and owner.name or owner and owner.userid or "无")
    if owner and container.Open then
        local ok = pcall(function()
            container.Open(owner)
        end)
        if not ok then
            add_utils.debug_print("Devourer 更新格子之后打开报错")
        end
    end
end
-- 精神状态切换
-- 某个精神状态当前能不能开(1=关闭永远可以)
function Devourer:IsSanityStatusAvailable(new_status)
    if new_status == 2 then
        local hat = self.upgrade_effects and self.upgrade_effects.alterguardianhat
        return hat ~= nil and hat.enab == true and self.stats ~= nil and (self.stats.lunar or 0) >= 5
    elseif new_status == 3 then
        return self.stats ~= nil and self.stats.zerosanity == true
    end
    return true
end

function Devourer:ChangeSanityStatus(new_status)
    local owner = self.inst.components.inventoryitem and (self.inst.components.inventoryitem:GetGrandOwner() or self.inst.components.inventoryitem.owner)
    if not owner or owner.components.sanity == nil or not self.inst then 
        return STRINGS.DP_DevourerPack.SANITY_CHANGE.NOT
    end

    -- 提前校验传入的固定状态是否合法(避免非法状态切换)
    if new_status ~= nil and not self:IsSanityStatusAvailable(new_status) then
        return STRINGS.DP_DevourerPack.SANITY_CHANGE.NOT
    end

    -- 无固定状态时，按开启的模式组合顺序切换
    if not new_status then
        local lunar_open = self.upgrade_effects.alterguardianhat.enab and self.stats.lunar and self.stats.lunar >= 5 -- 启迪模式是否开启
        local zero_open = self.stats.zerosanity -- 暗影模式是否开启

        -- 两种模式都没开启，返回错误
        if not lunar_open and not zero_open then
            return STRINGS.DP_DevourerPack.SANITY_CHANGE.NOT
        end

        -- 获取当前状态，默认1(正常)
        local current_status = self.control_switch.SanityChange or 1
        new_status = current_status -- 初始化新状态

        -- 核心：按开启的模式组合处理切换顺序
        if lunar_open and zero_open then
            -- 两者都开启：1→2→3→1 循环
            if current_status == 1 then
                new_status = 2 -- 正常 → 启迪
            elseif current_status == 2 then
                new_status = 3 -- 启迪 → 暗影
            elseif current_status == 3 then
                new_status = 1 -- 暗影 → 正常
            end
        elseif lunar_open then
            -- 仅启迪开启：1↔2 切换
            new_status = current_status == 1 and 2 or 1
        elseif zero_open then
            -- 仅暗影开启：1↔3 切换
            new_status = current_status == 1 and 3 or 1
        end

        add_utils.debug_print("Devourer:ChangeSanityStatus current_status:", current_status, "new_status:", new_status)
    end

    -- 更新状态到开关控制
    self.control_switch.SanityChange = new_status

    -- 统一处理Sanity效果
    self:ApplySanityEffects(self.inst, owner, new_status)
end

function Devourer:ApplySanityEffects(inst, owner, new_status)
    -- 清除所有残留效果
    owner.components.sanity:SetInducedLunacy(inst, false)
    owner.components.sanity:EnableLunacy(false, "lunacyhat")
    inst:RemoveTag("lunarseedmaxed")
    owner.components.sanity:SetInducedInsanity(inst, false)
    -- 应用新状态
    if new_status == 3 then
        owner.components.sanity:SetInducedInsanity(self.inst, true)
        local stats = inst.components.devourer and inst.components.devourer.stats
        if stats and stats.shadowdominance and not owner:HasTag("shadowdominance") then
            owner:AddTag("shadowdominance")
            add_utils.debug_print("[标签] shadowdominance已添加")
        end
    elseif new_status == 2 then
        owner.components.sanity:SetInducedLunacy(self.inst, true)
        owner.components.sanity:EnableLunacy(true, "lunacyhat")
        inst:AddTag("lunarseedmaxed")
    end
end
function Devourer:ChangeAreaAttackStatus()
    if not self:CheckSuit("shadow")  then
        self.inst.components.talker:Say(STRINGS.DP_DevourerPack.AOE_ATTACK.disabled)
        return
    end
	self.control_switch.AreaAttack = self.control_switch.AreaAttack == 1 and 2 or 1
    local msg = self.control_switch.AreaAttack == 2 and STRINGS.DP_DevourerPack.AOE_ATTACK.on or STRINGS.DP_DevourerPack.AOE_ATTACK.off
    self.inst.components.talker:Say(msg)
    TheNet:Announce(msg)
end

-- 当前分片 id(地表/洞穴各一个)；跨世界时不能拿"当前世界找不到"当炮塔已销毁
local function CurrentShardId()
    return TheShard ~= nil and TheShard:GetShardId() or nil
end

-- 当前背包绑定的炮塔数据：背包里的道具优先(uid 丢了也能认回来)，其次已部署的炮塔
function Devourer:GetTurretData()
    local container = self.inst.components.container
    local current_uid = self.turret_pack_uid
    if container ~= nil then
        for i = 1, container.numslots or 0 do
            local item = container:GetItemInSlot(i)
            local data = item ~= nil and item.components.devourer_turret_data or nil
            if data ~= nil and data.bound_uid ~= nil then
                if current_uid == nil then
                    -- 背包没有绑定：认领包里的炮塔道具(旧档/uid 丢失自愈)
                    add_utils.debug_print("[TURRET] 重新绑定 uid:", tostring(data.bound_uid))
                    self.turret_pack_uid = data.bound_uid
                    current_uid = data.bound_uid
                end
                if data.bound_uid == current_uid then
                    if self.upgrade_effects.eyeturret_item ~= nil and not self.upgrade_effects.eyeturret_item.enab then
                        self.upgrade_effects.eyeturret_item.enab = true
                        self.upgrade_effects.eyeturret_item.cur = 1
                        if TheWorld.ismastersim then
                            self:_SyncUpgradeEffects("eyeturret_item", true, 1)
                        end
                    end
                    self.turret_pack_shard = CurrentShardId()
                    return data
                end
                -- 包里还有一件不同 uid 的炮塔道具：不劫持当前绑定，留给 CheckTurretBinding 处理
            end
        end
    end
    local uid = self.turret_pack_uid
    local turret = TurretData.FindActiveTurret(uid)
    if turret ~= nil then
        self.turret_pack_shard = CurrentShardId()
        return turret.components.devourer_turret_data
    end
    -- 兜底：道具可能不在这个背包的格子里(另一个背包/容器/身上)，按 uid 扫一遍实体表
    if uid ~= nil then
        for _, v in pairs(Ents) do
            local data = v.components ~= nil and v.components.devourer_turret_data or nil
            if data ~= nil and data.bound_uid == uid and v:IsValid() then
                add_utils.debug_print("[TURRET] GetTurretData 兜底扫描命中 uid=" .. tostring(uid))
                self.turret_pack_shard = CurrentShardId()
                return data
            end
        end
    end
    return nil
end

function Devourer:HasTurret()
    return self:GetTurretData() ~= nil
end

-- 绑定自愈：装背包时检查一次
-- 1) 道具掉在世界上(读档/落水/被挤出来)→ 拉回背包
-- 2) 绑定的炮塔(背包里的道具或已部署的炮塔)都不在了 → 解绑，允许重新吞一个
function Devourer:CheckTurretBinding()
    if self.turret_pack_uid == nil then
        return
    end
    local data = self:GetTurretData()
    if data == nil then
        -- 炮塔可能在地表/洞穴的另一边，或者背包刚从另一个世界过来：当前分片找不到
        -- 不能当成"炮塔已销毁"，否则跨世界回来后绑定 uid 已经丢了，无法找回战损道具。
        local shard = CurrentShardId()
        if self.turret_pack_shard == nil or shard == nil or self.turret_pack_shard ~= shard then
            return
        end
        add_utils.debug_print("[TURRET] 绑定炮塔已不存在，自动解绑 uid=" .. tostring(self.turret_pack_uid))
        self.turret_pack_uid = nil
        self.turret_pack_shard = nil
        local effect = self.upgrade_effects.eyeturret_item
        if effect ~= nil then
            effect.enab = false
            effect.cur = 0
            if TheWorld.ismastersim then
                self:_SyncUpgradeEffects("eyeturret_item", false, 0)
            end
        end
        return
    end

    -- 道具在世界上(不在任何容器/物品栏里)就拉回背包
    local inst = data.inst
    local container = self.inst.components.container
    if inst ~= nil and inst:IsValid() and inst.prefab == "devourer_turret_item"
        and container ~= nil and inst.components.inventoryitem ~= nil
        and inst.components.inventoryitem.owner == nil and not inst:IsInLimbo()
        and container:GetItemSlot(inst) == nil then
        add_utils.debug_print("[TURRET] 炮塔道具掉在世界上，拉回背包")
        TurretData.GiveToBoundPack(inst, self.inst)
    end
end

-- 造一台炮塔道具并绑定本背包(吞官方眼球炮塔、测试命令都走这里)。
-- 失败时自己弹提示，返回 false。
function Devourer:_CreateTurretItem()
    local inst = self.inst
    if self:HasTurret() then
        inst.components.talker:Say(STRINGS.DP_DevourerPack.TURRET_LIMIT)
        return false
    end
    if not PrefabExists("devourer_turret_item") then
        inst.components.talker:Say(STRINGS.DP_DevourerPack.TURRET_NEED_RESTART)
        return false
    end
    local container = inst.components.container
    local turret_item = container ~= nil and SpawnPrefab("devourer_turret_item") or nil
    if turret_item == nil then
        inst.components.talker:Say(STRINGS.DP_DevourerPack.TURRET_NO_ROOM)
        return false
    end

    local uid = string.format("%d_%d", os.time(), math.random(100000, 999999))
    self.turret_pack_uid = uid
    self.turret_pack_shard = CurrentShardId()
    turret_item.components.devourer_turret_data:SetBound(uid)
    if not TurretData.GiveToBoundPack(turret_item, inst) then
        self.turret_pack_uid = nil
        turret_item:Remove()
        inst.components.talker:Say(STRINGS.DP_DevourerPack.TURRET_NO_ROOM)
        return false
    end
    self:_ReplayTurretFeeds() -- 之前吞过的炮塔材料在这里补上
    return true
end

-- 吞掉官方眼球炮塔 → 生成绑定的吞噬者炮塔道具
function Devourer:_DevourTurret(item, owner)
    local inst = self.inst
    if not self:_CreateTurretItem() then
        return true
    end
    item:Remove()
    if self.upgrade_effects.eyeturret_item ~= nil then
        self.upgrade_effects.eyeturret_item.enab = true
        self.upgrade_effects.eyeturret_item.cur = 1
        if TheWorld.ismastersim then
            self:_SyncUpgradeEffects("eyeturret_item", true, 1)
        end
    end

    local x, y, z = inst.Transform:GetWorldPosition()
    local fx = SpawnPrefab("fx_book_light_upgraded")
    if fx ~= nil then
        fx.Transform:SetPosition(x, y, z)
    end
    TheNet:Announce(STRINGS.DP_DevourerPack.TURRET_CREATED)
    return true
end

-- 先吞材料、后造炮塔的话，那些材料的"炮塔那一份"就漏了(喂点只在 OnDevourer 里做一次，
-- Upgrade 重算的是背包属性，不碰炮塔)。造出炮塔后按已吞噬记录补喂一遍，让顺序真的无所谓。
function Devourer:_ReplayTurretFeeds()
    local data = self:GetTurretData()
    if data == nil then
        return
    end
    for prefab, effect in pairs(self.upgrade_effects or {}) do
        local feed = TURRET_FEED_ITEMS[prefab]
        -- 依赖 UM 的炮塔用途(羽毛扇防烟)：没装 UM 时补喂也不生效，避免炮塔面板多出"防烟"
        if feed ~= nil and effect.enab and not (feed.um_only and not ModCompatUtil.HasUncompromising()) then
            local times = effect.cur or 1
            -- 一件材料可以同时给能力和扩距，所以这里顺序结算，不是互斥分支
            if feed.module then
                for _ = 1, times do
                    if not data:FeedModule(prefab) then
                        break
                    end
                end
            end
            if feed.field ~= nil and not data[feed.field] then
                data[feed.field] = true
            end
            if feed.range then
                data:AddRange(prefab)
            end
        end
    end
    if data.inst ~= nil and data.inst.ApplyTurretData ~= nil then
        data.inst:ApplyTurretData()
    end
end

-- 炮塔用途的"词条说明"文本：与面板 turret_panel_effects / turret_um_panel_effects 同源。
-- 没吞噬/绑定炮塔时调用方会在后面拼上"（需先吞噬炮塔）"；已有炮塔则直接显示。
local function GetTurretEffectDescription(prefab)
    local keys = add_configs.turret_panel_effects and add_configs.turret_panel_effects[prefab]
    if keys == nil then
        return nil
    end
    if type(keys) == "string" then
        keys = { keys }
    end
    local parts = {}
    for _, key in ipairs(keys) do
        local text = STRINGS.DP_DevourerPack[key]
        if text ~= nil and text ~= "" then
            table.insert(parts, text)
        end
    end
    local um_entry = add_configs.turret_um_panel_effects and add_configs.turret_um_panel_effects[prefab]
    if um_entry ~= nil and (not um_entry.um_only or ModCompatUtil.HasUncompromising()) then
        local text = STRINGS.DP_DevourerPack[um_entry.key]
        if text ~= nil and text ~= "" then
            table.insert(parts, text)
        end
    end
    if #parts == 0 then
        return nil
    end
    return table.concat(parts, "；")
end

-- 炮塔用途物品：材料加层数、能力建筑置位、扩距建筑扩半径。
-- 只管"炮塔那一份"，消耗和背包记账由 OnDevourer 的普通流程做，所以没绑炮塔也照样能吞。
-- count 是本次实际消耗的数量(堆叠材料会一次喂多层)。返回要替换普通吞噬公告的文案，nil 表示沿用普通公告。
function Devourer:_ApplyTurretFeed(item, count)
    local prefab = item.prefab
    local feed = TURRET_FEED_ITEMS[prefab]
    -- 炮塔用途完全依赖关联模组(目前只有羽毛扇防烟，依赖永不妥协)：没开该模组时
    -- 这件物品就按普通吞噬物品处理，不喂炮塔、公告里也不提炮塔/眼球炮塔。
    if feed.um_only and not ModCompatUtil.HasUncompromising() then
        return nil
    end
    local data = self:GetTurretData()
    if data == nil then
        -- 第二个返回值 true = 这是"还没吞噬炮塔"的提示：词条保持显示，只在后面接短提示
        local turret_desc = GetTurretEffectDescription(prefab)
        local hint = STRINGS.DP_DevourerPack.TURRET_NEED_TURRET
        if turret_desc ~= nil then
            return turret_desc .. hint, true
        end
        return hint, true
    end
    local msgs = {}
    -- 同一件材料可以同时给能力和扩距(龙鳞火炉/冰眼结晶器/暗影伞)，逐条结算完合并成一句公告
    if feed.module then
        -- 数值型材料：按 add_configs.turret_modules 的 adds 直接加数值，feeds 是这种材料的喂食次数上限
        local added = 0
        while added < (count or 1) and data:CanFeedModule(prefab) do
            data:FeedModule(prefab)
            added = added + 1
        end
        if added > 0 then
            -- 只报这次新增的数值/能力(不再把炮塔全量数值连同为 0 的项一起刷出来)
            local delta = data:GetFeedDeltaText(prefab, added) or data:GetLevelsText()
            table.insert(msgs, string.format(STRINGS.DP_DevourerPack.TURRET_UPGRADE, delta))
        end
    end
    if feed.field ~= nil and not data[feed.field] then
        data[feed.field] = true
        table.insert(msgs, STRINGS.DP_DevourerPack[feed.msg])
    end
    if feed.range and data:AddRange(prefab) then
        table.insert(msgs, STRINGS.DP_DevourerPack.TURRET_RANGE)
    end
    if #msgs == 0 then
        return STRINGS.DP_DevourerPack.TURRET_FULL
    end
    if data.inst ~= nil and data.inst.ApplyTurretData ~= nil then
        data.inst:ApplyTurretData()
    end
    return table.concat(msgs, STRINGS.DP_DevourerPack.TURRET_FEED_SEP)
end

-- 吞噬
function Devourer:OnDevourer(item, owner)
    if not item or not item.prefab or not self.upgrade_effects then
        return false
    end
    local prefab = item.prefab
    local inst = self.inst
    -- 处理特殊物品
    if prefab == "goldnugget" then
        self:ShowUnDevouredItems()          -- 随机推荐物品
        return true
    elseif prefab == "moonrocknugget" then
        self:_HandleMoonrockCheck()         -- 检查已有属性
        return true
    elseif prefab == "eyeturret_item" then
        return self:_DevourTurret(item, owner)
    end

    local effect = self.upgrade_effects[prefab]
    local inst = self.inst
    if not effect then
        -- add_utils.debug_print(string.format("[升级系统] 错误: 物品%s不在升级配方中", prefab))
        inst.components.talker:Say(STRINGS.DP_DevourerPack.NOT_IN_RECIPE)
        return true
    end
    
    if effect.enab == true then
        if effect.max == nil or effect.cur >= effect.max then
            -- add_utils.debug_print("[升级系统] 错误: 已达到最大升级次数")
            inst.components.talker:Say(STRINGS.DP_DevourerPack.ALREADY_MAX)
            return true
        end
    end
    -- 计算需要消耗的数量(核心逻辑)
    local to_consume = 1  -- 默认消耗1个(非堆叠物品)
    if item.components.stackable and item.components.stackable:StackSize() > 1 then
        -- 堆叠物品：可以消耗多个
        if self.upgrade_effects[prefab].max ~= nil then
            -- 有max限制时，计算最多能消耗多少个
            local remaining = self.upgrade_effects[prefab].max - (self.upgrade_effects[prefab].cur or 0)
            to_consume = math.min(remaining, item.components.stackable:StackSize())
        end
    end

    -- 炮塔用途物品：按本次实际消耗的数量喂炮塔(没绑炮塔就只记背包的账)
    -- turret_hint = true 表示 turret_msg 是"（需吞噬眼球炮塔）"提示，拼接时直接跟在效果后面
    local turret_msg, turret_hint = nil, false
    if TURRET_FEED_ITEMS[prefab] ~= nil then
        turret_msg, turret_hint = self:_ApplyTurretFeed(item, to_consume)
    end

    -- 更新cur值(仅在max存在时)
    if self.upgrade_effects[prefab].max ~= nil then
        self.upgrade_effects[prefab].cur = (self.upgrade_effects[prefab].cur or 0) + to_consume
    end

    -- 处理物品销毁(仅在not_remove为false时)
    if not effect.not_remove then
        if item.components.stackable and item.components.stackable:StackSize() > 1 then
            item.components.stackable:Get(to_consume):Remove()  -- 移除指定数量
        else
            item:Remove()  -- 非堆叠物品直接销毁
        end
    else
        if prefab == "ancient_altar" then
            MakeAncientBroken(item, owner)
        end
    end

    -- 始终标记为已启用
    self.upgrade_effects[prefab].enab = true
    -- 记录背包类型的吞噬先后(用于清洁扫把切换顺序)
    if DevourerSwap.TYPES[prefab] then
        self.devour_order = self.devour_order or {}
        if not table.contains(self.devour_order, prefab) then
            table.insert(self.devour_order, prefab)
        end
    end
    
    -- 检查是否满足升级条件
    local calc_level = self:CalcLevel()
    local can_level_up = calc_level > self.packlv.level
    if can_level_up then
        self.packlv.level = calc_level
    end
    
    -- 执行升级(属性应用),owner不传进去，因为需要背着才生效属性，吞噬物品可以不用背着，这个owner是操作者，而不是Upgrade里面所需要的装备背包的人
    self:Upgrade()
    
    if prefab == "pig_coin" then
        self:Summon(true) -- 最开始直接召唤猪人
    end

    -- 生成特效
    local x, y, z = inst.Transform:GetWorldPosition()
    local fx
    if can_level_up then
        fx = SpawnPrefab("fx_book_light_upgraded")
    else
        if effect.add_slot_cols and effect.add_slot_cols > 0 then
            fx = SpawnPrefab("fx_book_research_station")
        elseif effect.stacksize then
            fx = SpawnPrefab("chestupgrade_stacksize_taller_fx")-- 弹性空间制造器特效
        else
            fx = SpawnPrefab("fx_book_temperature")
        end
    end
    fx.Transform:SetPosition(x, y, z)
    -- 生成效果描述
    local effectDesc = self:GetEffectDescription(prefab, to_consume)
    local has_effect_desc = effectDesc ~= nil and effectDesc ~= ""
        and effectDesc ~= STRINGS.DP_DevourerPack.WAIT_UNLOCK

    -- 炮塔用途物品：背包自身的效果(如龙鳞火炉的保暖/加热格)和本次炮塔增量都要公告，
    -- 不能只报炮塔那一份把背包效果吞掉；纯炮塔材料(没有背包效果)只报炮塔增量。
    local msg
    if has_effect_desc then
        msg = STRINGS.DP_DevourerPack.DELICIOUS_BASE .. effectDesc
        if turret_msg ~= nil then
            if turret_hint then
                -- 没吞噬炮塔：炮塔词条后面带"（需先吞噬炮塔）"，拼在正常背包效果之后(逗号分隔)
                msg = msg .. (STRINGS.DP_DevourerPack.TURRET_HINT_SEP or "，") .. turret_msg
            else
                msg = msg .. STRINGS.DP_DevourerPack.TURRET_FEED_SEP .. turret_msg
            end
        end
    elseif turret_msg ~= nil then
        msg = STRINGS.DP_DevourerPack.DELICIOUS_BASE .. turret_msg
    else
        msg = STRINGS.DP_DevourerPack.WAIT_UNLOCK
    end
    TheNet:Announce(msg)
    -- 更新后同步(主机端执行)
    if TheWorld.ismastersim then
        -- 这些物品升级后会更新背包格子样式，必须先关闭背包再同步状态，否则会因为前后端格子数不匹配导致崩溃
        self:_SyncUpgradeEffects(prefab, true, self.upgrade_effects[prefab].cur) -- 同步数据
    end
    if can_level_up or add_configs.slot_specical_items[prefab] then --升级或者更新背包的特殊物品
        local target_level = can_level_up and calc_level or self.packlv.level
        self:SetPackState(target_level) -- 同步等级，更新背包样式
        if can_level_up then
            local current_lv = self.packlv.level
            local upgrade_msg = STRINGS.DP_DevourerPack.LEVEL_UP_MSG.UP .. STRINGS.NAMES.DEVOURER_PACK_NAMES[current_lv] .. STRINGS.DP_DevourerPack.LEVEL_UP_MSG[current_lv]
            TheNet:Announce(upgrade_msg)
        end
    end
    if self.max_level_reached then
        -- 获取玩家名称
        local player_name = "未知玩家"
        local owner = self.inst.components.inventoryitem and self.inst.components.inventoryitem.owner
        if owner and owner:HasTag("player") then
            player_name = owner:GetDisplayName() or owner.name or "未知玩家"
        end
        local announce_msg = string.format(STRINGS.DP_DevourerPack.MAX_LEVEL_REACHED, player_name,
            STRINGS.NAMES.DEVOURER_PACK_NAMES[4] or "")
        TheNet:Announce(announce_msg)
        self.max_level_reached = nil-- 通知之后删掉，避免重复通知
    end
    return true
end

-- 检查是否满足升级条件
function Devourer:CheckAllLevel(current_lv)
    if current_lv >= 3 then  -- lv3 不处理
        return false
    end
    local new_level = current_lv
    local can_level_up = true
    if current_lv == 2 then
        for prefab, _ in pairs(add_configs.level_up["lv"..2].item) do
            -- 检查物品是否在 upgrade_effects 中，并且 enab 为 true
            if not self.upgrade_effects[prefab] or not self.upgrade_effects[prefab].enab then
                can_level_up = false
                break  -- 只要有一个不满足，直接退出循环
            end
        end
    elseif current_lv == 1 then
        for prefab, _ in pairs(add_configs.level_up["lv"..1].item) do
            -- 检查物品是否在 upgrade_effects 中，并且 enab 为 true
            if not self.upgrade_effects[prefab] or not self.upgrade_effects[prefab].enab then
                can_level_up = false
                break  -- 只要有一个不满足，直接退出循环
            end
        end
    end
    -- 如果满足条件，升级
    if can_level_up then
        local new_level = current_lv + 1
        if new_level == 2 then-- 判断下1升级2的是否需要2升级3
            for prefab, _ in pairs(add_configs.level_up["lv"..2].item) do
                -- 检查物品是否在 upgrade_effects 中，并且 enab 为 true
                if not self.upgrade_effects[prefab] or not self.upgrade_effects[prefab].enab then
                    can_level_up = false
                    break  -- 只要有一个不满足，直接退出循环
                end
            end
            if can_level_up then
                new_level = new_level + 1
            end
        end
        self.packlv.level = new_level
        self:RefreshPackName()
        return true
    end
    return false
end

-- 通过计算获取等级
function Devourer:CalcLevel()
    local current_lv = 1
    local lvup_to2 = true
    for prefab, _ in pairs(add_configs.level_up["lv"..1].item) do
        -- 检查物品是否在 upgrade_effects 中，并且 enab 为 true
        if not self.upgrade_effects[prefab] or not self.upgrade_effects[prefab].enab then
            lvup_to2 = false
            break  -- 只要有一个不满足，直接退出循环
        end
    end
    if lvup_to2 then
        current_lv = 2
        local lvup_to3 = true
        for prefab, _ in pairs(add_configs.level_up["lv"..2].item) do
            -- 检查物品是否在 upgrade_effects 中，并且 enab 为 true
            if not self.upgrade_effects[prefab] or not self.upgrade_effects[prefab].enab then
                lvup_to3 = false
                break  -- 只要有一个不满足，直接退出循环
            end
        end
        if lvup_to3 then
            current_lv = 3
        end
    end
    return current_lv
end

function Devourer:SetEnabFalse(prefab, upgrade)
    self.upgrade_effects[prefab].enab = false
    if upgrade then
        self:Upgrade()
    end
    -- 更新后同步(主机端执行)
    if TheWorld.ismastersim then
        self:_SyncUpgradeEffects(prefab, false)
    end
end

-- 保存存档
function Devourer:OnSave()
    local ps = self.pig_state
    local pig = ps.pig
    -- 调试日志不进存档：它的默认值在 modinfo，面板改的只对本次运行有效。
    -- 存下来会让下次进档悄悄顶掉玩家在模组设置里的选择。
    local saved_controls = {}
    for k, v in pairs(self.control_switch or {}) do
        if k ~= "DebugLog" then
            saved_controls[k] = v
        end
    end
    local data = {
        packlv = self.packlv,
        upgrade_effects = {},
        pig_total_exp = ps.total_exp,
        pig_level_exp = ps.level_exp,
        pig_health = pig and pig:IsValid() and not IsEntityDead(pig) and pig.components.health.currenthealth or ps.health,
        pig_max_health = pig and pig:IsValid() and not IsEntityDead(pig) and pig.components.health.maxhealth or ps.max_health,
        pig_data = pig and pig:IsValid() and pig:GetSaveRecord() or nil,
        pig_hat = ps.hat_data,
        pig_name = ps.name,
        pig_variation = ps.variation,
        pig_alive = ps.alive,
        pig_level_up_monsters = ps.level_up_monsters,
        pig_stats = {
            total_kills = ps.total_kills,
            kill_elite = ps.kill_elite,
            kill_large = ps.kill_large,
            boss_assist = ps.boss_assist,
            boss_kill = ps.boss_kill,
            boss_kill_list = ps.boss_kill_list,
            planar_boss = ps.planar_boss,
            eat_count = ps.eat_count,
            eat_favorite_count = ps.eat_favorite_count,
            eat_favorite_types = ps.eat_favorite_types,
            work_count = ps.work_count,
            survival_days = ps.survival_days,
        },
        control_switch = saved_controls,
        devour_order = self.devour_order or {},
        max_level = self.max_level,
        current_bound_function = self.current_bound_function or "AreaAttack",
        turret_pack_uid = self.turret_pack_uid,
        turret_pack_shard = self.turret_pack_shard,
    }
    -- 三维 base/add/cur/max 跟背包存档走：跨世界/重启后不会重复叠加或把当前值压回基础
    -- 装备着存档时先记一份当前状态，官方三维存档不保留上限，重启后当前值会被夹回基础
    local stat_owner = self.inst.components.inventoryitem and self.inst.components.inventoryitem.owner
    local stat_equippable = self.inst.components.equippable
    if stat_owner ~= nil and stat_owner:HasTag("player")
        and stat_equippable ~= nil and stat_equippable:IsEquipped() then
        RecordStatState(self, stat_owner)
    end
    local stat_players = {}
    for guid, pd in pairs(self.PLAYER or {}) do
        local entry = {}
        for _, k in ipairs(STAT_SAVE_FIELDS) do
            if pd[k] ~= nil then entry[k] = pd[k] end
        end
        if next(entry) ~= nil then
            stat_players[guid] = entry
        end
    end
    data.stat_players = stat_players
    if self.upgrade_effects then
        for prefab, effect in pairs(self.upgrade_effects) do
            -- 只保存启用状态和有使用次数的条目
            if effect.enab and effect.max then
                data.upgrade_effects[prefab] = {
                    enab = true,
                    cur = math.min(effect.cur or 0, effect.max) -- 确保不超上限
                }
            elseif effect.enab then
                -- 无使用次数限制的只保存启用标记
                data.upgrade_effects[prefab] = { enab = true }
            end
        end
    end
    return data
end

-- 加载游戏时将保存的数据加载进来
function Devourer:OnLoad(data)
    if not data then return end
    -- 走过这里说明这个背包是从存档恢复的；新造的空背包不会调 OnLoad，
    -- prefab 里靠这个标记区分，决定要不要补一次堆叠同步(见 devourer_pack.lua)
    self._loaded = true
    self.max_level = data.max_level
    self.turret_pack_uid = data.turret_pack_uid
    self.turret_pack_shard = data.turret_pack_shard
    if data.stat_players ~= nil then
        self.PLAYER = self.PLAYER or {}
        for guid, entry in pairs(data.stat_players) do
            -- 旧版本按会话 GUID 存(每次进游戏都会变)，已无法对应到玩家，直接丢弃
            if type(guid) == "string" and guid ~= "" then
                local pd = self.PLAYER[guid] or {}
                for k, v in pairs(entry) do pd[k] = v end
                self.PLAYER[guid] = pd
            end
        end
        self._stat_legacy = false
    else
        -- 修复前的旧档没有 base/add 记录：首次装备时按"当前上限是否已包含加成"做一次迁移
        self._stat_legacy = true
    end
    if self.turret_pack_uid ~= nil and self.upgrade_effects.eyeturret_item ~= nil then
        -- 旧档没有存 enab/cur，按 uid 补上(面板“已生效”和客户端放行都靠它)
        self.upgrade_effects.eyeturret_item.enab = true
        self.upgrade_effects.eyeturret_item.cur = 1
    end
    if data.devour_order then
        self.devour_order = data.devour_order
    end
    if data.control_switch then
        -- 恢复控制开关状态
        for key, value in pairs(data.control_switch) do
            if self.control_switch[key] ~= nil then
                self.control_switch[key] = value
            end
        end
        -- 旧版「踏水」和「滑行」是两个独立开关，现在合并进 TreadWater 一个档位(1关闭/2踏水/3滑行)
        -- 旧档两者都开时按原规则踏水优先(2)；只开滑行时转成滑行档(3)
        if data.control_switch.Glide ~= nil then
            local old_tread = data.control_switch.TreadWater == 2
            local old_glide = data.control_switch.Glide == 2
            if old_tread then
                self.control_switch.TreadWater = 2
            elseif old_glide then
                self.control_switch.TreadWater = 3
            end
        end
    end
    self.control_switch["SleepAnywhere"] = 0 -- 睡觉功能不保存状态，每次加载默认关闭
    -- 调试日志也不跟存档走：默认值来自 modinfo（add_tunings.lua 已读进 TUNING），
    -- 面板改的只对本次运行有效。旧档里可能还留着值，这里统一按 modinfo 重置。
    self.control_switch.DebugLog = TUNING.DEVOURER_DEBUG and 2 or 1
    -- 恢复当前绑定的功能键(旧的滑行开关已并入水面行走)
    if data.current_bound_function then
        self.current_bound_function = data.current_bound_function == "Glide" and "TreadWater" or data.current_bound_function
    end
    if data.upgrade_effects then
        local legacy_names = add_configs.legacy_prefab_names or {}
        for prefab, saved in pairs(data.upgrade_effects) do
            -- 改过 key 的旧存档：按别名表换算成新 prefab 名再恢复(见 add_configs.legacy_prefab_names)
            local target = prefab
            if self.upgrade_effects[target] == nil and legacy_names[target] ~= nil then
                target = legacy_names[target]
                add_utils.debug_print(string.format("[读档] 旧key %s → %s", prefab, target))
            end
            -- 确保效果表存在(兼容新增物品)
            if self.upgrade_effects[target] then
                -- 恢复启用状态
                self.upgrade_effects[target].enab = saved.enab or saved.enabled
                -- 恢复使用次数(仅限有max的条目)
                if self.upgrade_effects[target].max and (saved.cur or saved.current) then
                    self.upgrade_effects[target].cur = math.min(saved.cur or saved.current, self.upgrade_effects[target].max)
                end
            end
        end
    end
    -- 优先度:存档等级 > 计算等级 > 初始等级
    -- (存档等级优先：重生护符复活用掉后 enab=false，若用 CalcLevel 重算会把等级拉回1级，导致 lv2/三维属性失效)
    local calc_level = self:CalcLevel() -- 计算等级(兼容旧档，按已启用效果)
    local default_level = self.packlv.level or self.packlv.x or 1 -- 初始等级
    local saved_level = data.packlv and data.packlv.level -- 存档等级
    local save_level = default_level
    if saved_level and saved_level > save_level then
        save_level = saved_level
    end
    if save_level < calc_level then
        save_level = calc_level -- 旧档/新效果：按已启用效果提升
    end
    self.packlv.level = save_level
    self:Upgrade()          -- 计算属性加成
    self:RefreshEnchantGem()  -- 读档后立即刷新附魔格子(container 组件先 OnLoad，物品已恢复)
    self:RefreshPackName()    -- 满级存档要显示第4阶段名，交给同一个入口判定
    -- 加载后同步
    if TheWorld.ismastersim then
        self:_SyncUpgradeEffects()
    end
    self:SetPackState()        -- 恢复背包格子数，这里不需要传，因为前面存了，不传默认原有的
    -- 恢复猪人状态(兼容旧存档 key 名)
    self.pig_state.total_exp = data.pig_total_exp or 0
    if data.pig_level_exp then
        self.pig_state.level_exp = data.pig_level_exp
    else
        local lv = self:GetPigLevel(self.pig_state.total_exp)
        self.pig_state.level_exp = self.pig_state.total_exp - (pig_config._cum_exp[lv] or 0)
    end
    self.pig_state.health = data.pig_health or self.pig_state.health
    self.pig_state.max_health = data.pig_max_health or 300
    self.pig_state.hat_data = data.pig_hat
    self.pig_state.name = data.pig_name
    self.pig_state.variation = data.pig_variation
    self.pig_state.alive = data.pig_alive
    if data.pig_stats then
        local st = data.pig_stats
        self.pig_state.total_kills = st.total_kills or 0
        self.pig_state.kill_elite = st.kill_elite or 0
        self.pig_state.kill_large = st.kill_large or 0
        self.pig_state.boss_assist = st.boss_assist or 0
        self.pig_state.boss_kill = st.boss_kill or 0
        self.pig_state.boss_kill_list = st.boss_kill_list or {}
        self.pig_state.planar_boss = st.planar_boss or 0
        self.pig_state.eat_count = st.eat_count or 0
        self.pig_state.eat_favorite_count = st.eat_favorite_count or 0
        self.pig_state.eat_favorite_types = st.eat_favorite_types or {}
        self.pig_state.work_count = st.work_count or 0
        self.pig_state.survival_days = st.survival_days or 0
    end
    if data.pig_level_up_monsters then
        self.pig_state.level_up_monsters = data.pig_level_up_monsters
    end
    local saved_pig_data = data.pig_data
    local pig_mode = self.control_switch and self.control_switch.PigSummon or 1
    if saved_pig_data then
        if pig_mode >= 2 then
            self.inst:DoTaskInTime(0, function() self:ChangePigSummon(pig_mode) end)
        else
            self:StartPigHealthRegen()
        end
    end
    -- 服务器重启后开关为开启但猪不存在且未死亡 → 自动重新召唤
    if pig_mode >= 2
        and not (self.pig_state.pig and self.pig_state.pig:IsValid())
        and self.pig_state.alive ~= false then
        self.inst:DoTaskInTime(0.5, function() self:Summon() end)
    end
    self:_SyncControlsToReplica() -- 同步控制面板数据到Replica，确保客户端状态正确
end

-- 同步控制配置到客户端
function Devourer:_SyncControlsToReplica()
    self.inst.replica.devourer:_SyncControls(self.control_switch, self:BumpSyncVersion("controls"))
end

-- 同步控制配置到客户端
function Devourer:ChangeLuck(stats)
    if not stats then
        stats = self.stats
    end
    local luck_mode = self.control_switch.Luck or 2
    local luck_value = 0
    local owner = self.inst.components.inventoryitem and (self.inst.components.inventoryitem:GetGrandOwner() or self.inst.components.inventoryitem.owner)

    if not self.inst.components.luckitem then
        self.inst:AddComponent("luckitem")
    end
    -- add_utils.debug_print("[Devourer:ChangeLuck] 计算幸运值，当前模式:", luck_mode, "当前属性: ", stats and ("luck:" .. (stats.luck or 0) .. ", badluck:" .. (stats.badluck or 0)) or "无")

    if luck_mode == 2 and stats.luck and stats.luck > 0 then -- 幸运
        local event_mult = self.event.YOTH and TUNING.HORSESHOE_EVENT_LUCK_MULTIPLIER or 1
        local base_luck = stats.luck or 0
        local suit_mult = owner and EntityHasSetBonus(owner, EQUIPMENTSETNAMES.YOTH_KNIGHT) and 2 or 1
        luck_value = base_luck * event_mult * suit_mult
    elseif luck_mode == 3 and stats.badluck and stats.badluck > 0 then -- 霉运
        luck_value = math.abs(stats.badluck) * -1
    elseif self.inst.components.luckitem then -- 关闭
        luck_value = 0
    end
    self.inst.components.luckitem:SetLuck(luck_value)
    self.inst.components.luckitem:SetEquippedLuck(luck_value)
    -- 推送给玩家更新 luckuser，由 updateownerluck 事件处理统一走 luckitem:OnEquip/OnUnequip 流程
    self.inst:PushEvent("updateownerluck")
end

-- 开关控制
return Devourer