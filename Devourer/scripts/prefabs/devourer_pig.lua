-- local GetPrefab = require("devourer_utils/getprefab")
-- local devourer_utils = require('devourer_utils')
-- local devourer_configs = require('devourer_configs')
-- local assets =
-- {
--     Asset("ANIM", "anim/ds_pig_basic.zip"),
--     Asset("ANIM", "anim/ds_pig_actions.zip"),
--     Asset("ANIM", "anim/ds_pig_attacks.zip"),
--     Asset("ANIM", "anim/ds_pig_elite.zip"),
--     Asset("ANIM", "anim/ds_pig_elite_intro.zip"),
--     Asset("ANIM", "anim/pig_elite_build.zip"),
--     Asset("ANIM", "anim/pig_guard_build.zip"),
--     Asset("ANIM", "anim/ds_pig_attacks_combo.zip"),
--     Asset("ANIM", "anim/slide_puff.zip"),
--     Asset("SOUND", "sound/pig.fsb"),
-- }

-- local prefabs =
-- {
--     "slide_puff",
-- }

-- local brain = require("brains/devourer_pigbrain")


-- local function ShouldSleep()
--     return false
-- end

-- local function ShouldWake()
--     return true
-- end

-- local function ontalk(inst, script)
--     inst.SoundEmitter:PlaySound((inst.sg:HasStateTag("intropose") or inst.sg:HasStateTag("endpose")) and "dontstarve/pig/attack" or "dontstarve/pig/grunt")
-- end

-- local function PushMusic(inst)
--     if ThePlayer ~= nil and ThePlayer:IsNear(inst, 30) then
--         ThePlayer:PushEvent("triggeredevent", { name = "pigking", duration = 1 })
--     end
-- end

