local containers = require("containers")
-- local devourer_body_upgrade = TUNING.DEVOURER_BODY_UPGRADE
local devourer_configs = require('devourer_configs')
local devourer_utils = require('devourer_utils')
local treadwater_hungerrate = 12
local voidwalk_hungerrate = 12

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
    if not owner.components.temperature then return end
    local inst = self.inst
    if inst and inst.monitor_temperature_task then
        inst.monitor_temperature_task:Cancel()
        inst.monitor_temperature_task = nil
    end
    local double = false
    if self:CheckSuit("season") then
        double = true  -- 四季Boss套装效果：保温/隔热效果翻倍
    end
    local keeptemp = self.control_switch and self.control_switch.keep_temp or 0
    if keeptemp == 0 then -- 自动变化
        inst.monitor_temperature_task = inst:DoPeriodicTask(1, function()
            local owner_temp = owner.components.temperature and owner.components.temperature.GetCurrent and owner.components.temperature:GetCurrent()
            
            if owner_temp and owner_temp < 35 then
                set_winter(self, inst, double)  -- self 是 DevourerHead 组件，inst 是背包实体
            elseif owner_temp and owner_temp > 35 then
                set_summer(self, inst, double)
            elseif owner_temp then
                change_back_for_temperature(inst)
            end
        end, 0)
    elseif keeptemp == 1 then
        set_winter(self, inst, double)  -- 保温
    elseif keeptemp == 2 then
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
    -- 月灵伤害计算（完全保留官方公式，仅替换格子相关参数）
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

local DevourerHead = Class(function(self, inst)
    self.inst = inst
    self:OnInit()
end, nil, {})

-- 初始化方法
function DevourerHead:OnInit()
    self.stats = { }
    self.upgrade_effects = devourer_utils.deepcopy(devourer_configs.head_devour_items)
    self.spellbook_effects = devourer_utils.deepcopy(devourer_configs.head_spellbook_effect)
    self.share_skins = devourer_configs.shared_head_prefabs or {}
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
    }
    self.tags = {}

    self.PLAYER = {}
end


function DevourerHead:DevourerTip(inst)
    print("DevourerTip,prefab:",inst and inst.prefab)
    local prefab = inst.prefab
    if prefab == "log" then
        self:ShowUnDevouredItems()          -- 吞噬提示
    -- elseif prefab == "" then
    end
    if inst.components.stackable and inst.components.stackable:StackSize() > 1 then
        inst.components.stackable:Get(1):Remove()  -- 移除1个用于提示
    else
        inst:Remove()  -- 非堆叠物品直接销毁
    end
    return true
end

function DevourerHead:CheckEnable(prefab)
    return self and self.upgrade_effects and self.upgrade_effects[prefab] and self.upgrade_effects[prefab].enab or false
end

