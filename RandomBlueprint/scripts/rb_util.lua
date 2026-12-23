-- 公共工具：蓝图抽取、吞噬者背包升级物品抽取、礼物打包，供猪王/暗夜灯/每日惊喜复用
local RBUtil = {}

-- 受限蓝图(直接生成概率更低)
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

local function find_elm(t, elm)
    for i, v in ipairs(t) do
        if v == elm then
            return true
        end
    end
    return false
end

-- 从 blueprint.lua 提取的初步筛选：排除无需蓝图、角色专属、TECH.LOST、TECH.NONE
function RBUtil.CanBlueprintRandomRecipe(recipe)
    if recipe.nounlock or recipe.builder_tag ~= nil then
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
    return hastech
end

-- 随机一个受限蓝图；restricted_chance 为受限物品被重新筛选的概率
function RBUtil.ChooseRandomBlueprint(restricted_chance)
    restricted_chance = restricted_chance or 0.1
    local recipes = {}
    for _, v in pairs(AllRecipes) do
        if IsRecipeValid(v.name) and RBUtil.CanBlueprintRandomRecipe(v) then
            table.insert(recipes, v)
        end
    end
    local name = (#recipes > 0 and recipes[math.random(#recipes)].name) or "unknown"
    if find_elm(need_rdtab, name) and math.random() < restricted_chance then
        name = (#recipes > 0 and recipes[math.random(#recipes)].name) or "unknown"
    end
    return name .. "_blueprint"
end

-- 获取玩家未解锁的蓝图；没有未解锁的则退回随机蓝图
function RBUtil.ChooseUnlockedBlueprint(player)
    if player == nil or player.components.builder == nil then
        return RBUtil.ChooseRandomBlueprint()
    end
    local unlocked = {}
    for _, v in pairs(AllRecipes) do
        if IsRecipeValid(v.name) and player.components.builder:KnowsRecipe(v.name) then
            unlocked[v.name] = true
        end
    end
    local possible = {}
    for _, v in pairs(AllRecipes) do
        if IsRecipeValid(v.name) and RBUtil.CanBlueprintRandomRecipe(v) and not unlocked[v.name] then
            table.insert(possible, v)
        end
    end
    if #possible > 0 then
        return possible[math.random(#possible)].name .. "_blueprint"
    end
    return RBUtil.ChooseRandomBlueprint()
end

-- 抛出物品
function RBUtil.LaunchItem(item, angle)
    local speed = math.random() * 4 + 2
    angle = (angle + math.random() * 60 - 30) * DEGREES
    item.Physics:SetVel(speed * math.cos(angle), math.random() * 2 + 8, speed * math.sin(angle))
end

-- 查找玩家身上的吞噬者背包（先装备栏，再物品栏）
function RBUtil.FindDevourerPack(player)
    if player == nil or player.components.inventory == nil then
        return nil
    end
    local inv = player.components.inventory
    for _, item in pairs(inv.equipslots) do
        if item and item.prefab == "devourer_pack" then
            return item
        end
    end
    for _, item in pairs(inv.itemslots or {}) do
        if item and item.prefab == "devourer_pack" then
            return item
        end
    end
    return nil
end

-- 抽取一个可吞噬的背包升级物品：未吞噬过或 max 未满；有 max 的给剩余数量 max-cur，没有 max 的给 1
-- 返回 { prefab = 物品名, count = 数量 }；没有背包时退回背包本身
function RBUtil.PickDevourerUpgrade(player)
    local pack = RBUtil.FindDevourerPack(player)
    local dev = pack and pack.components and pack.components.devourer or nil
    if dev == nil or dev.upgrade_effects == nil then
        return { prefab = "devourer_pack", count = 1 }
    end
    local candidates = {}
    local all = {}
    for prefab, effect in pairs(dev.upgrade_effects) do
        table.insert(all, prefab)
        local can_upgrade = effect.show and not effect.not_create
            and effect.hp == nil and effect.sanity == nil and effect.hunger == nil
            and ((not effect.enab) or (effect.max and (effect.cur or 0) < effect.max))
        if can_upgrade then
            local count = 1
            if effect.max then
                count = math.max(effect.max - (effect.cur or 0), 1)
            end
            table.insert(candidates, { prefab = prefab, count = count })
        end
    end
    if #candidates > 0 then
        return candidates[math.random(#candidates)]
    end
    -- 全部已吞噬/已满：退回随机一个升级物品
    if #all > 0 then
        return { prefab = all[math.random(#all)], count = 1 }
    end
    return { prefab = "devourer_pack", count = 1 }
end

-- 生成礼物盒：可堆叠物品叠成一摞，否则分成多件；玩家有背包则给玩家，否则放在目标位置
function RBUtil.SpawnGift(inst, giftloot)
    local bundleitems = {}
    for prefab, count in pairs(giftloot) do
        local item = SpawnPrefab(prefab)
        if item then
            if count > 1 then
                if item.components.stackable then
                    item.components.stackable.stacksize = count
                else
                    for i = 1, count - 1 do
                        local extra = SpawnPrefab(prefab)
                        if extra then
                            table.insert(bundleitems, extra)
                        end
                    end
                end
            end
            table.insert(bundleitems, item)
        end
    end
    local bundle = SpawnPrefab("gift")
    if bundle ~= nil then
        bundle.components.unwrappable:WrapItems(bundleitems)
    end
    for _, v in ipairs(bundleitems) do
        if v:IsValid() then
            v:Remove()
        end
    end
    if inst.components.inventory then
        inst.components.inventory:GiveItem(bundle)
    else
        local x, y, z = inst.Transform:GetWorldPosition()
        bundle.Transform:SetPosition(x, y, z)
    end
    return bundle
end

GLOBAL.RBUtil = RBUtil