-- local function SetupStatSystem(inst)
--     inst.statGrowth = {
--         {
--             base = TUNING.DEVOURER_PIG.HEALTH,
--             max = TUNING.DEVOURER_PIG.MAX_HEALTH,
--             increment = 1,
--             threshold = 1,
--             setFn = function(v) 
--                 local pct = inst.components.health:GetPercent()
--                 inst.components.health:SetMaxHealth(v)
--                 inst.components.health:SetPercent(pct, false)
--             end,
--             getFn = function() return inst.components.health.maxhealth end,
--             name = "HEALTH"
--         },
--         {
--             base = TUNING.DEVOURER_PIG.ATTACK,
--             max = TUNING.DEVOURER_PIG.MAX_ATTACK,
--             increment = 0.5,
--             threshold = 15,
--             setFn = function(v) inst.components.combat:SetDefaultDamage(v) end,
--             getFn = function() return inst.components.combat.defaultdamage end,
--             name = "ATTACK"
--         },
--         -- {
--         --     name = "attack_period",
--         --     base = TUNING.DEVOURER_PIG.ATTACK_PERIOD,
--         --     max = TUNING.DEVOURER_PIG.MAX_ATTACK_PERIOD,
--         --     -- type = "reduce",
--         --     increment = 1,
--         --     threshold = 1,
--         --     setFn = function(v) inst.components.combat:SetAttackPeriod(v) end,
--         --     getFn = function() return inst.components.combat.min_attack_period or TUNING.DEVOURER_PIG.ATTACK_PERIOD end,
--         --     msg = "ATTACK_PERIOD"
--         -- },
--         {
--             base = TUNING.DEVOURER_PIG.ATTACK_RANGE,
--             max = TUNING.DEVOURER_PIG.MAX_ATTACK_RANGE,
--             increment = 0.5,
--             threshold = 300,
--             setFn = function(v)
--                 inst.components.combat:SetRange(v)
--             end,
--             getFn = function() return inst.components.combat.attackrange or 0 end,
--             name = "RANGE",
--             -- format = function(v) return string.format("%.1f", v) end
--         },
--         {
--             base = 0,
--             max = TUNING.DEVOURER_PIG.MAX_DEFENSE,
--             increment = 0.01,
--             threshold = 25,
--             setFn = function(v) inst.components.health:SetAbsorptionAmount(v) end,
--             getFn = function() return inst.components.health.absorb end,
--             name = "ARMOR",
--             format = function(v) return math.floor(v * 100) end
--         },
--         {
--             base = 0,
--             max = TUNING.DEVOURER_PIG.MAX_PLANAR_ATTACK,
--             increment = 1,
--             threshold = 100,
--             setFn = function(v) inst.components.planardamage:SetBaseDamage(v) end,
--             getFn = function() return inst.components.planardamage:GetBaseDamage() end,
--             name = "PLANAR_ATK"
--         },
--         {
--             base = 0,
--             max = TUNING.DEVOURER_PIG.MAX_PLANAR_DEFENSE,
--             increment = 1,
--             threshold = 125,
--             setFn = function(v) inst.components.planardefense:SetBaseDefense(v) end,
--             getFn = function() return inst.components.planardefense:GetBaseDefense() end,
--             name = "PLANAR_DEF"
--         },
--         -- {
--         --     base = TUNING.DEVOURER_PIG.RUN_SPEED,
--         --     max = TUNING.DEVOURER_PIG.MAX_RUN_SPEED,
--         --     increment = 1,
--         --     threshold = 100,
--         --     setFn = function(v) 
--         --         inst.components.locomotor.runspeed = v
--         --         inst.components.locomotor.walkspeed = math.min(
--         --             TUNING.DEVOURER_PIG.WALK_SPEED + (v - TUNING.DEVOURER_PIG.RUN_SPEED)/3,
--         --             TUNING.DEVOURER_PIG.MAX_WALK_SPEED
--         --         )
--         --     end,
--         --     getFn = function() return inst.components.locomotor.runspeed end,
--         --     name = "SPEED"
--         -- },
--         {
--             base = TUNING.DEVOURER_PIG.FREEZE,
--             max = TUNING.DEVOURER_PIG.MAX_FREEZE,
--             increment = 1,
--             threshold = 100,
--             setFn = function(v)
--                 if inst.components.freezable then
--                     inst.components.freezable:SetResistance(v)
--                 end
--             end,
--             getFn = function()
--                 return inst.components.freezable and inst.components.freezable.resistance or 0
--             end,
--             name = "FREEZE_RESIST"
--         },
--         -- {
--         --     name = "taunt",
--         --     base = 0,
--         --     max = 1,
--         --     increment = 1,
--         --     threshold = 1,
--         --     setFn = function(v) inst.pig_taunt = v end,
--         --     getFn = function() return inst.pig_taunt or 0 end,
--         --     msg = "TAUNT"
--         -- }
--         {
--             base = TUNING.DEVOURER_PIG.BLOOD_SUCKING,
--             max = TUNING.DEVOURER_PIG.MAX_BLOOD_SUCKING,
--             increment = 0.01,
--             threshold = 800,
--             setFn = function(v)
--                 inst.bloodsucking = v
--             end,
--             getFn = function()
--                 return inst.bloodsucking or 0
--             end,
--             name = "BLOOD_SUCKING",
--             format = function(v) return math.floor(v * 100) end
--         },
--         -- {
--         --     base = TUNING.DEVOURER_PIG.AREA_ATTACK,
--         --     max = TUNING.DEVOURER_PIG.MAX_AREA_ATTACK,
--         --     increment = 0.1,
--         --     threshold = 500,
--         --     setFn = function(v)
--         --         inst.areaattack = v
--         --     end,
--         --     getFn = function()
--         --         return inst.areaattack or 0
--         --     end,
--         --     name = "AREA_ATTACK",
--         --     format = function(v) return math.floor(v * 100) end
--         -- },
--     }
--     inst.extra_stats = {
--         HEALTH = 0,       -- 额外生命
--         ATTACK = 0,       -- 额外攻击
--         RANGE = 0,        -- 额外攻击范围
--         ARMOR = 0,        -- 额外减伤
--         PLANAR_ATK = 0,   -- 额外平面攻击
--         PLANAR_DEF = 0,   -- 额外平面防御
--         FREEZE_RESIST = 0, -- 额外冰抗
--         BLOOD_SUCKING = 0,
--         AREA_ATTACK = 0,
--     }
-- end

