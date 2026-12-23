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
	
	if find_elment_intable(need_rdtab,r_blueprint_name) and (math.random()<0.1) then	--如果是要限制的物品，只有10%直接生成，否则重新筛一个
		r_blueprint_name = (#bl_allrecipes > 0 and bl_allrecipes[math.random(#bl_allrecipes)].name) or "unknown"
	end

    return r_blueprint_name.."_blueprint"
end
---------------
local announce_list = {
    "koalefant_winter", --冬象
    "koalefant_summer", --夏象
    "warg", --座狼
    "spat", --刚羊
    "gingerbreadwarg",--姜饼座狼
    "mutatedwarg", --附身座狼
    "claywarg", --黏土座狼
}

local announce_qianzhui = {}
for i, v in ipairs(STRINGS.RB_PrefixList) do
    table.insert(announce_qianzhui, {qianzhui = v})
    -- 为特殊前缀添加奖励标记
    if i == 26 or i == 27 or i == 28 then
        announce_qianzhui[#announce_qianzhui].award_qianzhui = i - 25
    elseif i == 44 then
        announce_qianzhui[#announce_qianzhui].award_qianzhui = 1
    end
end

local announce_houzhui = {}
for i, v in ipairs(STRINGS.RB_SuffixList) do
    table.insert(announce_houzhui, {houzhui = v})
    -- 为特殊后缀添加奖励标记
    if i == 12 then
        announce_houzhui[#announce_houzhui].award_houzhui = 1
    end
end

local function get_attacker(data)
    return data and data.attacker and data.attacker:GetDisplayName() or STRINGS.RB_UnknownPlayer
end

local function award_attacker(data,num)
    -- 关闭「禁止科技」时，不发放随机蓝图奖励
    if TUNING.RB_DISABLE_TECH == false then
        return
    end
    if data and data.attacker then
        for i = 1, num do
            if data.attacker.components.inventory and data.attacker:HasTag("player") then
                local award_blueprint = SpawnPrefab(choose_a_randomblueprint())
                data.attacker.components.inventory:GiveItem(award_blueprint)
            end
        end
        TheNet:Announce(STRINGS.RB_AwardMessage:format(get_attacker(data), num))
    end
end

for i, v in pairs(announce_list) do
    AddPrefabPostInit(v, function(inst)
        if not GLOBAL.TheWorld.ismastersim then
            return inst
        end
        inst:ListenForEvent("death", function(inst,data)
            inst:ListenForEvent("attacked", function(inst,data)
                local kill_qianzhui = announce_qianzhui[math.random(#announce_qianzhui)]
                local kill_houzhui = announce_houzhui[math.random(#announce_houzhui)]

                TheNet:Announce(kill_qianzhui.qianzhui.." "..inst:GetDisplayName().." 被"..get_attacker(data)..kill_houzhui.houzhui)
            
                local award_num = 0
                if kill_houzhui.award_houzhui then
                    award_num = award_num + kill_houzhui.award_houzhui
                end
            
                if kill_qianzhui.award_qianzhui ~= nil then
                    award_num = award_num + kill_qianzhui.award_qianzhui
                end

                if award_num>0 then
                    award_attacker(data,award_num)
                end
            end)
        end)
    end)
end

-- local change_loots_list = {
--     "koalefant_winter", --冬象
--     "koalefant_summer", --夏象
-- }

-- for k, v in pairs(change_loots_list) do
--     AddPrefabPostInit(v, function(inst)
--         if inst.components.lootdropper then
--             if v == "koalefant_summer" then
--                 inst.components.lootdropper:SetLoot({"meat","meat","meat","trunk_summer"})
--                 inst.components.lootdropper:AddChanceLoot(choose_a_randomblueprint(),1)
--             else
--                 inst.components.lootdropper:SetLoot({"meat","meat","meat","trunk_winter"})
--                 inst.components.lootdropper:AddChanceLoot(choose_a_randomblueprint(),1)
--             end
--         end
--     end)
-- end

-- local announce_list_boss = {
--     "lordfruitfly",		--果蝇王
--     "toadstool",		--毒菌蛤蟆
-- 	"toadstool_dark",	--黑暗毒菌蛤蟆
--     "malbatross",		--邪天翁
-- 	"crabking",			--帝王蟹
-- 	"stalker_forest",	--森林守护者
-- 	"stalker",			--复活的骨架
-- 	"stalker_atrium",	--织影者
--     "eyeofterror",		--恐怖之眼
-- 	"twinofterror1",	--激光眼
-- 	"twinofterror2",	--魔焰眼
--     "alterguardian_phase1",	--天体英雄1
-- 	"alterguardian_phase2",	--天体英雄2
-- 	"alterguardian_phase3",	--天体英雄3
--     "walrus",			--海象
--     "spiderqueen",		--蜘蛛女王
--     "shadow_rook",		--暗影战车
--     "shadow_bishop",	--暗影主教
--     "shadow_knight",	--暗影骑士
-- 	"antlion",			--蚁狮
-- 	"deerclops",		--巨鹿
-- 	"bearger",			--熊灌
-- 	"moose",			--鹿鸭
-- 	"minotaur",			--犀牛
-- 	"klaus",			--克劳斯
-- 	"beequeen",			--蜂后
-- 	"dragonfly",		--龙蝇
--     "chester",			--小妾
-- 	"hutch",			--哈奇
-- 	"friendlyfruitfly",	--友好果蝇
--     "glommer",			--格罗姆
-- }

-- for i, v in pairs(announce_list_boss) do
--     AddPrefabPostInit(v, function(inst)
--         if not GLOBAL.TheWorld.ismastersim then
--             return inst
--         end
--         inst:ListenForEvent("death", function(inst,data)
--             if v == "klaus" then
--                 if inst.r_b == nil then
--                     inst.r_b = 0
--                 end
--                 inst.r_b = inst.r_b + 1
--             end

--             inst:ListenForEvent("attacked", function(inst,data)
--                 if v ~= "klaus" then
--                     TheNet:Announce(STRINGS.RB_KillMessage:format(inst:GetDisplayName(), get_attacker(data)))
--                 else
--                     if inst.r_b and inst.r_b == 2 then
--                         TheNet:Announce(STRINGS.RB_KillMessage:format(inst:GetDisplayName(), get_attacker(data)))
--                     end
--                 end
--             end)
--         end)
--     end)
-- end

-- AddPrefabPostInit("daywalker", function(inst)   --梦魇疯猪单独弄一下
--     if not GLOBAL.TheWorld.ismastersim then
--         return inst
--     end
--     inst:ListenForEvent("headtrackingdirty", function (inst,data)   --疯猪被杀不是死亡事件，而是这个
--         if inst.r_b == nil then
--             inst.r_b = 0
--         end
--         inst.r_b = inst.r_b + 1

--         inst:ListenForEvent("attacked", function (inst,data)    --监听死亡前一刻攻击它的人
--             if inst.r_b ~= nil then
--                 if  inst.components.health and inst.components.health.currenthealth ~= nil then
--                     if inst.components.health.currenthealth <= 1 then
--                         TheNet:Announce(inst:GetDisplayName().." 被 "..get_attacker(data).."击杀！")
--                     end
--                 end
--             end
--             -- if inst.r_b and inst.r_b == 2 then
--             --     TheNet:Announce(inst:GetDisplayName().." 被 "..get_attacker(data).."击杀！")
--             -- end
--         end)
--     end)
-- end)

---------------------树精调整
local function GetGrowthStages_bl(inst) --手动写一下设置树精尺寸函数，官方的太复杂，不太会用
    if inst.components.growable.stage == 1 then
        return 0.75
    elseif inst.components.growable.stage == 2 then
        return 1
    elseif inst.components.growable.stage == 3 then
        return 1.25
    end
end

local function spawn_leif_bl(target)
    --assert(GetBuild(target).leif ~= nil)
    if target.prefab == "evergreen" then
        local leif = SpawnPrefab("leif")
            
        leif:SetLeifScale(GetGrowthStages_bl(target))--target.leifscale
        leif.AnimState:SetMultColour(target.AnimState:GetMultColour())
    
        if target.chopper ~= nil then
            leif.components.combat:SuggestTarget(target.chopper)
        end

        local x, y, z = target.Transform:GetWorldPosition()
        target:Remove()

        leif.Transform:SetPosition(x, y, z)
        leif.sg:GoToState("spawn")
        leif:AddTag("been_called")

    elseif target.prefab == "evergreen_sparse" then
        local leif = SpawnPrefab("leif_sparse")
            
        leif:SetLeifScale(GetGrowthStages_bl(target))--target.leifscale
        leif.AnimState:SetMultColour(target.AnimState:GetMultColour())
    
        if target.chopper ~= nil then
            leif.components.combat:SuggestTarget(target.chopper)
        end

        local x, y, z = target.Transform:GetWorldPosition()
        target:Remove()

        leif.Transform:SetPosition(x, y, z)
        leif.sg:GoToState("spawn")
        leif:AddTag("been_called")
    end
end

local function TransformIntoLeif_bl(inst, chopper)
    inst.noleif = true
    -- TheNet:Announce("这个树的尺寸为"..tostring(inst.components.growable.stage))
    inst.chopper = chopper
    inst:DoTaskInTime(1 + math.random() * 3, spawn_leif_bl(inst))
end

local LEIFTARGET_MUST_TAGS  = { "tree" }
local LEIFTARGET_ONEOF_TAGS = { "evergreens", "birchnut" }
local LEIFTARGET_CANT_TAGS  = { "leif", "fire", "stump", "burnt", "monster", "FX", "NOCLICK", "DECOR", "INLIMBO" }

local function DelayedStartMonster(inst)
    inst.monster_start_task = nil
    inst:StartMonster()
end

local function SpawnNewLeifs_bl(inst, x, y, z, doer, multiplier)
    local num_spawns = TUNING.LEIF_IDOL_NUM_SPAWNS * (multiplier or 1)

    local ents = TheSim:FindEntities(x, y, z, TUNING.LEIF_IDOL_SPAWN_RADIUS, LEIFTARGET_MUST_TAGS, LEIFTARGET_CANT_TAGS, LEIFTARGET_ONEOF_TAGS)

    for i, ent in ipairs(ents) do
        if inst:CanTransformIntoLeifTest(ent) then
            if ent.TransformIntoLeif ~= nil then
                TransformIntoLeif_bl(ent,doer)
                num_spawns = num_spawns - 1
            elseif ent.StartMonster ~= nil then
                ent.monster_start_task = ent:DoTaskInTime(math.random(1, 4), DelayedStartMonster)
                num_spawns = num_spawns - 1
            end
 
            if num_spawns <= 0 then
                break
            end
        end
    end

    return ents, num_spawns
end

AddPrefabPostInit("leif_idol", function(inst)
    inst.SpawnNewLeifs = SpawnNewLeifs_bl
end)

-- local leif_list = {
--     "leif",				--树精（常青树）
-- 	"leif_sparse",		--树精（粗壮常青树）
-- }

-- for i, v in pairs(leif_list) do
--     AddPrefabPostInit(v, function(inst)
--         if not GLOBAL.TheWorld.ismastersim then
--             return inst
--         end

--         inst:ListenForEvent("death", function(inst,data)
--             inst:ListenForEvent("attacked", function(inst,data)
--                 TheNet:Announce(STRINGS.RB_KillMessage:format(inst:GetDisplayName(), get_attacker(data)))
--                 if inst:HasTag("been_called") then
--                     TheNet:Announce(STRINGS.RB_SummonedLeifMessage)
--                 else
--                     if inst.components.lootdropper then
--                         inst.components.lootdropper:AddChanceLoot(choose_a_randomblueprint(),1)
--                     end
--                 end
--             end)
--         end)
--     end)
-- end