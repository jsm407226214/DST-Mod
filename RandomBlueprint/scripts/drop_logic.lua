-- 死亡掉落和挖矿砍树掉落逻辑

-- 导入必要的变量
local diaolv = GetModConfigData("lantudiaolv") --蓝图掉落倍率
local yuangulantu = GetModConfigData("yuangulantu") --是否禁用远古科技

-- 辅助函数
local function find_elment_intable (t,elm)
	for i, v in ipairs(t) do
		if v == elm then
			return true
		end
	end
	return false
end

-- 受限制的物品表
local need_rdtab = {
	"rope",
	"boards",
	"papyrus",
	"cutstone",
	"transistor",
	"icebox",
	"cookpot",
	"tent",
	"heatrock",
}

-- 从blueprint.lua中提取，初步筛选物品函数
local function CanBlueprintRandomRecipe_2(recipe)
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

-- 远古科技蓝图掉落函数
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

-- 从blueprint.lua中提取，蓝图掉落函数
local function lantudiaoluo_2 (inst,min,max)
	if inst.components.lootdropper == nil then
		-- 确保有掉落组件
		inst:AddComponent("lootdropper")
		if inst.components.lootdropper == nil then
			return
		end
	end

	-- 保存原始的掉落函数
	local original_lootsetfn = inst.components.lootdropper.lootsetfn
	local original_lootsetupfn = inst.components.lootdropper.lootsetupfn

	-- 生成要添加的额外掉落（蓝图）
	local extra_loots = {}
	local bl_allrecipes = {}
	for k, v in pairs(AllRecipes) do
		if IsRecipeValid(v.name) and CanBlueprintRandomRecipe_2(v) then
			table.insert(bl_allrecipes, v)
		end
	end

	for i=1, math.random(min,max) do
		local r_blueprint_name = (#bl_allrecipes > 0 and bl_allrecipes[math.random(#bl_allrecipes)].name) or "unknown"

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
			-- 先调用原始的 lootsetfn，确保原始掉落物会掉落
			original_lootsetfn(lootdropper)

			-- 然后添加额外掉落（蓝图）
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
			-- 先调用原始的 LootSetupFn，确保原始掉落物会掉落
			original_lootsetupfn(lootdropper)

			-- 然后添加额外掉落（蓝图）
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
		-- 直接添加额外掉落（蓝图），这样会在原始掉落的基础上额外掉落蓝图
		for _, loot in ipairs(extra_loots) do
			inst.components.lootdropper:AddChanceLoot(loot, 1)
		end

		if include_yuangulantu then
			yuangulantudiaoluo(inst)
		end
	end
end

-- 保留矿物和树木等非生物实体的列表
local non_creature_list = {
	-- 矿石
	"rock1", "rock2", "rock_flintless", "rock_flintless_med", "rock_flintless_low", 
	"stalagmite", "stalagmite_tall", "rock_moon", "rock_moon_shell", 
	"moonglass_rock", "seastack", "saltstack",
	
	-- 树木
	"evergreen", "evergreen_sparse", "deciduoustree",
	
	-- 石化树
	"rock_petrified_tree", "rock_petrified_tree_tall", "rock_petrified_tree_short", "rock_petrified_tree_old",
	
	-- 其他非生物
	-- "dead_sea_bones", 
	"bone", "sunkenchest",
	"lunarrift_crystal_small", "lunarrift_crystal_big"
}

-- 特殊生物的固定掉落
local special_drops = {
	["glommer"] = {1, 2},      -- 格罗姆掉落1-2个
	["hutch"] = {1, 1},        -- 哈奇掉落1个
	["chester"] = {1, 1},      -- 切斯特掉落1个
	["koalefant_winter"] = {1, 1},  -- 冬象掉落1个
	["koalefant_summer"] = {1, 1},  -- 夏象掉落1个
}

-- 为非生物实体添加掉落
for i,v in ipairs(non_creature_list) do
	AddPrefabPostInit(v, function(inst)
		if math.random()<.05*diaolv then
			lantudiaoluo_2(inst,1,1)
		end
	end)
end

-- 基于生物血量的掉落系统
-- 为所有生物添加掉落逻辑
local function AddBlueprintDropToCreature(inst)
	if not GLOBAL.TheWorld.ismastersim then
		return
	end
	
	-- 检查是否是生物（有战斗组件和生命值组件）
	if inst and inst.components and inst.components.combat and inst.components.health then
		-- 排除非生物实体
		if find_elment_intable(non_creature_list, inst.prefab) then
			return
		end
		
		-- 排除特殊处理的生物
		local special_creatures = {"leif", "leif_sparse"}
		if find_elment_intable(special_creatures, inst.prefab) then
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
		
		-- 获取生物的最大生命值
		local max_health = inst.components.health:GetMaxHealth()
		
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
	elseif inst and inst.components then
		-- 处理没血量的物品（使用倒数第二档概率：0.33*diaolv）
		if math.random()<0.33*diaolv then
			-- 确保有掉落组件
			if not inst.components.lootdropper then
				inst:AddComponent("lootdropper")
			end
			lantudiaoluo_2(inst, 1, 1)
		end
	end
end

-- 参考随机掉落模组的模式2实现
-- 通过修改lootdropper组件来实现蓝图的额外掉落
AddComponentPostInit("lootdropper", function(self)
	-- 保存原始的SpawnLootPrefab函数
	local original_SpawnLootPrefab = self.SpawnLootPrefab
	
	-- 重写SpawnLootPrefab函数
	function self:SpawnLootPrefab(lootprefab, pt)
		-- 先调用原始函数，确保原始掉落物会掉落
		local original_item = original_SpawnLootPrefab(self, lootprefab, pt)
		
		-- 检查是否是生物（有战斗组件和生命值组件）
		local inst = self.inst
		if inst and inst.components and inst.components.combat and inst.components.health then
			-- 排除非生物实体
			if find_elment_intable(non_creature_list, inst.prefab) then
				return original_item
			end
			
			-- 排除特殊处理的生物
			local special_creatures = {"daywalker", "daywalker2", "leif", "leif_sparse"}
			if find_elment_intable(special_creatures, inst.prefab) then
				return original_item
			end
			
			-- 处理特殊生物的固定掉落
			if special_drops[inst.prefab] then
				-- 确保有掉落组件
				if not inst.components.lootdropper then
					inst:AddComponent("lootdropper")
				end
				local min, max = unpack(special_drops[inst.prefab])
				-- 这里不需要调用lantudiaoluo_2，因为我们已经在下面根据生命值计算掉落
			end
			
			-- 获取生物的最大生命值
			local max_health = inst.components.health:GetMaxHealth()
			
			-- 根据生命值设置掉落概率和数量
			local drop_min, drop_max = 0, 0
			local should_drop = false
			
			if max_health <= 100 then
				-- 100以下
				if math.random()<0.01*diaolv then
					drop_min, drop_max = 1, 1
					should_drop = true
				end
			elseif max_health <= 300 then
				-- 101-300
				if math.random()<0.02*diaolv then
					drop_min, drop_max = 1, 1
					should_drop = true
				end
			elseif max_health <= 500 then
				-- 301-500
				if math.random()<0.05*diaolv then
					drop_min, drop_max = 1, 1
					should_drop = true
				end
			elseif max_health <= 800 then
				-- 501-800
				if math.random()<0.1*diaolv then
					drop_min, drop_max = 1, 1
					should_drop = true
				end
			elseif max_health <= 1000 then
				-- 801-1000
				if math.random()<0.2*diaolv then
					drop_min, drop_max = 1, 1
					should_drop = true
				end
			elseif max_health <= 1200 then
				-- 1001-1200
				if math.random()<0.33*diaolv then
					drop_min, drop_max = 1, 1
					should_drop = true
				end
			elseif max_health <= 1500 then
				-- 1201-1500
				drop_min, drop_max = 1, 1
				should_drop = true
			elseif max_health <= 2000 then
				-- 1501-2000
				drop_min, drop_max = 1, 2
				should_drop = true
			elseif max_health <= 5000 then
				-- 2001-5000
				drop_min, drop_max = 1, 3
				should_drop = true
			elseif max_health <= 10000 then
				-- 5001-10000
				drop_min, drop_max = 2, 4
				should_drop = true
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
				drop_min = math.min(base_min + n, 10)
				drop_max = math.min(base_max + n, 10)
				should_drop = true
			end
			
			-- 如果应该掉落蓝图，生成蓝图
			if should_drop then
				-- 生成要添加的额外掉落（蓝图）
				local extra_loots = {}
				local bl_allrecipes = {}
				for k, v in pairs(AllRecipes) do
					if IsRecipeValid(v.name) and CanBlueprintRandomRecipe_2(v) then
						table.insert(bl_allrecipes, v)
					end
				end
				
				local drop_count = math.random(drop_min, drop_max)
				for i=1, drop_count do
					local r_blueprint_name = (#bl_allrecipes > 0 and bl_allrecipes[math.random(#bl_allrecipes)].name) or "unknown"
					
					if find_elment_intable(need_rdtab,r_blueprint_name) and (math.random()<0.1) then	--如果是要限制的物品，只有10%直接生成，否则重新筛一个
						r_blueprint_name = (#bl_allrecipes > 0 and bl_allrecipes[math.random(#bl_allrecipes)].name) or "unknown"
					end
					
					local blueprint_prefab = r_blueprint_name.."_blueprint"
					-- 生成蓝图
					if blueprint_prefab then
						local blueprint = SpawnPrefab(blueprint_prefab)
						if blueprint then
							if pt then
								blueprint.Transform:SetPosition(pt.x, pt.y or 0, pt.z)
							else
								local x, y, z = inst.Transform:GetWorldPosition()
								blueprint.Transform:SetPosition(x, y or 0, z)
							end
						end
					end
				end
				
				-- 处理远古科技蓝图
				if yuangulantu then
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
			end
		end
		
		-- 为没血量的物品添加掉落
		if inst and inst.components and not (inst.components.combat and inst.components.health) then
			-- 使用倒数第二档概率：0.33*diaolv
			if math.random()<0.33*diaolv then
				-- 生成蓝图
				local bl_allrecipes = {}
				for k, v in pairs(AllRecipes) do
					if IsRecipeValid(v.name) and CanBlueprintRandomRecipe_2(v) then
						table.insert(bl_allrecipes, v)
					end
				end
				
				if #bl_allrecipes > 0 then
					r_blueprint_name = bl_allrecipes[math.random(#bl_allrecipes)].name
					local blueprint_prefab = r_blueprint_name.."_blueprint"
					local blueprint = SpawnPrefab(blueprint_prefab)
					if blueprint then
						if pt then
							blueprint.Transform:SetPosition(pt.x, pt.y or 0, pt.z)
						else
							local x, y, z = inst.Transform:GetWorldPosition()
							blueprint.Transform:SetPosition(x, y or 0, z)
						end
					end
				end
			end
		end
		
		return original_item
	end
end)

-- 为特殊生物添加掉落逻辑
AddWorldPostInit(function()
	-- 处理特殊生物的固定掉落
	for prefab_name, drop_range in pairs(special_drops) do
		AddPrefabPostInit(prefab_name, function(inst)
			if not GLOBAL.TheWorld.ismastersim then
				return inst
			end
			
			-- 确保有掉落组件
			if not inst.components.lootdropper then
				inst:AddComponent("lootdropper")
			end
			
			-- 添加固定掉落
			local min, max = unpack(drop_range)
			local drop_count = math.random(min, max)
			
			-- 生成蓝图
			local bl_allrecipes = {}
			for k, v in pairs(AllRecipes) do
				if IsRecipeValid(v.name) and CanBlueprintRandomRecipe_2(v) then
					table.insert(bl_allrecipes, v)
				end
			end
			
			for i=1, drop_count do
				if #bl_allrecipes > 0 then
					r_blueprint_name = bl_allrecipes[math.random(#bl_allrecipes)].name
					local blueprint_prefab = r_blueprint_name.."_blueprint"
					if blueprint_prefab then
						inst.components.lootdropper:AddChanceLoot(blueprint_prefab, 1)
					end
				end
			end
			
			return inst
		end)
	end
	
	-- 为所有生物添加蓝图掉落，确保在随机掉落模组模式1下也能正常工作
	local common_creatures = {
		-- 基础生物
		"spider", "hound", "pigman", "bunnyman", "merm", "frog", "bee", "butterfly",
		"rabbit", "perd", "crow", "robin", "firehound", "icehound", "mutatedhound",
		
		-- 中级生物
		"koalefant_summer", "koalefant_winter", "beefalo", "tallbird", "spiderqueen", "leif", "leif_sparse",
		"warg", "spat", "deer", "dangerous_smallbird", "walrus", "little_walrus",
		
		-- 高级生物
		"deerclops", "bearger", "dragonfly", "beequeen", "klaus", "malbatross", "stalker",
		"stalker_forest", "minotaur", "toadstool", "toadstool_dark", "eyeofterror",
		
		-- 特殊生物
		"glommer", "chester", "hutch", "krampus", "shadow_rook", "shadow_knight", "shadow_bishop",
		
		-- 海洋生物
		"shark", "crab", "oceanfish_small_1", "oceanfish_small_2", "oceanfish_medium_1", "oceanfish_medium_2",
		
		-- 洞穴生物
		"bat", "slurtle", "snurtle", "worm", "tentacle", "crawlinghorror", "terrorbeak",
		
		-- 其他生物
		"monkey", "rocky", "mossling", "penguin", "mutated_penguin", "grassgator", "moose",
	}
	
	for _, prefab_name in ipairs(common_creatures) do
		AddPrefabPostInit(prefab_name, function(inst)
			if not GLOBAL.TheWorld.ismastersim then
				return inst
			end
			
			-- 确保有掉落组件
			if not inst.components.lootdropper then
				inst:AddComponent("lootdropper")
			end
			
			-- 检查是否是生物（有战斗组件和生命值组件）
			if inst and inst.components and inst.components.combat and inst.components.health then
				-- 获取生物的最大生命值
				local max_health = inst.components.health:GetMaxHealth()
				
				-- 根据生命值设置掉落概率
				local should_add_blueprint = false
				
				if max_health <= 100 then
					-- 100以下
					if math.random()<0.01*diaolv then
						should_add_blueprint = true
					end
				elseif max_health <= 300 then
					-- 101-300
					if math.random()<0.02*diaolv then
						should_add_blueprint = true
					end
				elseif max_health <= 500 then
					-- 301-500
					if math.random()<0.05*diaolv then
						should_add_blueprint = true
					end
				elseif max_health <= 800 then
					-- 501-800
					if math.random()<0.1*diaolv then
						should_add_blueprint = true
					end
				elseif max_health <= 1000 then
					-- 801-1000
					if math.random()<0.2*diaolv then
						should_add_blueprint = true
					end
				elseif max_health <= 1200 then
					-- 1001-1200
					if math.random()<0.33*diaolv then
						should_add_blueprint = true
					end
				else
					-- 1201以上
					should_add_blueprint = true
				end
				
				-- 如果应该添加蓝图掉落
				if should_add_blueprint then
					-- 添加蓝图掉落
					local bl_allrecipes = {}
					for k, v in pairs(AllRecipes) do
						if IsRecipeValid(v.name) and CanBlueprintRandomRecipe_2(v) then
							table.insert(bl_allrecipes, v)
						end
					end
					
					if #bl_allrecipes > 0 then
						r_blueprint_name = bl_allrecipes[math.random(#bl_allrecipes)].name
						local blueprint_prefab = r_blueprint_name.."_blueprint"
						if blueprint_prefab then
							inst.components.lootdropper:AddChanceLoot(blueprint_prefab, 1)
						end
					end
				end
			end
		end)
	end
end)