function DevourerHead:CanDevourer(item)
    -- 初始日志：记录检查开始和传入的物品信息
    devourer_utils.debug_print("[DevourerHead Check] 开始检查物品是否可吞噬")
    devourer_utils.debug_print(string.format("  传入物品: %s", tostring(item and item.prefab or "nil")))

    -- 检查物品和升级效果表是否存在
    if item and item.prefab and self.upgrade_effects and self.upgrade_effects[item.prefab] and self.upgrade_effects[item.prefab].show then
        local tempcheck = self.upgrade_effects[item.prefab]
        devourer_utils.debug_print(string.format(" [DevourerHead Check] %s: max=%s, current=%s, enab=%s, show=%s", item.prefab,
            tostring(tempcheck.max),
            tostring(tempcheck.cur),
            tostring(tempcheck.enab),
            tostring(tempcheck.show)))

        if tempcheck.max ~= nil then
            -- 有数量限制的升级材料检查
            devourer_utils.debug_print("  处理有数量限制的材料...")
            local result = tempcheck.max > tempcheck.cur
            devourer_utils.debug_print(string.format("[DevourerHead Check] 检查结果: max:%s - current:%s" ,tempcheck.max ,tempcheck.cur))
            return result
        else
            -- 无数量限制的检查
            devourer_utils.debug_print("  处理无数量限制的材料...")
            local result = tempcheck.enab ~= true
            devourer_utils.debug_print(string.format("[DevourerHead Check] 检查结果: enab:%s" ,tostring(tempcheck.enab)))
            return result
        end
    end

    -- 默认情况日志
    if not item then
        devourer_utils.debug_print("[DevourerHead Check] 检查失败: 物品对象为nil")
    elseif not item.prefab then
        devourer_utils.debug_print("[DevourerHead Check] 检查失败: 物品prefab为nil")
    elseif not self.upgrade_effects then
        devourer_utils.debug_print("[DevourerHead Check] 检查失败: upgrade_effects表为nil")
    elseif not self.upgrade_effects[item.prefab] then
        devourer_utils.debug_print(string.format("[DevourerHead Check] 检查失败: 物品%s不在升级效果表中", item.prefab))
    elseif not self.upgrade_effects[item.prefab].show then
        devourer_utils.debug_print(string.format("[DevourerHead Check] 检查失败: 物品%s的Show字段为false", item.prefab))
    end

    return false
end

-- 攻击事件监听（这时候还没击中，只是攻击动作起手）
function DevourerHead:Event_OnAttack(player, data)
    -- devourer_utils.debug_print("[DevourerHead OnHit] 触发攻击事件")
    if self and data and data.target ~= nil and data.target:IsValid() and not data.redirected then
        local stats = self.stats
        if stats then
            if stats.gestaltattack and self:CheckControlSwitch("extra_damage", 1) then
                spawn_gestalt(self, player, data.target)
            end
        end
    end
end
-- 击中事件监听
function DevourerHead:On_Hit(player, data)
    if self and data and data.target ~= nil and data.target:IsValid() and not data.redirected and not self._attack_hit then
        self._attack_hit = true
        local target = data.target
        local stats = self.stats
        local inst = self.inst
        if stats then
            -- if stats.bloodsucking and stats.bloodsucking > 0 then
            --     self:BloodSucking(player, data)
            -- end
        end
        self._attack_hit = false  -- 标记攻击状态，避免重复触发
    end
end

function DevourerHead:CheckSuit(suitKey, stats) -- 检查套装是否启用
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
    -- devourer_utils.debug_print(string.format("[DevourerHead CheckSuit] 套装检查: %s, 当前数量: %d, 需要数量: %d, 允许效果: %s, 结果: %s",suitKey, currentCount, requiredCount, tostring(allowed), tostring(result)))

    return result
end

-- 添加特殊标签
local function AddPlayerTagWithLog(self, owner, tag, desc)
    if self.stats[tag] and not owner:HasTag(tag) then
        self.tags[tag] = true
        owner:AddTag(tag)
        devourer_utils.debug_print(string.format("[角色标签] 已添加: %s (%s)", tag, desc))
    end
end

