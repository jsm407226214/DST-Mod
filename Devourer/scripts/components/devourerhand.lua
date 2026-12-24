local containers = require("containers")
-- local devourer_body_upgrade = TUNING.DEVOURER_BODY_UPGRADE
local devourer_configs = require('devourer_configs')
local devourer_utils = require('devourer_utils')
local devourer_medal_compat = require("devourer_medal_compat")
local hand_torch_aura = require("components/devourerhand_torch_aura")
local treadwater_hungerrate = 12
local voidwalk_hungerrate = 12

-- 昼夜自动发光：沿用吞噬者背包那套（官方光源、falloff=1 软边缘、半径=累计 light 点数）
-- 发光半径 = 累计 light 格数 × (1 + lightmult)；女王火炬提供 lightmult = 1，即范围翻倍
local function hand_light_radius(stats)
    if stats == nil then return 0 end
    local base = stats.light or 0
    if base <= 0 then return 0 end
    return base * (1 + (stats.lightmult or 0))
end

local function hand_light_wanted()
    if TheWorld == nil then return false end
    if TheWorld:HasTag("cave") then return true end
    return TheWorld.state ~= nil and TheWorld.state.isnight == true
end

local function create_hand_light(self, owner)
    local inst = self.inst
    if not owner then return end
    if not inst._hand_light then
        inst._hand_light = SpawnPrefab("alterguardianhatlight")
        inst._hand_light.entity:SetParent(owner.entity)
        inst._hand_light.Light:SetColour(180 / 255, 195 / 255, 150 / 255)
        -- 1 = 正常衰减（0.9 以下反而会把光斑边缘糊开），内圈亮、外圈渐暗
        inst._hand_light.Light:SetFalloff(1)
    end
    -- 半径每次都重设：吞噬更多发光物品后光源实体不会重建
    inst._hand_light.Light:SetRadius(math.max(0, hand_light_radius(self.stats)))
end

local function remove_hand_light(inst)
    if inst and inst._hand_light ~= nil then
        inst._hand_light:Remove()
        inst._hand_light = nil
    end
end

local function apply_hand_light(self, owner)
    local inst = self.inst
    if owner == nil or not owner:IsValid() then
        remove_hand_light(inst)
        return
    end
    if hand_light_wanted() then
        create_hand_light(self, owner)
    else
        remove_hand_light(inst)
    end
end

local function stop_hand_light_task(inst)
    if inst and inst._hand_light_task ~= nil then
        inst._hand_light_task:Cancel()
        inst._hand_light_task = nil
    end
end

local function start_hand_light(self, owner)
    local inst = self.inst
    if inst._hand_light_task == nil then
        inst._hand_light_task = inst:DoPeriodicTask(0.5, function()
            local o = inst.components.inventoryitem ~= nil and inst.components.inventoryitem.owner or nil
            local equipped = inst.components.equippable ~= nil and inst.components.equippable:IsEquipped()
            if o == nil or not equipped or (self.stats.light or 0) <= 0 then
                remove_hand_light(inst)
                stop_hand_light_task(inst)
                return
            end
            apply_hand_light(self, o)
        end)
    end
    apply_hand_light(self, owner) -- 切换瞬间就判断一次，不用等 0.5 秒
end

-- 女王火炬暗影退避领域：吞噬了女王火炬后，让手杖参与官方 FindClosestQueenTorch 判定
-- 装备在玩家身上时以玩家为中心，丢在地上时以手杖自身为中心
local function update_hand_torch_aura(self)
    local inst = self.inst
    if not (inst and inst:IsValid()) then
        if inst then hand_torch_aura.Unregister(inst) end
        return
    end

    local center
    if self.stats and self.stats.queen_torch then
        local equippable = inst.components.equippable
        local inventoryitem = inst.components.inventoryitem
        if equippable and equippable:IsEquipped() then
            local owner = inventoryitem and inventoryitem.owner
            if owner and owner:IsValid() and owner:HasTag("player") then
                center = owner
            end
        elseif inventoryitem and inventoryitem.owner == nil and not inst:IsInLimbo() then
            center = inst
        end
    end

    if center then
        hand_torch_aura.Register(inst, center)
    else
        hand_torch_aura.Unregister(inst)
    end
end

-- 温度调节
local function change_back_for_temperature(inst)
	inst:RemoveComponent("insulator")
end
local function set_winter(self, inst, double)
    if not inst then
        inst = self.inst
    end
	if inst and not inst.components.insulator then
		inst:AddComponent("insulator")
	end
    if self.stats.kw > 0 then
        local temperature = self.stats.kw
        if double then
            temperature = temperature * 2
        end
        inst.components.insulator:SetInsulation(temperature)
        inst.components.insulator:SetWinter()
    else
        change_back_for_temperature(inst)
    end
end
local function set_summer(self, inst, double)
    if not inst then
        inst = self.inst
    end
	if inst and not inst.components.insulator then
		inst:AddComponent("insulator")
	end
    if self.stats.kc > 0 then 
        local temperature = self.stats.kc
        if double then
            temperature = temperature * 2
        end
        inst.components.insulator:SetInsulation(temperature)
        inst.components.insulator:SetSummer()
    else
        change_back_for_temperature(inst)
    end
end
local function monitor_temperature(self, owner)
    if not (owner and owner.components.temperature) then return end
    local inst = self.inst
    if inst and inst.monitor_temperature_task then
        inst.monitor_temperature_task:Cancel()
        inst.monitor_temperature_task = nil
    end
    local double = false
    if self:CheckSuit("season") then
        double = true  -- 四季Boss套装效果：保温/隔热效果翻倍
    end
    -- 控制项 KeepTemp：1 自动适应 / 2 保暖优先 / 3 隔热优先（和背包一致）
    local keeptemp = self.control_switch and self.control_switch.KeepTemp or 1
    if keeptemp == 1 then -- 自动变化
        inst.monitor_temperature_task = inst:DoPeriodicTask(1, function()
            local owner_temp = owner.components.temperature and owner.components.temperature.GetCurrent and owner.components.temperature:GetCurrent()
            
            if owner_temp and owner_temp < 35 then
                set_winter(self, inst, double)  -- self 是 DevourerHand 组件，inst 是手杖实体
            elseif owner_temp and owner_temp > 35 then
                set_summer(self, inst, double)
            elseif owner_temp then
                change_back_for_temperature(inst)
            end
        end, 0)
    elseif keeptemp == 2 then
        set_winter(self, inst, double)  -- 保温
    elseif keeptemp == 3 then
        set_summer(self, inst, double)  -- 隔热
    end
end
local function stop_monitor_temperature(inst)
    if inst and inst.monitor_temperature_task then 
        inst.monitor_temperature_task:Cancel()
        inst.monitor_temperature_task = nil
        change_back_for_temperature(inst)
    end
end

local DevourerHand = Class(function(self, inst)
    self.inst = inst
    self:OnInit()
end, nil, {})

-- 初始化方法
function DevourerHand:OnInit()
    self.stats = { }
    -- 兼容模组探测缓存（后续 Upgrade_HANDS 里会读 self.mod.medal；之前从未初始化，吃到红晶甲/蓝晶甲等给 chaos_defense 的物品会报 nil 错误）
    self.mod = { medal = devourer_medal_compat.HasMedalMod() }
    self.upgrade_effects = devourer_utils.deepcopy(devourer_configs.hand_devour_items)
    self.spellbook_effects = devourer_utils.deepcopy(devourer_configs.hand_spellbook_effect)
    self.share_skins = devourer_configs.shared_hand_prefabs or {}
    
    -- 初始化配置数据（写死，无需外部传入）
    local config_control_data = STRINGS.DEVOURER_ALL_CONTROLS.HAND or {}
    -- 存储当前值（基于default初始化）
    -- DebugLog 是纯运行期开关，刻意不进 control_switch：
    --  1) control_switch 会被 OnSave 整体存档，放进来就变成持久化的了；
    --  2) 它还被同步到 replica 供面板读取，放进来会盖掉客户端从 TUNING 读到的真实状态。
    self.control_switch = {}
    for key, cfg in pairs(config_control_data) do
        if key ~= "DebugLog" then
            self.control_switch[key] = cfg.default
        end
    end

    self._cooldown_timers = {
        extradamage = {
            all = 0.3,
            pre = 5
        },
    }
    self.event = {
        YOTP = IsSpecialEventActive(SPECIAL_EVENTS.YOTP),  -- 是否开启猪王年
        YOTR = IsSpecialEventActive(SPECIAL_EVENTS.YOTR),  -- 是否开启兔人年
        CARNIVAL = IsSpecialEventActive(SPECIAL_EVENTS.CARNIVAL),  -- 是否开启盛夏鸦年华
        HALLOWED_NIGHTS = IsSpecialEventActive(SPECIAL_EVENTS.YOTP),  -- 是否开启万圣节
        WINTERS_FEAST = IsSpecialEventActive(SPECIAL_EVENTS.YOTP),  -- 是否开启冬季盛宴
        YOTH = IsSpecialEventActive(SPECIAL_EVENTS.YOTH),  -- 是否开启发条骑士之年
    }
    self.tags = {}

    self.PLAYER = {}
end


function DevourerHand:DevourerTip(inst)
    local prefab = inst.prefab
    if prefab == "goldnugget" then
        self:ShowUnDevouredItems()          -- 吞噬提示
    elseif prefab == "moonrocknugget" then
        
    end
    if inst.components.stackable and inst.components.stackable:StackSize() > 1 then
        inst.components.stackable:Get(1):Remove()  -- 移除1个用于提示
    else
        inst:Remove()  -- 非堆叠物品直接销毁
    end
    return true
end

function DevourerHand:CheckEnable(prefab)
    return self and self.upgrade_effects and self.upgrade_effects[prefab] and self.upgrade_effects[prefab].enab or false
end

function DevourerHand:CanDevourer(item)
    -- 初始日志：记录检查开始和传入的物品信息
    devourer_utils.debug_print("[DevourerHand Check] 开始检查物品是否可吞噬")
    devourer_utils.debug_print(string.format("  传入物品: %s", tostring(item and item.prefab or "nil")))

    -- 检查物品和升级效果表是否存在
    if item and item.prefab and self.upgrade_effects and self.upgrade_effects[item.prefab] and self.upgrade_effects[item.prefab].show then
        local tempcheck = self.upgrade_effects[item.prefab]
        devourer_utils.debug_print(string.format(" [DevourerHand Check] %s: max=%s, current=%s, enab=%s, show=%s", item.prefab,
            tostring(tempcheck.max),
            tostring(tempcheck.cur),
            tostring(tempcheck.enab),
            tostring(tempcheck.show)))

        if tempcheck.max ~= nil then
            -- 有数量限制的升级材料检查
            devourer_utils.debug_print("  处理有数量限制的材料...")
            local result = tempcheck.max > tempcheck.cur
            devourer_utils.debug_print(string.format("[DevourerHand Check] 检查结果: max:%s - current:%s" ,tempcheck.max ,tempcheck.cur))
            return result
        else
            -- 无数量限制的检查
            devourer_utils.debug_print("  处理无数量限制的材料...")
            local result = tempcheck.enab ~= true
            devourer_utils.debug_print(string.format("[DevourerHand Check] 检查结果: enab:%s" ,tostring(tempcheck.enab)))
            return result
        end
    end

    -- 默认情况日志
    if not item then
        devourer_utils.debug_print("[DevourerHand Check] 检查失败: 物品对象为nil")
    elseif not item.prefab then
        devourer_utils.debug_print("[DevourerHand Check] 检查失败: 物品prefab为nil")
    elseif not self.upgrade_effects then
        devourer_utils.debug_print("[DevourerHand Check] 检查失败: upgrade_effects表为nil")
    elseif not self.upgrade_effects[item.prefab] then
        devourer_utils.debug_print(string.format("[DevourerHand Check] 检查失败: 物品%s不在升级效果表中", item.prefab))
    elseif not self.upgrade_effects[item.prefab].show then
        devourer_utils.debug_print(string.format("[DevourerHand Check] 检查失败: 物品%s的Show字段为false", item.prefab))
    end

    return false
