local data = require("event_data")

-- 「禁止科技」关闭时，风滚草事件/箱子中不再发放任何随机蓝图
local RB_TECH_DISABLED = (TUNING.RB_DISABLE_TECH == false)

local config = {}
local function Init(tuning)
	print("Init",tuning and tuning.DEVOURER_PACK_OPEN or "none")
    config = tuning
end

local function spawnAtGround(name, x,y,z, ignore_ocean)
    if ignore_ocean or TheWorld.Map:IsPassableAtPoint(x, y, z,false,true) then
        local item = SpawnPrefab(name)
        if item then
            item.Transform:SetPosition(x, y, z)
            return item
        end
    end
end

-- 物品位置, 半径, 几等分, 对象表, 将要执行的方法 是否忽略海洋 是否逆时针 最多绘制百分之几的圆 偏转几度
local function circular(target, r, num, lsit, fn, ignore_ocean, isreverse, angleE, def)
    if target == nil or lsit == nil or #lsit <= 0 then return end 
    local x,y,z = target.Transform:GetWorldPosition()
    for k=1,num do
        local angle = angleE and (k * angleE * 2 * PI / num) or (k * 2 * PI / num)
        if def then angle = angle + def end
        local item = isreverse and spawnAtGround(lsit[math.random(#lsit)], r*math.cos(angle)+x, 0, r*math.sin(angle)+z, ignore_ocean) or
            spawnAtGround(lsit[math.random(#lsit)], r*math.sin(angle)+x, 0, r*math.cos(angle)+z, ignore_ocean)
        if item ~= nil and fn ~= nil and type(fn) == "function" then 
            fn(item, target, k)
        end
    end
end

---------------edit by 陶笛c
---------------加一个可以在海上生成的方法
local function spawnAtAllGround(name, x,y,z)
    local item = SpawnPrefab(name)
    if item then
        item.Transform:SetPosition(x, y, z)
        return item
    end
end

local function circularA(target,r,num,lsit,fn)
    if target == nil or lsit == nil or #lsit <= 0 then return end 
    local x,y,z = target.Transform:GetWorldPosition()
    for k=1,num do
        local angle = k * 2 * PI / num
        local item = spawnAtAllGround(lsit[math.random(#lsit)], r*math.cos(angle)+x, 0, r*math.sin(angle)+z)
        if item ~= nil and fn ~= nil and type(fn) == "function" then 
            fn(item, target, k)
        end
    end 
end
---------------------------以上为根据老版海钓生成方法改的，懒得更新就直接保留吧

---------------------------加一个椭圆型的生成方法,r_ma为长轴,r_mi为短轴
local function circularE(target, r_ma , r_mi , num, lsit, fn, ignore_ocean, isreverse, angleE, def)
    if target == nil or lsit == nil or #lsit <= 0 then return end 
    local x,y,z = target.Transform:GetWorldPosition()
    for k=1,num do
        local angle = angleE and (k * angleE * 2 * PI / num) or (k * 2 * PI / num)
        if def then angle = angle + def end
        local item = isreverse and spawnAtGround(lsit[math.random(#lsit)], r_ma*math.cos(angle)+x, 0, r_mi*math.sin(angle)+z, ignore_ocean) or
            spawnAtGround(lsit[math.random(#lsit)], r_ma*math.sin(angle)+x, 0, r_mi*math.cos(angle)+z, ignore_ocean)
        if item ~= nil and fn ~= nil and type(fn) == "function" then 
            fn(item, target, k)
        end
    end
end

--从天上掉落一个一个物品，搬运自棱镜(没办法本人能力有限)，原作者使用的掉落物品功能看起来更像下雨，而不是天上掉馅饼hhh
local easing = require("easing")
_G.DropItem_fr = function(itemname, x, y, z, hitrange, hitdamage, fallingtime, fn_start, fn_doing, fn_end, if_remove, remove_time)
	local item = SpawnPrefab(itemname)
	if item ~= nil then
        if fallingtime == nil then fallingtime = 5 * FRAMES end

		item.Transform:SetPosition(x, y, z) --这里的y就得是下落前起始高度
		item.fallingpos = item:GetPosition()
		item.fallingpos.y = 0
		if item.components.inventoryitem ~= nil then
			item.components.inventoryitem.canbepickedup = false
		end

        if fn_start ~= nil then fn_start(item) end

		item.fallingtask = item:DoPeriodicTask(
            FRAMES,
            function(inst, startpos, starttime)
                local t = math.max(0, GetTime() - starttime)
                local pos = startpos + (inst.fallingpos - startpos) * easing.inOutQuad(t, 0, 1, fallingtime)
                if t < fallingtime and pos.y > 0 then
                    inst.Transform:SetPosition(pos:Get())
                    if fn_doing ~= nil then fn_doing(inst) end
                else
                    inst.Physics:Teleport(inst.fallingpos:Get())
                    inst.fallingtask:Cancel()
                    inst.fallingtask = nil
                    inst.fallingpos = nil
                    if inst.components.inventoryitem ~= nil then
                        inst.components.inventoryitem.canbepickedup = true
                    end

                    if hitrange ~= nil then
                        local someone = FindEntity(inst, hitrange,
                            function(target)
                                if target and target:IsValid() and
                                    target.components.combat ~= nil and
                                    target.components.health ~= nil and not target.components.health:IsDead()
                                then
                                    return true
                                end
                                return false
                            end,
                            {"_combat", "_health"}, {"NOCLICK", "shadow", "playerghost", "INLIMBO"}, nil
                        )
                        if someone ~= nil and someone.components.combat:CanBeAttacked() then
                            someone.components.combat:GetAttacked(inst, hitdamage, nil)
                        end
                    end

                    if fn_end ~= nil then fn_end(inst) end
                end
            end,
            0, item:GetPosition(), GetTime()
        )
        if if_remove then
            item:DoTaskInTime(remove_time, function ()
                if item.components.inventoryitem.owner == nil then
                    item:Remove()
                end
            end)         
        end
    end
end

--物品换皮肤方法，从钓鱼方法中截取
local function SetSpellCB(target,player)
    if not target:IsValid() then return false end
    player = player or target.components.inventorytarget.owner
    local target_types = {}
    if PREFAB_SKINS[target.prefab] ~= nil then
        for _,target_type in pairs(PREFAB_SKINS[target.prefab]) do
            if TheInventory:CheckClientOwnership(player.userid, target_type) then
                table.insert(target_types,target_type)
            end
        end
    end
    if #target_types<=0 then
        return false
    end
    TheSim:ReskinEntity( target.GUID, target.skinname, target_types[math.random(#target_types)], nil, player.userid ) --玩家有的随机物品皮肤
end
---------------返回一个受限制的随机蓝图
local function find_elment_intable (t,elm)
	for i, v in ipairs(t) do
		if v == elm then
			return true
		end
	end
	return false
end

local need_rdtab = {	--受限制的物品表
	"rope",
	"boards",
	"papyrus",
	"cutstone",
	"transistor",
	-- "nightmarefuel",
	-- "purplegem",
	"icebox",
	"cookpot",
	"tent",
	"heatrock",
}

local function CanBlueprintRandomRecipe_2(recipe)		--从blueprint.lua中提取，初步筛选物品函数
	-- 排除无需解锁蓝图
    if recipe.nounlock then
        return false
    end
    if recipe.builder_tag ~= nil then
        return false
    end
    local hastech = false
    for k, v in pairs(recipe.level) do
        if v >= 10 then
            --Exclude TECH.LOST
            return false
        elseif v > 0 then
            hastech = true
        end
    end
    --Exclude TECH.NONE
    return hastech
end

local function choose_a_randomblueprint()
    local r_blueprint_name = nil
	local bl_allrecipes = {}

	for k, v in pairs(AllRecipes) do
        if IsRecipeValid(v.name) and CanBlueprintRandomRecipe_2(v) then
            table.insert(bl_allrecipes, v)
        end
    end

	r_blueprint_name = (#bl_allrecipes > 0 and bl_allrecipes[math.random(#bl_allrecipes)].name) or "unknown"
	
	if find_elment_intable(need_rdtab,r_blueprint_name) and (math.random()<0.1) then	--如果是要限制的物品，只有20%直接生成，否则重新筛一个
		r_blueprint_name = (#bl_allrecipes > 0 and bl_allrecipes[math.random(#bl_allrecipes)].name) or "unknown"
	end

    return r_blueprint_name.."_blueprint"
end
---------------edit end
-----------------------------------------------------------------------------------------------------

local function campfirecircle(inst, player)
	local items = {"campfire","coldfire"}
    if TheWorld.state.iswinter then
        items = {"coldfire"}
    end
	circular(player,2,10,items)
	-- announce(player, "营火晚会")
    player:PushEvent("accident")
end

local function maxwellcircle(inst, player)
    circular(player,2,10,{"trap_teeth_maxwell"})
    circular(player,2.5,14,{"trap_teeth_maxwell"})

    local x,y,z = player.Transform:GetWorldPosition()
    if not RB_TECH_DISABLED and math.random()<0.6 then
        local r = 2.25
        local angle = 2*PI*math.random()
        spawnAtGround(choose_a_randomblueprint(), r*math.cos(angle)+x, 0, r*math.sin(angle)+z)
    end

    player:PushEvent("accident")
end

local function lightningTarget(inst, player)  --天雷陷阱方法，10道雷，分布在玩家1-5单位距离范围内(1块地皮大小4*4)
    player:StartThread(function()  --开启线程
        local x,y,z = player.Transform:GetWorldPosition()
        local num = 10
        for k = 1, num do
            local r = math.random(1, 5)
            local angle = k * 2 * PI / num
            local pos = Point(r*math.cos(angle)+x, y, r*math.sin(angle)+z)
            TheWorld:PushEvent("ms_sendlightningstrike", pos) --触发天雷事件(饥荒自带的降雷),提供坐标
            Sleep(.2 + math.random())
        end
    end)
    player:PushEvent("accident")
end

-- local function onAddHun(inst, player) --啜食
--     if player.components.modnewbuff then 
--         player.components.modnewbuff:StartTimer("OnAddHun",10,0,1,0) -- 持续10秒
--     end    
--     player:PushEvent("accident")
-- end

-- local function onAddSan(inst, player) --降智
--     if player.components.modnewbuff then
--         player.components.modnewbuff:StartTimer("OnAddSan",10,0,1,0) -- 持续10秒
--     end    
--     player:PushEvent("accident")
-- end

local function onAddHp(inst, player) --流血
    local add_hp_event = player:DoPeriodicTask(1, function (player)
        if player:IsValid() and player.components.health then
            player.components.health:DoDelta(-5)
        end 
    end)
    player:DoTaskInTime(6, function ()
        if add_hp_event ~= nil then
            add_hp_event:Cancel()
        end
    end)
end

local NO_REMOVE = {"player","INLIMBO","ignorewalkableplatforms","irreplaceable","shadowcreature","farm_plant","_combat",
                 "locomotor","boat","FX","NOBLOCK","NOCLICK","multiplayer_portal",
                 "siving_thetree","elecourmaline","moondungeon","terrarium","meteorspawner","monkeypillar","monkeyisland_portal","monkeyqueen"}
-- local function removeitems(inst, player) --清理物品
--     local x,y,z = player.Transform:GetWorldPosition()
--     local ents = TheSim:FindEntities(x,y,z,10,nil,NO_REMOVE)
--     if ents ~= nil then
--         for k,v in pairs(ents) do
--             v:Remove()
--         end
--     end
--     player:PushEvent("accident")
-- end

local function hedgehounds(inst, player) --蔷薇陷阱
    circular(player,4,math.random(4,5),{"hedgehound_bush"},function(inst, target)
        if target ~= nil and inst.components.combat then
            inst.components.combat:SuggestTarget(target) --仇恨
        end
    end)
    circular(player,6,math.random(4,6),{"hedgehound"},function(inst, target)
        if target ~= nil and inst.components.combat then
            inst.components.combat:SuggestTarget(target) --仇恨
        end
    end)

    player:PushEvent("accident")
end


--奇怪的雨
local function debrisitems(inst, player)
    SpawnDebrisLoots(player, 0.1, data.debrisitems, math.random(20,35), 20) --5格地皮范围内
    player:PushEvent("accident")
end
--[[
-- 饥饿为0 给个毒火鸡正餐 加血变为扣血
local function turkey(inst, player) --毒计？鸡
    local x, y, z = player.Transform:GetWorldPosition()
    local item = spawnAtGround("turkeydinner",x,y,z)
    if item then item.components.edible.healthvalue = -20 end
    player.components.hunger:DoDelta(-9999)

    player:PushEvent("accident")
end

local function dropequip(inst, player) --卸甲归田
    for k,v in pairs(player.components.inventory.equipslots) do
        player.components.inventory:DropItem(v)
    end

    player:PushEvent("accident")
end

-- 随机一样库存中的物品 藏到 宝藏里
local function stashloot(inst, player) --遗失宝藏
    local items = {}
    for k = 1, player.components.inventory.maxslots do --全部遍历一遍，获取存在的物品槽位
        local v = player.components.inventory.itemslots[k] 
        if v ~= nil then
            table.insert(items, v)
        end
    end
    if #items > 0 then --随机一项
        local item = items[math.random(#items)]
        if TheWorld.components.piratespawner then
            TheWorld.components.piratespawner:StashLoot(item)
            TheNet:Announce(player:GetDisplayName().."遗失了 "..(item:GetDisplayName() or item))
        end        
    end
    local x, y, z = player.Transform:GetWorldPosition()
    spawnAtGround("stash_map",x,y,z)

    player:PushEvent("accident")
end

-- 移形换影 互相交换位置 
local function transformation(inst, player)
    local closestPlayer = {}
    for i, v in ipairs(AllPlayers) do
        if v and v.entity:IsVisible() and v.userid ~= player.userid and Passable(v) then --目标不是自己 且目标没有链接自己
            table.insert(closestPlayer,v)
        end
    end
    if #closestPlayer > 0 then
        local target = closestPlayer[math.random(#closestPlayer)]
        local target_x, target_y, target_z = target.Transform:GetWorldPosition()
        local x, y, z = player.Transform:GetWorldPosition()
        player.Transform:SetPosition(target_x, target_y, target_z)
        target.Transform:SetPosition(x, y, z)
    else
        --还是算了 【没有直接传送到大门】
    end
    player:PushEvent("accident")
end

-- 兔吃曼草 背包里兔子吃曼德拉草
local function rabbiteater(inst, player)
    local tz = SpawnPrefab("rabbit")
    tz.Transform:SetPosition(player.Transform:GetWorldPosition())
    local md = SpawnPrefab("mandrake")
    tz.components.eater:Eat(md, player)
    player.components.inventory:GiveItem(tz)
    player:PushEvent("accident")
end

--升天
local function ascension(inst, player)
    local x, y, z = player.Transform:GetWorldPosition()
    player.Transform:SetPosition(x, 35, z)
    if player.components.drownable ~= nil then
        player.components.drownable.enabled = false --关闭溺水
    end
    player.Physics:SetDamping(.99)
    player:AddTag("refusefish") --禁止钓鱼 防止发生奇怪的事情
    player.ascensiontask = player:DoPeriodicTask(FRAMES, function(player) 
        local x, y, z = player.Transform:GetWorldPosition()
        if y <= 0.5 then
            if player.components.drownable ~= nil then --开启溺水
                player.components.drownable.enabled = true
            end
            player.Physics:SetDamping(5)
            player:RemoveTag("refusefish")
            player.ascensiontask:Cancel()
            player.ascensiontask = nil
        else
            if y <= 2 then
                player.Physics:SetMotorVel(0, 0, 0)
            end
        end
    end)
    player:PushEvent("accident")
end

-- 大范围冰冻
local function allfreezable(inst, player, target)
    local x, y, z = target.Transform:GetWorldPosition()
    local function onfreeze(inst, target)
        if not target:IsValid() then
            return
        end

        if target.components.burnable ~= nil then
            if target.components.burnable:IsBurning() then--灭火
                target.components.burnable:Extinguish()
            elseif target.components.burnable:IsSmoldering() then
                target.components.burnable:SmotherSmolder()
            end
        end

        if target.components.freezable ~= nil then
            target.components.freezable:AddColdness(10,10) --冻结层数10 冻结时间10s
            target.components.freezable:SpawnShatterFX()
        end
    end
    local ents = TheSim:FindEntities(x, y, z, 4*6, nil, {"crabking_claw","crabking", "shadow", "ghost", "playerghost", "FX", "NOCLICK", "DECOR", "INLIMBO"})
    for i,v in pairs(ents)do
        onfreeze(inst, v)
    end
    local fx = SpawnPrefab("crabking_ring_fx")
    fx.Transform:SetPosition(x, y, z)
    fx.Transform:SetScale(1.5,1.5,1.5)
    player:PushEvent("accident")
end
--]]

-- 青蛙雨 有概率掉鱼人
-- local function frograin(inst, player, target)
--     SpawnDebrisLoots(player, 0.75, {
--         {chance = 5, item = "frog"},--青蛙
--         {chance = 0.5, item = "merm"},--鱼人
--     }, math.random(20,35), 25) --6格地皮范围内
--     player:PushEvent("accident")
-- end
-- 相控阵激光 调整为相对好躲避 向后移动 小心船体
local function alterguardian_laser(inst, player, target)
    -- local target_pos = player:GetPosition()
    -- local itot = inst:GetPosition() - target_pos
    -- local x, y, z = inst.Transform:GetWorldPosition()
    -- SpawnSweep(inst, target_pos)
    -- if itot:LengthSq() > 0 then
    --     local itot_dir, itot_len = itot:GetNormalizedAndLength()
    --     SpawnSweep(inst, target_pos + (itot_dir * 4.5))
    --     if itot_len > 4.75 then
    --         SpawnSweep(inst, target_pos - (itot_dir * 4.5))
    --     end
    -- end
    local al = SpawnPrefab("alterguardian_laser")
    al.Transform:SetPosition(player.Transform:GetWorldPosition())
    al:Trigger(0.65)
    circular(player,4,15,{"alterguardian_laser"},function(inst2,p,i) inst2:Trigger(i*FRAMES) end, true, false, 0.7)
    circular(player,2,10,{"alterguardian_laser"},function(inst2,p,i) inst2:Trigger(i*FRAMES) end, true, true, 0.7, 0.5*PI)

end

-- 奶奶几种书的效果事件
-------------------------------------------------------------------
-------------------------------------------------------------------以下为个人版增加陷阱
--加一个小范围的清理物品，概率调高
-- local function removeitems_small(inst, player) --清理物品
--     local x,y,z = player.Transform:GetWorldPosition()
--     local ents = TheSim:FindEntities(x,y,z,4,nil,NO_REMOVE)
--     if ents ~= nil then
--         for k,v in pairs(ents) do
--             v:Remove()
--         end
--     end
-- end

local function tentacle_trap(inst, player)                 -- 触手陷阱
    circular(player,2,8,{"wall_moonrock"})    
    circular(player,0,1,{"tentacle"},function(inst, target)
    	if target ~= nil and inst.components.combat then
    		inst.components.combat:SuggestTarget(target) --仇恨
            if not RB_TECH_DISABLED and math.random()<0.5 and inst.components.lootdropper then   --这个触手50%掉蓝图
                inst.components.lootdropper:AddChanceLoot(choose_a_randomblueprint(),1)
            end
    	end
	end)
    local arm = SpawnPrefab("armormarble") --替换为大理石甲
    player.components.inventory:Equip(arm)
end

local function bloody_kiss(inst, player)                 -- 蚊子陷阱    
    circularA(player,3.5,8,{"mosquito"},function(inst, target)
        if inst.drinks then
			inst.drinks=4
			inst.AnimState:Show("body_4")
		end	
        if target ~= nil and inst.components.combat then
    		inst.components.combat:SuggestTarget(target) --仇恨
    	end

        if not RB_TECH_DISABLED and math.random()<0.06 and inst.components.lootdropper then  --这里每只蚊子6%掉蓝图
            inst.components.lootdropper:AddChanceLoot(choose_a_randomblueprint(),1)
        end
	end)
end

local function perf_lie (inst, player)                 -- 完美欺诈    
    circular(player,3,3,{"deciduoustree"},function(inst, target)
        if inst.StartMonster then
			inst:StartMonster(true)
		end
	end)
end

local function special_IKUN(inst, player)                 -- 生成8只火鸡，你干嘛哎呦
    circularA(player,3,8,{"perd"},function ()   --每只鸡10%掉蓝图
        if not RB_TECH_DISABLED and math.random()<0.1 and inst.components.lootdropper then
            inst.components.lootdropper:AddChanceLoot(choose_a_randomblueprint(),1)
        end
    end)
    
end

local function tornado_trap(inst, player)                 -- 生成5个旋风
    circularA(player,0.5+math.random(),6,{"tornado"})
	-- announce(player, "龙卷风摧毁停车场")
end

local function firewall_trap (inst, player)                 -- 燃烧陷阱    
    circular(player,2.5,8,{"wall_hay"},function(inst, target)
        if inst.components.burnable then
			inst.components.burnable:Ignite(true)
		end
	end)
end


local function meteor_shower (inst, player)                 -- 流星雨!    
    player:StartThread(function()  --开启线程
        local x,y,z = player.Transform:GetWorldPosition()
        local num = 25
        for k = 1, num do
            local r = math.random(2, 7)
            local angle = math.random(0,360)
            local pos = Point(r*math.cos(angle)+x, y, r*math.sin(angle)+z)
            spawnAtAllGround("shadowmeteor", r*math.cos(angle)+x, 0, r*math.sin(angle)+z)       
            Sleep(.2 + 0.2*math.random())
        end
    end)
end

local function fire_gunpowdercircle_trap (inst, player)                 -- 火药燃烧陷阱    
    circular(player,4.5,16,{"alterguardian_phase3trapprojectile"})
    circular(player,3,3,{"gunpowder"},function(inst, target)
        if inst.components.burnable then
			inst.components.burnable:Ignite(true)
		end
    end)

    circular(player,0,1,{"gunpowder"},function(inst, target)
        if inst.components.burnable then
			inst.components.burnable:Ignite(true)
		end
	end)
	-- announce(player, "火药燃烧陷阱")
end

local function water_trap (inst, player)                 -- 水球陷阱    
    circular(player,0,6,{"waterballoon"},function(inst, target)
        if inst.components.complexprojectile then
			inst.components.complexprojectile:Hit(player)
		end
	end)
	-- announce(player, "湿身")
end

local function sandspike_trap (inst, player)                 -- 沙刺陷阱    
    circular(player,5,15,{"sandblock"})
    player:StartThread(function()
	    local x,y,z = player.Transform:GetWorldPosition()
        local num = 30
        for k = 1, num do
            local r = math.random(1,4)
            local angle = math.random(0,360)
            spawnAtGround("sandspike", r*math.cos(angle)+x, 0, r*math.sin(angle)+z)          
            Sleep(.2)
        end
	end)
	-- announce(player, "沙刺陷阱")
end

local function bone_trap (inst, player)                 -- 规则版骨头陷阱    
    player:StartThread(function()  --开启线程
        local x,y,z = player.Transform:GetWorldPosition()
        circular(player,5,50,{"fossilspike"})
        circular(player,6,60,{"fossilspike"})

        for i=1,4 do
            local u,v,w = player.Transform:GetWorldPosition()
            for k = 1, 20 do
                local r = 2
                local angle = k * 2 * PI / 20
                spawnAtGround("fossilspike2", r*math.cos(angle)+u, 0, r*math.sin(angle)+w)        
                Sleep(.01)
            end
            circular(player,0,1,{"fossilspike2"})
            Sleep(.2)
        end

        Sleep(4.5)
        for k = 1, 80 do
            local r = 5
            local angle = k * 2 * PI / 80
            spawnAtGround("fossilspike", r*math.cos(angle)+x, 0, r*math.sin(angle)+z)                   
        end

        Sleep(.5)
        for k = 1, 100 do
            local r = 6
            local angle = k * 2 * PI / 100
            spawnAtGround("fossilspike", r*math.cos(angle)+x, 0, r*math.sin(angle)+z)                   
        end

        Sleep(.5)
        for k = 1, 120 do
            local r = 7
            local angle = k * 2 * PI / 120
            spawnAtGround("fossilspike", r*math.cos(angle)+x, 0, r*math.sin(angle)+z)                    
        end
    end)
    -- announce(player, "骨头陷阱")
end

local function e_bone_trap (inst, player)                 -- 骨刺陷阱,地上出来扎你    
    player:StartThread(function()  --开启线程
    local x,y,z = player.Transform:GetWorldPosition()
        for i=1,4 do
            local num = 30
            for k = 1, num do
                local r = math.random(1,6)
                local angle = k * 2 * PI / num
                spawnAtGround("fossilspike", r*math.cos(angle)+x, 0, r*math.sin(angle)+z)
            end
            Sleep(2)
        end
    end)
    -- announce(player, "骨刺陷阱")
end

local function f_bone_trap (inst, player)                 -- 骨刺陷阱，天上下来扎你    
    player:StartThread(function()  --开启线程
        for i=1,4 do
        local x,y,z = player.Transform:GetWorldPosition()
            local num = 30
            for k = 1, num do
                local r = math.random(1,6)
                local angle = k * 2 * PI / num
                spawnAtGround("fossilspike2", r*math.cos(angle)+x, 0, r*math.sin(angle)+z)
                Sleep(.05)
            end    
            Sleep(1)
        end
    end)
    -- announce(player, "骨刺陷阱")
end

local function g_bone_trap (inst, player)                 -- 混合骨头陷阱    
    player:StartThread(function()  --开启线程
        local x,y,z = player.Transform:GetWorldPosition()
        local num = 20

        for k=1,3 do
            circular(player,0,1,{"fossilspike2"})
            Sleep(1)
        end

        local tt = 1
        for i=1,4 do
            local u,v,w = player.Transform:GetWorldPosition()
            circular(player,0,1,{"fossilspike2"})
            tt = tt-0.2
            Sleep(tt)
        end

        for i=1,4 do
            
            for k = 1, num do
                local u,v,w = player.Transform:GetWorldPosition()
                local r = 3*math.random()+math.random()+1
                local angle = k * 2 * PI / num
                local angl = angle*math.random(1,6)
                local ang = angle*math.random(1,6)
                local an = angle*math.random(1,6)
                circular(player,0,1,{"fossilspike2"})
                spawnAtGround("fossilspike", r*math.cos(angl)+u, 0, r*math.sin(angl)+w)
                if math.random()>0.4 then
                    spawnAtGround("fossilspike", r*math.cos(ang)+u, 0, r*math.sin(ang)+w)
                end
                if math.random()>0.6 then
                    spawnAtGround("fossilspike", r*math.cos(an)+u, 0, r*math.sin(an)+w)
                end
                Sleep(.15)
            end         
        end

    end)

end

local function tentacle_arm_trap (inst, player)         --小触手陷阱
	circular(player,3,10,{"tentacle_pillar_arm"})
    circular(player,5,20,{"tentacle_pillar_arm"})
    circular(player,7,30,{"tentacle_pillar_arm"})
end

local function keepsandspike_trap (inst, player)                 -- 追踪沙刺陷阱    
    player:StartThread(function()
        local num = 30
        Sleep(0.1)
        for k = 1, num do
            local x,y,z = player.Transform:GetWorldPosition()
            spawnAtAllGround("sandspike", x, 0, z)
            Sleep(0.1)
        end
	end)
	-- announce(player, "追踪沙刺陷阱")
end

local function fireandice_trap (inst, player)                 -- 冰火陷阱

    circular(player,0,1,{"deer_fire_circle"},function(inst, target)
        inst:DoTaskInTime(10,inst.KillFX)           
	end)

    circular(player,4,10,{"deer_ice_circle"},function(inst, target)
        inst:DoTaskInTime(10,inst.KillFX)           
	end)

    circular(player,8,18,{"deer_fire_circle"},function(inst, target)
        inst:DoTaskInTime(10,inst.KillFX)           
	end)

    circular(player,12,30,{"deer_ice_circle"},function(inst, target)
        inst:DoTaskInTime(10,inst.KillFX)           
	end)
	-- announce(player, "冰火陷阱")
end

local function ice_trap (inst, player)                 -- 冰陷阱    
        circular(player,0,1,{"deer_ice_circle"},function(inst, target)
            inst:DoTaskInTime(10,inst.KillFX)
            local x,y,z=player.Transform:GetWorldPosition()
		    local ents = TheSim:FindEntities(x, y, z, 4, {"freezable"}, { "FX", "NOCLICK", "DECOR", "INLIMBO" })
		    for i,v in pairs(ents) do
			    if v.components.freezable then
				    v.components.freezable:AddColdness(6)
			    end
		    end
	    end)

        circular(player,3,10,{"deer_ice_circle"},function(inst, target)
            inst:DoTaskInTime(10,inst.KillFX)           
	    end)

        circular(player,5,18,{"deer_ice_circle"},function(inst, target)
            inst:DoTaskInTime(10,inst.KillFX)           
	    end)
	-- announce(player, "冰陷阱")
end

local function fire_trap (inst, player)                 -- 火陷阱    
    circular(player,0,1,{"deer_fire_circle"},function(inst, target)
        inst:DoTaskInTime(10,inst.KillFX)           
	end)

    circular(player,3,10,{"deer_fire_circle"},function(inst, target)
        inst:DoTaskInTime(10,inst.KillFX)           
	end)

    circular(player,5,18,{"deer_fire_circle"},function(inst, target)
        inst:DoTaskInTime(10,inst.KillFX)           
	end)
end

local function root_trap (inst, player)                 -- 树根陷阱    
    player:StartThread(function()  --开启线程
        local x,y,z = player.Transform:GetWorldPosition()
        local num = 20
        for k = 1, num do
            local r = 4
            local angle = k * 2 * PI / num  
            spawnAtGround("deciduous_root", r*math.cos(angle)+x, 0, r*math.sin(angle)+z)        
        end

        Sleep(0.5)
        for k = 1, 60 do
            local r = 8
            local angle = k * 2 * PI / num
            spawnAtGround("deciduous_root", r*math.cos(angle)+x, 0, r*math.sin(angle)+z)      
        end

        Sleep(2)
        for k = 1, 40 do
            local r = 6
            local angle = k * 2 * PI / num    
            spawnAtGround("deciduous_root", r*math.cos(angle)+x, 0, r*math.sin(angle)+z)        
        end

        for k = 1, 3 do
            spawnAtGround("deciduous_root",x, 0, z)        
        end
    end)
    -- announce(player, "树根陷阱")
end

local function wave_trap (inst, player)                 -- 海浪陷阱   
    player:StartThread(function()
	    local x,y,z = player.Transform:GetWorldPosition()
        local num = 20
        for i=1,4 do
	       for k = 1, num do
                local angle = k * 2 * PI / num
                for r = 1, 3, 1 do
                    spawnAtAllGround("wave_med", r*math.cos(angle)+x, 0, r*math.sin(angle)+z)
                end       
                Sleep(.1)
           end
           num=num+10
        end
	end)
	-- announce(player, "海浪陷阱")
end

local function moonspike_trap (inst, player)                 -- 蜘蛛刺陷阱    
    circular(player,5,40,{"moonspider_spike"})
    circular(player,6,60,{"moonspider_spike"})
    circular(player,7,80,{"moonspider_spike"})
    player:StartThread(function()
	    local x,y,z = player.Transform:GetWorldPosition()
        local num = 35
        for i=1,4 do
            for k = 1, num do
                local r = math.random(1,4)
                local angle = k * 2 * PI / num
                local angl = angle*math.random(1,6)

                if r==1 then
                    r=r*math.random(1,3)            --减少内圈次数
                end

                if (spawnAtGround("moonspider_spike", r*math.cos(angl)+x, 0, r*math.sin(angl)+z)) then 
                else
                    spawnAtGround("moonspider_spike", r*math.cos(angl+1.57)+x, 0, r*math.sin(angl+1.57)+z)
                end

                Sleep(.01)
            end

            local rd = 5
            for i=1,50 do
                local ang = i * 2 * PI / num
                spawnAtGround("moonspider_spike", rd*math.cos(ang)+x, 0, rd*math.sin(ang)+z)
                spawnAtGround("moonspider_spike", (rd+1)*math.cos(ang)+x, 0, (rd+1)*math.sin(ang)+z)
                spawnAtGround("moonspider_spike", (rd+2)*math.cos(ang)+x, 0, (rd+2)*math.sin(ang)+z)
            end
        end
	end)

end

local function moonspike_trap_c (inst, player)                 -- 蜘蛛刺陷阱规则版    
    circular(player,5,40,{"moonspider_spike"})
    circular(player,6,60,{"moonspider_spike"})
    circular(player,7,80,{"moonspider_spike"})
    player:StartThread(function()
	    local x,y,z = player.Transform:GetWorldPosition()
        local num = 35
        local numc = 30
        for i=1,4 do
            for k = 1, numc do
                local angle = k * 2 * PI / numc
                for r = 1, 4 do
                    spawnAtGround("moonspider_spike", r*math.cos(angle)+x, 0, r*math.sin(angle)+z)
                end       
                Sleep(.1)
            end
            numc=numc+10

            local rd = 5
            for i=1,50 do
                local ang = i * 2 * PI / num
                spawnAtGround("moonspider_spike", rd*math.cos(ang)+x, 0, rd*math.sin(ang)+z)
                spawnAtGround("moonspider_spike", (rd+1)*math.cos(ang)+x, 0, (rd+1)*math.sin(ang)+z)
                spawnAtGround("moonspider_spike", (rd+2)*math.cos(ang)+x, 0, (rd+2)*math.sin(ang)+z)
            end
        end
	end)

end

--[[
local function test_trap (inst, player)                 -- 测试用陷阱陷阱    
    player:StartThread(function()
	    local x,y,z = player.Transform:GetWorldPosition()
        local num = 3
        for k = 1, num do
            local r = math.random(0,4)
            local angle = k * 2 * PI / num
            --TheWorld:PushEvent("ms_sendlightningstrike", pos) --触发天雷事件(饥荒自带的降雷),提供坐标,在这里参考上面的写法
            if (spawnAtGround("sandspike", r*math.cos(angle)+x, 0, r*math.sin(angle)+z)) then 
            else
                local k,v,w = player.Transform:GetWorldPosition()
                spawnAtGround("sandspike", k, 0, w)
            end
            Sleep(.1)
        end
	end)
	-- announce(player, "测试陷阱")
end
--]]


local function big_trap (inst, player)                 -- 陷阱大礼包    
    player:StartThread(function()

        circular(player,8,60,{"deciduous_root"})
        Sleep(2)

        local num = 10
        local items = data.alltrap
        for i=1,4 do
            for k = 1, num do
                
                circular(player,math.random(1,8),4,items,function(inst, target)
                    if inst.drinks then
			            inst.drinks=4
			            inst.AnimState:Show("body_4")
		            end	
                    if target ~= nil and inst.components.combat then
    		            inst.components.combat:SuggestTarget(target) --仇恨
    	            end
                    if inst.prefab == "gunpowder" then
                        if inst.components.burnable then
                            inst.components.burnable:Ignite(true)
                        end
                    end
                    if inst.components.complexprojectile then
			            inst.components.complexprojectile:Hit(player)
		            end

                end)
                Sleep(.5)
            end
        end
	end)
	-- announce(player, "陷阱大礼包")
end

local function spore_trap(inst, player)                 -- 孢子陷阱
    circular(player,2,5,{"spore_moon"})
    circular(player,3,8,{"spore_small"})
    circular(player,4,11,{"spore_medium"})
    circular(player,5,14,{"spore_tall"})
    circular(player,6,17,{"spore_moon"})
    circular(player,7,20,{"spore_small"})
    circular(player,8,23,{"spore_medium"})
    circular(player,9,26,{"spore_tall"})
    circular(player,10,29,{"spore_moon"})
    circular(player,11,32,{"spore_small"})
    circular(player,12,35,{"spore_medium"})
    circular(player,13,38,{"spore_tall"})
	-- announce(player, "孢子陷阱")
end

local function mushroombomb_trap (inst, player)                 -- 蘑菇炸弹陷阱   
    player:StartThread(function()
	    local x,y,z = player.Transform:GetWorldPosition()
        local num = 10
        local i = 3
        while(i<=15) do
	       for k = 1, num do
                local r = i
                local angle = k * 2 * PI / num
                spawnAtGround("mushroombomb", r*math.cos(angle)+x, 0, r*math.sin(angle)+z)
           end
           Sleep(.5)
           num=num+5
           for k = 1, num do
                local r = i+2
                local angle = k * 2 * PI / num
                spawnAtGround("mushroombomb_dark", r*math.cos(angle)+x, 0, r*math.sin(angle)+z)
           end
           Sleep(.5)
           num=num+5
           i=i+4
        end
	end)
	-- announce(player, "蘑菇炸弹陷阱")
end

local function light_farm(inst, player)                 -- 发光果园
    circular(player,3,8,{"flower_cave","flower_cave_double","flower_cave_triple","lightflier_flower"})
end

local function evilflower_farm(inst, player)                 -- 恶魔花园
    circular(player,1,6,{"flower_evil"})
    circular(player,2,10,{"flower_evil"})
    circular(player,3,15,{"flower_evil"})
end

local function lichen_farm(inst, player)                 -- 苔藓果园
    circular(player,3,8,{"lichen"})
end

local function bluebarry_farm(inst, player)                 -- 蓝莓果园
    circular(player,3,8,{"wormlight_plant"})
end


local function jiuzhuandachang(inst, player)                 -- 九转大肠
    local item = SpawnPrefab("californiaroll")   --生成一个加州卷，属性是精神-200，血量+200
    if item then item.components.edible.healthvalue = 200 end
    if item then item.components.edible.sanityvalue = -200 end
    player.components.inventory:GiveItem(item)
    --player:PushEvent("accident")
end


local function ghost_trap(inst, player)                 -- 鬼魂陷阱
    circularA(player,5,10,{"ghost"},function(inst, target)
        if target ~= nil and inst.components.combat then
    		inst.components.combat:SuggestTarget(target) --仇恨
    	end

        if not RB_TECH_DISABLED and math.random()<0.05 and inst.components.lootdropper then  --每个鬼5%掉蓝图
            inst.components.lootdropper:AddChanceLoot(choose_a_randomblueprint(),1)
        end
	end)
end

local function maxwellcircle_A(inst, player)              --犬牙陷阱阵 太阳花阵
    for i=2,10 do
        circular(player,i,8,{"trap_teeth_maxwell"})
    end

    circular(player,3,16,{"trap_teeth_maxwell"})

    if not RB_TECH_DISABLED and math.random()<0.8 then
        local x,y,z = player.Transform:GetWorldPosition()
        local r = 3
        local angle = 2*PI*math.random()
        spawnAtGround(choose_a_randomblueprint(), r*math.cos(angle)+x, 0, r*math.sin(angle)+z)
    end
end

local function maxwellcircle_B(inst, player)              ----犬牙陷阱阵 四黄蛋阵
    circular(player,6,40,{"trap_teeth_maxwell"})
    local x,y,z = player.Transform:GetWorldPosition()
    spawnAtGround("eyeplant",x+4,0,z)
    spawnAtGround("eyeplant",x-4,0,z)
    spawnAtGround("eyeplant",x,0,z+4)
    spawnAtGround("eyeplant",x,0,z-4)

    if not RB_TECH_DISABLED then
        local rl = 3
        local angl = 2*PI*math.random()
        spawnAtGround(choose_a_randomblueprint(), rl*math.cos(angl)+x, 0, rl*math.sin(angl)+z)
    end

    local num = 16
    for k = 1, num do
        local r = 1.5
        local angle = k * 2 * PI / num
        spawnAtGround("trap_teeth_maxwell", r*math.cos(angle)+x+4, 0, r*math.sin(angle)+z)
    end

    for k = 1, num do
        local r = 1.5
        local angle = k * 2 * PI / num
        spawnAtGround("trap_teeth_maxwell", r*math.cos(angle)+x-4, 0, r*math.sin(angle)+z)
    end

    for k = 1, num do
        local r = 1.5
        local angle = k * 2 * PI / num
        spawnAtGround("trap_teeth_maxwell", r*math.cos(angle)+x, 0, r*math.sin(angle)+z+4)
    end

    for k = 1, num do
        local r = 1.5
        local angle = k * 2 * PI / num
        spawnAtGround("trap_teeth_maxwell", r*math.cos(angle)+x, 0, r*math.sin(angle)+z-4)
    end
end

local function mushroomtree_trap(inst, player)                 -- 蘑菇树陷阱
    player:StartThread(function()
        local items = data.multimushtree
        local x,y,z = player.Transform:GetWorldPosition()
        circular(player,3,8,items) 
        Sleep(1)
        spawnAtGround("sporecloud",x,0,z)
	end)    
end

local function monster_spider_circle(inst, player)                  --蜘蛛圈
    local items = data.mymulti_spider
    circular(player,6,10,items,function(inst, target)
    	if target ~= nil and inst.components.combat then
    		inst.components.combat:SuggestTarget(target) --仇恨
    	end

        if not RB_TECH_DISABLED and math.random()<0.05 and inst.components.lootdropper then   --每只蜘蛛5%掉蓝图
            inst.components.lootdropper:AddChanceLoot(choose_a_randomblueprint(),1)
        end
	end)
end

local function ice_road (inst, player)                 -- 雪花特效    
    player:StartThread(function()
        local num = 60
        for k = 1, num do
            local x,y,z = player.Transform:GetWorldPosition()
            spawnAtGround("crab_king_icefx", x, 0, z)
            Sleep(0.5)
        end
        local u,v,w = player.Transform:GetWorldPosition()
        local ents = TheSim:FindEntities(u, v, w, 2, {"freezable"}, { "FX", "NOCLICK", "DECOR", "INLIMBO" })
		for i,v in pairs(ents) do
			if v.components.freezable then
				v.components.freezable:AddColdness(6)
			end
		end
        local fx = SpawnPrefab("crabking_ring_fx")
        fx.Transform:SetPosition(u, v, w)
	end)
	-- announce(player, "雪花特效")
end

local function shield_trap (inst, player)                 -- 影袭陷阱（就是织影者的那个无敌弹开的圈）    
    player:StartThread(function()
        local num = 30
        Sleep(0.1)
        for k = 1, num do
            local x,y,z = player.Transform:GetWorldPosition()
            spawnAtGround("stalker_shield", x, 0, z)
            Sleep(0.1)
        end
	end)
end

local function yueling_trap (inst, player)                 -- 月灵陷阱    
    player:StartThread(function()
        local num = 15
        Sleep(0.1)
        for k = 1, num do
            local x,y,z = player.Transform:GetWorldPosition()
            spawnAtGround("gestalt_alterguardian_projectile", x, 0, z)
            Sleep(0.3)
        end
	end)
end
--[[
local function forsomegoodstogive_weapen (inst, player)            --给与一些武器
    local prefab = inst.prefab
    local items = nil

    if prefab == "treasurechest" then
        items = data.chest_weapen.weapen
    end

    if inst.components.workable then inst:RemoveComponent("workable") end --不能被敲
    if inst.components.burnable then inst:RemoveComponent("burnable") end --移除燃烧属性   
    inst.persists = false --退出时不会保存
    inst:DoTaskInTime(30, inst.Remove) --到30s清理掉
    -- announce(player, inst:GetDisplayName())
    if items == nil and type(items) ~= "table" and #items <= 0 then return end
    for i=1,math.random(3,6) do
        local giveItem = SpawnPrefab(items[math.random(#items)])
        SetSpellCB(giveItem,player)
        if inst.components.container then --箱子容器组件存在，添加到箱子里
            inst.components.container:GiveItem(giveItem)
        end  
    end
    for i=1,math.random(1,4) do
        local giveItem = SpawnPrefab("lifeinjector")
        if inst.components.container then 
            inst.components.container:GiveItem(giveItem)
        end  
    end
    TheNet:Announce(player:GetDisplayName().." 钓到了 武器补给箱")
end

local function forsomegoodstogive_armor (inst, player)              --给予一些护甲
    local prefab = inst.prefab
    local items = nil

    if prefab == "treasurechest" then
        items = data.chest_armor.armor
    end

    if inst.components.workable then inst:RemoveComponent("workable") end --不能被敲
    if inst.components.burnable then inst:RemoveComponent("burnable") end --移除燃烧属性   
    inst.persists = false --退出时不会保存
    inst:DoTaskInTime(30, inst.Remove) --到30s清理掉
    -- announce(player, inst:GetDisplayName())
    if items == nil and type(items) ~= "table" and #items <= 0 then return end
    for i=1,math.random(3,6) do
        local giveItem = SpawnPrefab(items[math.random(#items)])
        SetSpellCB(giveItem,player)
        if inst.components.container then --箱子容器组件存在，添加到箱子里
            inst.components.container:GiveItem(giveItem)
        end  
    end
    for i=1,math.random(1,4) do
        local giveItem = SpawnPrefab("lifeinjector")
        if inst.components.container then 
            inst.components.container:GiveItem(giveItem)
        end  
    end
    TheNet:Announce(player:GetDisplayName().." 钓到了 护甲补给箱")
end

local function forsomegoodstogive_goods (inst, player)              --给予一些物资
    local prefab = inst.prefab
    local items = nil

    if prefab == "treasurechest" then
        items = data.chest_goods.goods
    end

    if inst.components.workable then inst:RemoveComponent("workable") end --不能被敲
    if inst.components.burnable then inst:RemoveComponent("burnable") end --移除燃烧属性   
    inst.persists = false --退出时不会保存
    inst:DoTaskInTime(30, inst.Remove) --到30s清理掉
    -- announce(player, inst:GetDisplayName())
    if items == nil and type(items) ~= "table" and #items <= 0 then return end
    for i=1,8 do
        local giveItem = SpawnPrefab(items[math.random(#items)])
        if inst.components.container then --箱子容器组件存在，添加到箱子里
            inst.components.container:GiveItem(giveItem)
        end  
    end
    for i=1,3 do
        local giveItem = SpawnPrefab("lifeinjector")
        if inst.components.container then 
            inst.components.container:GiveItem(giveItem)
        end  
    end
    TheNet:Announce(player:GetDisplayName().." 钓到了 物资补给箱")
end
--]]

--[[
local function rockfall_trap(inst, player)         --测试落草
player:StartThread(function()
    local x,y,z = player.Transform:GetWorldPosition()
    local num = 20
    for k = 1, num do
        local r = 2*math.random()
        local angle = k * 2 * PI / num
        DropItem_fr("cutgrass", r*math.cos(angle)+x, y+20, r*math.sin(angle)+z, 3, 0, 20*FRAMES, nil, nil, nil)
    end
end)
end
--]]

local function goldnugget_fall_fuli(inst, player)         --落金子，被砸到扣30点血
player:StartThread(function()
    local num = 6  
    for k = 1, num do
        local x,y,z = player.Transform:GetWorldPosition()
        DropItem_fr("goldnugget", x, y+13, z, 1.5, 30, 8*FRAMES, nil, nil, nil)
        Sleep(1)
    end
end)
end

local function alterguardian_laser_b(inst, player, target) --相控阵激光 放射螺旋

    local al = SpawnPrefab("alterguardian_laser")
    al.Transform:SetPosition(player.Transform:GetWorldPosition())
    al:Trigger(0.65)
    player:StartThread(function()
        local def_a = 0.05*PI
        for i = 2, 12 do
            circular(player,i,10,{"alterguardian_laser"},function(inst2,p,i) inst2:Trigger() end, true, true, 1, def_a)
            def_a = def_a + (0.05*PI)
            Sleep(.05)
        end
    end)
end

local function alterguardian_laser_c(inst, player, target) --相控阵激光 椭圆

    local al = SpawnPrefab("alterguardian_laser")
    al.Transform:SetPosition(player.Transform:GetWorldPosition())
    al:Trigger(0.65)
    circularE(player,7,3,25,{"alterguardian_laser"},function(inst2,p,i) inst2:Trigger(i*FRAMES) end, true, true)
    circularE(player,3,7,25,{"alterguardian_laser"},function(inst2,p,i) inst2:Trigger(i*FRAMES) end, true, false)
end

local function alterguardian_laser_d(inst, player, target) --相控阵激光 交叉网
    player:StartThread(function()
        local x,y,z = player.Transform:GetWorldPosition()
        Sleep(1)
        for i = -9, 9, 1 do
            for k = -9, 9, 3 do
                local al = SpawnPrefab("alterguardian_laser")
                local ar = SpawnPrefab("alterguardian_laser")
                al.Transform:SetPosition(x+k,y,z+i)
                ar.Transform:SetPosition(x+i,y,z+k)
                al:Trigger()
                ar:Trigger()
            end
            Sleep(.05)
        end
        Sleep(1)
        for i = -9, 9, 1 do
            for k = -9, 9, 3 do
                local al = SpawnPrefab("alterguardian_laser")
                local ar = SpawnPrefab("alterguardian_laser")
                al.Transform:SetPosition(x-k,y,z-i)
                ar.Transform:SetPosition(x-i,y,z-k)
                al:Trigger()
                ar:Trigger()
            end
            Sleep(.05)
        end
    end)
end
------------------------------------------------------------------
-- 蓝图雨
local function blueprint_rain(inst, player)         
    if RB_TECH_DISABLED then return end
    player:StartThread(function()
        local x,y,z = player.Transform:GetWorldPosition()
        local num = math.random(15,30)
        for k = 1, num do
            local r = 15*math.random()
            local angle = k * 2 * PI / num
            local angl = angle*math.random(1,6)
            DropItem_fr(choose_a_randomblueprint(), r*math.cos(angl)+x, y+20, r*math.sin(angl)+z, 0, 0, 30*FRAMES, nil, nil, nil, true, 2.2)
            Sleep(1)
        end
    end)
end
-- 落蓝图，被砸到扣200点血
local function blueprint_fall (inst, player)         
    if RB_TECH_DISABLED then return end
    player:StartThread(function()
        local num = math.random(3,6)  
        for k = 1, num do
            local x,y,z = player.Transform:GetWorldPosition()
            DropItem_fr(choose_a_randomblueprint(), x, y+13, z, 1, 200, math.random(6,10)*FRAMES, nil, nil, nil, true, 3.5)
            Sleep(1)
        end
    end)
end
-- 眼疾手快，火药陷阱，中间放一个蓝图
local function blueprint_trap_gunpowder (inst,player)       
    if RB_TECH_DISABLED then return end
    circular(inst,2.5,4,{"gunpowder"},function(inst, target)
        if inst.components.burnable then
			inst.components.burnable:Ignite(true)
		end
    end)

    local x, y, z = inst.Transform:GetWorldPosition()

    local a_blueprint = SpawnPrefab(choose_a_randomblueprint())
    a_blueprint.Transform:SetPosition(x, y, z)

    a_blueprint:DoTaskInTime(2, function ()
        if a_blueprint.components.burnable and a_blueprint.components.inventoryitem.owner == nil then
			a_blueprint.components.burnable:Ignite(true)
		end
    end)
end
-- 陷阱箱
local function chest_trap (inst,player)       
    local x, y, z = inst.Transform:GetWorldPosition()
    local trap_chest = SpawnPrefab("treasurechest")
    SetSpellCB(trap_chest,player)   --换皮肤
    trap_chest.Transform:SetPosition(x, y, z)   --转移到风滚草被打开的位置

    trap_chest:AddTag("is_trapchest")

    if trap_chest.components.workable then trap_chest:RemoveComponent("workable") end --不能被敲
    if trap_chest.components.burnable then trap_chest:RemoveComponent("burnable") end --移除燃烧属性   
    trap_chest.persists = false --退出时不会保存

    local give_items = data.chest_trap

    if trap_chest.components.container then
        for i=1,math.random(6,9) do
            if not RB_TECH_DISABLED and math.random()<0.25 then  --每个物品都有25%被替换为一个受限制的蓝图
                local giveItem = SpawnPrefab(choose_a_randomblueprint())
                trap_chest.components.container:GiveItem(giveItem)
            else
                local giveItem = SpawnPrefab(give_items[math.random(#give_items)])
                trap_chest.components.container:GiveItem(giveItem)
            end
        end
    end 
    
    trap_chest:DoTaskInTime(480, trap_chest.Remove)  --一天后自动消失
end
-- 物资箱
local function chest_goods (inst,player)       
    local x, y, z = inst.Transform:GetWorldPosition()
    local trap_chest = SpawnPrefab("treasurechest")
    SetSpellCB(trap_chest,player)   --换皮肤
    trap_chest.Transform:SetPosition(x, y, z)   --转移到风滚草被打开的位置

    -- trap_chest:AddTag("is_trapchest")

    if trap_chest.components.workable then trap_chest:RemoveComponent("workable") end --不能被敲
    if trap_chest.components.burnable then trap_chest:RemoveComponent("burnable") end --移除燃烧属性   
    trap_chest.persists = false --退出时不会保存

    local give_items = data.chest_goods.goods

    if trap_chest.components.container then
        for i=1,math.random(3,6) do
            local the_giveitem = give_items[math.random(#give_items)]

            if the_giveitem == "walrus_tusk" then   --是象牙的话只给一个
                local giveItem = SpawnPrefab(the_giveitem)
                trap_chest.components.container:GiveItem(giveItem)
            else
                for k = 1, math.random(1,3) do
                    local giveItem = SpawnPrefab(the_giveitem)
                    trap_chest.components.container:GiveItem(giveItem)
                end
            end
        end

        for i=1,math.random(1,3) do
            local giveItem = SpawnPrefab("lifeinjector")
            trap_chest.components.container:GiveItem(giveItem)
        end
        if not RB_TECH_DISABLED and math.random()<0.5 then  --50%给一个蓝图
            local giveItem = SpawnPrefab(choose_a_randomblueprint())
            trap_chest.components.container:GiveItem(giveItem)
        end 
    end
    trap_chest:DoTaskInTime(30, trap_chest.Remove)  --30s后自动消失
end
-- 护甲箱
local function chest_armor (inst,player)       
    local x, y, z = inst.Transform:GetWorldPosition()
    local trap_chest = SpawnPrefab("treasurechest")
    SetSpellCB(trap_chest,player)   --换皮肤
    trap_chest.Transform:SetPosition(x, y, z)   --转移到风滚草被打开的位置

    -- trap_chest:AddTag("is_trapchest")

    if trap_chest.components.workable then trap_chest:RemoveComponent("workable") end --不能被敲
    if trap_chest.components.burnable then trap_chest:RemoveComponent("burnable") end --移除燃烧属性   
    trap_chest.persists = false --退出时不会保存

    local give_items = data.chest_armor.armor

    if trap_chest.components.container then
        for i=1,math.random(3,6) do
            local giveItem = SpawnPrefab(give_items[math.random(#give_items)])
            SetSpellCB(giveItem,player)   --换皮肤
            trap_chest.components.container:GiveItem(giveItem)
        end
        -- 给几个强心针
        for i=1,math.random(1,3) do
            local giveItem = SpawnPrefab("lifeinjector")
            trap_chest.components.container:GiveItem(giveItem)
        end
        if not RB_TECH_DISABLED and math.random()<0.5 then  --50%给一个蓝图
            local giveItem = SpawnPrefab(choose_a_randomblueprint())
            trap_chest.components.container:GiveItem(giveItem)
        end 
    end
    trap_chest:DoTaskInTime(30, trap_chest.Remove)  --30s后自动消失
end
-- 武器箱
local function chest_weapon (inst,player)       
    local x, y, z = inst.Transform:GetWorldPosition()
    local trap_chest = SpawnPrefab("treasurechest")
    SetSpellCB(trap_chest,player)   --换皮肤
    trap_chest.Transform:SetPosition(x, y, z)   --转移到风滚草被打开的位置

    -- trap_chest:AddTag("is_trapchest")

    if trap_chest.components.workable then trap_chest:RemoveComponent("workable") end --不能被敲
    if trap_chest.components.burnable then trap_chest:RemoveComponent("burnable") end --移除燃烧属性   
    trap_chest.persists = false --退出时不会保存

    local give_items = data.chest_weapen.weapen

    if trap_chest.components.container then
        for i=1,math.random(3,6) do
            local giveItem = SpawnPrefab(give_items[math.random(#give_items)])
            SetSpellCB(giveItem,player)   --换皮肤
            trap_chest.components.container:GiveItem(giveItem)
        end
        -- 给几个强心针
        for i=1,math.random(1,3) do
            local giveItem = SpawnPrefab("lifeinjector")
            trap_chest.components.container:GiveItem(giveItem)
        end
        if not RB_TECH_DISABLED and math.random()<0.5 then  --50%给一个蓝图
            local giveItem = SpawnPrefab(choose_a_randomblueprint())
            trap_chest.components.container:GiveItem(giveItem)
        end 
    end
    trap_chest:DoTaskInTime(30, trap_chest.Remove)  --30s后自动消失
end
-- 蓝图箱
local function chest_blueprint (inst,player)       
    if RB_TECH_DISABLED then return end
    local x, y, z = inst.Transform:GetWorldPosition()
    local trap_chest = SpawnPrefab("treasurechest")
    SetSpellCB(trap_chest,player)   --换皮肤
    trap_chest.Transform:SetPosition(x, y, z)   --转移到风滚草被打开的位置

    -- trap_chest:AddTag("is_trapchest")

    if trap_chest.components.workable then trap_chest:RemoveComponent("workable") end --不能被敲
    if trap_chest.components.burnable then trap_chest:RemoveComponent("burnable") end --移除燃烧属性   
    trap_chest.persists = false --退出时不会保存

    if trap_chest.components.container then
        for i = 1, math.random(4,8) do
            local giveItem = SpawnPrefab(choose_a_randomblueprint())
            trap_chest.components.container:GiveItem(giveItem)
        end
    end
    trap_chest:DoTaskInTime(30, trap_chest.Remove)  --30s后自动消失
end
-------------------------------------------------------------------
--一次性建造建筑的机会
local function get_random_builditem ()
    local r_list = {
        "cookpot",
        "icebox",
        "birdcage",
        "lightning_rod",
        "firesuppressor",
        "saltbox",
        "wardrobe",
        "nightlight",
        "cartographydesk",
        "sculptingtable",
    }
    return r_list[math.random(#r_list)]
end
local function AddBiuld_bl(inst,recname)
	if inst.components.builder then 
		local recipe = GetValidRecipe()
		inst.components.builder:AddRecipe(recname)
		-- inst.components.builder:UnlockRecipe(recname)
		inst.components.builder:ActivateCurrentResearchMachine(recipe)
		
		local materials = inst.components.builder:GetIngredients(recname)
        local wetlevel = inst.components.builder:GetIngredientWetness(materials)
        inst.components.builder.buffered_builds[recname] = wetlevel
		inst.replica.builder:SetIsBuildBuffered(recname, true)
	end
end

-- local function remove_re_bl(inst,recname)
-- 	if inst.components.builder then 
-- 		local recipe = GetValidRecipe()
--         local self_build = inst.components.builder
--         if self_build.current_prototyper ~= nil and
--             self_build.current_prototyper.components.prototyper ~= nil then
--                 self_build.current_prototyper.components.prototyper:TurnOff(self_build.inst)
--         end
-- 		inst.components.builder:ActivateCurrentResearchMachine(recipe)
-- 	end
-- end

local function is_knowrecipe (player,item)
    if player.components.builder then
        if player.components.builder:KnowsRecipe(item) or
            not player.components.builder:CanLearn(item) then
                return true
        else
                return false
        end
    end
end

local function onetimes_bulid (inst,player)
    if player ~= nil then
        local b_it = get_random_builditem()
        local is_k = is_knowrecipe(player,b_it)
        -- if is_k then
        --     TheNet:Announce(player:GetDisplayName().." 之前就知道此配方")
        -- else
        --     TheNet:Announce(player:GetDisplayName().." 之前不知道此配方")
        -- end
        -- AddBiuld(worker,string.sub(randomthing, strb+1, string.len(randomthing)))
        AddBiuld_bl(player,b_it)
        local function b_tset(inst,data)
            -- if data and data.item and not data.item.OnBuiltFn then
            --     TheNet:Announce(player:GetDisplayName().." 制作了 "..data.item:GetDisplayName())  
            -- end
            if data.item.prefab == b_it then
                -- TheNet:Announce(" 结束监听！ ")
                if player.components.builder and player.components.builder.recipes ~= nil then
                    -- TheNet:Announce(player:GetDisplayName().." 启用检测配方表 ")
                    for k, v in pairs(player.components.builder.recipes) do
                        if v ==  b_it then
                            -- TheNet:Announce(" 检测到应删除配方 ")
                            table.remove(player.components.builder.recipes,k)

                            -- if player.components.builder.buffered_builds then
                            --     TheNet:Announce(" 检测到应删除配方11 ")
                            --     player.components.builder.buffered_builds[b_it] = nil
                            -- end

                            -- if player.replica.builder then
                            --     TheNet:Announce(" 检测到应删除配方111 ")
                            --     player.replica.builder:SetIsBuildBuffered(b_it, false)
                            -- end
                            -- if player.components.builder.current_prototyper.components.prototyper then
                            --     TheNet:Announce(" 检测到应删除配方111 ")
                            --     player.components.builder.current_prototyper.components.prototyper:TurnOff(b_it)
                            -- end
                        end
                    end
                end
                inst:RemoveEventCallback("buildstructure",b_tset)
            end
        end

        if not is_k then
            player:ListenForEvent("buildstructure", b_tset)
        end
    end
end
-------------------------------------------------------------------
local function a_random_blueprint (inst, player)		--根据位置生成随机一个受限制的蓝图
    if RB_TECH_DISABLED then return end

    local x, y, z = inst.Transform:GetWorldPosition()

    local a_blueprint = SpawnPrefab(choose_a_randomblueprint())
    a_blueprint.Transform:SetPosition(x, y, z)

    local picker_name = player and player:GetDisplayName() or "???"
    local item_name = a_blueprint.name or STRINGS.RB_UnknownItem
    TheNet:Announce(picker_name .. STRINGS.RB_FoundItem .. item_name)
end
-------------------------------------------------------------------


-------------------------------------------------------------------
-- 吞噬者背包
-- 检查是否通过公告校验
local function CheckDevPack(picker)
    -- 吞噬者背包因为需要判断是否已经拥有，已拥有则换成背包升级物品，就不需要公告
    if not picker or not picker:HasTag("player") then
        return nil  -- 如果不是玩家，默认允许生成，运气好到这种程度就不要阻止了
    end
    
    -- 检查装备栏
    if picker.components.inventory.equipslots then
        for _, item in pairs(picker.components.inventory.equipslots) do
            if item and item.prefab == "devourer_pack" then
                return item
            end
        end
    end
    
    return nil
end
local function devourer_pack(inst, player)
    local picker_name = player and player:GetDisplayName() or "???"-- 获取玩家名字
    local x, y, z = inst.Transform:GetWorldPosition()-- 获取风滚草位置
    local announceStr = STRINGS.RB_DevourerPack
    local itemname = "devourer_pack"
    local pack = CheckDevPack(player)
    if pack then
        announceStr = STRINGS.RB_DEVPACK_UPGRADE
        local upgrade_items = {}
        local all_upgrade_items = {}
        -- 生成吞噬者背包升级物品
        if pack.components.devourer and pack.components.devourer.upgrade_effects then
            for prefab, effect in pairs(pack.components.devourer.upgrade_effects) do
                table.insert(all_upgrade_items, prefab)
                local shouldUpgrade = effect.show and ((not effect.enab) or (effect.max and effect.cur and effect.max > effect.cur)) 
                                            and effect.hp == nil and effect.sanity == nil and effect.hunger == nil
                if shouldUpgrade then
                    table.insert(upgrade_items, prefab)
                end
            end
        end
        if #upgrade_items > 0 then
            itemname = upgrade_items[math.random(#upgrade_items)]
        elseif #all_upgrade_items > 0 then
            itemname = all_upgrade_items[math.random(#all_upgrade_items)]
        end
        print("itemname update", itemname)
    end
    -- 生成吞噬者背包/升级物品
    local devour_item = SpawnPrefab(itemname)
    if devour_item then 
        -- 定位生成位置
        devour_item.Transform:SetPosition(x, y, z)
        TheNet:Announce(picker_name..STRINGS.RB_FoundItem..announceStr)
    else -- 避免报错
        a_random_blueprint(inst, player)
    end
end
-------------------------------------------------------------------

return {
    -- onAddHun = onAddHun, -- 啜食
    -- onAddSan = onAddSan, -- 降智
    -- turkey = turkey, --毒计？鸡
    -- dropequip = dropequip, --卸甲归田
    -- stashloot = stashloot, --遗失宝藏
    -- rabbiteater = rabbiteater, --兔吃曼草
    -- transformation = transformation, --移形换影
    -- ascension = ascension, --升天
    -- allfreezable = allfreezable, --大范围冰冻
    -- frograin = frograin, --青蛙雨
    Init = Init,
	devourer_pack = devourer_pack, -- 超级大奖
    -- debrisitems = debrisitems, --奇怪的雨
	campfirecircle = campfirecircle, -- 营火晚会
    maxwellcircle = maxwellcircle, -- 犬牙陷阱圈
    lightningTarget = lightningTarget, -- 天雷陷阱
    onAddHp = onAddHp, -- 流血
    hedgehounds = hedgehounds, --蔷薇陷阱
    alterguardian_laser = alterguardian_laser, --相控阵激光
    ------
    tentacle_trap = tentacle_trap, --触手陷阱
    bloody_kiss = bloody_kiss, --蚊子陷阱
    perf_lie = perf_lie, --完美欺诈
    special_IKUN = special_IKUN, --你干嘛哎呦
    firewall_trap = firewall_trap,
    tornado_trap = tornado_trap,
    fire_trap = fire_trap,
    meteor_shower = meteor_shower,
    fire_gunpowdercircle_trap = fire_gunpowdercircle_trap,
    water_trap = water_trap,
    sandspike_trap = sandspike_trap,
    bone_trap = bone_trap,
    --test_trap = test_trap,
    root_trap = root_trap,
    wave_trap = wave_trap,
    moonspike_trap = moonspike_trap,
    spore_trap = spore_trap,
    light_farm = light_farm,
    evilflower_farm = evilflower_farm,
    lichen_farm = lichen_farm,
    bluebarry_farm = bluebarry_farm,
    big_trap = big_trap,
    mushroombomb_trap = mushroombomb_trap,
    jiuzhuandachang = jiuzhuandachang,
    e_bone_trap = e_bone_trap,
    tentacle_arm_trap = tentacle_arm_trap,
    keepsandspike_trap = keepsandspike_trap,
    fireandice_trap = fireandice_trap,
    ice_trap = ice_trap,
    ice_road = ice_road, 
    mushroomtree_trap = mushroomtree_trap,
    f_bone_trap = f_bone_trap,
    g_bone_trap = g_bone_trap,
    monster_spider_circle = monster_spider_circle,
    shield_trap = shield_trap,
    yueling_trap = yueling_trap,
    ghost_trap = ghost_trap,
    maxwellcircle_A = maxwellcircle_A,
    maxwellcircle_B = maxwellcircle_B,
    moonspike_trap_c = moonspike_trap_c,
    alterguardian_laser_b = alterguardian_laser_b,
    alterguardian_laser_c = alterguardian_laser_c,
    alterguardian_laser_d = alterguardian_laser_d,
    a_random_blueprint = a_random_blueprint,
    ------
    blueprint_trap_gunpowder = blueprint_trap_gunpowder,
    blueprint_rain = blueprint_rain,
    goldnugget_fall_fuli = goldnugget_fall_fuli,
    blueprint_fall = blueprint_fall,
    chest_trap = chest_trap,
    chest_goods = chest_goods,
    chest_armor = chest_armor,
    chest_weapon = chest_weapon,
    chest_blueprint = chest_blueprint,
    onetimes_bulid = onetimes_bulid,
    ------
}