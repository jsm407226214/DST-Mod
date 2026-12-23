local disable_tech = GetModConfigData("disable_tech") -- 禁止科技总开关：关闭则不禁用科技，同时关闭蓝图掉落相关逻辑
if disable_tech == nil then disable_tech = true end
local diaolv = GetModConfigData("lantudiaolv") --蓝图掉落倍率
local jichulantu = GetModConfigData("jichulantu") --是否禁用基础科技
local yuangulantu = GetModConfigData("yuangulantu") --是否禁用远古科技
local modlantu = GetModConfigData("modlantu") -- Mod人物蓝图
local daygift = GetModConfigData("daygift") -- 每日惊喜

modimport("scripts/rb_tuning.lua") -- 先加载配置
modimport("scripts/language/language.lua") -- 加载语言包要在配置后面，因为要用到配置的语言设置

Ingredient = GLOBAL.Ingredient
TECH = GLOBAL.TECH
_G = GLOBAL

GLOBAL.setmetatable(env, {__index = function(t, k)
	return GLOBAL.rawget(GLOBAL, k)
end,})

-- 公共工具：蓝图抽取、吞噬者背包升级抽取、礼物打包
modimport("scripts/rb_util.lua")

-- 暗影灯的2x2垃圾箱格子UI动画（随暗夜灯交易配置启用）
if TUNING.RB_NIGHTLIGHT_MODIFY then
	Assets = {
		GLOBAL.Asset("ANIM", "anim/ui_chest_2x2.zip"),
	}
end

local List_Light_blueprint={
	--"lighter",
	"torch",                        --火把
	"campfire",                     --火堆
	"firepit",                      --篝火
	"coldfire",                     --小冷火
	"coldfirepit",                  --大冷火
	"pumpkin_lantern",              --南瓜灯
	"minerhat",                     --矿工帽
	"molehat",                      --鼹鼠帽
    --"wx78module_nightvision",
	"lantern",                      --提灯
    --"wx78module_light",
	"nightstick",                   --晨星
	"nightlight",                   --暗夜灯
	--"winona_spotlight",
	--"dragonflyfurnace",             
	--"mushroom_light",
	--"mushroom_light2",
	--"archive_resonator_item", 
}

local function yuangulantudiaoluo(inst,num)
	if inst.components.lootdropper then
		inst.components.lootdropper:AddRandomLoot('thulecite_blueprint',.003)              --铥矿
		inst.components.lootdropper:AddRandomLoot('nutrientsgoggleshat_blueprint',.003)    --先驱帽
		inst.components.lootdropper:AddRandomLoot('wall_ruins_item_blueprint',.003)        --铥墙
		inst.components.lootdropper:AddRandomLoot('nightmare_timepiece_blueprint',.003)    --噩梦奖章
		inst.components.lootdropper:AddRandomLoot('orangeamulet_blueprint',.003)           --懒人护符
		inst.components.lootdropper:AddRandomLoot('yellowamulet_blueprint',.003)           --磨光护符
		inst.components.lootdropper:AddRandomLoot('greenamulet_blueprint',.003)            --建造护符
		inst.components.lootdropper:AddRandomLoot('orangestaff_blueprint',.003)            --懒人手杖
		inst.components.lootdropper:AddRandomLoot('multitool_axe_pickaxe_blueprint',.003)  --稿斧
		inst.components.lootdropper:AddRandomLoot('greenstaff_blueprint',.003)             --分解法杖
		inst.components.lootdropper:AddRandomLoot('ruinshat_blueprint',.003)               --铥矿头
		inst.components.lootdropper:AddRandomLoot('armorruins_blueprint',.003)             --铥矿甲
		inst.components.lootdropper:AddRandomLoot('ruins_bat_blueprint',.003)              --铥矿棒
		inst.components.lootdropper:AddRandomLoot('eyeturret_item_blueprint',.003)         --眼球塔
		inst.components.lootdropper:AddRandomLoot('yellowstaff_blueprint',.003)            --唤星者法杖
		inst.components.lootdropper:AddRandomLoot('blueprint_craftingset_ruins_builder_blueprint',.003)
		inst.components.lootdropper:AddRandomLoot('blueprint_craftingset_ruinsglow_builder_blueprint',.003)
	end
end

-- local function lantudiaoluo(inst,min,max)--蓝图掉落函数
-- 	if inst.components.lootdropper == nil then return end
-- 	inst.components.lootdropper:AddRandomLoot("blueprint",1)	--by 陶笛：原作者这里其实是加权掉落，就导致像蜘蛛，蝴蝶等掉落蓝图的概率更低
-- 	inst.components.lootdropper.numrandomloot = math.random(min,max)
-- 	if yuangulantu then
-- 		yuangulantudiaoluo(inst)
-- 	end
-- end

-----------------------------------------edit by 陶笛c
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
            return false
        elseif v > 0 then
            hastech = true
        end
    end
    --Exclude TECH.NONE
    return hastech
end