end

-- 额外百分比物理
function DevourerHand:ExtraDamage(owner, target)
    if self and target and target.components.combat then
        local stats = self.stats
        local inst = self.inst
        local damage = 0
        local spdamage = { planar = 0 }
        local predamage = stats.predamage or 0 -- 怪物百分比生命值伤害
        local player_health_damage = stats.player_health_damage or 0 -- 玩家百分比生命值伤害
        -- local player_sanity_damage = stats.player_sanity_damage or 0 -- 玩家百分比精神值伤害
        -- local player_hunger_damage = stats.player_hunger_damage or 0 -- 玩家百分比饥饿值伤害
        if predamage > 0 and not inst.etd_pre_cooldown then -- 怪物百分比生命值伤害
            local etd_pre_cooldown = self._cooldown_timers.extradamage.pre or 5
            inst.etd_pre_cooldown = true
            inst:DoTaskInTime(etd_pre_cooldown, function()
                inst.etd_pre_cooldown = nil
            end)
            local predamage = math.max(target.components.health.maxhealth * predamage, 1)
            damage = damage + predamage
        end
        -- if player_health_damage > 0 and not inst.player_health_damage_cooldown then -- 玩家最大生命值百分比伤害
        --     local player_health_damage_cooldown = self._cooldown_timers.extradamage.player_health_damage or 30
        --     inst.player_health_damage_cooldown = true
        --     inst:DoTaskInTime(etd_pre_cooldown, function()
        --         inst.player_health_damage_cooldown = nil
        --     end)
        --     local predamage = math.max(owner.components.health.maxhealth * player_health_damage, 1)
        --     damage = damage + predamage
        -- end
        target.components.combat:GetAttacked(owner, damage, nil, nil, spdamage)
    end
end
-- 百分比吸血
function DevourerHand:BloodSucking(player, data)
    if self and self.stats and self.stats.bloodsucking and self.stats.bloodsucking > 0 
        and player and player.components.health and not player.components.health:IsDead() then
        local damage = data and data.damage
        if damage and damage > 0 then
            player.components.health:DoDelta(damage * self.stats.bloodsucking)
        end
    end
end
local AREAATTACK_MUST_TAGS = { "_combat" }
-- 范围攻击
function DevourerHand:AreaAttack(player, target)
    local weapon = self.inst
    local x, y, z = target.Transform:GetWorldPosition()
    local range = 3
    local excludetags = TheNet:GetPVPEnabled() and devourer_configs.AreaAttack_EXCLUDE_TAGS_PVP or devourer_configs.AreaAttack_EXCLUDE_TAGS
    local area_attack_bonus = 0.5 -- 范围伤害倍率

    local area_attack_success = false
    local ents = TheSim:FindEntities(x, y, z, range, AREAATTACK_MUST_TAGS, excludetags)
    for i, ent in ipairs(ents) do
        if ent ~= target and ent.components.combat and player.components.combat:IsValidTarget(ent) then
            -- player:PushEvent("onareaattackother", { target = ent, weapon = weapon, stimuli = "shadow" })
            player:PushEvent("onareaattackother", { target = ent, weapon = weapon })
            local dmg, spdmg = player.components.combat:CalcDamage(ent, weapon, area_attack_bonus)
            ent.components.combat:GetAttacked(player, dmg, weapon, "shadow", spdmg)
            area_attack_success = true
        end
    end
    if area_attack_success then
        -- 生成特效
        -- local fx = SpawnPrefab("shadow_merm_smacked_poof_fx")
        local fx = SpawnPrefab("waterballoon_splash") -- 因为是海洋之力，所以要找个水花特效
        fx.Transform:SetPosition(x, y, z)
        player.components.sanity:DoDelta(-1, true)
    end
end
----------------------------------------------------------------------------------------------------
----- 电击·闪电链（照吞噬者背包 scripts/components/devourer.lua 的 ChainLightning 复刻）
----- 刻意不使用官方 weapon:SetElectric()：官方会给攻击加 electric stimuli，
----- 命中后走官方触电流程，burn_on_electrocute 的生物会被点着（晨星锤就是这个坑）。
----- 这里改成命中后自己补一次电系伤害：主目标 + 附近最多 ELECTRIC_CHAIN_COUNT 个目标，
----- 各受本次攻击力 ELECTRIC_DMG_MULT 的电系伤害；僵直仍走官方 electrocute 事件入口，
----- 但显式 noburn，伤害本身也不带 electric stimuli，所以不会着火。
local ELECTRIC_DMG_MULT = 0.5      -- 电系伤害 = 本次攻击力 × 50%
local ELECTRIC_CHAIN_COUNT = 3     -- 额外连锁目标数
local ELECTRIC_CHAIN_RANGE = 8     -- 连锁搜索半径（格）
local ELECTRIC_FX_DURATION = 0.8   -- 补挂触电特效的时长（秒）
local ELECTRIC_FX_COLOR = { 0.1, 0.09, 0.12 }  -- 黑色电流（和背包保持一致；官方全局触电特效不动）
local ELECTRIC_FX_SCALE = 0.6      -- 补挂特效缩放（官方本体按体型取，偏大）

-- 连锁排除标签：直接复用范围攻击那份名单（companion/glommer/abigail/notarget/player 等），
-- 再补墙、建筑（别拆自家基地）和能量静电（瓦格斯塔夫实验目标，打死会判定实验失败）
local function make_electric_exclude_tags(src)
    local t = { "FX", "wall", "structure", "moonstorm_static" }
    for _, tag in ipairs(src) do
        table.insert(t, tag)
    end
    return t
end
local ELECTRIC_CHAIN_EXCLUDE_TAGS_PVP = make_electric_exclude_tags(devourer_configs.AreaAttack_EXCLUDE_TAGS_PVP)
local ELECTRIC_CHAIN_EXCLUDE_TAGS = make_electric_exclude_tags(devourer_configs.AreaAttack_EXCLUDE_TAGS)

-- 月灵助攻召唤物是友方，不该被链
local function IsOurSummon(ent)
    return ent ~= nil and ent.prefab == "alterguardianhat_projectile"
end

-- 官方 SGdaywalker 疲劳(tired)阶段的 nil 漏洞（同背包注释）：被电进 electrocute 状态会崩服务端，
-- 这个窗口只结算伤害、不电倒它
local function IsTiredDaywalker(ent)
    return ent ~= nil and ent.prefab == "daywalker"
        and ent.sg ~= nil and ent.sg:HasStateTag("tired")
end

-- 取这一击的攻击力：官方 CalcDamage 返回 (物理伤害, 特殊伤害表)，
-- 有些模组把物理整体塞进特殊通道，只读第一个返回值会恒为 0
local function GetHandAttackDamage(combat, target, weapon, mult)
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
    return dmg or 0
end