-- 头部装备的吞噬特殊方法
function Devourer:EquipUpdate_HEAD(inst, owner)
    local stats = self and self.stats
    -- 85%以上精神值，攻击有虚影跟随攻击，onattackother表示攻击开始时（动画阶段）
    if stats.gestaltattack then
        self.attackother_equip = true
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
        self.attacked_equip = true
        if inst._pseudo_invincible then
            inst._pseudo_invincible = nil
        end
        -- 初始化铥矿头功能
        inst._pseudo_invincible = CreatePseudoInvincibilitySystem(self, owner)
    end

    -- 蜘蛛巢不减速
    if stats.creep and owner.components.locomotor then
        owner.components.locomotor:SetTriggersCreep(false)
    end

    -- 增加视野距离
    if stats.extraview and stats.extraview > 0 and owner.isplayer and TUNING.DEVOURER_BODY_EFFECT.EXTRAVIEW > 0 then
        local max_extraview = stats.extraview
        if TUNING.DEVOURER_BODY_EFFECT.EXTRAVIEW >= 0 then
            max_extraview = math.min(TUNING.DEVOURER_BODY_EFFECT.EXTRAVIEW, stats.extraview)
        end
        owner:AddCameraExtraDistance(inst, max_extraview, "devourer_body")
    end

    -- 如履平地（蚁狮陷坑不减速）
    if stats.walksinkhole and owner.components.carefulwalker then
        if not inst.original_careful_speed then-- 记录原始值
            inst.original_careful_speed = owner.components.carefulwalker.carefulwalkingspeedmult
        end
        -- 设置速度为1（无减速）
        owner.components.carefulwalker:SetCarefulWalkingSpeedMultiplier(1)
    end

    AddPlayerTagWithLog(self, owner, "wagstaff_detector", "显示瓦格斯特夫")
    AddPlayerTagWithLog(self, owner, "beefalo" ,"牛牛伪装")
    AddPlayerTagWithLog(self, owner, "ghost_ally", "幽灵盟友")
    AddPlayerTagWithLog(self, owner, "spiderdisguise" ,"蜘蛛伪装")
    AddPlayerTagWithLog(self, owner, "master_crewman", "海盗水手")
    AddPlayerTagWithLog(self, owner, "boat_health_buffer", "海盗船长") 
    AddPlayerTagWithLog(self, owner, "rabbitdisguise" ,"兔子伪装")  
    AddPlayerTagWithLog(self, owner, "shadowdominance", "影怪无仇恨") 
    AddPlayerTagWithLog(self, owner, "insect", "蜜蜂之友") 
    
end

-- 开启特殊效果
function DevourerHead:EquipUpdate(inst, owner)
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
        
        self:EquipUpdate_HEAD(inst, owner)

        if not self.PLAYER[owner.GUID] then
            self.PLAYER[owner.GUID] = {}
        end

        -- if stats.planardefense and stats.planardefense > 0 then
        --     if not owner.components.planardefense then
        --         owner:AddComponent("planardefense")
        --     end
        --     owner.components.planardefense:AddBonus(inst, stats.planardefense, "devourer_body")
        -- end

        if stats.externaldamage and stats.externaldamage > 0 and owner and owner.components.combat then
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

        -- 冰冻抗性
        if stats.freeze_res and stats.freeze_res > 0 and owner.components.freezable then
            if not inst._original_freeze_res then
                inst._original_freeze_res = owner.components.freezable.resistance or 1
            end
            owner.components.freezable:SetResistance(inst._original_freeze_res + stats.freeze_res) 
        end
        
        if self:CheckSuit("overlord") then
            AddPlayerTagWithLog(self, owner, "overlord", "霸者神威")
        end
        -- if self.hitother_equip then    -- 击中事件监听
        --     if inst._onhit then -- 每次加载的时候去掉之前的，因为这个可以重复，避免多个一起导致数据异常
        --         owner:RemoveEventCallback("onhitother", inst._onhit)
        --         inst._onhit = nil
        --     end
        --     inst._onhit = function(owner, data) 
        --         self:On_Hit(owner, data) 
        --     end
        --     owner:ListenForEvent("onhitother", inst._onhit)
        -- end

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
function DevourerHead:UnEquipUpdate(inst, owner)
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
        if not (inst and owner and owner:HasTag("player")) then
            return
        end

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

        -- 冰冻抗性
        if stats.freeze_res and stats.freeze_res > 0 and owner.components.freezable and inst._original_freeze_res then
            owner.components.freezable:SetResistance(inst._original_freeze_res) 
            inst._original_freeze_res = nil
        end
        
        if stats.mightiness and stats.mightiness > 0 and owner.components.mightiness then
            owner.components.mightiness.ratemodifiers:RemoveModifier(inst, "devourer_body")
        end

        -- 踏雪无痕（冰面不打滑）
        if stats.walkice and owner.components.slipperyfeet then
            local original_sf_decay_accel = inst.original_sf_decay_accel or TUNING.WILSON_RUN_SPEED * 2 or 12
            owner.components.slipperyfeet.decay_accel = original_sf_decay_accel
            inst.original_sf_decay_accel = nil
            local original_sf_threshold = inst.original_sf_threshold or TUNING.WILSON_RUN_SPEED * 4 or 24
            owner.components.slipperyfeet.threshold = original_sf_threshold
            inst.original_sf_threshold = nil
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
        -- RemovePlayerTag("overlord")
        RemovePlayerTag("rabbitdisguise")
        RemovePlayerTag("master_crewman")
        RemovePlayerTag("boat_health_buffer")
    
        if inst._onattack then -- 安全移除之前的回调（如果存在）
            inst:RemoveEventCallback("onattackother", inst._onattack, owner)
            inst._onattack = nil
        end
        -- if inst._onhit then -- 每次加载的时候去掉之前的，因为这个可以重复，避免多个一起导致数据异常
        --     owner:RemoveEventCallback("onhitother", inst._onhit)
        --     inst._onhit = nil
        -- end
    end
