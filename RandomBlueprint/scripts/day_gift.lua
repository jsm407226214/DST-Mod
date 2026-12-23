--------------数据紊乱----------
AddClassPostConstruct("widgets/badge", function(self) 
	local old_SetPercent = self.SetPercent
	function self:SetPercent(val,max,...)
		
		if self.owner and self.owner:HasTag("rb_datashowbug")   and val ~=nil then	
			val=val*math.random(300)*0.01		
		end
		old_SetPercent(self,val,max,...)
	end

end)

---------随机伤害-----------
AddComponentPostInit("combat", function(self)
local oldGetAttacked=self.GetAttacked
function self:GetAttacked(attacker,damage,...)
    if attacker ~= nil and damage ~= nil then
        if attacker:HasTag("rb_damage") or self.inst:HasTag("rb_damage2") then
            damage=damage*math.random(200)*0.01--伤害在0%-200%随机
        elseif attacker:HasTag("rb_strongman") then
            damage=damage*1.5--伤害*1.5
        elseif attacker:HasTag("rb_weakman") then
            damage=damage*0.66--伤害*0.66
        end
    end
    return oldGetAttacked(self, attacker, damage,...)--执行伤害
    end
end)

----------强者无需地图----------------------
AddClassPostConstruct("widgets/controls", function(self)
	local oldShowMap = self.ShowMap
	function self:ShowMap(world_position)
		if self.owner ~= nil and self.owner:HasTag("rb_nomap")  then--特殊标签无法打开地图
			return
		end
		return oldShowMap(self,world_position)
	end
	local oldToggleMap = self.ToggleMap
	function self:ToggleMap()
		if self.owner ~= nil and self.owner:HasTag("rb_nomap") and self.owner.HUD ~= nil and not self.owner.HUD:IsMapScreenOpen() then
			return
		end
		return oldToggleMap(self)
	end
end)

---------------每日惊喜：状态类效果统一持续一个游戏日（约480秒/8分钟）----------------
-- 用 key 管理每个状态各自的定时器，重复抽到同一效果时先取消旧计时，避免旧计时误删新效果
local DAILY_BUFF_DURATION = 480

local function CancelDailyBuffTask(inst, key)
    if inst.rb_daily_buff_tasks and inst.rb_daily_buff_tasks[key] then
        inst.rb_daily_buff_tasks[key]:Cancel()
        inst.rb_daily_buff_tasks[key] = nil
    end
end

local function AddDailyTagBuff(inst, key, tag)
    inst:AddTag(tag)
    CancelDailyBuffTask(inst, key)
    inst.rb_daily_buff_tasks = inst.rb_daily_buff_tasks or {}
    inst.rb_daily_buff_tasks[key] = inst:DoTaskInTime(DAILY_BUFF_DURATION, function()
        if inst:IsValid() then
            inst:RemoveTag(tag)
        end
        inst.rb_daily_buff_tasks[key] = nil
    end)
end

local function AddDailySpeedBuff(inst, key, mult)
    if inst.components.health and not inst.components.health:IsDead() and inst.components.locomotor then
        inst.components.locomotor:SetExternalSpeedMultiplier(inst, "speed_gift", mult)
        CancelDailyBuffTask(inst, key)
        inst.rb_daily_buff_tasks = inst.rb_daily_buff_tasks or {}
        inst.rb_daily_buff_tasks[key] = inst:DoTaskInTime(DAILY_BUFF_DURATION, function()
            if inst:IsValid() and inst.components.locomotor then
                inst.components.locomotor:RemoveExternalSpeedMultiplier(inst, "speed_gift")
            end
            inst.rb_daily_buff_tasks[key] = nil
        end)
    end
end

-- 跨天兜底清理：取消所有状态定时器并还原所有状态（防止定时器因断线/重载丢失而残留）
local DAILY_BUFF_TAGS = {"rb_datashowbug", "rb_nomap", "rb_damage", "rb_damage2", "rb_strongman", "rb_weakman", "rb_warrior_god"}
local function ClearAllDailyBuffs(inst)
    if inst.rb_daily_buff_tasks then
        for key, task in pairs(inst.rb_daily_buff_tasks) do
            if task then task:Cancel() end
        end
        inst.rb_daily_buff_tasks = {}
    end
    for _, tag in ipairs(DAILY_BUFF_TAGS) do
        if inst:HasTag(tag) then inst:RemoveTag(tag) end
    end
    if inst.components.locomotor then
        inst.components.locomotor:RemoveExternalSpeedMultiplier(inst, "speed_gift")
    end
    if inst.components.health and inst.rb_immortal_original_minhealth ~= nil then
        inst.components.health:SetMinHealth(inst.rb_immortal_original_minhealth)
        inst.rb_immortal_original_minhealth = nil
    end
end
----------------传送相关函数-----------------

