-- 吞噬者修复材料，被吞噬的装备的初始化
local require = require
local devourer_configs = require('devourer_configs')
local devourer_utils = require('devourer_utils')



-- 初始化吞噬者升级材料
local init_devourer_material = function(inst)
    if not inst:HasTag("devourer_material") then
        inst:AddTag("devourer_material")
    end
end
if devourer_configs and devourer_configs.hand_devour_items then
    for prefab_name, item in pairs(devourer_configs.hand_devour_items) do
        AddPrefabPostInit(prefab_name, function(inst)
            init_devourer_material(inst)
        end)
    end
end
if devourer_configs and devourer_configs.head_devour_items then
    for prefab_name, item in pairs(devourer_configs.head_devour_items) do
        AddPrefabPostInit(prefab_name, function(inst)
            init_devourer_material(inst)
        end)
    end
end
if devourer_configs and devourer_configs.body_devour_items then
    for prefab_name, item in pairs(devourer_configs.body_devour_items) do
        AddPrefabPostInit(prefab_name, function(inst)
            init_devourer_material(inst)
        end)
    end
end

-- 初始化吞噬者修复材料（这里读取tuning，因为这些不会变化，虽然其他的也不会变化，不过懒得改了）
if TUNING.DEVOURER and TUNING.DEVOURER.REPAIR then
    for prefab_name, repair in pairs(TUNING.DEVOURER.REPAIR) do
        AddPrefabPostInit(prefab_name, function(inst)
            -- 仅服务器端执行
            if not GLOBAL.TheWorld.ismastersim then
                return
            end
            -- 防止重复添加
            if not inst.components.devourer_repair then
                inst:AddComponent("devourer_repair")
            end
            -- 每个材料的吞噬者修复组件保存下对应的修复比例，避免后续还需要读取tuning
            inst.components.devourer_repair.repair = repair
        end)
    end
end

-- 提示方法的物品
if devourer_configs and devourer_configs.tip_devour_items then
    for prefab_name, repair in pairs(devourer_configs.tip_devour_items) do
        AddPrefabPostInit(prefab_name, function(inst)
            -- 仅服务器端执行
            if not GLOBAL.TheWorld.ismastersim then
                return
            end
            -- 防止重复添加
            if not inst.components.devourer_tip then
                inst:AddComponent("devourer_tip")
            end
        end)
    end
end