end

-- 检查某个效果是否应该被应用
function DevourerHead:CheckEffect(effectKey)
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

function DevourerHead:CheckTool(name)
    local tool_info = devourer_utils.GetToolDataByName(devourer_configs.head_spellbook, name)
    local last_tool_info = devourer_utils.GetToolDataByName(devourer_configs.head_spellbook, self.inst.tool_type)
    local check = true
    local msg = nil
    -- 某些工具切换前的检查，譬如海钓竿切换成其他工具，需要判断是否正在垂钓，是的话不能切换
    if last_tool_info and last_tool_info.change_checkfn then
        check, msg = last_tool_info.change_checkfn(self.inst)
    end
    if check then -- 前面的校验通过或者没有，则判断切换后的工具是否解锁
        if tool_info and tool_info.checkfn then
            check, msg = tool_info.checkfn(self.inst, self.stats)
        else
            if not self.stats[name] then
                check = false
            end
        end
    end
    return check, msg
end
function DevourerHead:ClearTool(is_broken, name)
    local inst = self.inst
    local tool_info = devourer_utils.GetToolDataByName(devourer_configs.head_spellbook, name or inst.tool_type)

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
end
function DevourerHead:ChangeNewTool()
    local inst = self.inst
    local tool_info = devourer_utils.GetToolDataByName(devourer_configs.head_spellbook, inst.tool_type)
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
        print("ChangeNewTool tool_type:",inst.tool_type or "nil",",new_prefab:",new_prefab or "nil",",image:",tool_info.image or "nil")
        inst.tool_skins[inst.tool_type] = { -- 初始化工具的属性
            prefab = new_prefab or tool_info.image, -- 这里用image这个字段，因为name是工具的属性，而不是用于显示的默认物品的名称
            bank = skin.bank or tool_info.bank,
            build = skin.build or tool_info.build,
            anim = skin.idle or tool_info.anim or "idle",
            swap = skin.swap or tool_info.swap or "swap_"..inst.tool_type,
            loop = skin.loop or tool_info.loop,
        }
    end
    
    local tool_skin = inst.tool_skins[inst.tool_type] or {}
    inst.components.inventoryitem:ChangeImageName(tool_skin.prefab or tool_info.image)
    inst.AnimState:SetBank(tool_skin.bank or tool_info.bank)
    inst.AnimState:SetBuild(tool_skin.build or tool_info.build)
    inst.AnimState:PlayAnimation(tool_skin.anim or tool_info.anim, tool_info.loop)

    -- 切换的时候也需要更新皮肤，譬如你从斧头切换成鹤嘴锄，但是皮肤不换，会导致手持的时候显示不出来
    local skin = inst.tool_skins and inst.tool_skins[inst.tool_type]
    if skin and skin.current_skin and skin.skin_userid then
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
    print("ChangeNewTool SetToolType:",inst.tool_type or "nil")
    if TheWorld.ismastersim then
        print("ChangeNewTool net_tool_type")
        if inst.net_tool_type then
            print("ChangeNewTool net_tool_type set")
            inst.net_tool_type:set(inst.tool_type) -- 会自动同步到所有客户端
        end
    end
    