-- local function GetMessage(inst, key, value)
--     return string.format(STRINGS.DEVOURER_PIG_MESSAGES[key], value or 0)
-- end
-- local function ProcessKill(inst, isshow, newKill)
--     inst.killCount = newKill or 0
--     local update = false
--     local msgs = {  }

--     -- 在 PREFIX 前插入当前等级和经验进度
--     local level = 1
--     local exp = inst.killCount
--     local levelExp = TUNING.DEVOURER_PIG.LEVEL_EXP  -- 等级所需经验
--     local maxLevel = TUNING.DEVOURER_PIG.MAX_LEVEL  -- 最高等级限制

--     -- 计算当前等级
--     level = math.floor((exp-1) / levelExp) + 1
--     if level > maxLevel then
--         level = maxLevel  -- 限制最高等级
--     end
--     -- 计算当前经验（超出部分会被截断）
--     local currentExp = math.min(exp - (level - 1) * levelExp, levelExp)
--     table.insert(msgs, STRINGS.DEVOURER_PIG_MESSAGES.PREFIX)
--     local levelMsg = string.format("LV%d %d/%d", level, currentExp, levelExp)
--     table.insert(msgs, levelMsg)

--     for _, stat in ipairs(inst.statGrowth) do
--         local killTimes = math.floor(inst.killCount / stat.threshold)
--         local newVal = math.min(stat.base + killTimes * stat.increment, stat.max)
--         local oldVal = stat.getFn()
--         if newVal > oldVal then
--             update = true
--             stat.setFn(newVal)
--             -- 计算变化量（用于显示消息）
--             local delta = newVal - oldVal
--             local mul = delta / stat.increment
--             local displayVal = (stat.format and stat.format(stat.increment) or stat.increment) * mul
--             table.insert(msgs, string.format(STRINGS.DEVOURER_PIG_MESSAGES[stat.name], displayVal))
--             if inst.extra_stats[stat.name] then
--                 inst.extra_stats[stat.name] = stat.format and stat.format(newVal - stat.base) or (newVal - stat.base)
--             end
--             devourer_utils.debug_print("ProcessKill name:", stat.name,",extra_stats:",inst.extra_stats[stat.name] or "nil")
--         end
--     end

--     if update and not isshow then
--         if #msgs > 1 and inst.components.talker then
--             inst.components.talker:Say(table.concat(msgs, " "))
--         end
--     end
-- end

-- local function OnAttacked(inst, data)
--     local attacker = data ~= nil and data.attacker or nil
-- 	if attacker then
-- 		if inst.components.follower and inst.components.follower:GetLeader() == attacker then
-- 			PreventTargetingOnAttacked(inst, attacker, "player")
-- 			-- inst.components.follower:StopFollowing()
-- 		elseif attacker.components.combat and not inst.components.combat:HasTarget() then
-- 			inst.components.combat:SetTarget(attacker)
-- 		end
-- 	end
-- end
-- -- 嘲讽附近想攻击玩家的敌人
-- local function Taunt(inst)
--     GetPrefab.TauntCreatures(inst)
-- end
-- -- 攻击时2秒一次嘲讽周围敌人，非攻击取消嘲讽任务
-- local function TauntTask(inst,attack)
--     if attack then
--         if inst.pig_taunt > 0 and not inst._taunttask then
--             inst._taunttask = inst:DoPeriodicTask(2, Taunt)
--         end
--     else
--         if inst._taunttask then
--             inst._taunttask:Cancel()
--             inst._taunttask = nil
--         end
--     end
-- end