local function lantudiaoluo_2 (inst,min,max)		--从blueprint.lua中提取，蓝图掉落函数
	if inst.components.lootdropper == nil then return end

	local r_blueprint_name = nil
	local bl_allrecipes = {}
    for k, v in pairs(AllRecipes) do
        if IsRecipeValid(v.name) and CanBlueprintRandomRecipe_2(v) then
            -- local known = false
            -- for i, player in ipairs(allplayers) do
            --     if player.components.builder:KnowsRecipe(v) or
            --         not player.components.builder:CanLearn(v.name) then
            --         known = true
            --         break
            --     end
            -- end
            table.insert(bl_allrecipes, v)
        end
    end
    
        -- (#unknownrecipes > 0 and unknownrecipes[math.random(#unknownrecipes)].name) or
        -- (#knownrecipes > 0 and knownrecipes[math.random(#knownrecipes)].name) or
        -- "unknown"

	-- 保存原始的 lootsetfn 和 LootSetupFn
	local original_lootsetfn = inst.components.lootdropper.lootsetfn
	local original_lootsetupfn = inst.components.lootdropper.lootsetupfn
	
	-- 生成要添加的额外掉落
	local extra_loots = {}
	for i=1, math.random(min,max) do
		r_blueprint_name = (#bl_allrecipes > 0 and bl_allrecipes[math.random(#bl_allrecipes)].name) or "unknown"
	
		if find_elment_intable(need_rdtab,r_blueprint_name) and (math.random()<0.1) then	--如果是要限制的物品，只有10%直接生成，否则重新筛一个
			r_blueprint_name = (#bl_allrecipes > 0 and bl_allrecipes[math.random(#bl_allrecipes)].name) or "unknown"
		end
		
		table.insert(extra_loots, r_blueprint_name.."_blueprint")
	end
	
	-- 处理远古科技蓝图
	local include_yuangulantu = yuangulantu
	
	-- 如果有原始的 lootsetfn，替换为新的函数
	if original_lootsetfn then
		inst.components.lootdropper.lootsetfn = function(lootdropper)
			-- 先调用原始的 lootsetfn
			original_lootsetfn(lootdropper)
			
			-- 然后添加额外掉落
			for _, loot in ipairs(extra_loots) do
				lootdropper:AddChanceLoot(loot, 1)
			end
			
			-- 添加远古科技蓝图
			if include_yuangulantu then
				yuangulantudiaoluo(lootdropper.inst)
			end
		end
	-- 如果有原始的 LootSetupFn，替换为新的函数
	elseif original_lootsetupfn then
		inst.components.lootdropper:SetLootSetupFn(function(lootdropper)
			-- 先调用原始的 LootSetupFn
			original_lootsetupfn(lootdropper)
			
			-- 然后添加额外掉落
			for _, loot in ipairs(extra_loots) do
				lootdropper:AddChanceLoot(loot, 1)
			end
			
			-- 添加远古科技蓝图
			if include_yuangulantu then
				yuangulantudiaoluo(lootdropper.inst)
			end
		end)
	-- 如果没有特殊设置函数，直接添加额外掉落
	else
		for _, loot in ipairs(extra_loots) do
			inst.components.lootdropper:AddChanceLoot(loot, 1)
		end
		
		if include_yuangulantu then
			yuangulantudiaoluo(inst)
		end
	end
end

local function choose_a_randomblueprint()	--返回一个受限制的蓝图
    local r_blueprint_name = nil
	local bl_allrecipes = {}

	for k, v in pairs(AllRecipes) do
        if IsRecipeValid(v.name) and CanBlueprintRandomRecipe_2(v) then
            table.insert(bl_allrecipes, v)
        end
    end

	r_blueprint_name = (#bl_allrecipes > 0 and bl_allrecipes[math.random(#bl_allrecipes)].name) or "unknown"
	
	if find_elment_intable(need_rdtab,r_blueprint_name) and (math.random()<0.2) then	--如果是要限制的物品，只有20%直接生成，否则重新筛一个
		r_blueprint_name = (#bl_allrecipes > 0 and bl_allrecipes[math.random(#bl_allrecipes)].name) or "unknown"
	end

    return r_blueprint_name.."_blueprint"
end
-----------------------------------------edit end

local List_ancient_blueprint={
	"thulecite_blueprint",
	"wall_ruins_item_blueprint",
	"nightmare_timepiece_blueprint",
	"orangeamulet_blueprint",
	"yellowamulet_blueprint",
	"greenamulet_blueprint",
	"orangestaff_blueprint",
	"yellowstaff_blueprint",
	"greenstaff_blueprint",
	"multitool_axe_pickaxe_blueprint",
	"nutrientsgoggleshat_blueprint",
	"ruinshat_blueprint",
	"armorruins_blueprint",
	"ruins_bat_blueprint",
	"eyeturret_item_blueprint",
	"blueprint_craftingset_ruins_builder_blueprint",
	"blueprint_craftingset_ruinsglow_builder_blueprint"
}

local randomIndex
local randomEle

local List_ancient_things=
{
	"ruins_plate",--远古家具
	"ruins_bowl",--远古家具
	"ruins_chipbowl",--远古家具
	"ruins_statue_head",--远古雕像
	"ruins_statue_mage",--远古雕像
	"ruins_statue_head_nogem",--远古雕像
	"ruins_statue_mage_nogem",--远古雕像
	"archive_moon_statue",--远古雕像
	"rook_nightmare",--远古战车
	"knight_nightmare",--远古主教
	"bishop_nightmare",--远古骑士
}

local List_add_ancient_things =
{
	"nightmarebeak",	--裂隙出的嘴哥
	"crawlingnightmare",	--裂隙出的影胖
	"monkey",	--穴居猴
	"worm",	--蠕虫
	"slurper", --缀食者
}

--远古科技蓝图（仅在开启禁止科技时生效）
if disable_tech and yuangulantu then
	AddRecipe2("ruinshat",{Ingredient("thulecite", 4), Ingredient("nightmarefuel", 4)},TECH.LOST,{nounlock=false},{"CRAFTING_STATION"})
	AddRecipe2("thulecite",{Ingredient("thulecite_pieces", 6)},TECH.LOST,{nounlock=false},{"CRAFTING_STATION"})
	AddRecipe2("wall_ruins_item",{Ingredient("thulecite", 1)},	TECH.LOST,{nounlock=false, numtogive=6},{"CRAFTING_STATION"})
	AddRecipe2("nightmare_timepiece",{Ingredient("thulecite", 2), Ingredient("nightmarefuel", 2)},TECH.LOST,{nounlock=false},{"CRAFTING_STATION"})
	AddRecipe2("orangeamulet",{Ingredient("thulecite", 2), Ingredient("nightmarefuel", 3), Ingredient("orangegem", 1)},TECH.LOST,{nounlock=false},{"CRAFTING_STATION"})
	AddRecipe2("yellowamulet",{Ingredient("thulecite", 2), Ingredient("nightmarefuel", 3), Ingredient("yellowgem", 1)},TECH.LOST,{nounlock=false},{"CRAFTING_STATION"})
	AddRecipe2("greenamulet",{Ingredient("thulecite", 2), Ingredient("nightmarefuel", 3), Ingredient("greengem", 1)},TECH.LOST,	{nounlock=false},{"CRAFTING_STATION"})
	AddRecipe2("orangestaff",{Ingredient("nightmarefuel", 2), Ingredient("cane", 1), Ingredient("orangegem", 2)},TECH.LOST,{nounlock=false},{"CRAFTING_STATION"})
	AddRecipe2("yellowstaff",{Ingredient("nightmarefuel", 4), Ingredient("livinglog", 2), Ingredient("yellowgem", 2)},TECH.LOST,{nounlock=false},{"CRAFTING_STATION"})
	AddRecipe2("greenstaff",{Ingredient("nightmarefuel", 4), Ingredient("livinglog", 2), Ingredient("greengem", 2)},TECH.LOST,{nounlock=false},{"CRAFTING_STATION"})
	AddRecipe2("multitool_axe_pickaxe",{Ingredient("goldenaxe", 1), Ingredient("goldenpickaxe", 1), Ingredient("thulecite", 2)},TECH.LOST,{nounlock=false},{"CRAFTING_STATION"})
	AddRecipe2("nutrientsgoggleshat",{Ingredient("plantregistryhat", 1), Ingredient("thulecite_pieces", 4), Ingredient("purplegem", 1)},TECH.LOST,{nounlock=false},{"CRAFTING_STATION"})
	AddRecipe2("armorruins",{Ingredient("thulecite", 6), Ingredient("nightmarefuel", 4)},TECH.LOST,{nounlock=false},{"CRAFTING_STATION"})
	AddRecipe2("ruins_bat",{Ingredient("livinglog", 3), Ingredient("thulecite", 4), Ingredient("nightmarefuel", 4)},TECH.LOST,{nounlock=false},{"CRAFTING_STATION"})
	AddRecipe2("eyeturret_item",{Ingredient("deerclops_eyeball", 1), Ingredient("minotaurhorn", 1), Ingredient("thulecite", 5)},TECH.LOST,{nounlock=false},{"CRAFTING_STATION"})
	AddRecipe2("blueprint_craftingset_ruins_builder",{Ingredient("papyrus", 3)},TECH.LOST,{nounlock=false},{"CRAFTING_STATION"})
	AddRecipe2("blueprint_craftingset_ruinsglow_builder",{Ingredient("papyrus", 3)},TECH.LOST,{nounlock=false},{"CRAFTING_STATION"})
	for i,v in ipairs(List_ancient_things) do
		AddPrefabPostInit(v, function(inst)
			if math.random()<.05*diaolv then		
				if inst.components.lootdropper == nil then return end
				randomIndex=math.random(1,#List_ancient_blueprint)
				randomEle=List_ancient_blueprint[randomIndex]
				inst.components.lootdropper:AddChanceLoot(randomEle,1)
			end
		end)
	end

	for i,v in ipairs(List_add_ancient_things) do
		AddPrefabPostInit(v, function(inst)
			if math.random()<.015*diaolv then
				if v == "monkey" and math.random() < 0.5 then	--是猴子的话再降低一次概率
					if inst.components.lootdropper == nil then return end
					randomIndex=math.random(1,#List_ancient_blueprint)
					randomEle=List_ancient_blueprint[randomIndex]
					inst.components.lootdropper:AddChanceLoot(randomEle,1)
				else
					if inst.components.lootdropper == nil then return end
					randomIndex=math.random(1,#List_ancient_blueprint)
					randomEle=List_ancient_blueprint[randomIndex]
					inst.components.lootdropper:AddChanceLoot(randomEle,1)
				end		
			end
		end)
	end

	AddPrefabPostInit("minotaur", function(inst) 
		if inst.components.lootdropper then
			for i = .5,1,.5 do
				randomIndex=math.random(1,#List_ancient_blueprint)
				randomEle=List_ancient_blueprint[randomIndex]
				inst.components.lootdropper:AddChanceLoot(randomEle,i)
			end
		end
	end)
end



-- 特殊生物的固定掉落
local special_drops = {
	["glommer"] = {1, 2},      -- 格罗姆掉落1-2个
	["hutch"] = {1, 1},        -- 哈奇掉落1个
	["chester"] = {1, 1},      -- 切斯特掉落1个
	["koalefant_winter"] = {1, 1},  -- 冬象掉落1个
	["koalefant_summer"] = {1, 1},  -- 夏象掉落1个
	["spat"] = {1, 1},  -- 刚羊掉落1个
	["warg"] = {1, 1},  -- 座狼掉落1个
	["gingerbreadwarg"] = {1, 1},  -- 姜饼座狼掉落1个
	["mutatedwarg"] = {2, 3},  -- 附身座狼掉落2-3个
	["claywarg"] = {1, 1},  -- 黏土座狼掉落1个
	["mutatedbuzzard_gestalt"] = {2, 3},  -- 水晶冠秃鹫掉落2-3个
	["shadow_knight"] = {1, 1},  -- 暗影骑士掉落1个
	["shadow_bishop"] = {1, 1},  -- 暗影主教掉落1个
	["shadow_rook"] = {1, 1},  -- 暗影战车掉落1个
    ["shadowthrall_hands"] = {1, 1},  -- 墨荒 手掉落1个
    ["shadowthrall_horns"] = {1, 1},  -- 墨荒 角掉落1个
    ["shadowthrall_wings"] = {1, 1},  -- 墨荒 翼掉落1个
    ["gestalt_guard_evolved"] = {1, 2},  -- 敌意虚影掉落1-2个
    ["lunarthrall_plant"] = {1, 2},  -- 致命亮茄掉落1-2个
    ["shadowthrall_mouth"] = {1, 2},  -- 狞笑掉落1-2个
}

-- 整合所有prefab为一个大列表
local List_blueprint_ALL =
{
	-- TINY 列表
	"lightflier",--光虫
	"mosquito",--蚊子
	"spider",--蜘蛛
	"frog",--青蛙
	"hound*",--普通猎犬
	"rabbit",--兔子
	"mole",--鼹鼠
	"bee",--蜜蜂
	"killerbee",--杀人蜂
	"fruitfly",--果蝇
	"beeguard",--蜜蜂守卫
	"rock_petrified_tree",--石化树
	"rock_petrified_tree_tall",--石化树
	"rock_petrified_tree_short",--石化树
	"rock_petrified_tree_old",--石化树
	"butterfly",--蝴蝶
	"moonbutterfly",--蝴蝶
	"robin",--鸟
	"robin_winter",--鸟
	"crow",--鸟
	"puffin",--鸟
	"canary",--鸟
	"birchnutdrake",--小桦树精
	"evergreen",--常青树
	"evergreen_sparse",--粗壮常青树
    "mutatedbird",--亮喙鸟
    "lightcrab", --发光蟹
    "friendlyfruitfly", --友好果蝇
    "bird_mutant_spitter", --奇形鸟
    "bird_mutant", --月盲乌鸦
    "itemmimic_revealed", -- 拟态蠕虫
    "cave_vent_mite", --地热螨
    "shadow_leech", --寄生暗影
    "gingerbreadpig", --姜饼猪
    -- "lavae", --岩浆虫
    "wobster_moonglass_land", --月光龙虾
    "mandrake_active", --曼德拉草
    "shadowtentacle", --暗影触手
    "wagdrone_rolling", --螨地爬
    "oceanfish_small_8_inv", --炽热太阳鱼
	-- SMALL 列表
	"nightmarebeak",--影怪
	"crawlingnightmare",--影怪
	"crawlinghorror",--影怪
	"terrorbeak",--影怪
	"krampus",--坎普斯
	"bat",--蝙蝠
	"monkey",--猴子
	"spider_hider",--洞穴蜘蛛
	"spider_dropper",--白蜘蛛
	"firehound",--红色獵犬
	"icehound",--藍色獵犬
	"mutatedhound",--恐怖獵犬
    "hedgehound", --蔷薇狼
	"spider_warrior",--蜘蛛戰士
	"spider_spitter",--吐網蜘蛛
	"spider_healer",--护士蜘蛛
	"spider_moon",--月蜘蛛
	"slurper",--啜食獸
	"pigman",--猪人
	"carrat",--胡萝卜鼠
	"bunnyman",--兔人
	"rock1",--矿石
	"rock2",--矿石
	"rock_flintless",--矿石
	"rock_flintless_med",--矿石
	"rock_flintless_low",--矿石
	"stalagmite",--矿石
	"stalagmite_tall",--矿石
	"rock_moon",--矿石
	"rock_moon_shell",--矿石
	"grassgekko",--草蜥蜴
	"moonglass_rock",--矿石
	"seastack",--矿石
	"saltstack",--盐
    "hutch",--哈奇
    "graveguard_ghost", --大惊吓
    "eyeofterror_mini", --可疑窥视者
    "little_walrus", --小海象
    "powder_monkey", --火药猴
    "rabbitkingminion_bunnyman", --皇家兔子警卫
    "crabking_mob", --蟹卫
    "crabking_mob_knight", --蟹骑士
    "crabking_cannontower", --加农炮塔
    "crabking_claw", --巨钳
	-- MEDSMALL 列表
	"penguin",--企鹅
	"mutated_penguin",--企鹅
    "merm",--鱼人
	"dustmoth",--尘蛾
	"molebat",--蝙蝠猪
	"mushgnome",--蘑菇地精
	"worm",--洞穴蠕虫
	"slurtle",--蜗牛
	"snurtle",--蜗牛
	"perd",--火鸡
	"buzzard",--秃鹫
	"squid",--鱿鱼
	"babybeefalo",--小牛
	"fruitdragon",--沙拉蝾螈
	"deer",--无眼鹿
	"tentacle_pillar",--巨型觸手
	"tentacle",--觸手
	"tallbird",--高鸟
	"teenbird",--高鸟
	"smallbird",--高鸟
	"waterplant",--藤壶
	"dead_sea_bones",--骨头
	"bone",--骨头
	"cookiecutter",--饼干
	"lunarrift_crystal_small",--小裂隙晶体
	"fused_shadeling",--融合暗影
    "waterplant", --海草
    "mermguard_shadow", --暗影鱼人守卫
    "merm_shadow", --暗影鱼人
    "mermguard_lunar", --变异鱼人守卫
    "merm_lunar", --变异鱼人
	"mermguard",--鱼人守卫
    "deer_red", --无眼鹿-红宝石
    "deer_blue", --无眼鹿-蓝宝石
	-- MED 列表
	"beefalo",--牛
	"catcoon",--浣熊
	"lightninggoat",--电羊
	"rocky",--石虾
	"knight",--发条骑士
	"bishop",--发条主教
	"rook",--发条战车
    "knight_yoth",--镀金骑士（发条年活动）
	"walrus",--海象
	"mossling",--小鸭子
	"walrus_wee_loot",--小海象
	"lunarrift_crystal_big",--大裂隙晶体 
	"ruins_shadeling",--休眠恐惧
    "gelblob", --恶液
    "oceanhorror", --恐怖利爪
    "prime_mate", --大副
    "otter", --水獭掠夺者
    "lunarfrog", --明眼青蛙
    "chest_mimic_revealed", --暴躁箱子
    "grassgator", --草鳄鱼
    "mermking", --鱼王
	-- MEDPLUS 列表
	"lunarthrall_plant",--致命亮茄
	"shadowthrall_hands",--墨荒 手
	"shadowthrall_horns",--墨荒 角
	"shadowthrall_wings",--墨荒 翼
    "gestalt_guard_evolved", --敌意虚影
    "mutatedbuzzard_gestalt", --水晶冠秃鹫
    "shadowthrall_mouth", --狞笑
	-- MEDLARGE 列表
	"koalefant_summer",--夏天大象
	"koalefant_winter",--冬天大象
    "glommer",--格罗姆
	"shark",--白鲨
	"gnarwail",--一角鲸
	"shell_cluster",--贝壳
	"spiderqueen",--蜘蛛女王
    "rabbitking_aggressive",--暴戾兔王
    "rabbitking_passive",--和善兔王
    "warglet", --青年座狼
    "shadowthrall_centipede_controller", --涟漪
    "lordfruitfly", --果蝇王
    "shadow_knight", --暗影骑士
    "shadow_bishop", --暗影主教
    "shadow_rook", --暗影战车
	-- MEDLARGEPLUS 列表
	"spat",--刚羊
	"warg",--座狼
    "gingerbreadwarg",--姜饼座狼
    "mutatedwarg", --附身座狼
    "claywarg", --黏土座狼
    -- "sharkboi", --大霜鲨
	-- LARGE 列表
	"leif",--树精
	"leif_sparse",--树精
	"alterguardian_phase1",--天体英雄1
    "alterguardian_phase1_lunarrift", --天体仇灵
	"moose",--鸭子
	"deciduoustree",--桦树精
	"sunkenchest",--沉底宝箱
	"eyeofterror",		--恐怖之眼
	"twinofterror1",	--激光眼
	"twinofterror2",	--魔焰眼
    "malbatross", --邪天翁
    "worm_boss", --巨大洞穴蠕虫
	-- HUGE 列表
	"alterguardian_phase2",--天体英雄2
	"alterguardian_phase3",--天体英雄3
	"klaus",--克劳斯
	"bearger",--熊大
	"antlion",--蚁狮
	"deerclops",--巨鹿
	"minotaur",--远古守护者
	"daywalker",--梦魇疯猪
	"daywalker2", --拾荒疯猪
    "mutateddeerclops", --晶体独眼巨鹿
    "mutatedbearger", --装甲熊獾
    "stalker_atrium", --远古织影者
	-- SUPERHUGE 列表
	"dragonfly",--龙蝇
	"beequeen",--蜂后
	"malbatross",--谢天翁
	"crabking",--帝王蟹
	"toadstool",--蛤蟆
	"toadstool_dark",--黑暗蛤蟆
    "alterguardian_phase4_lunarrift", --天体后裔
}

-- 为所有prefab添加基于血量的掉落逻辑（仅在开启禁止科技时生效）
if disable_tech then
for i,v in ipairs(List_blueprint_ALL) do
	AddPrefabPostInit(v, function(inst)
		-- 排除特殊处理的生物
		local special_creatures = {"leif", "leif_sparse"}
		if find_elment_intable(special_creatures, inst.prefab) then
            local should_drop = false
            -- 召唤出来的树精只有20%几率掉落蓝图
            if not inst:HasTag("been_called") or math.random()<0.2*diaolv then
                should_drop = true
            end
            if should_drop then
                lantudiaoluo_2(inst, 1, 1)
            end
			return
		end
		
		-- 处理特殊生物的固定掉落
		if special_drops[inst.prefab] then
			-- 确保有掉落组件
			if not inst.components.lootdropper then
				inst:AddComponent("lootdropper")
			end
			local min, max = unpack(special_drops[inst.prefab])
			lantudiaoluo_2(inst, min, max)
			return
		end
		
		-- 检查是否是生物（有战斗组件和生命值组件）
		if inst and inst.components and inst.components.combat and inst.components.health then
			-- 获取生物的最大生命值
			local max_health = inst.components.health.maxhealth
			
			-- 根据生命值设置掉落概率和数量
			if max_health <= 100 then
				-- 100以下
				if math.random()<0.01*diaolv then
					lantudiaoluo_2(inst, 1, 1)
				end
			elseif max_health <= 300 then
				-- 101-300
				if math.random()<0.02*diaolv then
					lantudiaoluo_2(inst, 1, 1)
				end
			elseif max_health <= 500 then
				-- 301-500
				if math.random()<0.05*diaolv then
					lantudiaoluo_2(inst, 1, 1)
				end
			elseif max_health <= 800 then
				-- 501-800
				if math.random()<0.1*diaolv then
					lantudiaoluo_2(inst, 1, 1)
				end
			elseif max_health <= 1000 then
				-- 801-1000
				if math.random()<0.2*diaolv then
					lantudiaoluo_2(inst, 1, 1)
				end
			elseif max_health <= 1200 then
				-- 1001-1200
				if math.random()<0.33*diaolv then
					lantudiaoluo_2(inst, 1, 1)
				end
			elseif max_health <= 1500 then
				-- 1201-1500
				lantudiaoluo_2(inst, 1, 1)
			elseif max_health <= 2000 then
				-- 1501-2000
				lantudiaoluo_2(inst, 1, 2)
			elseif max_health <= 5000 then
				-- 2001-5000
				lantudiaoluo_2(inst, 1, 3)
			elseif max_health <= 10000 then
				-- 5001-10000
				lantudiaoluo_2(inst, 2, 4)
			else
				-- 10001及以上
				-- 每次在上个基础上再多加5000: 10001-15000, 15001-25000, 25001-40000
				local health_above_10k = max_health - 10000
				
				-- 计算n值的函数
				local function calculate_n(health)
					local cumulative = 0
					local n = 0
					
					while true do
						n = n + 1
						local step = 5000 * n
						cumulative = cumulative + step
						
						if health <= cumulative or n >= 8 then
							return n
						end
					end
				end
				
				local n = calculate_n(health_above_10k)
				local base_min = 2
				local base_max = 4
				
				-- 计算掉落数量，最多为10
				local min_drop = math.min(base_min + n, 10)
				local max_drop = math.min(base_max + n, 10)
				
				lantudiaoluo_2(inst, min_drop, max_drop)
			end
		else
			-- 处理没血量的物品（使用倒数第二档概率：0.33*diaolv）
			if math.random()<0.33*diaolv then
				-- 确保有掉落组件
				if not inst.components.lootdropper then
					inst:AddComponent("lootdropper")
				end
				lantudiaoluo_2(inst, 1, 1)
			end
		end
	end)
end
end



--蓝图学习公告（仅在开启禁止科技时生效）
if disable_tech then
local original_TEACH = _G.ACTIONS.TEACH.fn
_G.ACTIONS.TEACH.fn = function(act)
    local ret, reason = original_TEACH(act)
    if ret and act.invobject.components.teacher then
        local blueprint_str = act.invobject.name
        if blueprint_str:sub(-9):lower() == "blueprint" then
            blueprint_str = blueprint_str:sub(1,-11)
        end
        local a_or_an = string.find(blueprint_str, "^[aeoiuAOIEU]") ~= nil and " " or " "

        _G.TheNet:Announce(STRINGS.RB_LEARN_BLUEPRINT:format(act.doer:GetDisplayName(), a_or_an, blueprint_str))
    end
    return ret, reason
end
end

--火堆开礼物
AddComponentPostInit("giftreceiver", function(self)
    local original_SetGiftMachine = self.SetGiftMachine
    self.SetGiftMachine = function(self, inst)
        local pos = self.inst:GetPosition()
        local ents = _G.TheSim:FindEntities(pos.x, pos.y, pos.z, _G.TUNING.RESEARCH_MACHINE_DIST, { "giftmachine", "structure" }, { "INLIMBO", "burnt" })
        local gift_inst = nil
        for _,ent in ipairs(ents) do
            gift_inst = ent
            break
        end
        inst = gift_inst ~= nil and gift_inst:HasTag("giftmachine") and _G.CanEntitySeeTarget(self.inst, gift_inst) and self.inst.components.inventory.isopen and gift_inst or nil
        original_SetGiftMachine(self, inst)
    end
end)
AddPrefabPostInit("firepit", function(inst)
    if not _G.TheWorld.ismastersim then
        return inst
    end
    inst:AddTag("giftmachine")
end)

-- 以下为蓝图掉落/奖励相关逻辑（仅在开启禁止科技时生效）
if disable_tech then

--钓鱼
AddComponentPostInit("fishable", function(self)
    local oldHookFish=self.HookFish
    self.HookFish = function(self,fisherman)
        if math.random() < 0.02*diaolv then
            local px,py,pz= fisherman.Transform:GetWorldPosition()
            local lantu = _G.SpawnPrefab(choose_a_randomblueprint())
            lantu.Transform:SetPosition(px, 0, pz)
            _G.SpawnPrefab("small_puff").Transform:SetPosition(px, 0, pz)

            _G.TheNet:Announce(STRINGS.RB_FISHING_REWARD:format(fisherman:GetDisplayName(), lantu:GetDisplayName()))
        end
        return oldHookFish and oldHookFish(self,fisherman) or nil
    end
end)

--海钓
AddComponentPostInit("oceanfishingrod", function(self)
    local oldCatchFish=self.CatchFish
    self.CatchFish = function(self)
        if self.target and self.target.components.oceanfishable then
            if math.random() < 0.02*diaolv  then
                local px,py,pz= self.fisher.Transform:GetWorldPosition()
                local lantu = _G.SpawnPrefab(choose_a_randomblueprint())
                lantu.Transform:SetPosition(px, 0, pz)
                _G.SpawnPrefab("small_puff").Transform:SetPosition(px, 0, pz)

                _G.TheNet:Announce(STRINGS.RB_OCEAN_FISHING_REWARD:format(self.fisher:GetDisplayName(), self.target:GetDisplayName(), lantu:GetDisplayName()))
            end
        end
        return oldCatchFish and oldCatchFish(self) or nil
    end
end)

--烹饪料理
AddComponentPostInit("stewer", function(self)
    local oldStartCooking=self.StartCooking
    self.StartCooking = function(self,doer)
        oldStartCooking(self,doer)
        if doer~=nil and self.product~=nil then
            if math.random() < 0.01*diaolv  then
                local px,py,pz= doer.Transform:GetWorldPosition()
                local lantu = _G.SpawnPrefab(choose_a_randomblueprint())
                lantu.Transform:SetPosition(px, 0, pz)
                local liaoli = _G.SpawnPrefab(self.product)
                _G.SpawnPrefab("small_puff").Transform:SetPosition(px, 0, pz)

                _G.TheNet:Announce(STRINGS.RB_COOKING_REWARD:format(
                    doer:GetDisplayName(),
                    liaoli:GetDisplayName(),
                    lantu:GetDisplayName()
                ))
                liaoli:Remove()
            end
        end
    end
end)

--普通烹饪
AddComponentPostInit("cooker", function(self)
    local oldCookItem=self.CookItem
    self.CookItem = function(self,item, chef)
        if item and chef and chef:HasTag("player") then
            if math.random() < 0.005*diaolv  then
                local px,py,pz= chef.Transform:GetWorldPosition()
                local lantu = _G.SpawnPrefab(choose_a_randomblueprint())
                lantu.Transform:SetPosition(px, 0, pz)
                _G.SpawnPrefab("small_puff").Transform:SetPosition(px, 0, pz)

                _G.TheNet:Announce(STRINGS.RB_GRILLING_REWARD:format(
                    chef:GetDisplayName(),
                    item:GetDisplayName(),
                    lantu:GetDisplayName()
                ))
            end
        end
        return oldCookItem and oldCookItem(self,item, chef) or nil
    end
end)

local oversized_list = {	--14种巨型作物列表
	"farm_plant_potato",
	"farm_plant_asparagus",
	"farm_plant_garlic",
	"farm_plant_pumpkin",
	"farm_plant_corn",
	"farm_plant_onion",
	"farm_plant_dragonfruit",
	"farm_plant_pomegranate",
	"farm_plant_eggplant",
	"farm_plant_watermelon",
	"farm_plant_pepper",
	"farm_plant_durian",
	"farm_plant_carrot",
	"farm_plant_tomato",
}

-- 采集作物
AddComponentPostInit("pickable", function(self)
    local oldPick = self.Pick
    self.Pick = function(self, picker)
        if picker and picker:HasTag("player") and self.inst then
            if find_elment_intable(oversized_list, self.inst.prefab) and self.inst.is_oversized then
                if math.random() < 0.15*diaolv then
                    local px, py, pz = picker.Transform:GetWorldPosition()
                    local lantu = _G.SpawnPrefab(choose_a_randomblueprint())
                    lantu.Transform:SetPosition(px, 0, pz)
                    _G.SpawnPrefab("small_puff").Transform:SetPosition(px, 0, pz)

                    _G.TheNet:Announce(STRINGS.RB_HARVEST_OVERSIZED_REWARD:format(
                        picker:GetDisplayName(),
                        self.inst:GetDisplayName(),
                        lantu:GetDisplayName()
                    ))
                end
            elseif math.random() < 0.003*diaolv then
                local px, py, pz = picker.Transform:GetWorldPosition()
                local lantu = _G.SpawnPrefab(choose_a_randomblueprint())
                lantu.Transform:SetPosition(px, 0, pz)
                _G.SpawnPrefab("small_puff").Transform:SetPosition(px, 0, pz)

                _G.TheNet:Announce(STRINGS.RB_HARVEST_REWARD:format(
                    picker:GetDisplayName(),
                    self.inst:GetDisplayName(),
                    lantu:GetDisplayName()
                ))
            end
        end
        return oldPick and oldPick(self, picker) or nil
    end
end)

--种植作物
AddComponentPostInit("farmplantable", function(self)
    local oldPlant = self.Plant
    self.Plant = function(self, target, planter)
        if planter and planter:HasTag("player") and target and self.inst then
            if math.random() < 0.003*diaolv then
                local px, py, pz = planter.Transform:GetWorldPosition()
                local lantu = _G.SpawnPrefab(choose_a_randomblueprint())
                lantu.Transform:SetPosition(px, 0, pz)
                _G.SpawnPrefab("small_puff").Transform:SetPosition(px, 0, pz)

                _G.TheNet:Announce(STRINGS.RB_PLANTING_REWARD:format(
                    planter:GetDisplayName(),
                    self.inst:GetDisplayName(),
                    lantu:GetDisplayName()
                ))
            end
        end
        return oldPlant and oldPlant(self, target, planter) or nil
    end
end)

-- 进食
AddComponentPostInit("eater", function(self)
    local oldEat = self.Eat
    self.Eat = function(self, food, feeder)
        if feeder and feeder:HasTag("player") and food and self.inst then
            if math.random() < 0.001*diaolv then
                local px, py, pz = feeder.Transform:GetWorldPosition()
                local lantu = _G.SpawnPrefab(choose_a_randomblueprint())
                lantu.Transform:SetPosition(px, 0, pz)
                _G.SpawnPrefab("small_puff").Transform:SetPosition(px, 0, pz)

                _G.TheNet:Announce(STRINGS.RB_EATING_REWARD:format(
                    feeder:GetDisplayName(),
                    food:GetDisplayName(),
                    lantu:GetDisplayName()
                ))
            end
        end
        return oldEat and oldEat(self, food, feeder) or nil
    end
end)

-- 生存掉落
AddComponentPostInit("age", function(self, inst)
    inst:DoPeriodicTask(480, function(inst)
        if inst ~= nil and inst:HasTag("player") and not inst:HasTag("playerghost") and inst.components.age then
            local playerday = inst.components.age:GetAgeInDays() + 1
            if math.random() < 0.05*diaolv then
                local px, py, pz = inst.Transform:GetWorldPosition()
                local lantu = _G.SpawnPrefab(choose_a_randomblueprint())
                lantu.Transform:SetPosition(px, 0, pz)
                _G.SpawnPrefab("small_puff").Transform:SetPosition(px, 0, pz)

                _G.TheNet:Announce(STRINGS.RB_SURVIVAL_REWARD:format(
                    inst:GetDisplayName(),
                    playerday,
                    lantu:GetDisplayName()
                ))
            end
			
			--------------新人保护试写
			-- if playerday <= 41 then
			-- 	local ab_pre =0.01*(41 - playerday)
			-- 	local absorb_rate = nil
			-- 	if ab_pre>= 0 then absorb_rate = ab_pre else absorb_rate = 0 end

			-- 	if inst.components.health then
			-- 		inst.components.health:SetAbsorptionAmount(absorb_rate)
			-- 	end
			-- 	if absorb_rate >= 0 then
			-- 		_G.TheNet:Announce("玩家 "..inst:GetDisplayName().." 的生存时间不满40天，当前自带额外 "..tostring(40 - playerday + 1).." %伤害减免 ")
			-- 	end
			-- end
        end
    end)
end)
end

-- 以下为禁用科技相关逻辑（仅在开启禁止科技时生效）
if disable_tech then

--移除科技制作和万物百科（随机解锁一个蓝图）这个物品
AddRecipe2("researchlab",						{Ingredient("goldnugget", 1),Ingredient("log", 4),Ingredient("rocks", 4)},						TECH.LOST,			{placer="researchlab_placer"})
AddRecipe2("researchlab2",						{Ingredient("boards", 4),Ingredient("cutstone", 2), Ingredient("transistor", 2)},				TECH.LOST,			{placer="researchlab2_placer"})
AddRecipe2("seafaring_prototyper",				{Ingredient("boards", 4)},																		TECH.LOST,			{placer="seafaring_prototyper_placer"})
AddRecipe2("researchlab4",						{Ingredient("rabbit", 4), Ingredient("boards", 4), Ingredient("tophat", 1)},					TECH.LOST,			{placer="researchlab4_placer"})
AddRecipe2("researchlab3",						{Ingredient("livinglog", 3), Ingredient("purplegem", 1), Ingredient("nightmarefuel", 7)},		TECH.LOST,				{placer="researchlab3_placer"})
AddRecipe2("tacklestation",					    {Ingredient("driftwood_log", 1), Ingredient("transistor", 1), Ingredient("boneshard", 1)},		TECH.LOST,			{placer="tacklestation_placer"})
AddRecipe2("book_research_station", 	  {Ingredient("papyrus", 2), Ingredient("transistor", 1)}, TECH.LOST, 		  {builder_tag="bookbuilder"})

--让影灯制作不需要科技
AddRecipe2("nightlight", {Ingredient("goldnugget", 8), Ingredient("nightmarefuel", 2), Ingredient("redgem", 1)}, TECH.NONE ,{placer="nightlight_placer"})
--移除科技功能
local TechTree = require("techtree")
TUNING.PROTOTYPER_TREES.SCIENCEMACHINE = TechTree.Create({SCIENCE = 0,MAGIC = 0,})
TUNING.PROTOTYPER_TREES.ALCHEMYMACHINE = TechTree.Create({SCIENCE = 0,MAGIC = 0,})        
TUNING.PROTOTYPER_TREES.PRESTIHATITATOR = TechTree.Create({MAGIC = 0,})
TUNING.PROTOTYPER_TREES.SHADOWMANIPULATOR = TechTree.Create({MAGIC = 0,})
TUNING.PROTOTYPER_TREES.BOOKCRAFT = TechTree.Create({BOOKCRAFT = 1,SCIENCE = 0,MAGIC = 0,}) 
  
--蓝图作祟不能更换蓝图
local function OnHaunt2(inst, haunter)	--将原本作祟普通蓝图有几率换蓝图的功能去掉
    if not inst.is_rare then
		inst.components.hauntable.hauntvalue = TUNING.HAUNT_SMALL
		return true
	end
	return false
end

AddPrefabPostInit("blueprint", function(inst)
    if inst.components.hauntable ~= nil then
        inst.components.hauntable.onhaunt = nil		--先重置作祟的功能
		MakeHauntableLaunch(inst)
		AddHauntableCustomReaction(inst, OnHaunt2, true, false, true)	--插入新功能
    end
end)

--老奶奶不自带一本，人物自带科技不需要解锁
AddPrefabPostInit("wickerbottom", function(inst)
 if _G.TheWorld and _G.TheWorld.ismastersim then
    if inst.components.builder then
        inst.components.builder.science_bonus = 0
	end
end
end)

AddPrefabPostInit("wurt", function(inst)
 if _G.TheWorld and _G.TheWorld.ismastersim then
    if inst.components.builder then
        inst.components.builder:UnlockRecipe("mermhouse_crafted")
        inst.components.builder:UnlockRecipe("mermthrone_construction")
        inst.components.builder:UnlockRecipe("mermwatchtower")
        inst.components.builder:UnlockRecipe("turf_marsh")
	end
end
end)

AddPrefabPostInit("walter", function(inst)
 if _G.TheWorld and _G.TheWorld.ismastersim then
    if inst.components.builder then
        inst.components.builder:UnlockRecipe("slingshotammo_marble")
        inst.components.builder:UnlockRecipe("slingshotammo_poop")
        inst.components.builder:UnlockRecipe("slingshotammo_freeze")
        inst.components.builder:UnlockRecipe("slingshotammo_slow")
        inst.components.builder:UnlockRecipe("slingshotammo_gold")
        inst.components.builder:UnlockRecipe("portabletent_item")
	end
end
end)

AddPrefabPostInit("wolfgang", function(inst)
 if _G.TheWorld and _G.TheWorld.ismastersim then
    if inst.components.builder then
        inst.components.builder:UnlockRecipe("mighty_gym")
	end
end
end)

AddPrefabPostInit("wanda", function(inst)
 if _G.TheWorld and _G.TheWorld.ismastersim then
    if inst.components.builder then
        inst.components.builder:UnlockRecipe("pocketwatch_recall")
        inst.components.builder:UnlockRecipe("pocketwatch_portal")
        inst.components.builder:UnlockRecipe("pocketwatch_weapon")
	end
end
end)

end -- disable_tech

CHARACTER_INGREDIENT = _G.CHARACTER_INGREDIENT

if disable_tech and jichulantu then
    --AddRecipe2("researchlab",						{Ingredient("goldnugget", 1),Ingredient("log", 4),Ingredient("rocks", 4)},						TECH.SCIENCE_ONE,					{placer="researchlab_placer"})
    AddRecipe2("axe",								{Ingredient("twigs", 1),Ingredient("flint", 1)},												TECH.SCIENCE_ONE)
    AddRecipe2("pickaxe",							{Ingredient("twigs", 2),Ingredient("flint", 2)},												TECH.SCIENCE_ONE)
    AddRecipe2("hammer",							{Ingredient("twigs", 3),Ingredient("rocks", 3), Ingredient("cutgrass", 6)},						TECH.SCIENCE_ONE)
    AddRecipe2("miniflare",						{Ingredient("twigs", 1), Ingredient("cutgrass", 1), Ingredient("nitre", 1)},					TECH.SCIENCE_ONE)
    AddRecipe2("compass",							{Ingredient("goldnugget", 1), Ingredient("flint", 1)},											TECH.SCIENCE_ONE)
    AddRecipe2("reviver",							{Ingredient("cutgrass", 3), Ingredient("spidergland", 1), Ingredient(CHARACTER_INGREDIENT.HEALTH, 40)},	TECH.SCIENCE_ONE)
    AddRecipe2("torch",							{Ingredient("cutgrass", 2),Ingredient("twigs", 2)},												TECH.SCIENCE_ONE)
    AddRecipe2("campfire",							{Ingredient("cutgrass", 3),Ingredient("log", 2)},												TECH.SCIENCE_ONE,					{placer="campfire_placer"})
    AddRecipe2("firepit",							{Ingredient("log", 2),Ingredient("rocks", 12)},													TECH.SCIENCE_ONE,					{placer="firepit_placer"})
    AddRecipe2("trap",								{Ingredient("twigs", 2),Ingredient("cutgrass", 6)},												TECH.SCIENCE_ONE)
    AddRecipe2("armorgrass",						{Ingredient("cutgrass", 10), Ingredient("twigs", 2)},											TECH.SCIENCE_ONE)
    AddRecipe2("minifan",							{Ingredient("twigs", 3), Ingredient("petals",1)},												TECH.SCIENCE_ONE)
    AddRecipe2("grass_umbrella",					{Ingredient("twigs", 4) ,Ingredient("cutgrass", 3), Ingredient("petals", 6)},					TECH.SCIENCE_ONE)
    AddRecipe2("flowerhat", 						{Ingredient("petals", 12)}, 																	TECH.SCIENCE_ONE)
    AddRecipe2("strawhat", 						{Ingredient("cutgrass", 12)}, 																	TECH.SCIENCE_ONE)
    AddRecipe2("earmuffshat", 						{Ingredient("rabbit", 2), Ingredient("twigs",1)}, 												TECH.SCIENCE_ONE)
    AddRecipe2("kelphat", 							{Ingredient("kelp", 6)},																		TECH.SCIENCE_ONE)
end



---------------对风滚草进行修改，目的是让风滚草可以开出各种陷阱，蓝图
local events = require("event_table")
local possible_loot = {
    -- 基础资源
    {chance = 40, item = "cutgrass"},
    {chance = 40, item = "twigs"},
    {chance = 1, item = "petals"},
    {chance = 1, item = "foliage"},
    {chance = 1, item = "silk"},
    {chance = 1, item = "rope"},
    {chance = 1, item = "seeds"},
    {chance = 1, item = "cutreeds"},
    {chance = 1, item = "berries"},
    {chance = 1, item = "petals_evil"},
    {chance = 1, item = "beefalowool"},
    {chance = 1, item = "butterflywings"},
    {chance = 1, item = "houndstooth"},
    {chance = 1, item = "stinger"},
    {chance = 1, item = "gears"},

    -- 稀有资源
    {chance = 0.1, item = "purplegem"},
    {chance = 0.1, item = "bluegem"},
    {chance = 0.1, item = "redgem"},
    {chance = 0.1, item = "orangegem"},
    {chance = 0.1, item = "yellowgem"},
    {chance = 0.1, item = "greengem"},
    {chance = 0.1, item = "beardhair"},
    {chance = 0.1, item = "boneshard"},
    {chance = 0.1, item = "cookingrecipecard"},

    -- 生物
    {chance = 0.1, item = "rabbit"},
    {chance = 0.1, item = "mole"},
    {chance = 0.1, item = "spider", aggro = true},
    {chance = 0.1, item = "frog", aggro = true},
    {chance = 0.1, item = "bee", aggro = true},
    {chance = 0.1, item = "mosquito", aggro = true},

    -- 特殊事件
    {chance = 6, item = "tumbleweedsurprised_a", announce = true, fn_content = 
        {
            {name= STRINGS.RB_MeteorShower, eventT = events.meteor_shower},--流星雨
            {name= STRINGS.RB_BloodyKiss, eventT = events.bloody_kiss},--真爱之吻
            {name= STRINGS.RB_PerfectLie, eventT = events.perf_lie},--完美欺诈
            {name= STRINGS.RB_SpecialIKUN, eventT = events.special_IKUN},--你干嘛哎呦
            {name= STRINGS.RB_TornadoTrap, eventT = events.tornado_trap},--龙卷风摧毁停车场		
            {name= STRINGS.RB_CampfireCircle, eventT = events.campfirecircle},--营火晚会		
            {name= STRINGS.RB_LightningTrap, eventT = events.lightningTarget},--天雷陷阱
            -- {name= STRINGS.RB_AddHunger, eventT = events.onAddHun},--饥荒
            -- {name= STRINGS.RB_AddSanity, eventT = events.onAddSan},--降智
            {name= STRINGS.RB_AddHealth, eventT = events.onAddHp},--流血
            {name= STRINGS.RB_Hedgehounds, eventT = events.hedgehounds},--蔷薇陷阱
            {name= STRINGS.RB_TentacleTrap, eventT = events.tentacle_trap},--触手陷阱
            {name= STRINGS.RB_FirewallTrap, eventT = events.firewall_trap},--燃烧陷阱
            {name= STRINGS.RB_GunpowderTrap, eventT = events.fire_gunpowdercircle_trap},--引线在燃烧
            {name= STRINGS.RB_SandspikeTrap, eventT = events.sandspike_trap},--沙刺陷阱
            {name= STRINGS.RB_BoneTrap, eventT = events.bone_trap},--骨刺陷阱
            {name= STRINGS.RB_RootTrap, eventT = events.root_trap},--树根抽打
            {name= STRINGS.RB_WaveTrap, eventT = events.wave_trap},--海浪来袭
            {name= STRINGS.RB_MoonSpikeTrap, eventT = events.moonspike_trap},--扎不扎你
            {name= STRINGS.RB_MoonSpikeTrap2, eventT = events.moonspike_trap_c},--扎不扎你2
            {name= STRINGS.RB_SporeTrap, eventT = events.spore_trap},--真真假假
            {name= STRINGS.RB_LightFarm, eventT = events.light_farm},--发光果园
            {name= STRINGS.RB_LichenFarm, eventT = events.lichen_farm},--苔藓果园
            {name= STRINGS.RB_BlueberryFarm, eventT = events.bluebarry_farm},--蓝莓果园
            {name= STRINGS.RB_EvilFlowerFarm, eventT = events.evilflower_farm},--恶魔花园
            {name= STRINGS.RB_BigTrap, eventT = events.big_trap},--陷阱大礼包
            {name= STRINGS.RB_MushroomBomb, eventT = events.mushroombomb_trap},--蘑菇炸弹!
            {name= STRINGS.RB_JiuZhuanDaChang, eventT = events.jiuzhuandachang},--你自己尝了吗,是故意的还是不小心的?
            {name= STRINGS.RB_BoneTrap2, eventT = events.e_bone_trap},--骨刺陷阱
            {name= STRINGS.RB_BoneTrap3, eventT = events.f_bone_trap},--骨刺陷阱2
            {name= STRINGS.RB_BoneTrap4, eventT = events.g_bone_trap},--骨刺陷阱3
            {name= STRINGS.RB_TentacleArmTrap, eventT = events.tentacle_arm_trap},--小触手阵
            {name= STRINGS.RB_TrackingSandspike, eventT = events.keepsandspike_trap},--追踪沙刺
            {name= STRINGS.RB_FireAndIce, eventT = events.fireandice_trap},--冰火两重天
            {name= STRINGS.RB_IceTrap, eventT = events.ice_trap},--极冰之地
            {name= STRINGS.RB_FireTrap, eventT = events.fire_trap},--火山喷发
            {name= STRINGS.RB_MushroomTree, eventT = events.mushroomtree_trap},--蘑菇蘑菇树
            {name= STRINGS.RB_SpiderCircle, eventT = events.monster_spider_circle},--一圈蜘蛛
            {name= STRINGS.RB_ShadowStrike, eventT = events.shield_trap},--影袭
            {name= STRINGS.RB_MoonlingAttack, eventT = events.yueling_trap},--月灵来袭
            {name= STRINGS.RB_GhostAttack, eventT = events.ghost_trap},--鬼魂来袭
            {name= STRINGS.RB_MaxwellCircle, eventT = events.maxwellcircle},--犬牙陷阱圈
            {name= STRINGS.RB_MaxwellCircle2, eventT = events.maxwellcircle_A},--犬牙陷阱圈2
            {name= STRINGS.RB_MaxwellCircle3, eventT = events.maxwellcircle_B},--犬牙陷阱圈3
            {name= STRINGS.RB_LaserArray, eventT = events.alterguardian_laser_b},--相控阵激光
            {name= STRINGS.RB_LaserArray2, eventT = events.alterguardian_laser_c},--相控阵激光2
            {name= STRINGS.RB_LaserArray3, eventT = events.alterguardian_laser_d},--相控阵激光3		
            ----------------------------------以下为一些福利陷阱
            {name= STRINGS.RB_GoldNuggetFall, eventT = events.goldnugget_fall_fuli},--落金子，被砸到扣血
            {name= STRINGS.RB_BlueprintRain, eventT = events.blueprint_rain},--蓝图雨
            {name= STRINGS.RB_GunpowderBlueprint, eventT = events.blueprint_trap_gunpowder},--火药蓝图陷阱
            {name= STRINGS.RB_ChestTrap, eventT = events.chest_trap},--陷阱箱
            {name= STRINGS.RB_BlueprintFall, eventT = events.blueprint_fall},--落蓝图，被砸到狠狠的扣血
            {name= STRINGS.RB_ArmorChest, eventT = events.chest_armor},--护甲箱
            {name= STRINGS.RB_WeaponChest, eventT = events.chest_weapon},--武器箱
            {name= STRINGS.RB_SuppliesChest, eventT = events.chest_goods},--物资箱
        }
    },
    {chance = 7, item = "a_random_blueprint", eventT = events.a_random_blueprint }, -- 随机蓝图
    {chance = 1, item = "tumbleweedsurprised", name = STRINGS.RB_ChestTrap, eventT = events.chest_trap, announce = true},-- 陷阱箱
    {chance = 0.2, item = "tumbleweedsurprised", name = STRINGS.RB_BlueprintChest, eventT = events.chest_blueprint, announce = true},-- 蓝图箱

    {chance = 1, item = "tumbleweedsurprised", name = STRINGS.RB_OneTimeBuild, eventT = events.onetimes_bulid, announce = true}, -- 一次性建造物品

    -- 草图
    {chance = 0.1, item = "chesspiece_muse_sketch"},
    {chance = 0.1, item = "chesspiece_formal_sketch"},

    -- 可兑换物品
    {chance = 1, item = "trinket", fn_content = 
        {
            {item = "cotl_trinket"},-- 红眼冠
            {item = "trinket_1"},
            {item = "trinket_2"},
            {item = "trinket_3"},
            {item = "trinket_4"},
            {item = "trinket_5"},
            {item = "trinket_6"},
            {item = "trinket_7"},
            {item = "trinket_8"},
            {item = "trinket_9"},
            {item = "trinket_10"},
            {item = "trinket_11"},
            {item = "trinket_12"},
            {item = "trinket_13"},
            {item = "trinket_14"},
            {item = "trinket_15"},
            {item = "trinket_16"},
            {item = "trinket_17"},
            {item = "trinket_18"},
            {item = "trinket_19"},
            {item = "trinket_20"},
            {item = "trinket_21"},
            {item = "trinket_22"},
            {item = "trinket_23"},
            {item = "trinket_24"},
            {item = "trinket_25"},
            {item = "trinket_26"},
            {item = "trinket_27"},
            {item = "trinket_28"},
            {item = "trinket_29"},
            {item = "trinket_30"},
            {item = "trinket_31"},
        }
    },
}

-- 关闭「禁止科技」时，一并屏蔽风滚草中的蓝图掉落类奖励（随机蓝图、蓝图箱、蓝图雨、火药蓝图、落蓝图）
if not disable_tech then
    local filtered_loot = {}
    for _, n in ipairs(possible_loot) do
        local keep = true
        if n.eventT == events.a_random_blueprint or n.eventT == events.chest_blueprint then
            keep = false
        elseif n.eventT == events.blueprint_rain or n.eventT == events.blueprint_trap_gunpowder or n.eventT == events.blueprint_fall then
            keep = false
        elseif n.fn_content then
            local filtered_content = {}
            for _, e in ipairs(n.fn_content) do
                if e.eventT ~= events.blueprint_rain and e.eventT ~= events.blueprint_trap_gunpowder and e.eventT ~= events.blueprint_fall then
                    table.insert(filtered_content, e)
                end
            end
            n.fn_content = filtered_content
        end
        if keep then
            table.insert(filtered_loot, n)
        end
    end
    possible_loot = filtered_loot
end

-- 生成风滚草资源列表
local function MakeLoot_bl(inst, picker)
    local totalchance = 0
    for _, n in ipairs(possible_loot) do
        totalchance = totalchance + n.chance
    end

    inst.loot = {}
    local num_loots = 3
    local has_event = false -- 是否已生成事件类物品

    while num_loots > 0 do
        local next_chance = math.random() * totalchance
        local next_loot, next_aggro, next_fn, next_name, next_announce

        for _, n in ipairs(possible_loot) do
            next_chance = next_chance - n.chance
            if next_chance <= 0 then
                if n.item == "tumbleweedsurprised_a" or n.item == "tumbleweedsurprised" or n.item == "devourer_pack" or n.item == "trinket" or n.item == "devourer_pack_upgrade" then
                    next_loot = n.item
                    next_announce = n.announce
                    
                    if n.fn_content then
                        local fn_random = n.fn_content[math.random(#n.fn_content)]
                        if fn_random.item then
                            next_loot = fn_random.item
                            if fn_random.name ~= nil then
                                next_name = fn_random.name
                            elseif n.name ~= nil then
                                next_name = n.name
                            end
                        else
                            next_fn = fn_random.eventT
                            next_name = fn_random.name
                        end
                    elseif n.eventT then
                        next_fn = n.eventT
                        next_name = n.name
                    end
                else
                    next_loot = n.item
                    next_aggro = n.aggro
                    next_fn = n.eventT
                    next_name = n.name
                    next_announce = n.announce
                end
                break
            end
        end

        if next_loot and (not has_event or not next_fn) then
            table.insert(inst.loot, {
                item = next_loot,
                aggro = next_aggro,
                announce = next_announce,
                name = next_name
            })

            if next_fn then
                table.insert(inst.loot, {pickfn = next_fn})
                has_event = true
            end

            num_loots = num_loots - 1
        end
    end
end

-- 记录开启次数，每50次赠送一个随机蓝图
local function pick_num(picker)
    if picker and picker:HasTag("player") then
        local data = TheWorld.components.worldstate.data
        data.t_picking_num = data.t_picking_num or {}
        data.t_picking_num[picker.userid] = (data.t_picking_num[picker.userid] or 0) + 1

        if disable_tech and data.t_picking_num[picker.userid] % 50 == 0 then
            picker.components.inventory:GiveItem(SpawnPrefab(choose_a_randomblueprint())) 
            TheNet:Announce(picker:GetDisplayName() .. STRINGS.RB_TumbleweedPickCount:format(data.t_picking_num[picker.userid]))
        end 
    end      
end

-- 打开风滚草
local function onpickup_bl(inst, picker)
    local x, y, z = inst.Transform:GetWorldPosition()
    MakeLoot_bl(inst, picker)
    inst:PushEvent("detachchild")

    for _, v in ipairs(inst.loot) do
        if v.pickfn and picker and picker:HasTag("player") then
            v.pickfn(inst, picker)
        elseif v.item then
            if v.item ~= "tumbleweedsurprised" and v.item ~= "tumbleweedsurprised_a" and v.item ~= "a_random_blueprint" and v.item ~= "devourer_pack" then
                local item = SpawnPrefab(v.item)
                if item then
                    item.Transform:SetPosition(x, y, z)

                    if item.components.inventoryitem and item.components.inventoryitem.ondropfn then
                        item.components.inventoryitem.ondropfn(item)
                    end

                    if v.aggro and item.components.combat and picker and not (item:HasTag("spider") and (picker:HasTag("spiderwhisperer") or picker:HasTag("spiderdisguise"))) then
                        item.components.combat:SuggestTarget(picker)
                    end
                end
            end

            if v.announce then
                local picker_name = picker and picker:GetDisplayName() or "???"
                local item_name = v.name or (v.item and v.item.GetDisplayName and v.item:GetDisplayName()) or "此事件未知，也可能什么情况出错了"
				if picker~=nil and picker:HasTag("player") then
					TheNet:Announce(picker_name .. STRINGS.RB_FoundItem .. item_name)
				end
            else
                
            end
        end
    end

    pick_num(picker)
    SpawnPrefab("tumbleweedbreakfx").Transform:SetPosition(x, y, z)
    inst:Remove()
    return true
end

AddPrefabPostInit("tumbleweed", function(inst)
    if inst.components.pickable and TUNING.MODIFY_TUMBLEWEED_DROPS then
		inst.components.pickable.onpickedfn = onpickup_bl
	end
end)

-- Mod人物专属物品解锁
-- 这个数组用来判断是否是原版的人物或者其他原版东西的物品的，在这个数组里面则跳过
local character_tags = {
	-- 人物
    "wilson", "wendy", "wolfgang", "wx78", "wickerbottom", "woodie", "wes", "waxwell", "wathgrithr", "webber", "winona", "warly", "wortox", "wormwood", "wurt", "walter", "wanda"
	-- 非人物
	,"spiderwhisperer","merm_builder","shadowmagic","werehuman","masterchef","bookbuilder","handyperson","upgrademoduleowner","clockmaker","strongman","pebblemaker","elixirbrewer"
	,"ghostlyfriend","pinetreepioneer","battlesinger","portableengineer","balloonomancer","professionalchef","cartographydesk","bookstation","winona_teleport_pad_item"
    ,"yotr_rabbitshrine",""
}
-- 将数组转换为哈希表
local charactertagSet = {}
for _, tag in ipairs(character_tags) do
    charactertagSet[tag] = true
end

-- 判断名称是否存在于哈希表中
function check_contains(set, target)
    return set[target] or false
end

-- 获取Mod人物专属的可制作物品
local function get_mod_recipes()
	local buildertag_recipes = {}
    -- 遍历所有配方
    for k, v in pairs(_G.AllRecipes) do
		
		-- print("get_mod_recipes",v.builder_tag or "none",v.name)
		local has_tech = false
        -- 检查配方是否有效，配方是否专属
		if IsRecipeValid(v.name) and v.builder_tag and v.builder_tag ~= nil then
			-- 非原版人物配方才需要
			if not check_contains(charactertagSet,v.builder_tag) then 
				-- 如果禁用了基础科技，则添加所有专属物品的蓝图
				if jichulantu then
					has_tech = true
				else
					-- 如果没有禁用基础科技，则只添加需要科技的专属物品的蓝图
					for tech_level, required_level in pairs(v.level) do
						if required_level > 0 then
							has_tech = true
							break
						end
					end
				end
			end
        end
		if has_tech then
			table.insert(buildertag_recipes, v)
		end
    end

    return buildertag_recipes
end

-- 在modmain.lua中添加：

local recipes_to_modify = {
    "book_horticulture",
    "book_silviculture",
    "book_brimstone",
    "book_tentacles",
    "book_birds",
    "book_fish",
    "book_light_upgraded",
    "book_gardening",
    "book_rain",
    "book_sleep"
}

local function RemoveTechRequirements()
    for _, recipe_name in ipairs(recipes_to_modify) do
        if AllRecipes[recipe_name] then
            local recipe = AllRecipes[recipe_name]
            recipe.level = TECH.NONE
            print("[成功] 已修改为无需科技:", recipe_name)
        end
    end
end

local function UnlockCharacterSpecificRecipes()
	-- 关闭「禁止科技」时，不修改任何配方的科技要求
	if not disable_tech then
		return
	end
	-- mod人物蓝图解锁，不开启则mod人物的需要科技的专属物品无法解锁，Mod人物的难度提升，因为mod人物蓝图有特殊限制，不能直接掉落
	if modlantu then
		local buildertag_recipes = get_mod_recipes()
		-- print("buildertag_recipes",#buildertag_recipes)
		if buildertag_recipes and #buildertag_recipes > 0 then
			for k, recipe in pairs(buildertag_recipes) do
                if recipe.level.SCIENCE > 0 or recipe.level.MAGIC > 0 then
                    recipe.level = TECH.NONE
                    print("[成功] 已修改为无需科技:"..recipe.name..",专属于:"..recipe.builder_tag)
                else
                    print("[失败] 无法修改科技:"..recipe.name..",专属于:"..recipe.builder_tag)
                end
			end
		end
	end

	RemoveTechRequirements()
		
	-- 更新界面显示
	if ThePlayer then
		ThePlayer.components.builder:UpdateTechTrees()
	end
end

AddSimPostInit(UnlockCharacterSpecificRecipes)

-- 猪王修改，让其可以交易蓝图（蓝图相关玩法，仅在开启禁止科技时生效）
if disable_tech and TUNING.RB_PIGKING_MODIFY == true then
	modimport("scripts/pigkingmodify.lua")
end
-- 陷阱箱函数
modimport("scripts/trap_chest.lua")
-- 大型生物击杀公告，考拉象凋落物调整，树精调整
modimport("scripts/dead_announce.lua")
-- 影灯抽奖机
if TUNING.RB_NIGHTLIGHT_MODIFY then
    modimport("scripts/nightlight_lottery.lua")
end

-- 每日惊喜系统
if daygift == 2 then
    modimport("scripts/day_gift.lua")
end
------------------------------edit end