end
function DevourerHead:SetToolAction()
    local inst = self.inst
    local tool_info = devourer_utils.GetToolDataByName(devourer_configs.head_spellbook, inst.tool_type)
    -- 设置动作
    if tool_info.actionfn and not inst:HasTag("broken") then
        tool_info.actionfn(inst, self.stats)
    end
end
-- 手部装备的功能切换
function DevourerHead:SwitchTool(name)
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
end

-- 手部装备的吞噬特殊方法
function DevourerHead:Upgrade_HANDS(inst, owner)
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
-- function DevourerHead:Update_SpellBook(added_effects)
--     local inst = self.inst
--     devourer_utils.Update_SpellBook(inst, devourer_configs.ordered_tools, added_effects, devourer_configs.head_spellbook)
--     if TheWorld.ismastersim then
--         -- print("Update_SpellBook net_spell_list")
--         if inst.net_spell_list then
--             local string_data = json.encode(added_effects) -- 把table转成字符串，用于数据同步
--             print("Update_SpellBook net_spell_list ",string_data)
--             inst.net_spell_list:set(string_data) -- 会自动同步到所有客户端
--         end
--     end
-- end

-- 更新数据
function DevourerHead:Upgrade()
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
        light = 0,                 -- 光照范围（提供光源的强度）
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



        -- 勋章兼容
        chaos_damage = 0,            -- 混沌伤害开关
        chaos_defense = 0,           -- 混沌防御开关
        chaos_bonus = 0,            -- 混沌伤害/防御倍率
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
    --     print("spellbook_effects", name, value)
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
            devourer_utils.debug_print("[DevourerHead] 可装备组件被其他Mod移除，重新添加避免报错")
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
            devourer_utils.debug_print("[DevourerHead] 可装备组件被其他Mod移除，重新添加避免报错")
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
            devourer_utils.debug_print("[DevourerHead] medal_chaosdefense组件已注册，可以用！")
            
            if not inst.components.medal_chaosdefense then
                inst:AddComponent("medal_chaosdefense")
            end
            if inst.components.medal_chaosdefense.SetBaseDefense then
                local chaos_defense = Get_Reduce(stats.chaos_defense) * stats.chaos_bonus * 2.5
                inst.components.medal_chaosdefense:SetBaseDefense(chaos_defense)
            end
        else
            devourer_utils.debug_print("[DevourerHead] medal_chaosdefense未注册！")
        end
    end

    self.stats = stats
    self:Upgrade_HANDS(inst, owner)
    -- print("spell_list", inst.spell_list and #inst.spell_list or "nil", "added_effects", #added_effects)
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
function DevourerHead:GetEffectDescription(prefab, to_consume)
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
function DevourerHead:ShowUnDevouredItems()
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

function DevourerHead:_SyncUpgradeEffects(key, enab, cur)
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
        devourer_utils.debug_print("DevourerHead _SyncUpgradeEffects key:",key,",enab:",enab,",cur:",cur)
        self.inst.replica.devourerhead:_SyncUpgradeEffects(sync_data)
        return
    end
    -- 全量同步
    local batch = {}
    for prefab, effect in pairs(self.upgrade_effects) do
        if effect.enab then
            batch[prefab] = {
                e = true,
                c = effect.cur
            }
        end
    end
    self.inst.replica.devourerhead:_SyncUpgradeEffects(batch)
end

function DevourerHead:UpdatePrefabList()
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
function DevourerHead:OnDevourer(item)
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

function DevourerHead:SetEnabFalse(prefab, upgrade)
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
function DevourerHead:OnSave()
    local data = {
        upgrade_effects = {}, -- 物品属性
    }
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
function DevourerHead:OnLoad(data)
    if not data then return end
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
    end
    
end
return DevourerHead