-- -- 百分比吸血
-- local function BloodSucking(inst, data)
--     if inst and inst.bloodsucking and inst.bloodsucking > 0 and inst and inst.components.health and not inst.components.health:IsDead() then
--         local damage = data and data.damage
--         if damage and damage > 0 then
--             inst.components.health:DoDelta(damage * inst.bloodsucking)
--         end
--     end
-- end
-- local AREAATTACK_MUST_TAGS = { "_combat" }
-- -- 范围攻击
-- local function AreaAttack(inst, data)
--     if inst and inst.areaattack and inst.areaattack > 0 then
--         local x, y, z = data.target.Transform:GetWorldPosition()
--         local ents = TheSim:FindEntities(x, y, z, 3, AREAATTACK_MUST_TAGS, devourer_configs.AreaAttack_EXCLUDE_TAGS)
--         for i, ent in ipairs(ents) do
--             if ent ~= data.target and ent ~= inst.inst and ent.components.combat and inst.components.combat:IsValidTarget(ent) then
--                 inst:PushEvent("onareaattackother", { target = ent, weapon = nil, stimuli = "shadow" })
--                 local dmg, spdmg = inst.components.combat:CalcDamage(ent, nil, inst.areaattack)    -- 0.5的范围伤害倍率
--                 ent.components.combat:GetAttacked(inst, dmg, nil, "shadow", spdmg)
--             end
--         end
--     end
--     -- -- 生成特效
--     -- local fx = SpawnPrefab("shadow_merm_smacked_poof_fx")
--     -- fx.Transform:SetPosition(x, y, z)
-- end
-- local function OnHit(inst, data)
--     BloodSucking(inst, data)
--     -- AreaAttack(inst, data)
-- end