-- 电击·闪电链本体，由 Weapon_OnAttack 在「攻击特效」开关打开时调用
function DevourerHand:Attack_ElectricChain(player, target)
    local inst = self.inst
    if not (player ~= nil and player:IsValid() and target ~= nil and target:IsValid()) then
        return
    end
    if player.components.combat == nil then
        return
    end

    local atk = GetHandAttackDamage(player.components.combat, target, inst, 1)
    if atk <= 0 and inst.components.weapon ~= nil then
        atk = inst.components.weapon.damage or 0 -- 兜底：武器自身的攻击力
    end
    if atk <= 0 then
        return
    end

    local function Zap(ent, from_pos)
        if not (ent ~= nil and ent:IsValid() and ent.components.combat ~= nil) then
            return
        end
        if ent.components.health ~= nil and ent.components.health:IsDead() then
            return
        end

        -- 电系伤害（不带 stimuli，避免目标状态机再触发一次会着火的触电）
        ent.components.combat:GetAttacked(player, atk * ELECTRIC_DMG_MULT, inst, nil, nil)

        -- 电羊充电：官方入口就是实体事件 lightningstrike
        if ent:IsValid() and ent:HasTag("lightninggoat") and not ent:HasTag("charged") then
            ent:PushEvent("lightningstrike")
            devourer_utils.debug_print("[电击] 已为电羊充电")
        end

        -- 僵直：走官方触电事件入口，attacker 参与电抗递增判定，noburn 明确不着火
        local stunned = false
        local tired_pig = IsTiredDaywalker(ent)
        if not tired_pig and ent:IsValid() and ent.sg ~= nil and ent.components.health ~= nil then
            stunned = CommonHandlers.TryElectrocuteOnEvent(ent, { attacker = player, noburn = true }) == true
            devourer_utils.debug_print(string.format("[电击] 僵直 %s: %s", tostring(ent), stunned and "成功" or "被拒"))
        end

        -- 电流特效统一用我们这套（黑色、缩小）：僵直成功时改状态机自己挂的那份，失败时自己补一份
        local fx = nil
        if stunned then
            fx = ent.sg.statemem and ent.sg.statemem.fx
        elseif not tired_pig then
            fx = SpawnPrefab("electrocute_fx")
            if fx ~= nil then
                fx:SetFxTarget(ent, ELECTRIC_FX_DURATION, nil)
            end
        end
        if fx ~= nil and fx:IsValid() and fx.AnimState ~= nil then
            fx.AnimState:SetMultColour(ELECTRIC_FX_COLOR[1], ELECTRIC_FX_COLOR[2], ELECTRIC_FX_COLOR[3], 1)
            -- SetFxTarget 内部会做随机镜像，这里连镜像一起重设
            fx.AnimState:SetScale(math.random() < 0.5 and -ELECTRIC_FX_SCALE or ELECTRIC_FX_SCALE, ELECTRIC_FX_SCALE)
        end

        -- 链接电弧：从来源位置到目标画官方 shock_arc_fx（和黑色命中电光区分开）
        if from_pos ~= nil and ent.Transform ~= nil then
            local x, y, z = ent.Transform:GetWorldPosition()
            local arc = SpawnPrefab("shock_arc_fx")
            if arc ~= nil then
                arc.Transform:SetPosition((x + from_pos[1]) / 2, from_pos[2], (z + from_pos[3]) / 2)
                arc:ForceFacePoint(x, y, z)
            end
        end
    end

    local tx, ty, tz = target.Transform:GetWorldPosition()
    Zap(target, nil)

    -- 连锁：附近还能打的目标，按距离由近到远
    local excludetags = TheNet:GetPVPEnabled() and ELECTRIC_CHAIN_EXCLUDE_TAGS_PVP or ELECTRIC_CHAIN_EXCLUDE_TAGS
    local ents = TheSim:FindEntities(tx, ty, tz, ELECTRIC_CHAIN_RANGE, nil, excludetags)
    local chain_targets = {}
    for _, ent in ipairs(ents) do
        if ent ~= target and ent ~= player
            and ent.components.combat ~= nil and ent.components.health ~= nil
            and not ent.components.health:IsDead()
            and not IsTiredDaywalker(ent)
            and not IsOurSummon(ent)
            and player.components.combat:IsValidTarget(ent) then
            table.insert(chain_targets, ent)
        end
    end
    table.sort(chain_targets, function(a, b)
        return a:GetDistanceSqToInst(target) < b:GetDistanceSqToInst(target)
    end)
    devourer_utils.debug_print(string.format("[电击] 闪电链: 攻击力=%.1f 主伤害=%.1f 连锁目标=%d",
        atk, atk * ELECTRIC_DMG_MULT, math.min(ELECTRIC_CHAIN_COUNT, #chain_targets)))
    for i = 1, math.min(ELECTRIC_CHAIN_COUNT, #chain_targets) do
        Zap(chain_targets[i], { tx, ty, tz })
    end
end

function DevourerHand:Attack_Freeze(target, stats) -- 攻击冰冻敌人，并且熄灭火焰
    if target.components.sleeper ~= nil and target.components.sleeper:IsAsleep() then
        target.components.sleeper:WakeUp()
    end
    if target.components.burnable ~= nil then
        if target.components.burnable:IsBurning() then
            target.components.burnable:Extinguish()
        elseif target.components.burnable:IsSmoldering() then
            target.components.burnable:SmotherSmolder()
        end
    end
    if target.sg ~= nil and not target.sg:HasStateTag("frozen") and target.components.freezable ~= nil and target:IsValid() then
        target.components.freezable:AddColdness(stats.freeze or 1)
        target.components.freezable:SpawnShatterFX()
    end
end
function DevourerHand:Attack_ControlledBurn(inst, attacker, target)
    -- 点燃敌人, 不能重复点燃
    if not target._devourer_attack_fire_flag then -- 标记，存在说明被点燃，不重复点燃
        if target.components.burnable and target.components.health ~= nil and not target.components.health:IsDead() then
            -- 标记正在燃烧
            target._devourer_attack_fire_flag = true
            -- 触发点燃时的特效
            local point = target:GetPosition()
            SpawnPrefab("tauntfire_fx").Transform:SetPosition(point:Get())
            target.components.burnable.controlled_burn = {
                duration_creature = 3,
                damage = 0, -- 这里设置为0，因为官方的可控燃烧会限制技能
            }
            if target and target.sg and target.sg.mem and target.sg.mem.burn_on_electrocute then
                target.sg.mem.burn_on_electrocute = false
                target._devourer_burn_on_electrocute_flag = true
            end
            target.components.burnable:SpawnFX(nil)
            target.components.burnable.controlled_burn = nil
            if target.components.freezable then
                target._devourer_freeze_damagetobreak = target.components.freezable.damagetobreak or 0
                target.components.freezable.damagetobreak = TUNING.DEVOURER.HAND.DAMAGE_BURN * 2 -- 打破冻结的伤害是燃烧伤害+1，这里*2，避免一些小问题
            end
            if target._devourer_attack_fire_task == nil then
                target._devourer_attack_fire_task = target:DoPeriodicTask(0.5,function ()
                    if target.components.health ~= nil and not target.components.health:IsDead() then
                        target.components.health:DoDelta(-TUNING.DEVOURER.HAND.DAMAGE_BURN)
                    -- else
                    --     if target.components.burnable then
                    --         target.components.burnable:KillFX()
                    --     end
                    --     if target._devourer_attack_fire_task then
                    --         target._devourer_attack_fire_task:Cancel()
                    --         target._devourer_attack_fire_task = nil
                    --     end
                    elseif target._devourer_burn_on_electrocute_flag then
                        target._devourer_burn_on_electrocute_flag = true
                    end
                end)
            end
            target:DoTaskInTime(10,function ()
                if target then
                    -- 标记停止燃烧
                    target._devourer_attack_fire_flag = false
                    if target.components.burnable then
                        target.components.burnable:KillFX()
                    end
                    if target._devourer_attack_fire_task then
                        target._devourer_attack_fire_task:Cancel()
                        target._devourer_attack_fire_task = nil
                    end
                    if target._devourer_burn_on_electrocute_flag then
                        target._devourer_burn_on_electrocute_flag = true
                    end
                    if target._devourer_freeze_damagetobreak then
                        if target.components.freezable then
                            target.components.freezable.damagetobreak = target._devourer_freeze_damagetobreak
                            target._devourer_freeze_damagetobreak = nil
                        end
                    end
                end
            end)
        end
    end
end
function DevourerHand:CheckControlSwitch(switch_name, check_value)
    local switch = self.control_switch[switch_name]
    if switch == nil then
        devourer_utils.debug_print("CheckControlSwitch: 无效的开关名称", switch_name)
        return false
    end
    
    return switch >= check_value  -- 数字值大于等于检查值则视为开启
end
-- 击中事件监听
function DevourerHand:On_Hit(player, data)
    if self and data and data.target ~= nil and data.target:IsValid() and not data.redirected and not self._attack_hit then
        self._attack_hit = true
        local target = data.target
        local stats = self.stats
        local inst = self.inst
        if stats then
            if stats.bloodsucking and stats.bloodsucking > 0 then
                self:BloodSucking(player, data)
            end
        end
        self._attack_hit = false  -- 标记攻击状态，避免重复触发
    end
end

function DevourerHand:CheckSuit(suitKey, stats) -- 检查套装是否启用
    -- 检查 self 和 self.stats 是否存在
    if not self or not suitKey then
        return false
    end
    if not stats then
        stats = self.stats or {}
    end
    -- 检查套装配置是否存在
    local requiredCount = devourer_configs.suits[suitKey]
    if not requiredCount then
        return false
    end
    -- 检查当前套装数量是否足够
    local currentCount = stats[suitKey] or 0
    -- 最终判断
    local result = (currentCount >= requiredCount)
    -- devourer_utils.debug_print(string.format("[DevourerHand CheckSuit] 套装检查: %s, 当前数量: %d, 需要数量: %d, 允许效果: %s, 结果: %s",suitKey, currentCount, requiredCount, tostring(allowed), tostring(result)))

    return result
end

-- 冰冻抗性：官方 Freezable:SetResistance(res) 只接收一个参数，是直接覆盖 freezable.resistance，
-- 没有 source / modifier 机制（见 scripts/components/freezable.lua 第 73 行）。
-- 所以多件提供 freeze_res 的装备各自调一次会互相覆盖，后装备的把前面的顶掉。
-- 这里改成在 owner 上登记所有来源，统一算一次总和再写回去（同 slipperyfeet 的多来源做法）。
local function refresh_freeze_res(owner)
    local freezable = owner ~= nil and owner.components.freezable or nil
    local sources = owner ~= nil and owner._devourer_freeze_sources or nil
    if freezable == nil or sources == nil then
        return
    end

    local total = 0
    for _, v in pairs(sources) do
        total = total + v
    end

    if next(sources) == nil then
        -- 没有来源了，还原成第一次接管时记下的基础值（护甲/角色本身）
        freezable:SetResistance(owner._devourer_freeze_base or 1)
        owner._devourer_freeze_sources = nil
        owner._devourer_freeze_base = nil
    else
        freezable:SetResistance((owner._devourer_freeze_base or 1) + total)
    end
end

local function add_freeze_res(self, owner, amount)
    if owner == nil or owner.components.freezable == nil then
        return
    end
    if owner._devourer_freeze_sources == nil then
        owner._devourer_freeze_sources = {}
        -- 只记一次：第一个来源接管前的原始抗性
        owner._devourer_freeze_base = owner.components.freezable.resistance or 1
    end
    owner._devourer_freeze_sources[self.inst] = amount
    refresh_freeze_res(owner)
end

local function remove_freeze_res(self, owner)
    local sources = owner ~= nil and owner._devourer_freeze_sources or nil
    if sources == nil then
        return
    end
    sources[self.inst] = nil
    refresh_freeze_res(owner)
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

-- 添加特殊标签
local function AddPlayerTagWithLog(self, owner, tag, desc)
    if self.stats[tag] and not owner:HasTag(tag) then
        self.tags[tag] = true
        owner:AddTag(tag)
        devourer_utils.debug_print(string.format("[角色标签] 已添加: %s (%s)", tag, desc))
    end
end

-- 手部装备的吞噬特殊方法
function DevourerHand:EquipUpdate_HANDS(inst, owner)
    local stats = self and self.stats
    if stats.attack_speed and stats.attack_speed > 0 and owner.components.combat then -- 额攻击距离
        if not self.old_attack_speed then
            self.old_attack_speed = owner.components.combat.min_attack_period or 4
        end
        local new_attack_speed = self.old_attack_speed - stats.attack_speed
        owner.components.combat:SetAttackPeriod(new_attack_speed)
    end
    -- 吸血,onhitother表示攻击命中后（伤害计算完成）
    if stats.bloodsucking and stats.bloodsucking > 0 then
        self.hitother_equip = true
    end
    
    -- 沃尔夫冈力量流失
    if stats.mightiness and stats.mightiness > 0 and owner.components.mightiness then
        local mightiness_rate = math.max(1-stats.mightiness, 0)
        owner.components.mightiness.ratemodifiers:SetModifier(inst, mightiness_rate, "devourer_body")
    end

    -- -- 踏雪无痕（冰面不打滑）
    -- if stats.walkice and owner.components.slipperyfeet then
    --     if not owner.original_sf_decay_accel and owner.components.slipperyfeet.decay_accel then-- 记录原始值
    --         owner.original_sf_decay_accel = owner.components.slipperyfeet.decay_accel
    --     end
    --     -- 禁用滑行衰减加速
    --     owner.components.slipperyfeet.decay_accel = 0
    --     if not owner.original_sf_threshold and owner.components.slipperyfeet.threshold then-- 记录原始值
    --         owner.original_sf_threshold = owner.components.slipperyfeet.threshold
    --     end
    --     owner.components.slipperyfeet.threshold = 10000
    -- end

    -- 赋值逻辑：添加来源并取最大值
    -- 踏雪无痕（冰面不打滑）
    if stats.walkice and owner.components.slipperyfeet then
        InitSourceTables(owner)
        local sourceKey = "devourerhand"  -- 当前来源标识，可根据实际来源命名
        
        -- 处理decay_accel
        if not owner.original_sf_decay_accel then
            -- 首次记录原始值
            owner.original_sf_decay_accel = owner.components.slipperyfeet.decay_accel
        end
        -- 记录当前来源的值（这里0是该来源要设置的值）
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
        -- 记录当前来源的值（这里10000是该来源要设置的值）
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

    -- 发光：有发光点数就交给昼夜轮询，白天/出洞自动熄灭
    if stats.light and stats.light > 0 then
        start_hand_light(self, owner)
    else
        remove_hand_light(inst)
        stop_hand_light_task(inst)
    end

    -- 女王火炬暗影退避：装备后以玩家为领域中心
    update_hand_torch_aura(self)
end

-- 开启特殊效果
function DevourerHand:EquipUpdate(inst, owner)
    local stats = self and self.stats
    -- if devourer_body_upgrade and stats then
    if stats then
        if not inst then 
            inst = self.inst
        end
        if inst and not owner then 
            owner = inst.components.inventoryitem.owner
        end
        if not (inst and owner and owner:HasTag("player")) then
            return
        end
        if inst.slot_type == EQUIPSLOTS.HANDS then
            self:EquipUpdate_HANDS(inst, owner)
        elseif inst.slot_type == EQUIPSLOTS.BODY then
            self:EquipUpdate_BODY(inst, owner)
        elseif inst.slot_type == EQUIPSLOTS.HEAD then
            self:EquipUpdate_HEAD(inst, owner)
        end

        if not self.PLAYER[owner.GUID] then
            self.PLAYER[owner.GUID] = {}
        end

        -- if stats.planardefense and stats.planardefense > 0 then
        --     if not owner.components.planardefense then
        --         owner:AddComponent("planardefense")
        --     end
        --     owner.components.planardefense:AddBonus(inst, stats.planardefense, "devourer_body")
        -- end

        if stats.externaldamage and stats.externaldamage > 0 and owner and owner.components.combat and self:CheckControlSwitch("ExtraDamage", 2) then
            owner.components.combat.externaldamagemultipliers:SetModifier(inst, 1 + stats.externaldamage)
        end

        -- 饥饿速度
        if stats.hunger_rate and stats.hunger_rate > 0 and owner.components.hunger then
            local hunger_rate = stats.hunger_rate
            hunger_rate = math.max(1 - hunger_rate, 0.1)
            owner.components.hunger.burnratemodifiers:SetModifier(inst, hunger_rate, "devourer_body")
        end

        -- 保暖/隔热
        if (stats.kw and stats.kw > 0) or (stats.kc and stats.kc > 0) and owner.components.temperature then
            monitor_temperature(self, owner)
        end

        -- 理智下降抗性
        if stats.saresistance and stats.saresistance > 0 and owner.components.sanity then
            local saresistance = math.max(1 - stats.saresistance, 0) -- 这里的值是百分比，0-1之间，0.1即是只受到10%影响，譬如原本每分钟下降10，现在下降1
            owner.components.sanity.neg_aura_modifiers:SetModifier(inst, saresistance)
        end

        -- 火焰伤害减免
        if stats.firedreduction and stats.firedreduction > 0 and owner.components.health ~= nil and owner.components.health.externalfiredamagemultipliers then
            local firedrate = math.max(1 - stats.firedreduction, 0)
            owner.components.health.externalfiredamagemultipliers:SetModifier(inst, firedrate)
        end

        -- 冰冻抗性（多来源加算，见 refresh_freeze_res 上方注释）
        if stats.freeze_res and stats.freeze_res > 0 then
            add_freeze_res(self, owner, stats.freeze_res)
        end
        
        if self:CheckSuit("overlord") then
            AddPlayerTagWithLog(self, owner, "overlord", "霸者神威")
        end
        if self.hitother_equip then    -- 击中事件监听
            if inst._onhit then -- 每次加载的时候去掉之前的，因为这个可以重复，避免多个一起导致数据异常
                owner:RemoveEventCallback("onhitother", inst._onhit)
                inst._onhit = nil
            end
            inst._onhit = function(owner, data) 
                self:On_Hit(owner, data) 
            end
            owner:ListenForEvent("onhitother", inst._onhit)
        end

        if self.attacked_equip then    -- 被击中事件监听
            if inst._on_attacked then
                inst:RemoveEventCallback("attacked", inst._on_attacked, owner)
                inst._on_attacked = nil
            end
            inst._on_attacked = function(owner, data)
                self:On_Attacked(owner, data)
            end
            inst:ListenForEvent("attacked", inst._on_attacked, owner)
        end
    end
end

-- 关闭特殊效果
function DevourerHand:UnEquipUpdate(inst, owner)
    local stats = self and self.stats
    -- if devourer_body_upgrade and stats then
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

        -- 女王火炬暗影退避：卸下后按新状态重算领域中心（丢地→手杖自身，入包→注销）
        -- 放在早退判断之前，确保丢地(owner=nil)时也能刷新
        update_hand_torch_aura(self)

        if not (inst and owner and owner:HasTag("player")) then
            return
        end

        -- 卸下即撤灯并停掉昼夜轮询
        remove_hand_light(inst)
        stop_hand_light_task(inst)

        -- 额外伤害
        if stats.externaldamage and stats.externaldamage > 0 and owner and owner.components.combat then
            owner.components.combat.externaldamagemultipliers:RemoveModifier(inst)
        end
    
        -- 饥饿速度恢复正常
        if owner.components.hunger ~= nil then 
            owner.components.hunger.burnratemodifiers:RemoveModifier(inst, "devourer_body")
        end
    
        -- 保暖/隔热
        if (stats.kw and stats.kw > 0) or (stats.kc and stats.kc > 0) then
            stop_monitor_temperature(inst)
        end

        -- 理智下降抗性
        if owner.components.sanity then
            owner.components.sanity.neg_aura_modifiers:RemoveModifier(inst)
        end
        if stats.attack_speed and stats.attack_speed > 0 and owner.components.combat and self.old_attack_speed then -- 额攻击距离
            owner.components.combat:SetAttackPeriod(self.old_attack_speed)
            self.old_attack_speed = nil
        end
        -- 吸血
        if stats.bloodsucking and stats.bloodsucking > 0 then
            hitother = true
        end
        
        -- 火焰伤害减免
        if stats.firedreduction and stats.firedreduction > 0 and owner.components.health ~= nil and owner.components.health.externalfiredamagemultipliers then
            owner.components.health.externalfiredamagemultipliers:RemoveModifier(inst)
        end

        -- 冰冻抗性（只摘掉自己这一条来源，其余来源重新算总和）
        remove_freeze_res(self, owner)
        
        if stats.mightiness and stats.mightiness > 0 and owner.components.mightiness then
            owner.components.mightiness.ratemodifiers:RemoveModifier(inst, "devourer_body")
        end

        -- -- 踏雪无痕（冰面不打滑）
        -- if stats.walkice and owner.components.slipperyfeet then
        --     local original_sf_decay_accel = owner.original_sf_decay_accel or TUNING.WILSON_RUN_SPEED * 2 or 12
        --     owner.components.slipperyfeet.decay_accel = original_sf_decay_accel
        --     owner.original_sf_decay_accel = nil
        --     local original_sf_threshold = owner.original_sf_threshold or TUNING.WILSON_RUN_SPEED * 4 or 24
        --     owner.components.slipperyfeet.threshold = original_sf_threshold
        --     owner.original_sf_threshold = nil
        -- end
        -- 移除逻辑：移除指定来源并重新计算最大值
        -- 踏雪无痕（冰面不打滑）
        if stats.walkice and owner.components.slipperyfeet and owner.slipperyfeet_sources then
            local sourceKey = "devourerhand"  -- 要移除的来源标识，需与添加时一致
            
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
        
        if self:CheckSuit("shadow") then
            hitother = true
        end

        -- 移除特殊标签
        local function RemovePlayerTag(tag, desc)
            if owner:HasTag(tag) and self.tags[tag] then
                owner:RemoveTag(tag)
            end
        end
        RemovePlayerTag("overlord")
        RemovePlayerTag("rabbitdisguise")
        RemovePlayerTag("master_crewman")
        RemovePlayerTag("boat_health_buffer")
    
        if inst._onattack then -- 安全移除之前的回调（如果存在）
            inst:RemoveEventCallback("onattackother", inst._onattack, owner)
            inst._onattack = nil
        end
        if inst._onhit then -- 每次加载的时候去掉之前的，因为这个可以重复，避免多个一起导致数据异常
            owner:RemoveEventCallback("onhitother", inst._onhit)
            inst._onhit = nil
        end
    end
end

-- 检查某个效果是否应该被应用
function DevourerHand:CheckEffect(effectKey)
    return true
    -- -- 获取配置值（大写键名）
    -- local tuning_value
    -- if effectKey == "hp" or effectKey == "hunger" or effectKey == "sanity" then
    --     tuning_value = TUNING.DEVOURER_BODY_FOOD_MAX
    -- else  
    --     local tuning_key = string.upper(effectKey)
    --     tuning_value = TUNING.DEVOURER_EFFECT[tuning_key]
    -- end
    
    -- -- 记录调试信息
    -- devourer_utils.debug_print(string.format("[CheckEffect] 检查效果: %s (配置值: %s)", 
    --     effectKey, 
    --     tostring(tuning_value)
    -- ))
    
    -- -- 判断逻辑：
    -- -- 1. 如果配置不存在 → 正常处理（返回 true）
    -- -- 2. 如果配置存在且为 true → 正常处理（返回 true）
    -- -- 3. 如果配置存在且为非零数值 → 正常处理（返回 true）
    -- -- 4. 如果配置存在且为 false 或 0 → 跳过（返回 false）
    -- if tuning_value == nil then
    --     devourer_utils.debug_print(string.format("[CheckEffect] 效果 %s 未被配置，默认允许", effectKey))
    --     return true  -- 配置不存在，正常处理
    -- elseif tuning_value == true then
    --     devourer_utils.debug_print(string.format("[CheckEffect] 效果 %s 配置为 true，允许", effectKey))
    --     return true  -- 配置为 true，正常处理
    -- elseif type(tuning_value) == "number" and tuning_value ~= 0 then
    --     devourer_utils.debug_print(string.format("[CheckEffect] 效果 %s 配置为数值 %s，允许", effectKey, tostring(tuning_value)))
    --     return true  -- 配置为非零数值，正常处理
    -- else
    --     devourer_utils.debug_print(string.format("[CheckEffect] 效果 %s 配置为 %s，跳过", effectKey, tostring(tuning_value)))
    --     return false -- 其他情况（false 或 0），跳过
    -- end
end

function DevourerHand:CheckTool(name)
    local tool_info = devourer_utils.GetToolDataByName(devourer_configs.tool_spellbook, name)
    local last_tool_info = devourer_utils.GetToolDataByName(devourer_configs.tool_spellbook, self.inst.tool_type)
    local check = true
    local msg = nil
    -- 某些工具切换前的检查，譬如海钓竿切换成其他工具，需要判断是否正在垂钓，是的话不能切换
    if last_tool_info and last_tool_info.change_checkfn then
        check, msg = last_tool_info.change_checkfn(self.inst)
    end
    if check then -- 前面的校验通过或者没有，则判断切换后的工具是否解锁
        if tool_info and tool_info.checkfn then
            check, msg = tool_info.checkfn(self.inst, self)
        else
            if not self.stats[name] then
                check = false
            end
        end
    end
    return check, msg
end

local function cane_unequipped(inst)
    if inst._vfx_fx_inst ~= nil then
        inst._vfx_fx_inst:Remove()
        inst._vfx_fx_inst = nil
    end
    if inst._trailtask ~= nil then
        inst._trailtask:Cancel()
        inst._trailtask = nil
    end
end
function DevourerHand:ClearTool(is_broken, name)
    local inst = self.inst
    local tool_info = devourer_utils.GetToolDataByName(devourer_configs.tool_spellbook, name or inst.tool_type)

    for k, v in pairs(inst.components.tool.actions) do
        inst:RemoveTag(k.id.."_tool")
    end
    inst.components.tool.actions = {}
    if tool_info and tool_info.clearfn then
        tool_info.clearfn(inst, is_broken)
    end
	if not is_broken and inst.components.equippable and inst.components.equippable:IsEquipped() then
		local owner = inst.components.inventoryitem and inst.components.inventoryitem:GetGrandOwner()
		if owner ~= nil and owner.AnimState ~= nil then
            inst._sepcial_unequip(inst, owner)
		end
	end
    cane_unequipped(inst)
    -- 工具形态被清掉后刷新能力勋章侧状态（月光标签 / owner 字段 / GetLossPouch 等）
    devourer_medal_compat.Update(inst)
end
function DevourerHand:ChangeNewTool()
    local inst = self.inst
    local tool_info = devourer_utils.GetToolDataByName(devourer_configs.tool_spellbook, inst.tool_type)
    -- inst.AnimState:SetMultColour(0, 0, 0, .5)

    if not (inst.tool_skins and inst.tool_skins[inst.tool_type]) then -- 没有初始化的赋值一下
        local prefab_list = devourer_utils.FilterPrefabsByToolType(inst.tool_type, inst.prefab_list, devourer_configs.tool_skins)
        
        local skin = {}
        local new_prefab = nil
         -- 先找当前工具类型的默认皮肤，没有就用解锁的工具皮肤
        if not (tool_info and tool_info.image and prefab_list and table.contains(prefab_list, tool_info.image)) then
            new_prefab = prefab_list and prefab_list[1]
            skin = devourer_configs.special_hand_default_skins[new_prefab or inst.tool_type] or {}
        end
        inst.tool_skins[inst.tool_type] = { -- 初始化工具的属性
            prefab = new_prefab or tool_info.image, -- 这里用image这个字段，因为name是工具的属性，而不是用于显示的默认物品的名称
            bank = skin.bank or tool_info.bank,
            build = skin.build or tool_info.build,
            anim = skin.idle or tool_info.anim or "idle",
            swap = skin.swap or tool_info.swap or "swap_"..inst.tool_type,
            loop = skin.loop or tool_info.loop,
        }
    end
    
    local tool_skin = inst.tool_skins and inst.tool_skins[inst.tool_type] or {}
    devourer_utils.debug_print("new skin", tool_skin.prefab, tool_skin.bank or "nil", tool_skin.build or "nil", tool_skin.anim or "nil"
        , tool_skin.loop or "nil", tool_skin.current_skin or "nil", tool_skin.skin_userid or "nil")
    inst.components.inventoryitem:ChangeImageName(tool_skin.prefab or tool_info.image)
    inst.AnimState:SetBank(tool_skin.bank or tool_info.bank)
    inst.AnimState:SetBuild(tool_skin.build or tool_info.build)
    inst.AnimState:PlayAnimation(tool_skin.anim or tool_info.anim, tool_info.loop)

    if tool_skin and tool_skin.current_skin and tool_skin.skin_userid then
        devourer_utils.change_skin(inst)
    else -- 被切换的没皮肤就设置皮肤为空
        inst.skinname = nil
        inst.skin_build_name = nil
    end

	if inst.components.equippable and inst.components.equippable:IsEquipped() then
		local owner = inst.components.inventoryitem and inst.components.inventoryitem:GetGrandOwner()
		if owner ~= nil and owner.AnimState ~= nil then
            inst._onequip(inst, owner)
            inst._sepcial_equip(inst, owner)
		end
	end
    if TheWorld.ismastersim then
        if inst.net_tool_type then
            inst.net_tool_type:set(inst.tool_type) -- 会自动同步到所有客户端
        end
    end
    
end
function DevourerHand:SetToolAction()
    local inst = self.inst
    local tool_info = devourer_utils.GetToolDataByName(devourer_configs.tool_spellbook, inst.tool_type)
    -- 设置动作
    if tool_info and tool_info.actionfn and not inst:HasTag("broken") then
        tool_info.actionfn(inst, self)
    end
    -- 形态动作重设后同步能力勋章侧状态（耐久修好后恢复月光标签 / 玻璃钓竿能力等）
    devourer_medal_compat.Update(inst)
end
-- 手部装备的功能切换
function DevourerHand:SwitchTool(name)
    -- 检查是否解锁
    local checktool, checkmsg = self:CheckTool(name)
    if not checktool then
        if checkmsg then
            self.inst.components.talker:Say(checkmsg)
        else
            self.inst.components.talker:Say(STRINGS.DEVOURER_HAND_TOOL.SWITCH.disabled)
        end
        return
    end
    -- 1.清除上一个工具的功能
    self:ClearTool()
    self.inst.tool_type = name -- 这里设置下，用于其他地方读取，而不用读取devourer组件
    -- 2.新增功能并且更新样式
    self:SetToolAction()
    self:ChangeNewTool()
    -- 3.能力勋章侧状态（月光工具标签、玻璃钓竿 GetLossPouch 等）按新形态重建
    devourer_medal_compat.Update(self.inst)
end

-- 手部装备的吞噬特殊方法
function DevourerHand:Upgrade_HANDS(inst, owner)
    local stats = self and self.stats
    -- if stats.damage and stats.damage > 0 then -- 额外伤害
    --     inst.components.weapon:SetDamage(TUNING.DEVOURER.HAND.DAMAGE + stats.damage)
    -- end
    -- if stats.spdamage and stats.spdamage > 0 then -- 额外位面伤害
    --     if not inst.components.planardamage then
    --         inst:AddComponent("planardamage")
    --     end
    --     inst.components.planardamage:SetBaseDamage(stats.spdamage)
    -- end
    -- -- 带电攻击
    -- if stats.electricattack then
    --     inst.components.weapon:SetElectric()
    -- end
    -- if stats.attack_range and stats.attack_range > 0 then -- 攻击距离
    --     inst.components.weapon:SetRange(stats.attack_range)
    -- end
    -- if not stats.orangestaff then -- 懒人魔杖的闪现
    --     if inst.components.blinkstaff then
    --         inst:RemoveComponent("blinkstaff")
    --     end
    -- else
    --     if not inst.components.blinkstaff then
    --         inst:AddComponent("blinkstaff")
    --         inst.components.blinkstaff:SetFX("sand_puff_large_front", "sand_puff_large_back")
    --         inst.components.blinkstaff.onblinkfn = onblink
    --     end
    -- end

    -- -- tool.SetAction表示启用对应的工具作用，finiteuses:SetConsumption代表对应消耗的耐久，不同工具动作消耗不同耐久
    -- if stats.axe then -- 斧头
    --     inst.components.tool:SetAction(ACTIONS.CHOP, TUNING.DEVOURER.HAND.EFFICIENCY + (stats.axe_work or 0)) -- 斧头工作效率
    --     if inst.components.finiteuses then
    --         inst.components.finiteuses:SetConsumption(ACTIONS.CHOP, TUNING.DEVOURER.HAND.CONSUME.CHOP) -- 砍树（斧头）
    --     end
    -- end
    -- if stats.pickaxe then -- 镐子(挖矿)
    --     inst.components.tool:SetAction(ACTIONS.MINE, TUNING.DEVOURER.HAND.EFFICIENCY + (stats.pickaxe_work or 0)) -- 镐子工作效率
    --     if inst.components.finiteuses then
    --         inst.components.finiteuses:SetConsumption(ACTIONS.MINE, TUNING.DEVOURER.HAND.CONSUME.MINE) -- 挖矿（镐子）
    --     end
    -- end
    -- if stats.hammer then -- 锤子
    --     inst.components.tool:SetAction(ACTIONS.HAMMER, TUNING.DEVOURER.HAND.EFFICIENCY + (stats.hammer_work or 0)) -- 锤子工作效率
    --     if inst.components.finiteuses then
    --         inst.components.finiteuses:SetConsumption(ACTIONS.HAMMER, TUNING.DEVOURER.HAND.CONSUME.HAMMER) -- 锤击（锤子）
    --     end
    -- end
    -- if stats.shovel then -- 铲子
    --     inst.components.tool:SetAction(ACTIONS.DIG, TUNING.DEVOURER.HAND.EFFICIENCY + (stats.shovel_work or 0)) -- 铲子工作效率   
    --     if inst.components.finiteuses then
    --         inst.components.finiteuses:SetConsumption(ACTIONS.DIG, TUNING.DEVOURER.HAND.CONSUME.DIG) -- 挖掘（铲子）
    --     end
    -- end
    -- if stats.pitchfork then -- 草叉(铲地皮)
    --     inst:AddInherentAction(ACTIONS.TERRAFORM)
    --     if inst.components.finiteuses then
    --         inst.components.finiteuses:SetConsumption(ACTIONS.TERRAFORM, TUNING.DEVOURER.HAND.CONSUME.TERRAFORM)
    --     end
    -- end
    -- if stats.farm_hoe then -- 锄头（耕地）
    --     -- 耕地相关组件和逻辑
    --     inst:AddInherentAction(ACTIONS.TILL)
    --     inst:AddComponent("farmtiller")
    --     if inst.components.finiteuses then
    --         inst.components.finiteuses:SetConsumption(ACTIONS.TILL, TUNING.DEVOURER.HAND.CONSUME.TILL) -- 耕地（园艺锄）
    --     end
    -- end
    -- if stats.bugnet then -- 捕虫网
    --     inst.components.tool:SetAction(ACTIONS.NET) -- 捕捉（捕虫网）捕虫网一下抓一只，没有效率一说（应该吧）
    --     if inst.components.finiteuses then
    --         inst.components.finiteuses:SetConsumption(ACTIONS.NET, TUNING.DEVOURER.HAND.CONSUME.NET) -- 捕捉（捕虫网）
    --     end
    -- end
    -- if stats.fishingrod then
    --     if not inst.components.fishingrod then
    --         inst:AddComponent("fishingrod")
    --     end
    --     if not inst:HasTag("fishingrod") then
    --         inst:AddTag("fishingrod")
    --     end
    --     local minWaitTime = TUNING.DEVOURER.FISH.MinWaitTime or 4
    --     local maxWaitTime = TUNING.DEVOURER.FISH.MaxWaitTime or 40
    --     local minStrainTime = TUNING.DEVOURER.FISH.MinStrainTime or 0
    --     local maxStrainTime = TUNING.DEVOURER.FISH.MaxStrainTime or 5
    --     inst.components.fishingrod:SetWaitTimes(minWaitTime, maxWaitTime)
    --     inst.components.fishingrod:SetStrainTimes(minStrainTime, maxStrainTime)
    -- end
    -- if stats.oar then
    --     if not inst.components.oar then
    --         inst:AddComponent("oar")
    --     end
    --     inst.components.oar.force = TUNING.DEVOURER.HAND.OAR.BaseForce * (1 + (stats.oar_work or 0))
    --     inst.components.oar.max_velocity = 1.2 -- 划船速度上限
    --     inst.components.finiteuses:SetConsumption(ACTIONS.ROW, TUNING.DEVOURER.CONSUME.OAR.BASE)
    --     inst.components.finiteuses:SetConsumption(ACTIONS.ROW_CONTROLLER, TUNING.DEVOURER.CONSUME.OAR.BASE)
    --     inst.components.finiteuses:SetConsumption(ACTIONS.ROW_FAIL, TUNING.DEVOURER.CONSUME.OAR.FAIL) --划船过快失败消耗的耐久
    --     inst.components.finiteuses:SetModifyUseConsumption(UseModifier) -- 如果有特殊标签，则划船耐久度消耗减半
    -- end


    -- local spells = {}
    -- addSpell(spells, "weapon")
    -- -- tool.SetAction表示启用对应的工具作用，finiteuses:SetConsumption代表对应消耗的耐久，不同工具动作消耗不同耐久
    -- if stats.axe then -- 斧头
    --     addSpell(spells, "axe")
    -- end
    -- if stats.pickaxe then -- 镐子(挖矿)
    --     addSpell(spells, "pickaxe")
    -- end
    -- if stats.hammer then -- 锤子
    --     addSpell(spells, "hammer")
    -- end
    -- if stats.shovel then -- 铲子
    --     addSpell(spells, "shovel")
    -- end
    
    -- if stats.axe and stats.pickaxe and stats.hammer and stats.shovel then -- 四合一
    --     addSpell(spells, "mul_tool")
    -- end

    -- if stats.bugnet then -- 捕虫网
    --     addSpell(spells, "bugnet")
    -- end
    -- if stats.pitchfork then -- 草叉(铲地皮)
    --     addSpell(spells, "pitchfork")
    -- end
    -- if stats.farm_hoe then -- 锄头（耕地）
    --     addSpell(spells, "farm_hoe")
    -- end
    -- if stats.fishingrod then
    --     addSpell(spells, "fishingrod")
    -- end
    -- if stats.oceanfishingrod then
    --     addSpell(spells, "oceanfishingrod")
    -- end
    -- if stats.oar then
    --     addSpell(spells, "oar")
    -- end
    -- if stats.orangestaff then
    --     addSpell(spells, "orangestaff")
    -- end
    -- if stats.greenstaff then
    --     addSpell(spells, "greenstaff")
    -- end
    -- if stats.yellowstaff then
    --     addSpell(spells, "yellowstaff")
    -- end
    -- if stats.opalstaff then
    --     addSpell(spells, "opalstaff")
    -- end
    -- if stats.wateringcan then
    --     addSpell(spells, "wateringcan")
    -- end
    -- if stats.brush then
    --     addSpell(spells, "brush")
    -- end

	-- inst.components.spellbook:SetItems(spells) -- 设置工具切换轮盘
    self:SwitchTool(inst.tool_type or "weapon")

    if stats.tough_work then -- 强力开采
        inst.components.tool:EnableToughWork(true)
    end
    if stats.durability and stats.durability > 0 and inst.components.finiteuses then -- 耐久度
        inst.components.finiteuses:SetMaxUses(TUNING.DEVOURER.HAND.USES + stats.durability) -- 最大耐久度
        -- inst.components.finiteuses:SetUses(inst.components.finiteuses.current + stats.durability) -- 当前耐久度，这个不加，因为无法确定这次吞噬的耐久度是多少，durability是总共的额外耐久度
    end
end

-- -- 装备切换的解锁，需要通知客户端
-- function DevourerHand:Update_SpellBook(added_effects)
--     local inst = self.inst
--     devourer_utils.Update_SpellBook(inst, devourer_configs.ordered_tools, added_effects, devourer_configs.tool_spellbook)
--     if TheWorld.ismastersim then
--         if inst.net_spell_list then
--             local string_data = json.encode(added_effects) -- 把table转成字符串，用于数据同步
--             inst.net_spell_list:set(string_data) -- 会自动同步到所有客户端
--         end
--     end
-- end

-- 更新数据
function DevourerHand:Upgrade()
    -- if not self.upgrade_effects or not devourer_body_upgrade then
    if not self.upgrade_effects then
        devourer_utils.debug_print("[警告] 无升级效果数据或未启用升级功能")
        return 
    end
    local inst = self.inst
    local owner = inst.components.inventoryitem and inst.components.inventoryitem.owner
    local stats = {
        defense = 0,               -- 基础防御力（百分比）
        planardefense = 0,         -- 位面防御（固定值）
        resistance = false,        -- 骨甲免伤
        waterproof = 0,            -- 防水
        speed = 0,                 -- 移动速度加成
        preserver = 0,             -- 减缓食物腐烂速度
        insulated = false,         -- 是否绝缘（防电击）
        dapperness = 0,            -- 精神值恢复
        stacksize = false,         -- 是否影响堆叠数量（弹性空间制造器）
        heavyarmor = false,        -- 免疫击退
        goggles = false,           -- 防风沙
        gestaltprotection = false, -- 免疫月灵攻击
        shadowdominance = false,   -- 影怪无仇恨
        acidrainimmune = false,    -- 是否免疫酸雨伤害
        bramble_resistant = false, -- 免疫荆棘伤害
        hunger_rate = 0,           -- 饥饿速率调整
        kw = 0,                    -- 保暖值（对抗寒冷环境）
        kc = 0,                    -- 隔热值（对抗炎热环境）
        light = 1,                 -- 光照范围（提供光源的强度）；手杖初始自带火把，基础发光 1
        lightmult = 0,             -- 发光范围倍率加成（1 = 范围翻倍），女王火炬提供，独立于 light 格数
        queen_torch = false,       -- 女王火炬暗影退避领域（布尔标记，吞噬后由配置置 true）
        staffboost = 0,            -- 魔杖强化（国王魔杖）：法杖消耗/冷却减半
        gestaltattack = false,     -- 月灵跟随攻击
        externaldamage = 0,        -- 额外伤害加成
        forcefield = false,        -- 力场护盾（铥矿头）
        junk = false,              -- 免疫垃圾堆伤害（拾荒疯猪丢的垃圾）
        health = 0,                -- 自动回复血量
        extraview = 0,             -- 增加视野距离
        saresistance = 0,          -- 理智下降抗性
        beefalo = false,           -- 发情牛不攻击
        wagstaff_detector = false, -- 显示瓦格斯塔夫
        creep = false,          -- 蜘蛛巢不减速
        bloodsucking = 0,       -- 吸血
        rebirth = false,        -- 复活
        firedreduction = 0,     -- 火焰伤害减免
        sleep_res = 0,          -- 催眠抗性
        manrabbitscarer = false,-- 兔人恐惧
        spiderdisguise = false, -- 蜘蛛伪装
        electricattack = false, -- 电击攻击
        freeze_res = 0,         -- 冰冻抗性
        rabbitdisguise = false, -- 兔子伪装
        voidwalk = 0,           -- 虚空行走
        monkey_token = 0,       -- 诅咒解析
        level = 1,              -- 格子等级
        basereflect = 0,        -- 物理反弹伤害
        planarreflect = 0,      -- 位面反弹伤害
        specialreflect = 0,     -- 百分比当前生命值反弹伤害（最低1）
        aoereflect = 0,         -- aoe反伤
        damage = 0,             -- 额外固定伤害
        spdamage = 0,           -- 额外位面伤害
        predamage = 0,          -- 额外百分比生命值伤害（最低1）
        souljar = false,        -- 灵魂罐
        mightiness = 0,         -- 力量流失减缓
        ghost_ally = false,     -- 幽灵朋友
        ingredientmod = 0,      -- 建造消耗减少
        walksinkhole = false,   -- 如履平地
        walkice = false,        -- 踏雪无痕
        lunar = 0,              -- 启迪加成（5则为强制启迪状态，可以用噩梦燃料开关）
        zerosanity = false,     -- 0精神状态
        food_add = 0,           -- 进食恢复
        shadowlevel = 0,        -- 暗影等级
        master_crewman = false, -- 海盗水手 
        boat_health_buffer = false, -- 海盗船长
        tend = false,           -- 自动照顾农作物
        hidesmeats = false,     -- 肉类隐藏
        fightpig = false,       -- 猪人守护
        bravery_buff = false,   -- 勇气Buff
        houndfriend = false,    -- 狗狗朋友
        devourer_bee = false,   -- 蜜蜂之友
        insect = false,
        joustsource = false,    -- 冲锋
        -- devourer_pig_friend = false,-- 猪人之友
        
        hp = 0,                 -- 血量
        sanity = 0,             -- 精神
        hunger = 0,             -- 饱食度

        -- 套装效果
        season = 0,             -- 四季套装，保温隔热翻倍
        shadow = 0,             -- 暗影套装，范围伤害
        lunarplant = 0,         -- 亮茄套装（暗影敌对）
        dreadstone = 0,         -- 绝望石套装（月亮敌对）
        ruins = 0,              -- 铥矿套装，恢复惩罚血量
        miasmaimmune = 0,       -- 虚空套装（瘴气免疫）
        overlord = 0,           -- 受击无僵直(上面五个套装)
        warbis = 0,             -- W.A.R.B.I.S套装
        terraria = 0,           -- 泰拉瑞亚联动套装
        season_fish = 0,        -- 四季鱼套装
        stronggrip = 0,         -- 武器套装（强握，武器不脱手）
        snail = 0,              -- 蜗牛套装（减伤+5%）
        nightvision = 0,        -- 夜视
        fastbuilder = 0,        -- 护符套装（快速制作）
        
        lunar_weapon = 0,     -- 月亮武器套装（对暗影敌人增伤翻倍）
        shadow_weapon = 0,    -- 暗影武器套装（对月亮敌人增伤翻倍）
        damagetype_shadow = 0,-- 对暗影敌人增伤
        damagetype_lunar = 0, -- 对月亮敌人增伤
        area_attack = 0,      -- 范围攻击


        axe = false,            -- 工具
        pickaxe = false,
        hammer = false,
        shovel = false,
        pitchfork = false,
        farm_hoe = false,
        bugnet = false,
        brush = false,
        oar = false,
        wateringcan = false,
        fishingrod = false,
        oceanfishingrod = false,
        scythe = false,
        trident = false,          -- 刺耳三叉戟的炸鱼功能（炸鱼+照料20码的农田，虽然照料感觉没屁用）
        orangestaff = false,          -- 手部专用的传送魔杖的传送方法
        
        yellowstaff = 0,        -- 唤星，需要吞噬魔杖本身+矮星
        opalstaff = 0,          -- 唤月，需要吞噬魔杖本身+极光
        greenstaff = 0,         -- 拆解，需要吞噬拆解魔杖+建造护符，并且有使用时间限制，就是为了避免超模（虽然这样也挺超模。。。）
        telestaff = false,      -- 传送魔杖：解锁传送（功能同官方 telestaff）
        mult_four = false, -- 四合一



        axe_work = 0,
        pickaxe_work = 0,
        hammer_work = 0,
        shovel_work = 0,
        
        tough_work = false,

        durability = 0,         -- 增加装备耐久

        freeze = 0, -- 攻击冰冻
        controlled_burner = false, -- 可控燃烧攻击状态

        attack_range = 0,
        attack_speed = 0,

        fishtime = 0,           -- 钓鱼时间减少
        straintime = 0,         -- 僵持时间增加（秒，咬钩后收线窗口两端同加）
        use_reduce = 0,         -- 耐久消耗减少（百分比，0~0.8，能力勋章月光玻璃工具）



        -- 勋章兼容
        chaos_damage = 0,            -- 混沌伤害开关
        chaos_defense = 0,           -- 混沌防御开关
        chaos_bonus = 0,            -- 混沌伤害/防御倍率
        moon_shovel = false,        -- 月光玻璃铲：铲形态解锁 月光移植 / 普通移植
        moon_hammer = false,        -- 月光玻璃锤：锤形态解锁 月光破坏
        moon_bugnet = false,        -- 月光玻璃网：网形态解锁 月亮孢子捕获
        glass_rod = false,          -- 玻璃钓竿：淡水钓竿形态 岩浆池钓鱼 + 遗失塑料袋
    }
    devourer_utils.debug_print("[背包升级] 已初始化属性统计表")

    -- 遍历升级效果
    local enab_effects = 0
    for prefab, effect in pairs(self.upgrade_effects) do
        if effect.enab and (not effect.max or effect.cur > 0) then
            enab_effects = enab_effects + 1
            local current = effect.cur or 0
            devourer_utils.debug_print(string.format("[详细] 处理物品 %s (数量: %d)", prefab, current))
            for attr, value in pairs(effect) do
                if self:CheckEffect(attr) and not devourer_configs.excluded_attrs[attr] then
                    --- 处理普通属性
                    if stats[attr] ~= nil then
                        local old_value = stats[attr]
                        if type(value) == "boolean" then
                            stats[attr] = stats[attr] or value
                            devourer_utils.debug_print(string.format("[属性] %s: %s → %s (布尔或)", 
                                attr, tostring(old_value), tostring(stats[attr])))
                        else
                            local delta = current > 0 and (value or 0) * current or (value or 0)
                            stats[attr] = stats[attr] + delta
                            devourer_utils.debug_print(string.format("[属性] %s: %.2f + %.2f = %.2f", 
                                attr, old_value, delta, stats[attr]))
                        end
                    end
                end
            end
        end
    end
    devourer_utils.debug_print(string.format("[背包升级] 已处理 %d 个生效的升级效果", enab_effects))

    -- local added_effects = { "weapon" } -- 改为键值对形式，因为直接用字符串数组，同步到客户端会有一些问题
    -- for effect, value in pairs(self.spellbook_effects) do
    --     local name = effect
    -- -- for effect, value in pairs(self.spellbook_effects) do
    --     if stats[name] ~= nil and value then
    --         local stats_check = false
    --         if type(stats[name]) == "boolean" then
    --             if stats[name] then
    --                 stats_check = true
    --             end
    --         else
    --             if stats[name] > 0 then
    --                 stats_check = true
    --             end
    --         end
    --         if stats_check then
    --             if type(value) == "boolean" then
    --                 table.insert(added_effects, name)-- added_effects[name] = true
    --             elseif type(value) == "function" and value(stats) then
    --                 table.insert(added_effects, name)-- added_effects[name] = true
    --             end
    --         end
    --     end
    -- end
    

    -- if self:CheckSuit("season_fish", stats) then
    --     stats.preserver = stats.preserver + 0.4 -- 四季鱼套装+40%
    --     devourer_utils.debug_print("[四季鱼套装] 腐败率-40%")
    -- end

    -- 应用防水
    if stats.waterproof and stats.waterproof > 0 then
        if not inst.components.waterproofer then
            inst:AddComponent("waterproofer")
            devourer_utils.debug_print("[组件] 添加防水组件")
        end
        inst.components.waterproofer:SetEffectiveness(stats.waterproof)
        devourer_utils.debug_print(string.format("[防水] 设置效果: %.0f%%", stats.waterproof * 100))
    end

    -- 应用移速
    if stats.speed and stats.speed > 0 then
        if not inst.components.equippable then
            inst:AddComponent("equippable")
            devourer_utils.debug_print("[DevourerHand] 可装备组件被其他Mod移除，重新添加避免报错")
        end
        local maxSpeed = TUNING.DEVOURER_EFFECT and TUNING.DEVOURER_EFFECT.SPEED > 0 and TUNING.DEVOURER_EFFECT.SPEED or 6
        local speed = 1 + math.min(stats.speed, maxSpeed)
        inst.components.equippable.walkspeedmult = speed
        devourer_utils.debug_print(string.format("[移速] 设置加成: %.0f%%", (speed - 1) * 100))
    end

    -- 应用精神恢复
    if stats.dapperness and stats.dapperness > 0 then
        if not inst.components.equippable then
            inst:AddComponent("equippable")
            devourer_utils.debug_print("[DevourerHand] 可装备组件被其他Mod移除，重新添加避免报错")
        end
        local rate = stats.dapperness / 0.9 / 60
        inst.components.equippable.dapperness = rate
        devourer_utils.debug_print(string.format("[精神] 每分钟恢复: %.1f", stats.dapperness))
    end

    if stats.shadowlevel and stats.shadowlevel > 0 then 
        if not inst.components.shadowlevel then
            inst:AddComponent("shadowlevel")
        end
        inst.components.shadowlevel:SetDefaultLevel(stats.shadowlevel)
    end

    -- 添加特殊标签
    local function AddTagWithLog(tag, desc)
        if stats[tag] and not inst:HasTag(tag) then
            inst:AddTag(tag)
            devourer_utils.debug_print(string.format("[标签] 已添加: %s (%s)", tag, desc))
        end
    end
    AddTagWithLog("acidrainimmune", "免疫酸雨")
    AddTagWithLog("manrabbitscarer", "兔人恐惧")
    AddTagWithLog("rabbitdisguise", "兔子伪装")
    AddTagWithLog("hidesmeats", "肉类隐藏")

    -- 勋章兼容
    if stats.chaos_defense and stats.chaos_defense > 0 and stats.chaos_bonus and stats.chaos_bonus > 0 then
        if self.mod.medal then
            devourer_utils.debug_print("[DevourerHand] medal_chaosdefense组件已注册，可以用！")
            
            if not inst.components.medal_chaosdefense then
                inst:AddComponent("medal_chaosdefense")
            end
            if inst.components.medal_chaosdefense.SetBaseDefense then
                local chaos_defense = Get_Reduce(stats.chaos_defense) * stats.chaos_bonus * 2.5
                inst.components.medal_chaosdefense:SetBaseDefense(chaos_defense)
            end
        else
            devourer_utils.debug_print("[DevourerHand] medal_chaosdefense未注册！")
        end
    end

    self.stats = stats
    self:Upgrade_HANDS(inst, owner)
    -- 钓竿容器格数（0/1/2格，按 淡水竿/玻璃竿/海钓竿 的吞噬情况切换）
    if inst.tool_UpdateRodContainer ~= nil then
        inst:tool_UpdateRodContainer()
    end
    devourer_medal_compat.Update(inst)

    -- 属性重算后同步光源半径；读档/换绑时轮询表可能还没起来，这里补一次
    if (stats.light or 0) <= 0 then
        remove_hand_light(inst)
        stop_hand_light_task(inst)
    elseif inst._hand_light ~= nil and inst._hand_light:IsValid() then
        inst._hand_light.Light:SetRadius(hand_light_radius(stats))
    end

    -- 女王火炬暗影退避：吞噬/读档导致属性重算后同步领域（含读档恢复 queen_torch）
    update_hand_torch_aura(self)
    -- 解锁状态变化后刷新轮盘（未解锁的不显示、多工具吸收四件套）
    self:SyncUnlockedTools()
    -- if inst.spell_list and #added_effects > #inst.spell_list then
    --     self:Update_SpellBook(added_effects)
    -- end
    -- devourer_utils.debug_print("[背包升级] 属性统计表已保存")

    devourer_utils.debug_print("[Debug] stats firedreduction:", stats and stats.firedreduction or "nil")
    -- 刷新装备状态
    if inst.components.equippable and inst.components.equippable:IsEquipped() then
        if owner and inst.is_loaded then
            -- devourer_utils.debug_print("[装备] 正在刷新装备者状态")
            self:EquipUpdate(inst, owner)
        else
            -- devourer_utils.debug_print("[信息] 当前没有装备者，无法刷新装备属性")
        end
    else
        -- devourer_utils.debug_print("[信息] 背包未装备，跳过属性刷新")
    end

    -- devourer_utils.debug_print("[背包升级] 升级处理完成")
end

local function InsertLevelEffectDesc(effectKey, effects, new_desc)
    table.insert(effects, new_desc)
end
function DevourerHand:GetEffectDescription(prefab, to_consume)
    if not self or not self.upgrade_effects or not self.upgrade_effects[prefab] then
        return ""
    end
    local effect = self.upgrade_effects[prefab]
    local effects = {}

    -- 数值效果处理（添加调试日志）
    for k, v in pairs(effect) do
        if self:CheckEffect(k) and not devourer_configs.excluded_attrs[k] then
            local formatStr = STRINGS.DP_DEVOURER_HAND.EFFECTS[k]
            if formatStr then
                -- 数值处理
                if type(v) == "number" then
                    local displayValue = devourer_configs.percent_effects[k] and v * 100 or v
                    if to_consume and to_consume > 1 then
                        displayValue = displayValue * to_consume
                    end
                    if devourer_configs.suits[k] and devourer_configs.suits[k] > 0 then
                        local suit_max = devourer_configs.suits[k]
                        local suit_cur = self.stats[k] or 1
                        if suit_max > suit_cur then
                            local step_des = formatStr..tostring(suit_cur).."/"..tostring(suit_max)
                            InsertLevelEffectDesc(k, effects, step_des)
                        else
                            InsertLevelEffectDesc(k, effects, formatStr)
                        end
                    else
                        -- table.insert(effects, formatStr:format(displayValue))
                        InsertLevelEffectDesc(k, effects, formatStr:format(displayValue))
                    end
                elseif v == true then
                    -- table.insert(effects, formatStr)
                    InsertLevelEffectDesc(k, effects, formatStr)
                end
            end
        end
    end

    return #effects > 0 and table.concat(effects, "，") or ""
end

-- 创建缓存表
local cached_roles = {}
local cached_mods = {}
-- 预定义文本格式化函数（不依赖局部变量）
local function formatItemText(base_name, extra_info, remaining)
    if extra_info and extra_info ~= "" then
        extra_info = "(" .. extra_info .. ")"
    else
        extra_info = ""
    end
    return base_name .. extra_info .. (remaining or "")
end
function DevourerHand:ShowUnDevouredItems()
    local STRINGS_UI = STRINGS.DP_DEVOURER_HAND.UI
    local msg_lines = {}

    local owner = self.inst.components.inventoryitem:GetGrandOwner()
    local owner_role = owner and owner.prefab

    -- 1. 收集所有候选物品（排除食物、Mod物品、未解锁活动物品等）
    local candidate_keys = {}
    for prefab, effect in pairs(self.upgrade_effects or {}) do
        local is_food = (effect.hp or effect.sanity or effect.hunger) and true or false
        if not effect.mod 
           and not is_food
           and (not effect.event or self.event[effect.event])
           and (not effect.role or not owner or effect.role == owner_role) then
            if not effect.enab or (effect.max and (effect.cur or 0) < effect.max) then
                table.insert(candidate_keys, prefab)
            end
        end
    end

    -- 2. 随机选取最多10个不重复的物品
    local raw_other_items = {}
    for _ = 1, math.min(10, #candidate_keys) do
        local rand_idx = math.random(#candidate_keys)
        local prefab = candidate_keys[rand_idx]
        local effect = self.upgrade_effects[prefab]
        local item_name = STRINGS.NAMES[string.upper(prefab)] or prefab
        local remaining = effect.max and STRINGS_UI.MORE_TIMES:format(effect.max - (effect.cur or 0)) or ""
        local event = effect.event and "(" .. STRINGS.DP_DEVOURER_HAND.EVENT[effect.event] .. ")" or ""
        table.insert(raw_other_items, item_name .. event .. remaining)
        table.remove(candidate_keys, rand_idx) -- 避免重复
    end

    -- 3. 构建消息（移除 priority_items 相关逻辑）
    if #raw_other_items == 0 then
        table.insert(msg_lines, STRINGS_UI.FULLY_UPGRADED)
    else
        table.insert(msg_lines, STRINGS_UI.OTHER_MATERIALS)
        table.insert(msg_lines, table.concat(raw_other_items, "，"))
    end

    -- 4. 发送公告
    TheNet:Announce(table.concat(msg_lines, "\n"))
end

function DevourerHand:_SyncUpgradeEffects(key, enab, cur)
    -- 单个key同步（无需分片）
    if key then
        if enab == nil then
            enab = true
        end
        local sync_data = {
            [key] = {
                e = enab,
                c = cur
            }
        }
        devourer_utils.debug_print("DevourerHand _SyncUpgradeEffects key:",key,",enab:",enab,",cur:",cur)
        self.inst.replica.devourerhand:_SyncUpgradeEffects(sync_data)
        return
    end
    -- 全量同步：所有条目都显式带上 e（false 也要发），客户端据此完整覆盖本地状态，
    -- 避免客户端残留旧数据导致"显示不可吞噬、服务端却已吞噬"这类不同步
    local batch = {}
    for prefab, effect in pairs(self.upgrade_effects) do
        batch[prefab] = {
            e = effect.enab == true,
            c = effect.cur
        }
    end
    self.inst.replica.devourerhand:_SyncUpgradeEffects(batch)
end

function DevourerHand:UpdatePrefabList()
    for prefab, effects in pairs(self.upgrade_effects) do
        -- 检查三个条件：
        -- 1. enab为true
        -- 2. 存在于share_skins中
        -- 3. 不存在于prefab_list中
        if effects.enab == true and
           table.contains(self.share_skins, prefab) and
           not table.contains(self.inst.prefab_list, prefab) then
            table.insert(self.inst.prefab_list, prefab)
        end
    end
end

-- 吞噬
function DevourerHand:OnDevourer(item)
    if not item or not item.prefab or not self.upgrade_effects then
        return false
    end
    local prefab = item.prefab
    local inst = self.inst

    local effect = self.upgrade_effects[prefab]
    local inst = self.inst
    if not effect then
        -- devourer_utils.debug_print(string.format("[升级系统] 错误: 物品%s不在升级配方中", prefab))
        inst.components.talker:Say(STRINGS.DP_DEVOURER_HAND.NOT_IN_RECIPE)
        return true
    end
    
    if effect.enab == true then
        if effect.max == nil or effect.cur >= effect.max then
            -- devourer_utils.debug_print("[升级系统] 错误: 已达到最大升级次数")
            inst.components.talker:Say(STRINGS.DP_DEVOURER_HAND.ALREADY_MAX)
            return true
        end
    end
    -- 计算需要消耗的数量（核心逻辑）
    local to_consume = 1  -- 默认消耗1个（非堆叠物品）
    if item.components.stackable and item.components.stackable:StackSize() > 1 then
        -- 堆叠物品：可以消耗多个
        if self.upgrade_effects[prefab].max ~= nil then
            -- 有max限制时，计算最多能消耗多少个
            local remaining = self.upgrade_effects[prefab].max - (self.upgrade_effects[prefab].cur or 0)
            to_consume = math.min(remaining, item.components.stackable:StackSize())
        end
    end

    -- 更新cur值（仅在max存在时）
    if self.upgrade_effects[prefab].max ~= nil then
        self.upgrade_effects[prefab].cur = (self.upgrade_effects[prefab].cur or 0) + to_consume
    end

    -- 处理物品销毁（仅在not_remove为false时）
    if not effect.not_remove then
        if item.components.stackable and item.components.stackable:StackSize() > 1 then
            item.components.stackable:Get(to_consume):Remove()  -- 移除指定数量
        else
            item:Remove()  -- 非堆叠物品直接销毁
        end
    end

    -- 始终标记为已启用
    self.upgrade_effects[prefab].enab = true
    -- local can_level_up_y = false
    
    self:UpdatePrefabList()
    -- 执行升级（属性应用）
    self:Upgrade()
    
    if prefab == "pig_coin" then
        self:Summon()
    end

    -- 生成特效
    local x, y, z = inst.Transform:GetWorldPosition()
    local fx = SpawnPrefab("fx_book_temperature")
    fx.Transform:SetPosition(x, y, z)
    -- 生成效果描述
    local effectDesc = self:GetEffectDescription(prefab, to_consume)
    
    local msg = STRINGS.DP_DEVOURER_HAND.DELICIOUS_BASE
    if effectDesc and effectDesc ~= "" then
        msg = msg .. effectDesc
    else
        msg = STRINGS.DP_DEVOURER_HAND.SKIN_UNLOCK
    end
    TheNet:Announce(msg)
    -- 更新后同步（主机端执行）
    if TheWorld.ismastersim then
        self:_SyncUpgradeEffects(prefab, true, self.upgrade_effects[prefab].cur)
    end
    return true
end

function DevourerHand:SetEnabFalse(prefab, upgrade)
    self.upgrade_effects[prefab].enab = false
    if upgrade then
        self:Upgrade()
    end
    -- 更新后同步（主机端执行）
    if TheWorld.ismastersim then
        self:_SyncUpgradeEffects(prefab, false)
    end
end

-- 保存游戏时将当前人物等级保存下来
function DevourerHand:OnSave()
    local data = {
        upgrade_effects = {}, -- 物品属性
        control_switch = {}, -- 控制开关
    }
    -- 控制开关：逐个拷一份，排除 DebugLog（调试日志只在本次游戏有效，不进存档，
    -- 否则重进世界会被存档里的旧值盖掉模组设置的初始值）
    if self.control_switch then
        for key, value in pairs(self.control_switch) do
            if key ~= "DebugLog" then
                data.control_switch[key] = value
            end
        end
    end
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
function DevourerHand:OnLoad(data)
    if not data then return end
    if data.control_switch then
        -- 恢复控制开关状态
        for key, value in pairs(data.control_switch) do
            if self.control_switch[key] ~= nil then
                self.control_switch[key] = value
            end
        end
    end
    if data.upgrade_effects then
        for prefab, saved in pairs(data.upgrade_effects) do
            -- 确保效果表存在（兼容新增物品）
            if self.upgrade_effects[prefab] then
                -- 恢复启用状态
                self.upgrade_effects[prefab].enab = saved.enab or saved.enabled
                -- 恢复使用次数（仅限有max的条目）
                if self.upgrade_effects[prefab].max and (saved.cur or saved.current) then
                    self.upgrade_effects[prefab].cur = math.min(saved.cur or saved.current, self.upgrade_effects[prefab].max)
                end
            end
        end
    end
    self:UpdatePrefabList()
    self:Upgrade()          -- 计算属性加成
    -- 加载后同步
    if TheWorld.ismastersim then
        self:_SyncUpgradeEffects()
        self:_SyncControlsToReplica() -- 同步控制面板数据到Replica，确保客户端状态正确
    end
    
end


-- 同步控制配置到客户端
function DevourerHand:_SyncControlsToReplica()
    self.inst.replica.devourerhand:_SyncControls(self.control_switch)
end

-- 开关控制
function DevourerHand:ChangeControlSwitch(key, value)
    local result = { success = false, reason = "", key = key, value = value }
    -- 根据当前功能调用对应的处理函数
    if key == "AreaAttack" then
        self.control_switch[key] = value
        result.success = true
    elseif key == "ExtraDamage" then
        self.control_switch[key] = value
        result.success = true
    elseif key == "SpecialAttack" then
        self.control_switch[key] = value
        result.success = true
    elseif key == "Charge" then
        -- 冲锋开关：只记开关值，重装武器时由 AddWeapon 读取
        self.control_switch[key] = value
        result.success = true
    elseif key == "KeepTemp" then
        -- 温度调节：1 自动适应 / 2 保暖优先 / 3 隔热优先
        -- 未吞噬对应属性(kw 保温 / kc 隔热)的物品时拒绝切到该档（和背包一致）
        local stats = self.stats or {}
        if value == 2 and not (stats.kw and stats.kw > 0) then
            result.reason = STRINGS.DP_DEVOURER_HAND.KeepTemp.disabled
            result.value = self.control_switch[key]
        elseif value == 3 and not (stats.kc and stats.kc > 0) then
            result.reason = STRINGS.DP_DEVOURER_HAND.KeepTemp.disabled
            result.value = self.control_switch[key]
        else
            self.control_switch[key] = value
            local owner = self.inst.components.inventoryitem and self.inst.components.inventoryitem.owner
            if owner then
                monitor_temperature(self, owner)
            end
            result.success = true
        end
    elseif key == "DebugLog" then
        -- 调试日志：只改运行期标志，不写 control_switch，所以不会进存档，
        -- 重进世界后回到模组设置里的初始值（和背包面板的行为一致）
        TUNING.DEVOURER_HAND_DEBUG = (value == 2)
        result.success = true
    else
        result.reason = "未知的控制开关键:"..key
        -- result.success = false
    end
    return result
end

-- 设置控制开关（带权限验证和结果反馈）
function DevourerHand:SetControl(key, value, callback_id)
    local result = self:ChangeControlSwitch(key, value)

    result.callback_id = callback_id  -- 客户端传来的唯一标识
    -- result.key = key
    -- result.value = result.success and value or self.control_switch[key]  -- 成功用新值，失败用旧值

    -- 成功则更新服务端数据并同步到Replica
    if result.success then
        devourer_utils.debug_print("[DevourerHand:SetControl] 成功更新，key:", key, " value:", value)
        self:_SyncControlsToReplica()  -- 同步到Replica（你已实现的逻辑）
    end
    -- 执行装备刷新
    -- 调试日志只改运行期标志、温度调节只改温度策略（都不涉及工具形态和属性），
    -- 跳过重装/重算，否则点一下开关就会把手上的工具形态清掉重来
    local owner = self.inst.components.inventoryitem.owner
    if key ~= "DebugLog" and key ~= "KeepTemp" and owner then
        local slot = self.inst.components.equippable.equipslot
        owner:PushEvent("unequip", {item=self.inst,eslot=slot})
        owner:PushEvent('equip', {item=self.inst,eslot=slot,no_animation=true})
        self.inst.components.devourerhand:ClearTool(true, self.inst.tool_type or "weapon") -- 清除功能，避免错误
        self.inst.components.devourerhand:SwitchTool(self.inst.tool_type or "weapon")
    end

    if owner and owner:IsValid() then
        devourer_utils.debug_print("[DevourerHand:SetControl] 发送结果到客户端，key:", key, " value:", result.value, " success:", result.success, " reason:", result.reason, " callback_id:", result.callback_id)
        
        -- 和吞噬者背包一致：SendModRPCToClient 的第一个可变参数是路由用的 userid，不会传进回调；
        -- 布尔值会被序列化丢掉，实体也不能传（传 owner 会报 Invalid RPC data type），
        -- 所以统一只发基础类型：1/0、字符串、数字
        SendModRPCToClient(
            CLIENT_MOD_RPC["devourer"]["OnControlUpdated"],
            owner.userid, -- 只用于路由，回调里拿不到
            result.success and 1 or 0,
            tostring(result.key or ""),
            tonumber(result.value) or 0,
            tostring(result.reason or ""),
            tonumber(result.callback_id) or 0
        )
    else
        devourer_utils.debug_print("[DevourerHand:SetControl] 无有效拥有者，无法发送结果到客户端")
    end
end


-- 供 prefab 的丢地/放包/销毁回调调用（必须在 Class 声明之后定义）
function DevourerHand:RefreshTorchAura()
    update_hand_torch_aura(self)
end

-- 计算当前已解锁的工具名集合（用于轮盘：未解锁不显示）
-- 规则：有 checkfn 的用它判断解锁，没 checkfn 的看 stats 里有没有该属性
function DevourerHand:GetUnlockedTools()
    local stats = self.stats or {}
    local unlocked = {}

    -- 四合一：斧/镐/锤/铲 + 多工具全部解锁时，只保留 mult_four，隐藏那四件
    local mult_info = devourer_utils.GetToolDataByName(devourer_configs.tool_spellbook, "mult_four")
    local mult_ready = mult_info ~= nil and mult_info.checkfn ~= nil
        and mult_info.checkfn(self.inst, self) and true or false

    local hidden_by_mult = {
        axe = true, pickaxe = true, hammer = true, shovel = true,
    }

    for _, v in ipairs(devourer_configs.tool_spellbook) do
        local name = v.name
        local ok
        if name == "mult_four" then
            ok = mult_ready
        elseif mult_ready and hidden_by_mult[name] then
            ok = false -- 被多功能工具吸收了，不再单独显示
        elseif v.checkfn ~= nil then
            ok = v.checkfn(self.inst, self) and true or false
        else
            ok = stats[name] ~= nil and stats[name] ~= false
        end
        if ok then
            unlocked[name] = true
        end
    end
    return unlocked
end

-- 把解锁集合写进 netvar 下发客户端，客户端据此重建轮盘列表
function DevourerHand:SyncUnlockedTools()
    local inst = self.inst
    if not (inst and inst.net_spell_list) then
        return
    end
    local unlocked = self:GetUnlockedTools()
    local names = {}
    for _, v in ipairs(devourer_configs.tool_spellbook) do
        if unlocked[v.name] then
            table.insert(names, v.name)
        end
    end
    -- 服务端本地也同步一份，保持两端轮盘顺序/内容一致
    if inst.components.spellbook ~= nil then
        inst.components.spellbook:SetItems(devourer_configs.BuildHandSpellItems(unlocked))
    end
    inst.net_spell_list:set(table.concat(names, ","))
end

-- 实体被直接删除（未走正常卸下流程）时，也要摘掉自己的冰冻抗性来源，避免残留在 owner 身上
function DevourerHand:OnRemoveFromEntity()
    local inst = self.inst
    local owner = inst ~= nil and inst.components.inventoryitem ~= nil and inst.components.inventoryitem.owner or nil
    if owner ~= nil then
        remove_freeze_res(self, owner)
    end
end

return DevourerHand