local function getrandomposition(caster)

		local centers = {}
		for i, node in ipairs(TheWorld.topology.nodes) do
			if TheWorld.Map:IsPassableAtPoint(node.x, 0, node.y) and node.type ~= NODE_TYPE.SeparatedRoom then
				table.insert(centers, {x = node.x, z = node.y})
			end
		end
		if #centers > 0 then
			local pos = centers[math.random(#centers)]
			return Point(pos.x, 0, pos.z)
		else
			return caster:GetPosition()
		end

end

local function teleport_end(teleportee, locpos)


    if teleportee.components.inventory ~= nil and teleportee.components.inventory:IsHeavyLifting() then
        teleportee.components.inventory:DropItem(
            teleportee.components.inventory:Unequip(EQUIPSLOTS.BODY),
            true,
            true
        )
    end

    --#v2c hacky way to prevent lightning from igniting us
    local preventburning = teleportee.components.burnable ~= nil and not teleportee.components.burnable.burning
    if preventburning then
        teleportee.components.burnable.burning = true
    end
    TheWorld:PushEvent("ms_sendlightningstrike", locpos)
    if preventburning then
        teleportee.components.burnable.burning = false
    end

    if teleportee:HasTag("player") then
        teleportee.sg.statemem.teleport_task = nil
        teleportee.sg:GoToState(teleportee:HasTag("playerghost") and "appear" or "wakeup")
        teleportee.SoundEmitter:PlaySound( "dontstarve/common/staffteleport")
    else
        teleportee:Show()
        if teleportee.DynamicShadow ~= nil then
            teleportee.DynamicShadow:Enable(true)
        end
        if teleportee.components.health ~= nil then
            teleportee.components.health:SetInvincible(false)
        end
        teleportee:PushEvent("teleported")
    end
end

local function teleport_continue(teleportee, locpos)
    if teleportee.Physics ~= nil then
        teleportee.Physics:Teleport(locpos.x, 0, locpos.z)
    else
        teleportee.Transform:SetPosition(locpos.x, 0, locpos.z)
    end

    if teleportee:HasTag("player") then
        teleportee:SnapCamera()
        teleportee:ScreenFade(true, 1)
        teleportee.sg.statemem.teleport_task = teleportee:DoTaskInTime(1, teleport_end, locpos)
    else
        teleport_end(teleportee, locpos)
    end
end

local function teleport_start(teleportee)
    local ground = TheWorld


    local locpos = getrandomposition(teleportee)


    if teleportee.components.locomotor ~= nil then
        teleportee.components.locomotor:StopMoving()
    end




    if ground:HasTag("cave") then
        -- There's a roof over your head, magic lightning can't strike!
        ground:PushEvent("ms_miniquake", { rad = 3, num = 5, duration = 1.5, target = teleportee })
        return
    end

    local isplayer = teleportee:HasTag("player")
    if isplayer then
        teleportee.sg:GoToState("forcetele")
    else
        if teleportee.components.health ~= nil then
            teleportee.components.health:SetInvincible(true)
        end
        if teleportee.DynamicShadow ~= nil then
            teleportee.DynamicShadow:Enable(false)
        end
        teleportee:Hide()
    end

    --#v2c hacky way to prevent lightning from igniting us
    local preventburning = teleportee.components.burnable ~= nil and not teleportee.components.burnable.burning
    if preventburning then
        teleportee.components.burnable.burning = true
    end
    ground:PushEvent("ms_sendlightningstrike", teleportee:GetPosition())
    if preventburning then
        teleportee.components.burnable.burning = false
    end


    ground:PushEvent("ms_deltamoisture", TUNING.TELESTAFF_MOISTURE)

    if isplayer then
        teleportee.sg.statemem.teleport_task = teleportee:DoTaskInTime(3, teleport_continue,locpos)
    else
        teleport_continue(teleportee,locpos)
    end
end

-- 礼物打包复用公共工具
local function spawnGift(inst,giftloot)
	return RBUtil.SpawnGift(inst, giftloot)
end

local function spawnattacker(inst, prefab, py)
    py = py or 10
    local pos = GLOBAL.Vector3(inst.Transform:GetWorldPosition())
    local attacker = SpawnPrefab(prefab)
    if attacker == nil then
        return nil
    end
    -- 附近找可站立/可停靠的落点，避免生成到海里或不可通行处后消失；找不到就落在玩家脚下
    local offset = FindWalkableOffset(pos, math.random() * 2 * PI, math.random() * py, 12, false, false, nil, false, true)
    if offset ~= nil then
        attacker.Transform:SetPosition(pos.x + offset.x, pos.y + offset.y, pos.z + offset.z)
    else
        attacker.Transform:SetPosition(pos.x, pos.y, pos.z)
    end
    return attacker
end

-- 实现幸运时刻的双倍产出效果
AddComponentPostInit("pickable", function(self)
    local old_Pick = self.Pick
    function self:Pick(picker, ...)
        local result = old_Pick(self, picker, ...)
        if picker and picker:HasTag("rb_lucky_time") and result then
            -- 直接生成额外资源，而不是再次调用Pick
            local product = self.product
            if product then
                local loot = SpawnPrefab(product)
                if loot then
                    if loot.components.stackable and self.numtoharvest > 1 then
                        loot.components.stackable.stacksize = self.numtoharvest
                    end
                    if picker.components.inventory then
                        picker.components.inventory:GiveItem(loot)
                    else
                        loot.Transform:SetPosition(self.inst.Transform:GetWorldPosition())
                    end
                end
            end
        end
        return result
    end
end)


-- 实现武神效果（击杀回血回精神）
AddComponentPostInit("combat", function(self)
    local old_onkilledbyother = self.onkilledbyother
    function self.onkilledbyother(inst, attacker)
        if old_onkilledbyother then
            old_onkilledbyother(inst, attacker)
        end
        -- print("onkilledbyother triggered,", attacker ~= nil and attacker.prefab or "nil",
        --      ",rb_warrior_god:", attacker ~= nil and attacker:HasTag("rb_warrior_god") or "not rb_warrior_god") -- 调试输出
        if attacker and attacker:HasTag("rb_warrior_god") then
            -- 击杀怪物后回血回精神
            if attacker.components.health then
                attacker.components.health:DoDelta(5)
            end
            if attacker.components.sanity then
                attacker.components.sanity:DoDelta(5)
            end
        end
        return result
    end
end)

-- 吞噬者背包升级礼物：共用公共抽取（未吞噬或max未满，有max的给 max-cur 个）
local function devourer_pack(inst)
    local pick = RBUtil.PickDevourerUpgrade(inst)
    RBUtil.SpawnGift(inst, {[pick.prefab] = pick.count})
end

-- 寒冰之牢清理：取消本轮所有任务；存活到期恢复状态，死亡/变鬼只恢复饥饿与控制权(无敌和解冻交给官方死亡流程)
local function StopIcePrison(inst, restore)
    if inst.freezabletask2 ~= nil then
        inst.freezabletask2:Cancel()
        inst.freezabletask2 = nil
    end
    if inst.iceprison_entertask ~= nil then
        inst.iceprison_entertask:Cancel()
        inst.iceprison_entertask = nil
    end
    if inst.iceprison_endtask ~= nil then
        inst.iceprison_endtask:Cancel()
        inst.iceprison_endtask = nil
    end
    local was_active = inst.iceprison_active
    inst.iceprison_active = nil
    if not was_active or not inst:IsValid() then
        return
    end
    if inst.components.hunger ~= nil then
        inst.components.hunger:Resume()
    end
    if inst.components.playercontroller ~= nil then
        inst.components.playercontroller:Enable(true)
    end
    if not restore then
        return
    end
    if inst:HasTag("playerghost") or inst.components.health == nil or inst.components.health:IsDead() then
        return
    end
    if inst.components.locomotor ~= nil then
        inst.components.locomotor:Stop()
    end
    if inst.components.health ~= nil then
        inst.components.health:SetInvincible(false)
    end
    if inst.components.freezable ~= nil then
        inst.components.freezable:AddColdness(-99999)
        if inst.components.freezable:IsFrozen() then
            inst.components.freezable:Unfreeze()
        end
    end
end

-- 每日惊喜限次通用记录：player.rb_daily_once[key] = { count = n, picks = { [选项] = true } }
-- 兼容旧版布尔值 true(表示已触发1次)；随玩家存档持久化，地上/地下共用
local function GetDailyEventState(player, key)
    player.rb_daily_once = player.rb_daily_once or {}
    local state = player.rb_daily_once[key]
    if state == nil then
        state = { count = 0 }
        player.rb_daily_once[key] = state
    elseif state == true then
        state = { count = 1 }
        player.rb_daily_once[key] = state
    elseif state.count == nil then
        state.count = 1
        player.rb_daily_once[key] = state
    end
    return state
end

-- 限次事件用 gift.once 作 key、gift.limit 作次数(默认1)；无 once 则不限次
local function GetDailyEventLimit(gift)
    if gift.once == nil then
        return nil
    end
    return gift.limit or 1
end

local function CanPlayerTriggerDailyEvent(player, gift)
    local limit = GetDailyEventLimit(gift)
    if limit == nil then
        return true
    end
    return GetDailyEventState(player, gift.once).count < limit
end

local function CanAnyPlayerTriggerDailyEvent(gift)
    if GetDailyEventLimit(gift) == nil then
        return true
    end
    if #AllPlayers == 0 then
        return false
    end
    for _, p in ipairs(AllPlayers) do
        if CanPlayerTriggerDailyEvent(p, gift) then
            return true
        end
    end
    return false
end

local function MarkDailyEventTriggered(player, gift)
    if gift.once ~= nil then
        local state = GetDailyEventState(player, gift.once)
        state.count = state.count + 1
    end
end

-- 不重复选项抽取：排除该玩家已抽过的选项；若全部已抽过则退回全列表
local function PickDailyEventOption(player, key, options)
    local state = GetDailyEventState(player, key)
    state.picks = state.picks or {}
    local remaining = {}
    for _, opt in ipairs(options) do
        if not state.picks[opt] then
            table.insert(remaining, opt)
        end
    end
    if #remaining == 0 then
        remaining = options
    end
    local picked = remaining[math.random(#remaining)]
    state.picks[picked] = true
    return picked
end

-- 青蛙雨落点：官方 frog 从空中落下(与官方青蛙雨同款落法)
local function SpawnFallingFrogNear(player)
    if player == nil or not player:IsValid() or player:HasTag("playerghost") then
        return
    end
    if player.components.health ~= nil and player.components.health:IsDead() then
        return
    end
    local pos = Vector3(player.Transform:GetWorldPosition())
    local offset = FindWalkableOffset(pos, math.random() * 2 * PI, 2 + math.random() * 6, 12, false, false, nil, false, true)
    if offset == nil then
        return
    end
    local frog = SpawnPrefab("frog")
    if frog == nil then
        return
    end
    frog.persists = false
    if frog.sg ~= nil then
        frog.sg:GoToState("fall")
    end
    frog.Physics:Teleport(pos.x + offset.x, 35, pos.z + offset.z)
end

-- 通用事件列表（除了春夏秋冬之外的所有事件）
local common_gifts={

    {Announce=STRINGS.RB_DailySurprise.PigmanFollower,
    fn=function(inst)   
        if not inst:HasTag("monster") then
            local pigman = spawnattacker(inst, "pigman", 4)
            if pigman ~= nil and inst.components.leader then 
                inst.components.leader:AddFollower(pigman) 
            end
        end
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.BeargerSpawn,
    worldfn=function(inst)
        -- 随机在一个玩家附近生成熊大
        local player = AllPlayers[math.random(#AllPlayers)]
        local bearger =	spawnattacker(player, "bearger") 
        -- bearger.sg:GoToState("yawn")
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.MonkeyFamily,
    fn=function(inst)   
        local powder_monkey =	spawnattacker(inst,"powder_monkey") 
        if inst.components.inventory then 
            for i = 1,3 do
                inst.components.inventory:GiveItem(SpawnPrefab("cursed_monkey_token"))
            end
        end
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.PunchKnockback,
    fn=function(inst)   
        inst:PushEvent("knockback", {
            knocker = inst, -- 攻击者
            radius = 400, -- 击飞范围
            strengthmult = 2 -- 力量倍率
        })
    end,

    },
    {Announce=STRINGS.RB_DailySurprise.DataShowBug,
    fn=function(inst)   
        AddDailyTagBuff(inst, "datashowbug", "rb_datashowbug")
    end,
    },
    {Announce=STRINGS.RB_DailySurprise.Hunger,
    fn=function(inst)   
        if inst.components.hunger then inst.components.hunger:SetPercent(0.1)end
    end,
    },
    {Announce=STRINGS.RB_DailySurprise.Sanity,
    fn=function(inst)   
        if inst.components.sanity then inst.components.sanity:SetPercent(0.1)end
    end,
    },
    {Announce=STRINGS.RB_DailySurprise.RandomTeleport,
    worldfn=function(inst)
        local player = AllPlayers[math.random(#AllPlayers)]
        teleport_start(player)
    end,
    },
    {Announce=STRINGS.RB_DailySurprise.TurtleArmor,
    once = "turtle_armor",
    fn=function(inst) 
        local giftloot={armorsnurtleshell=1,slurtlehat=1}
        spawnGift(inst,giftloot)
    end,
    },
    {Announce=STRINGS.RB_DailySurprise.WeaponPack,
    once = "weapon_pack",
    fn=function(inst) 
        local giftloot={ruins_bat=1,nightsword=1,batbat=1}
        spawnGift(inst,giftloot)
    end,
    },
    {Announce=STRINGS.RB_DailySurprise.StandFightSet,
    once = "stand_fight_set",
    limit = 3,
    fn=function(inst)
        -- 每人3次，依次抽铥矿棒/铥矿头/铥矿甲，已抽过的不再抽
        local prefab = PickDailyEventOption(inst, "stand_fight_set", {"ruins_bat", "ruinshat", "armorruins"})
        spawnGift(inst, {[prefab] = 1})
    end,
    },
    {Announce=STRINGS.RB_DailySurprise.Mining,
    fn=function(inst)
        -- 家里有矿：各一组硝石、燧石、石头、金子（按官方堆叠上限：小物品40，金块默认20）
        local small = TUNING.STACK_SIZE_SMALLITEM or 40
        local medium = TUNING.STACK_SIZE_MEDITEM or 20
        local giftloot = {nitre = small, flint = small, rocks = small, goldnugget = medium}
        spawnGift(inst, giftloot)
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.EnlightenmentCrown,
    once = "enlightenment_crown",
    fn=function(inst) 
        local giftloot={alterguardianhat=1}
        spawnGift(inst,giftloot)
    end,
    },
    {Announce=STRINGS.RB_DailySurprise.StarMoonMyth,
    once = "star_moon_myth",
    fn=function(inst)
        -- 星月神话：唤星者法杖 + 唤月法杖
        local giftloot={yellowstaff=1,opalstaff=1}
        spawnGift(inst,giftloot)
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.CelestialFinale,
    once = "celestial_finale",
    fn=function(inst)
        -- 天体终章：天体珠宝 ×5
        spawnGift(inst, {lunar_seed = 5})
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.ShadowFinale,
    once = "shadow_finale",
    fn=function(inst)
        -- 暗影终章：女王火炬 + 国王魔杖
        spawnGift(inst, {queen_torch = 1, king_cane = 1})
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.FrogRain,
    worldfn=function(inst)
        -- 青蛙雨：持续半天(240秒)自动停，每5秒给每名在线玩家附近落一只青蛙
        local elapsed = 0
        local task
        task = inst:DoPeriodicTask(5, function()
            elapsed = elapsed + 5
            if elapsed >= 240 then
                if task ~= nil then
                    task:Cancel()
                    task = nil
                end
                return
            end
            for _, p in ipairs(AllPlayers) do
                SpawnFallingFrogNear(p)
            end
        end)
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.GemTycoon,
    once = "gem_tycoon",
    limit = 7,
    fn=function(inst)
        -- 宝石大亨：7种宝石各一次，不重复
        local gem = PickDailyEventOption(inst, "gem_tycoon",
            {"redgem", "bluegem", "purplegem", "orangegem", "yellowgem", "greengem", "opalpreciousgem"})
        spawnGift(inst, {[gem] = TUNING.STACK_SIZE_SMALLITEM or 40})
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.TentacleMonster,
    fn=function(inst)
        spawnattacker(inst, "tentacle", 5)
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.Lullaby,
    fn=function(inst)
        -- 摇篮曲：仿官方熊獾哈欠，打哈欠后被睡意击倒(骑乘时坐骑也困)
        if inst.components.health ~= nil and not inst.components.health:IsDead() then
            local sleep_time = TUNING.BEARGER_YAWN_SLEEPTIME or 10
            local mount = inst.components.rider ~= nil and inst.components.rider:GetMount() or nil
            if mount ~= nil then
                mount:PushEvent("ridersleep", { sleepiness = 7, sleeptime = sleep_time })
            end
            inst:PushEvent("yawn", {
                grogginess = 4,
                knockoutduration = sleep_time,
            })
        end
    end,
    },
    {Announce=STRINGS.RB_DailySurprise.MeteorShower,
    fn=function(inst)   
    local easing = require("easing")
                local num_meteor = math.random(10, 30)
                inst:StartThread(function()
                    for k = 0, num_meteor-1 do
                        -- 实时获取玩家位置
                        local px,py,pz= inst.Transform:GetWorldPosition()
                        local theta = math.random() * 2 * PI
                        local radius = easing.outSine(math.random(), math.random() * 5, 5, 1)
                        local fan_offset = FindValidPositionByFan(theta, radius, 30,
                            function(offset)
                                return TheWorld.Map:IsPassableAtPoint(px + offset.x, py + offset.y, pz + offset.z)
                            end)
                        local met = SpawnPrefab("shadowmeteor")
                        met.Transform:SetPosition(px + fan_offset.x, py + fan_offset.y, pz + fan_offset.z)
                        Sleep(.3 + math.random() * .2)
                    end
                end)
    end,
    },
    -- {Announce=STRINGS.RB_DailySurprise.NoSurprise,
    -- fn=function(inst)   

    -- end,
    -- },
    {Announce=STRINGS.RB_DailySurprise.FlashTime,
    fn=function(inst)   
            AddDailySpeedBuff(inst, "speed", 2.0) -- +100% 速度，持续一天
    end,
    },
    {Announce=STRINGS.RB_DailySurprise.TurtleTime,
    fn=function(inst)   
            AddDailySpeedBuff(inst, "speed", 0.66)
    end,
    },
    {Announce=STRINGS.RB_DailySurprise.NoMap,
    fn=function(inst)   
            AddDailyTagBuff(inst, "nomap", "rb_nomap")
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.Rain,
    worldfn=function(inst)   
        TheWorld:PushEvent('ms_forceprecipitation', true)
    end,
    },

    -- {Announce=STRINGS.RB_DailySurprise.Resurrection,
    -- fn=function(inst)   
    -- 		if  inst:HasTag("playerghost") then  
    -- 			inst:PushEvent("respawnfromghost")
    -- 		end
    -- end,
    -- },

    {Announce=STRINGS.RB_DailySurprise.IcePrison,
    fn=function(inst)
        -- 只对活着的玩家生效
        if not (inst.components.health and not inst.components.health:IsDead()) then
            return
        end
        -- 重复触发时先清掉上一轮任务与恢复状态
        StopIcePrison(inst, true)
        inst.iceprison_active = true

        inst.iceprison_entertask = inst:DoTaskInTime(0.1, function(inst)
            inst.iceprison_entertask = nil
            if not inst.iceprison_active or not inst:IsValid() or inst:HasTag("playerghost")
                or inst.components.health == nil or inst.components.health:IsDead() then
                return
            end
            if inst.components.locomotor then inst.components.locomotor:Stop() end
            if inst.components.playercontroller then inst.components.playercontroller:Enable(false) end
            if inst.components.health then inst.components.health:SetInvincible(true) end
            if inst.components.hunger then inst.components.hunger:Pause() end
        end)

        inst.freezabletask2 = inst:DoPeriodicTask(0.01, function(inst)
            -- 任务内判断玩家死亡/变鬼：直接结束并取消全部任务，避免复活后旧任务继续加冷触发 freeze 事件导致状态机崩溃
            if not inst.iceprison_active or not inst:IsValid() or inst:HasTag("playerghost")
                or inst.components.health == nil or inst.components.health:IsDead() then
                if inst.iceprison_active then
                    StopIcePrison(inst, false)
                end
                return
            end
            if inst.components.freezable then
                inst.components.freezable:AddColdness(99999)
            end
        end)
        local random_duration = math.random(60, 120) -- 冰牢持续时间，随机60到120秒
        inst.iceprison_endtask = inst:DoTaskInTime(random_duration, function(inst)
            inst.iceprison_endtask = nil
            StopIcePrison(inst, true)
        end)
    end,
    },
    {Announce=STRINGS.RB_DailySurprise.FullMoon,
    worldfn=function(inst)   
        TheWorld:PushEvent("ms_setclocksegs", {day = 0, dusk = 0, night = 16})
        TheWorld:PushEvent("ms_setmoonphase", {moonphase = "full", iswaxing = true})
        TheWorld:PushEvent("ms_setmoonphasestyle", {style = "default"})
        TheWorld:PushEvent("ms_lockmoonphase", {lock = false})
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.LoveKitchen,
    once = "love_kitchen",
    fn=function(inst) 
        local giftloot={cookpot=1}
        spawnGift(inst,giftloot)
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.GoldRain,
    fn=function(inst)
        local x, y, z = inst.Transform:GetWorldPosition()
        inst:StartThread(function()
            for i = 1, 40 do
                local gold = SpawnPrefab("goldnugget")
                gold.Transform:SetPosition(x + math.random() * 8 - 4, y + 10, z + math.random() * 8 - 4)
                Sleep(0.1)
            end
        end)
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.Poop,
    fn=function(inst)
        if inst.components.inventory then
            for i = 1, 10 do
                inst.components.inventory:GiveItem(SpawnPrefab("poop"))
            end
        end
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.RabbitAttack,
    fn=function(inst)
        for i = 1, 3 do
            spawnattacker(inst, "rabbit")
        end
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.AllHeal,
    worldfn=function(inst)
        for i, v in ipairs(AllPlayers) do
            if v.components.health and not v.components.health:IsDead() then
                v.components.health:SetPercent(1)
            end
        end
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.AllSanity,
    worldfn=function(inst)
        for i, v in ipairs(AllPlayers) do
            if v.components.health and not v.components.health:IsDead() and v.components.sanity then
                v.components.sanity:SetPercent(1)
            end
        end
    end,
    },


    {Announce=STRINGS.RB_DailySurprise.AllHunger,
    worldfn=function(inst)
        for i, v in ipairs(AllPlayers) do
            if v.components.health and not v.components.health:IsDead() and v.components.hunger then
                v.components.hunger:SetPercent(1)
            end
        end
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.AllTeleport,
    worldfn=function(inst)
        for i, v in ipairs(AllPlayers) do
            teleport_start(v)
        end
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.CarrotRain,
    fn=function(inst)
        for i = 1, 20 do
            inst:DoTaskInTime(i * 0.1, function()
                local x, y, z = inst.Transform:GetWorldPosition()
                local dx = math.random(-5, 5)
                local dz = math.random(-5, 5)
                local carrot = SpawnPrefab("carrot")
                if carrot then
                    carrot.Transform:SetPosition(x + dx, y + 15, z + dz)
                end
            end)
        end
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.MushroomParadise,
    fn=function(inst)
        local x, y, z = inst.Transform:GetWorldPosition()
        local mushrooms = {"red_mushroom", "green_mushroom", "blue_mushroom"}
        -- 随机选择一种蘑菇
        local selected_mushroom = mushrooms[math.random(#mushrooms)]
        local radius = 5 -- 生成半径
        
        -- 生成10个选中的蘑菇
        for j = 1, 10 do
            local angle = math.random() * 2 * math.pi
            local spawn_x = x + radius * math.cos(angle)
            local spawn_z = z + radius * math.sin(angle)
            -- 检查位置是否可放置
            if TheWorld.Map:IsPassableAtPoint(spawn_x, 0, spawn_z) then
                local mush = SpawnPrefab(selected_mushroom)
                if mush then
                    mush.Transform:SetPosition(spawn_x, 0, spawn_z)
                end
            end
        end
    end,
    },
    
    

    {Announce=STRINGS.RB_DailySurprise.RandomDamage,
    fn=function(inst)   
            AddDailyTagBuff(inst, "damage", "rb_damage")
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.RandomDamage2,
    fn=function(inst)   
        AddDailyTagBuff(inst, "damage2", "rb_damage2")
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.BigHeal,
    worldfn=function(inst)
        
        for i, v in ipairs(AllPlayers) do
            if v.components.health and not v.components.health:IsDead() then
                v.components.health:SetPercent(1)
                if v.components.hunger then
                    v.components.hunger:SetPercent(1)
                end
                if v.components.sanity then
                    v.components.sanity:SetPercent(1)
                end
            end
        end
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.SmallHeal,
    worldfn=function(inst)
        
        for i, v in ipairs(AllPlayers) do
            if v.components.health and not v.components.health:IsDead() then
                local current_health = v.components.health:GetPercent()
                if current_health < 0.75 then
                    v.components.health:SetPercent(0.75)
                end
                if v.components.hunger then
                    local current_hunger = v.components.hunger:GetPercent()
                    if current_hunger < 0.75 then
                        v.components.hunger:SetPercent(0.75)
                    end
                end
                if v.components.sanity then
                    local current_sanity = v.components.sanity:GetPercent()
                    if current_sanity < 0.75 then
                        v.components.sanity:SetPercent(0.75)
                    end
                end
            end
        end 
            
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.HoundPursuit,
    fn=function(inst)
        local hound_count = math.random(1, 2)
        for i = 1, hound_count do
            spawnattacker(inst, "hound")
        end
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.BeeWrath,
    fn=function(inst)
        local bee_count = math.random(1, 3)
        for i = 1, bee_count do
            spawnattacker(inst, "killerbee")
        end
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.GhostHaunt,
    fn=function(inst)
        local ghost_count = math.random(1, 2)
        for i = 1, ghost_count do
            spawnattacker(inst, "ghost")
        end
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.BunnyBaby,
    fn=function(inst)
        spawnattacker(inst, "bunnyman")
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.Merm,
    fn=function(inst)
        spawnattacker(inst, "merm")
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.ToolDurability,
    fn=function(inst) 
        -- 回满玩家物品栏和背包中工具的耐久
        if inst.components.inventory then
            -- 检查物品栏
            for k, v in pairs(inst.components.inventory.itemslots) do
                if v and v.components.finiteuses then
                    v.components.finiteuses:SetPercent(1)
                end
                if v and v.components.fueled then
                    v.components.fueled:SetPercent(1)
                end
            end
            -- 检查装备栏
            for k, v in pairs(inst.components.inventory.equipslots) do
                if v and v.components.finiteuses then
                    v.components.finiteuses:SetPercent(1)
                end
                if v and v.components.fueled then
                    v.components.fueled:SetPercent(1)
                end
                -- 检查背包
                if v.components.container then
                    for j, m in pairs(v.components.container.slots) do
                        if m and m.components.finiteuses then
                            m.components.finiteuses:SetPercent(1)
                        end
                        if m and m.components.fueled then
                            m.components.fueled:SetPercent(1)
                        end
                    end
                end
            end
        end
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.TemperatureFluctuation,
    fn=function(inst) 
        if inst.components.temperature then
            local new_temp = math.random(0, 70)
            inst.components.temperature:SetTemperature(new_temp)
        end
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.Strongman,
    fn=function(inst) 
        AddDailyTagBuff(inst, "strongman", "rb_strongman")
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.Weakman,
    fn=function(inst) 
        AddDailyTagBuff(inst, "weakman", "rb_weakman")
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.RagingKlaus,
    fn=function(inst) 
        -- 召唤克劳斯
        local klaus = spawnattacker(inst, "klaus")
        -- 设置为狂暴状态
        if klaus then
            -- 立即解放他，使其无法复活
            klaus:Unchain(true)
            -- 狂暴状态，免伤增加
            klaus:PushEvent("ms_setrage", true)
            
            -- 设置血量为1%到10%随机
            if klaus.components.health then
                local max_health = klaus.components.health.maxhealth
                local new_health = math.min(333, max_health) -- 固定 333 血
                klaus.components.health:SetCurrentHealth(new_health)
                klaus.components.health:ForceUpdateHUD(true)
                -- 禁止回血：停掉官方非战斗回血并屏蔽 StartRegen
                klaus.components.health:StopRegen()
                klaus.components.health.StartRegen = function() end
                -- 兜底：其他mod若另行回血，每秒压回上限，防止血量涨到上限
                klaus:DoPeriodicTask(1, function()
                    if klaus:IsValid() and not klaus.components.health:IsDead()
                        and klaus.components.health.currenthealth > new_health then
                        klaus.components.health:SetCurrentHealth(new_health)
                    end
                end)
            end
            -- 确保死后掉落坎普斯背包
            local old_OnKilled = klaus.components.combat.onkilledbyother
            klaus.components.combat.onkilledbyother = function(klaus, attacker) 
                if old_OnKilled then
                    old_OnKilled(klaus, attacker)
                end
                -- 生成坎普斯背包
                local x, y, z = klaus.Transform:GetWorldPosition()
                local krampus_sack = SpawnPrefab("krampus_sack")
                if krampus_sack then
                    krampus_sack.Transform:SetPosition(x, y, z)
                end
            end
        end
    end,
    },
    
    {Announce=STRINGS.RB_DailySurprise.KrampusVisit,
    worldfn=function(inst) 
        -- 随机锁定一名玩家，用官方 ms_forcenaughtiness 召唤坎普斯并设置敌意目标
        if #AllPlayers > 0 and TheWorld.components.kramped ~= nil then
            local target_player = AllPlayers[math.random(#AllPlayers)]
            TheWorld:PushEvent("ms_forcenaughtiness", { player = target_player, numspawns = 1 })
        end
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.ShadowBeakAttack,
    fn=function(inst) 
        -- 生成一个nightmarebeak攻击玩家
        spawnattacker(inst, "nightmarebeak")
    end,
    },
    
    {Announce=STRINGS.RB_DailySurprise.ShadowThree,
    worldfn=function(inst) 
        -- 在三个暗影生物中随机选择一个生成
        local shadow_creatures = {"shadow_knight", "shadow_bishop", "shadow_rook"}
        local selected_creature = shadow_creatures[math.random(#shadow_creatures)]
        
        -- 随机选择一个玩家
        local target_player = AllPlayers[math.random(#AllPlayers)]
        -- 在玩家附近生成
        spawnattacker(target_player, selected_creature)
    end,
    },
    
    {Announce=STRINGS.RB_DailySurprise.DeerclopsAlone,
    worldfn=function(inst) 
        -- 随机选择一个玩家生成deerclops
        local target_player = AllPlayers[math.random(#AllPlayers)]
        -- 在玩家附近生成
        spawnattacker(target_player, "deerclops")
    end,
    },
    
    {Announce=STRINGS.RB_DailySurprise.ClockworkTurning,
    fn=function(inst) 
        -- 在三个发条生物中随机选择一个生成
        local clockwork_creatures = {"knight", "rook", "bishop"}
        local selected_creature = clockwork_creatures[math.random(#clockwork_creatures)]
        -- 在玩家附近生成
        spawnattacker(inst, selected_creature)
    end,
    },
    
    {Announce=STRINGS.RB_DailySurprise.EatTheRainbow,
    fn=function(inst) 
        -- 生成10个jellybean
        local giftloot = {jellybean = 10}
        spawnGift(inst, giftloot)
    end,
    },
    
    {Announce=STRINGS.RB_DailySurprise.FoodHeaven,
    fn=function(inst) 
        -- 普通料理列表
        local regular_dishes = {
            "baconeggs", "bananajuice", "bananapop", "barnaclepita", "barnaclestuffedfishhead",
            "barnaclesushi", "barnaclinguine", "bonestew", "bunnystew", "butterflymuffin",
            "californiaroll", "ceviche", "dragonpie", "figatoni", "figkabab",
            "fishsticks", "fishtacos", "flowersalad", "frogglebunwich", "frognewton",
            "frozenbananadaiquiri", "fruitmedley", "guacamole", "honeyham", "honeynuggets",
            "hotchili", "icecream", "jammypreserves", "justeggs", "kabobs",
            "koalefig_trunk", "leafloaf", "leafymeatburger", "leafymeatsouffle", "lobsterbisque",
            "lobsterdinner", "mandrakesoup", "mashedpotatoes", "meatballs", "meatysalad",
            "monsterlasagna", "pepperpopper", "perogies", "potatotornado", "pumpkincookie",
            "ratatouille", "salsa", "seafoodgumbo", "shroombait", "shroomcake",
            "stuffedeggplant", "surfnturf", "taffy", "talleggs", "turkeydinner",
            "unagi", "veggieomlet", "vegstinger", "waffles", "asparagussoup",
            "watermelonicle", "trailmix"
        }
        
        -- 随机选择三种料理
        local selected_dishes = {}
        for i = 1, 3 do
            local random_index = math.random(#regular_dishes)
            table.insert(selected_dishes, regular_dishes[random_index])
            -- 从列表中移除已选择的料理，避免重复
            table.remove(regular_dishes, random_index)
        end
        
        -- 生成料理
        local giftloot = {}
        for _, dish in ipairs(selected_dishes) do
            giftloot[dish] = math.random(3, 6)
        end
        
        spawnGift(inst, giftloot)
    end,
    },
    
    {Announce=STRINGS.RB_DailySurprise.FoodGod,
    fn=function(inst) 
        -- 大厨料理列表
        local chef_dishes = {
            "frogfishbowl", "voltgoatjelly", "dragonchilisalad", "gazpacho", "glowberrymousse",
            "moqueca", "bonesoup", "monstertartare", "potatosouffle", "freshfruitcrepes", "nightmarepie"
        }
        
        -- 随机选择三种料理
        local selected_dishes = {}
        for i = 1, 3 do
            local random_index = math.random(#chef_dishes)
            table.insert(selected_dishes, chef_dishes[random_index])
            -- 从列表中移除已选择的料理，避免重复
            table.remove(chef_dishes, random_index)
        end
        
        -- 生成料理
        local giftloot = {}
        for _, dish in ipairs(selected_dishes) do
            giftloot[dish] = math.random(3, 6)
        end
        
        spawnGift(inst, giftloot)
    end,
    },
    
    {Announce=STRINGS.RB_DailySurprise.MysteryBox,
    worldfn=function(inst) 
        local target_player = AllPlayers[math.random(#AllPlayers)]
        local x, y, z = target_player.Transform:GetWorldPosition()
        
        -- 随机生成10-30个风滚草
        local tumbleweed_count = math.random(10, 30)
        
        for i = 1, tumbleweed_count do
            -- 在玩家附近随机位置生成风滚草
            local offset_x = math.random(-20, 20)
            local offset_z = math.random(-20, 20)
            local tumbleweed_pos = Vector3(x + offset_x, 0, z + offset_z)
            
            -- 检查位置是否可放置
            if TheWorld.Map:IsPassableAtPoint(tumbleweed_pos.x, 0, tumbleweed_pos.z) then
                local tumbleweed = SpawnPrefab("tumbleweed")
                if tumbleweed then
                    tumbleweed.Transform:SetPosition(tumbleweed_pos.x, 0, tumbleweed_pos.z)
                end
            end
        end
    end,
    },
    
    {Announce=STRINGS.RB_DailySurprise.TopADC,
    worldfn=function(inst) 
        local target_player = AllPlayers[math.random(#AllPlayers)]
        -- 在玩家附近生成海象
        spawnattacker(target_player, "walrus")
    end,
    },

    
    {Announce=STRINGS.RB_DailySurprise.TreeWrath,
    worldfn=function(inst) 
        local target_player = AllPlayers[math.random(#AllPlayers)]
        -- 在玩家附近生成
        spawnattacker(target_player, "leif_sparse")
    end,
    },
    
    {Announce=STRINGS.RB_DailySurprise.IceAndFire,
    worldfn=function(inst) 
        local target_player = AllPlayers[math.random(#AllPlayers)]
        -- 生成冰猎犬、火猎犬、恐怖猎犬各一个
        spawnattacker(target_player, "icehound")
        spawnattacker(target_player, "firehound")
        spawnattacker(target_player, "mutatedhound")
    end,
    },
    


    {Announce=STRINGS.RB_DailySurprise.WarriorGod,
    fn=function(inst)
        AddDailyTagBuff(inst, "warrior_god", "rb_warrior_god")
    end,
    },

    {Announce=STRINGS.RB_DailySurprise.Immortal,
    fn=function(inst) 
        if inst.components.health and inst.components.health.SetMinHealth then
            -- 只在首次记录原始最小生命值，避免重复获得时把增益值当成原始值
            if inst.rb_immortal_original_minhealth == nil then
                inst.rb_immortal_original_minhealth = inst.components.health.minhealth or 0
            end
            local original_min_health = inst.rb_immortal_original_minhealth
            inst.components.health:SetMinHealth(1)
            CancelDailyBuffTask(inst, "immortal")
            inst.rb_daily_buff_tasks = inst.rb_daily_buff_tasks or {}
            inst.rb_daily_buff_tasks["immortal"] = inst:DoTaskInTime(DAILY_BUFF_DURATION, function()
                if inst:IsValid() and inst.components.health then
                    inst.components.health:SetMinHealth(original_min_health)
                end
                inst.rb_daily_buff_tasks["immortal"] = nil
                inst.rb_immortal_original_minhealth = nil
            end)
        end
    end,
    },

}

local devourer_gift = 
{
    Announce=STRINGS.RB_DailySurprise.DevourerPack,
    fn=function(inst)
        devourer_pack(inst)
    end,
}

-- 地上世界事件列表（通用事件 + 春夏秋冬事件）
local forest_gifts = {
    {
        Announce=STRINGS.RB_DailySurprise.SpringSeason,
        worldfn=function(inst)   
            TheWorld:PushEvent("ms_setseason","spring")
            -- 春天下雨
            -- TheWorld:PushEvent("ms_forceprecipitation",true)
        end,
    },
    {
        Announce=STRINGS.RB_DailySurprise.SummerSeason,
        worldfn=function(inst)   
            TheWorld:PushEvent("ms_setseason","summer")
        end,
    },
    {
        Announce=STRINGS.RB_DailySurprise.AutumnSeason,
        worldfn=function(inst)   
            TheWorld:PushEvent("ms_setseason","autumn")
        end,
    },
    {
        Announce=STRINGS.RB_DailySurprise.WinterSeason,
        worldfn=function(inst)   
            TheWorld:PushEvent("ms_setseason","winter")
        end,
    },
    {
        Announce=STRINGS.RB_DailySurprise.ThunderLightning,
        worldfn=function(inst) 
            -- 随机选择一个玩家
            local target_player = AllPlayers[math.random(#AllPlayers)]
            
            -- 随机次数闪电
            local lightning_count = math.random(10, 30)
            local delay = 0
            
            for i = 1, lightning_count do
                target_player:DoTaskInTime(delay, function()
                    -- 实时获取玩家位置
                    local x, y, z = target_player.Transform:GetWorldPosition()
                    -- 在玩家附近随机位置生成闪电
                    local offset_x = math.random(-5, 5)
                    local offset_z = math.random(-5, 5)
                    local lightning_pos = Vector3(x + offset_x, 0, z + offset_z)
                    TheWorld:PushEvent("ms_sendlightningstrike", lightning_pos)
                end)
                delay = delay + 1.5
            end
        end,
    },
}

-- 复制通用事件到地上世界列表
for i, gift in ipairs(common_gifts) do
    table.insert(forest_gifts, gift)
end

-- 洞穴世界事件列表（通用事件 + 洞穴特殊事件）
local cave_gifts = {
    {
        Announce=STRINGS.RB_DailySurprise.WormAttack,
        fn=function(inst)
            spawnattacker(inst, "worm")
        end,
    },
    {
        Announce=STRINGS.RB_DailySurprise.Lightbug,
        fn=function(inst)
            local giftloot={lightflier=4}
            spawnGift(inst, giftloot)
        end,
    },
}

-- 复制通用事件到洞穴世界列表
for i, gift in ipairs(common_gifts) do
    table.insert(cave_gifts, gift)
end

-- 季节性事件列表
-- 春季事件列表
local spring_events = {
    {
        Announce=STRINGS.RB_DailySurprise.SpringRainProtection,
        fn=function(inst)
            local giftloot={eyebrellahat=1}
            spawnGift(inst,giftloot)
        end,
    }
}

-- 夏季事件列表
local summer_events = {
    {
        Announce=STRINGS.RB_DailySurprise.SummerCooling,
        fn=function(inst)
            local giftloot={eyebrellahat=1}
            spawnGift(inst,giftloot)
        end,
    },
    {
        Announce=STRINGS.RB_DailySurprise.SummerCoolingSet,
        fn=function(inst)
            local giftloot={icecream=5,hermitcrabtea_succulent_picked=1,gazpacho=5}
            spawnGift(inst,giftloot)
        end,
    }
}

-- 秋季事件列表
local autumn_events = {
    -- 秋季暂无特殊事件
}

-- 冬季事件列表
local winter_events = {
    {
        Announce=STRINGS.RB_DailySurprise.WinterWarmth,
        fn=function(inst)
            local giftloot={beargervest=1}
            spawnGift(inst,giftloot)
        end,
    },
    {
        Announce=STRINGS.RB_DailySurprise.WinterSpicySet,
        fn=function(inst)
            local giftloot={hermitcrabtea_firenettles=1,dragonchilisalad=5,hotchili=5}
            spawnGift(inst,giftloot)
        end,
    }
}

local function attacker(inst)--用来移除玩家身上的临时状态
    TheWorld.random_gift=nil
    ClearAllDailyBuffs(inst)
    -- fn是玩家执行的，worldfn是世界执行的，attacker的时间是4秒，比world多1秒，可以保证随机筛选完毕后再执行玩家的事件
    local time = 10
    if inst.giftAnnouncetask then
        inst.giftAnnouncetask:Cancel()
        inst.giftAnnouncetask=nil 
    end
    inst.giftAnnouncetask=inst:DoPeriodicTask(1, function(inst)
        time=time-1
        if TheWorld.random_gift ~= nil then -- 事件获取执行完毕后，执行玩家事件
            -- print("Daily Surprise event executed for player:", inst:GetDisplayName())
            local gift = TheWorld.random_gift
            if gift.fn ~= nil then
                if CanPlayerTriggerDailyEvent(inst, gift) then
                    MarkDailyEventTriggered(inst, gift)
                    gift.fn(inst)
                end
            end
            if inst.giftAnnouncetask then
                inst.giftAnnouncetask:Cancel()
                inst.giftAnnouncetask=nil 
            end
        elseif time<=0 then -- 超时保护
            if inst.giftAnnouncetask then
                inst.giftAnnouncetask:Cancel()
                inst.giftAnnouncetask=nil 
            end
        end 
    end)
end
local function attackerAnnounce(inst,phase)--发送信息
    TheWorld.random_gift=nil
    -- 检查玩家数量，如果为0则直接返回
    local playerCount = #AllPlayers
    if playerCount == 0 then
        -- print("No players in the world. Exiting attackerAnnounce.")
        return
    end
    
    -- 优先检查是否有死亡玩家，50%几率直接复活
    local has_dead_players = false
    for i, v in ipairs(AllPlayers) do
        if v:HasTag("playerghost") then
            has_dead_players = true
            break
        end
    end
    
    -- 正常的每日惊喜流程
    local world_prefix = ""
    if TheWorld:HasTag("cave") then 
        world_prefix = STRINGS.RB_DailySurprise.CavePrefix
    elseif TheWorld:HasTag("forest") then 
        world_prefix = STRINGS.RB_DailySurprise.ForestPrefix
    else
        world_prefix = STRINGS.RB_DailySurprise.UnknownWorldPrefix
    end
    
    -- 发送开始公告
    TheNet:Announce(world_prefix..STRINGS.RB_DailySurprise.Announcing)
    
    local time = 3
    if inst.giftAnnouncetask then
        inst.giftAnnouncetask:Cancel()
        inst.giftAnnouncetask=nil 
    end
    
    inst.giftAnnouncetask=inst:DoPeriodicTask(1, function(inst)
        if time > 0 then
            -- 发送倒计时通知
            TheNet:Announce(world_prefix..string.format(STRINGS.RB_DailySurprise.Countdown, time))
            time = time - 1
        else
            if inst.giftAnnouncetask then
                inst.giftAnnouncetask:Cancel()
                inst.giftAnnouncetask=nil 
            end
            
            if has_dead_players and math.random() < 0.5 then
                TheNet:Announce(world_prefix..STRINGS.RB_DailySurprise.Resurrection)
                for i, v in ipairs(AllPlayers) do
                    if v:HasTag("playerghost") then  
                        v:PushEvent("respawnfromghost")
                    end
                end
            else
                -- 根据世界类型选择事件列表
                local current_gifts = {}
                -- 复制原始表中的事件
                local source_gifts = forest_gifts
                if TheWorld:HasTag("cave") then
                    source_gifts = cave_gifts
                end
                -- 复制事件到当前可选列表，直接=引用会导致后续添加季节性事件时出错
                for i, gift in ipairs(source_gifts) do
                    table.insert(current_gifts, gift)
                end
                -- 检查是否存在devourer_pack物品，存在则添加吞噬者背包功能
                -- if PrefabExists("devourer_pack") then
                if TUNING.DEVOURER_PACK_CHECK then
                    table.insert(current_gifts, devourer_gift)
                end
                
                -- 添加季节性事件
                local current_season = TheWorld.state.season
                
                -- 根据当前季节添加对应事件
                if current_season == "spring" then
                    for i, gift in ipairs(spring_events) do
                        table.insert(current_gifts, gift)
                    end
                elseif current_season == "summer" then
                    for i, gift in ipairs(summer_events) do
                        table.insert(current_gifts, gift)
                    end
                elseif current_season == "autumn" then
                    for i, gift in ipairs(autumn_events) do
                        table.insert(current_gifts, gift)
                    end
                elseif current_season == "winter" then
                    for i, gift in ipairs(winter_events) do
                        table.insert(current_gifts, gift)
                    end
                end
                -- 过滤掉所有玩家都已领过的一次性事件(还有人没领/非一次性则保留)
                local eligible_gifts = {}
                for _, g in ipairs(current_gifts) do
                    if CanAnyPlayerTriggerDailyEvent(g) then
                        table.insert(eligible_gifts, g)
                    end
                end
                if #eligible_gifts == 0 then
                    eligible_gifts = current_gifts
                end
                local random_index = math.random(#eligible_gifts)
                local gift=eligible_gifts[random_index]
                print("Total available Daily Surprise events:", #eligible_gifts, " Selected event index:", random_index, " Event announce:", gift.Announce)
                -- 发送惊喜通知
                TheNet:Announce(world_prefix..gift.Announce)
                
                TheWorld.random_gift=gift
                if TheWorld.random_gift.worldfn ~=nil then
                    -- print("Daily Surprise event executed for world")
                    TheWorld.random_gift.worldfn(inst) 
                end 
            end
        end
    end)

end
AddPrefabPostInit("world", function(inst) 
    if not TheWorld.ismastersim then
		return
	end
	inst:WatchWorldState("cycles", attackerAnnounce)--转时间阶段时触发
end)
AddPlayerPostInit(function(inst) 
    if not TheWorld.ismastersim then
		return
	end
	inst:WatchWorldState("cycles", attacker)--转时间阶段时触发
end)

-- 持久化每人限一次的每日惊喜记录（与暗夜灯玩家扩展字段链式叠加）
AddPlayerPostInit(function(inst)
    if not TheWorld.ismastersim then
        return
    end
    local old_OnSave = inst.OnSave
    inst.OnSave = function(inst, data)
        if old_OnSave ~= nil then
            old_OnSave(inst, data)
        end
        if inst.rb_daily_once ~= nil and next(inst.rb_daily_once) ~= nil then
            data.rb_daily_once = inst.rb_daily_once
        end
        return data
    end
    local old_OnLoad = inst.OnLoad
    inst.OnLoad = function(inst, data)
        local ret = old_OnLoad ~= nil and old_OnLoad(inst, data) or nil
        if data ~= nil and data.rb_daily_once ~= nil then
            inst.rb_daily_once = data.rb_daily_once
        end
        return ret
    end
end)