-- local function OnAttack(inst, data)
--     -- 获取当前游戏时间（秒）
--     local current_time = GetTime()
--     -- 检查是否距离上次播放超过 5 秒（避免太频繁）
--     if current_time - (inst.last_say_time or 0) >= 5 and math.random(4) <= 1 then
--         -- 检查台词数组是否有效
--         if STRINGS.DEVOURER_PIG_TALK_HELP_CHOP_WOOD and #STRINGS.DEVOURER_PIG_TALK_HELP_CHOP_WOOD > 0 then
--             -- 随机选择一句台词
--             local random_index = math.random(1, #STRINGS.DEVOURER_PIG_TALK_HELP_CHOP_WOOD)
--             local line = STRINGS.DEVOURER_PIG_TALK_HELP_CHOP_WOOD[random_index]
            
--             -- 播放台词（如果存在）
--             if line then
--                 inst.components.talker:Say(line)
--             end
            
--             -- 更新最后播放时间
--             inst.last_say_time = current_time
--         end
--     end
--     -- 如果未超过3秒，则什么都不做（跳过播放）
-- end

-- local function OnRemove(inst)
--     -- print("OnRemove Devourer_Pig,GUID:", inst and inst.GUID)
-- end

-- local function OnChangedLeader(inst, new_leader, prev_leader)
--     if not (new_leader and new_leader:HasTag("player")) then
--          --玩家消失猪人也消失，避免玩家背着背包下洞穴，上面的猪还留着
--         -- 有方法调方法，这样会显示特效，没方法就用ErodeAway自动抹除
--         if new_leader and new_leader.components.devourer and new_leader.components.devourer.Unsummon then
--             new_leader.components.devourer:Unsummon()
--         else
--             ErodeAway(inst)
--             -- inst._should_despawn = true
--         end
--     end
-- end

-- local function OnEat(inst, food)
--     -- print("OnEat")
--     if food.components.edible ~= nil then
--         if food.components.edible.foodtype == FOODTYPE.VEGGIE then
--             SpawnPrefab("poop").Transform:SetPosition(inst.Transform:GetWorldPosition())
--         elseif food.components.edible.foodtype == FOODTYPE.MEAT and
--             inst.components.werebeast ~= nil and
--             not inst.components.werebeast:IsInWereState() and
--             food.components.edible:GetHealth(inst) < 0 then
--             inst.components.werebeast:TriggerDelta(1)
--         end
--     end
-- end

-- local function OnDevourerEatItem(inst, item)
--     local addExp
--     if item:HasTag("preparedfood") then
--         addExp = math.random(4) <= 3  -- 料理 3/4 概率
--     else
--         addExp = math.random(3) <= 1  -- 普通食物 1/3 概率
--     end
--     local addExpMsg = ""
--     if addExp then
--         local leader = inst.components.follower and inst.components.follower.leader
--         if leader and leader:HasTag("player") then
--             local pack = devourer_utils.GetDevourerbody(leader)
--             if pack and pack.components.devourer then
--                 local addExpSuc = pack.components.devourer:PigEat(inst)
--                 if addExpSuc then
--                     addExpMsg = STRINGS.DEVOURER_PIG_MESSAGES.EAT_PREFIX
--                 end
--             end
--         end
--     end
--     -- 1. 显示当前等级和经验（同上）
--     local level = 1
--     local exp = inst.killCount
--     local levelExp = TUNING.DEVOURER_PIG.LEVEL_EXP
--     local maxLevel = TUNING.DEVOURER_PIG.MAX_LEVEL

--     level = math.floor((exp - 1) / levelExp) + 1
--     if level > maxLevel then
--         level = maxLevel
--     end

--     local currentExp = 0
--     if exp > 0 then
--         currentExp = math.min(exp - (level - 1) * levelExp, levelExp)
--     end

--     local levelMsg = string.format("LV%d %d/%d", level, currentExp, levelExp)
--     devourer_utils.debug_print("OnDevourerEatItem: " .. levelMsg)

--     -- 2. 显示当前额外属性加成（每3条换行）
--     local statsLines = {}  -- 存储每行的属性字符串
--     local currentLine = "" -- 当前行
--     local attrsInCurrentLine = 0  -- 当前行已有的属性数量

--     for name, value in pairs(inst.extra_stats) do
--         if value > 0 then
--             local formattedStr = STRINGS.DEVOURER_PIG_MESSAGES[name]
--             if formattedStr then
--                 local attrStr = string.format(formattedStr, value)
                
--                 -- 如果当前行不为空，先加一个空格
--                 if currentLine ~= "" then
--                     currentLine = currentLine .. " "
--                 end
--                 currentLine = currentLine .. attrStr
--                 attrsInCurrentLine = attrsInCurrentLine + 1

--                 -- 如果当前行已有3条属性，提交该行并重置
--                 if attrsInCurrentLine >= 3 then
--                     table.insert(statsLines, currentLine)
--                     currentLine = ""
--                     attrsInCurrentLine = 0
--                 end
--             end
--         end
--     end

--     -- 提交最后一行（如果有剩余属性）
--     if currentLine ~= "" then
--         table.insert(statsLines, currentLine)
--     end

--     -- 拼接所有行（用 \n 分隔）
--     local statsMsg = table.concat(statsLines, "\n")

--     if statsMsg ~= "" then
--         devourer_utils.debug_print("OnDevourerEatItem: 属性加成:\n" .. statsMsg)
--     else
--         devourer_utils.debug_print("OnDevourerEatItem: 无额外属性加成")
--     end

--     -- 3. 向玩家显示完整信息（通过 talker）
--     if inst.components.talker and not inst.sg:HasStateTag("busy") then
--         local msg = addExpMsg .. levelMsg
--         if addExpMsg == "" and statsMsg ~= "" then
--             msg = msg .. "\n" .. statsMsg  -- 属性加成整体换行
--         end
--         inst.components.talker:Say(msg)
--     end
-- end

-- --in order: blue, red, white, green
-- local BUILD_VARIATIONS =
-- {
--     ["1"] = { "pig_ear", "pig_head", "pig_skirt", "pig_torso", "spin_bod" },
--     ["2"] = { "pig_arm", "pig_ear", "pig_head", "pig_skirt", "pig_torso", "spin_bod" },
--     ["3"] = { "pig_arm", "pig_ear", "pig_head", "pig_skirt", "pig_torso", "spin_bod" },
--     ["4"] = { "pig_head", "pig_skirt", "pig_torso", "spin_bod" },
-- }

-- local function MakePigEliteFighter(variation)
--     local function fn()
--         local inst = CreateEntity()

--         inst.entity:AddTransform()
--         inst.entity:AddAnimState()
--         inst.entity:AddSoundEmitter()
--         inst.entity:AddDynamicShadow()
--         inst.entity:AddNetwork()

--         inst:SetPhysicsRadiusOverride(.5)
--         MakeCharacterPhysics(inst, 50, inst.physicsradiusoverride)

--         inst.DynamicShadow:SetSize(1.5, .75)
--         inst.Transform:SetFourFaced()

--         inst:AddTag("character")
--         inst:AddTag("pig")
--         inst:AddTag("devourer_pig")
--         inst:AddTag("companion")
--         inst:AddTag("pigelite")
--         inst:AddTag("scarytoprey")
--         inst:AddTag("noepicmusic")
-- 		inst:AddTag("ignorewalkableplatformdrowning")

--         inst.AnimState:SetBank("pigman")
--         inst.AnimState:SetBuild("pig_guard_build")
--         inst.AnimState:AddOverrideBuild("slide_puff")
--         inst.AnimState:PlayAnimation("idle_loop", true)
--         inst.AnimState:Hide("hat")
--         -- inst.AnimState:Show("hat")
--         inst.AnimState:Hide("ARM_carry")
--         inst.AnimState:Hide("ARM_carry_up")

--         if not variation then
--             variation = tostring(math.random(4))
--         end
--         local build_data = BUILD_VARIATIONS[variation] or BUILD_VARIATIONS["2"]  -- 默认使用红色
--         for i, v in ipairs(build_data) do
--             inst.AnimState:OverrideSymbol(v, "pig_elite_build", v.."_"..variation)
--         end

--         inst:AddComponent("talker")
--         inst.components.talker.fontsize = 35
--         inst.components.talker.font = TALKINGFONT
--         inst.components.talker.offset = Vector3(0, -400, 0)
--         inst.components.talker:MakeChatter()

-- 		if not TheNet:IsDedicated() then
-- 			inst:DoPeriodicTask(0.5, PushMusic, 0)
-- 		end

--         inst.Physics:ClearCollisionMask()
--         inst.Physics:CollidesWith(COLLISION.GROUND)
--         for _, mask in ipairs({COLLISION.OBSTACLES, COLLISION.SMALLOBSTACLES, COLLISION.CHARACTERS, COLLISION.GIANTS}) do
--             inst.Physics:CollidesWith(mask)
--         end
--         inst.Physics:Teleport(inst.Transform:GetWorldPosition())

--         -- -- 溺水组件控制
--         -- if inst.components.drownable then
--         --     inst.components.drownable.enabled = false
--         -- end

--         inst.entity:SetPristine()
--         if not TheWorld.ismastersim then
--             return inst
--         end

--         -- 添加统计变量
--         inst.killCount = 0          -- 击杀计数
        
--         -- 初始化上次播放时间（初始为0）
--         inst.last_say_time = 0

--         inst.components.talker.ontalk = ontalk

--         inst:AddComponent("locomotor") -- locomotor must be constructed before the stategraph
--         inst.components.locomotor.runspeed = TUNING.DEVOURER_PIG.RUN_SPEED
--         inst.components.locomotor.walkspeed = TUNING.DEVOURER_PIG.WALK_SPEED
-- 		inst.components.locomotor:SetAllowPlatformHopping(true)
-- 		inst:AddComponent("embarker")

            
--         inst:AddComponent("eater")
--         inst.components.eater:SetDiet({ FOODGROUP.OMNI }, { FOODGROUP.OMNI })
--         inst.components.eater:SetCanEatHorrible()
--         inst.components.eater:SetCanEatRaw()
--         inst.components.eater:SetStrongStomach(true) -- can eat monster meat!
--         inst.components.eater:SetOnEatFn(OnEat)

--         inst:AddComponent("health")
--         inst.components.health:SetMaxHealth(TUNING.DEVOURER_PIG.HEALTH)
--         -- inst.components.health:SetAbsorptionAmount(0)
--         -- 非战斗状态生命恢复逻辑
--         inst:DoPeriodicTask(5, function()  -- 每5秒检查一次
--             if inst.components.health ~= nil and not inst.components.health:IsDead() and inst.components.health.currenthealth < inst.components.health:GetMaxWithPenalty() then
--                 -- 更精确的战斗状态判断
--                 local is_in_combat = inst.components.combat ~= nil 
--                                 and (inst.components.combat:HasTarget() 
--                                     or GetTime() - inst.components.combat:GetLastAttackedTime() < 10)  -- 10秒内被攻击过也算战斗状态
                
--                 if not is_in_combat then
--                     -- 计算10%最大生命值的1/12（因为每分钟=12次*5秒）
--                     local heal_amount = inst.components.health.maxhealth * 0.1 / 12
--                     inst.components.health:DoDelta(heal_amount)
--                 end
--             end
--         end)

--         inst:AddComponent("combat")
--         inst.components.combat.hiteffectsymbol = "pig_torso"
--         inst.components.combat:SetRange(TUNING.DEVOURER_PIG.ATTACK_RANGE)
--         inst.components.combat:SetDefaultDamage(TUNING.DEVOURER_PIG.ATTACK)
--         inst.components.combat:SetAttackPeriod(0.5)

--         inst:AddComponent("planardamage")
        
--         inst:AddComponent("planardefense")

--         inst:AddComponent("follower")
--         inst.components.follower:KeepLeaderOnAttacked()
--         inst.components.follower.OnChangedLeader = OnChangedLeader

--         inst:AddComponent("inventory")

--         inst:AddComponent("inspectable")
--         inst:AddComponent("entitytracker")

--         inst:AddComponent("sleeper")
--         inst.components.sleeper:SetResistance(3)
--         inst.components.sleeper:SetSleepTest(ShouldSleep)
--         inst.components.sleeper:SetWakeTest(ShouldWake)

--         MakeMediumFreezableCharacter(inst, "pig_torso")
--         inst.components.freezable:SetDefaultWearOffTime(TUNING.DEVOURER_PIG.FREEZE)
--         inst.components.freezable.diminishingreturns = true

--         MakeMediumBurnableCharacter(inst, "pig_torso")
--         MakeHauntablePanic(inst)

--         inst:SetBrain(brain)
--         inst:SetStateGraph("SGdevourer_pig")

--         devourer_utils.debug_print("Devourer Pig variation:", variation)
--         inst.sg.mem.variation = variation
--         -- 初始化属性系统
--         SetupStatSystem(inst)
--         inst:AddComponent("trader")
--         -- -- 只接受可食用食物
--         -- inst.components.trader:SetAcceptTest(function(inst, item)
--         --     return item.components.edible ~= nil and
--         --         (item.components.edible.foodtype == FOODTYPE.MEAT or
--         --             item.components.edible.foodtype == FOODTYPE.HORRIBLE)
--         -- end)
--         inst.components.trader:SetAcceptTest(function(inst, item)
--             -- 接受所有可装备在头部的物品
--             if item.components.equippable ~= nil and item.components.equippable.equipslot == EQUIPSLOTS.HEAD then
--                 return true
--             end
--             -- 食物接受逻辑
--             return item.components.edible ~= nil and
--                 (item.components.edible.foodtype == FOODTYPE.MEAT or
--                 item.components.edible.foodtype == FOODTYPE.HORRIBLE)
--         end)
--         -- 接受后调用自定义函数
--         inst.components.trader.onaccept = function(inst, giver, item)
--             -- 处理头盔
--             if item.components.equippable ~= nil and item.components.equippable.equipslot == EQUIPSLOTS.HEAD then
--                 local current = inst.components.inventory:GetEquippedItem(EQUIPSLOTS.HEAD)
--                 if current ~= nil then
--                     inst.components.inventory:DropItem(current)  -- 丢弃当前头盔
--                 end
--                 inst.components.inventory:Equip(item)  -- 装备新头盔
--                 inst.AnimState:Show("hat")  -- 显示头部装备
--             end
--             -- 如果是食物，就调用我们的处理函数
--             if item.components.edible ~= nil then
--                 OnDevourerEatItem(inst, item)
--             end
--         end
--         -- 拒绝时做什么
--         inst.components.trader.onrefuse = function(inst, item)
--             -- 播放拒绝动画
--             inst.sg:GoToState("refuse")
--         end
--         inst.components.trader.deleteitemonaccept = false

-- 		-- inst:ListenForEvent("newcombattarget", onnewcombattarget)
-- 	    inst:ListenForEvent("attacked", OnAttacked)
-- 	    inst:ListenForEvent("blocked", OnAttacked)
--         inst:ListenForEvent("onattackother", OnAttack)
--         inst:ListenForEvent("onhitother", OnHit)

--         inst:DoTaskInTime(5, function()
--             inst.components.talker:Say(STRINGS.DEVOURER_PIG_ELITE_SUMMONED)
--         end)
--         inst:DoTaskInTime(0.1, function()
--             -- 1. 获取 leader 并打印是否有效
--             local leader = inst.components.follower and inst.components.follower.leader
--             devourer_utils.debug_print("Check Pig leader:", leader and "exists" or "nil")
            
--             -- 2. 如果 leader 存在，检查是否有 "player" 标签
--             if leader then
--                 local hasPlayerTag = leader:HasTag("player")
--                 devourer_utils.debug_print("Check Pig leader has 'player' tag:", hasPlayerTag and "true" or "false")
                
--                 -- 3. 如果 leader 是 player，则检查 pack 是否有效
--                 if hasPlayerTag then
--                     local pack = devourer_utils.GetDevourerbody(leader)
--                     devourer_utils.debug_print("Check Pig pack exists:", pack and "exists" or "nil")
                    
--                     if pack then
--                         local devourerComp = pack.components.devourer
--                         devourer_utils.debug_print("Check Pig pack has devourer component:", devourerComp and "exists" or "nil")
                        
--                         if devourerComp then
--                             local pig = devourerComp.pig
--                             devourer_utils.debug_print("Check Pig pack's pig exists:", pig and "exists" or "nil")
                            
--                             if pig then
--                                 devourer_utils.debug_print("Check Pig pack's pig GUID:", pig.GUID)
--                                 devourer_utils.debug_print("Check Pig inst GUID:", inst.GUID)
--                                 local isSamePig = (pig.GUID == inst.GUID)
--                                 devourer_utils.debug_print("Check Pig pack's pig GUID matches inst GUID:", isSamePig and "true" or "false")
                                
--                                 if not isSamePig then
--                                     ErodeAway(inst)
--                                     return
--                                 end
--                             else
--                                 -- pig 不存在，直接 ErodeAway
--                                 ErodeAway(inst)
--                                 return
--                             end
--                         else
--                             -- devourerComp 不存在，直接 ErodeAway
--                             ErodeAway(inst)
--                             return
--                         end
--                     else
--                         -- pack 不存在，直接 ErodeAway
--                         ErodeAway(inst)
--                         return
--                     end
--                 else
--                     -- leader 是 player，直接 ErodeAway
--                     ErodeAway(inst)
--                     return
--                 end
--             else
--                 -- leader 不存在，直接 ErodeAway
--                 ErodeAway(inst)
--                 return
--             end
--         end)
        
--         inst.ProcessKill = ProcessKill
        
--         inst.persists = false
--         return inst
--     end

--     return Prefab("devourer_pig"..variation, fn, assets, prefabs)
-- end

-- --For searching: "pigelitefighter1", "pigelitefighter2", "pigelitefighter3", "pigelitefighter4"
-- -- return MakePigEliteFighter()  -- 使用自定义变体
-- return MakePigEliteFighter("1"),
--     MakePigEliteFighter("2"),
--     MakePigEliteFighter("3"),
--     MakePigEliteFighter("4")
