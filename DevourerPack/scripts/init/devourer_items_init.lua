local add_configs = require('configs/add_configs')
local add_utils = require('utils/add_utils')

-- 给指定的可升级物品添加升级组件
if add_configs and add_configs.upgrade_effects then
    for prefab_name, effect in pairs(add_configs.upgrade_effects) do
        AddPrefabPostInit(prefab_name, function(inst)
            -- no_move：不可移动物品，只加 devourer_no_move 标签(拿背包对准地上物品吞)
            -- two_way(双向吞噬)：标签和 devourer_pack_up 组件都加(拿着物品右键背包吞 / 拿背包对地上吞 都行)
            add_utils.debug_print("Init upgrade_effects for prefab:", prefab_name,
                ", no_move:", effect and effect.no_move and "yes" or "no",
                ", two_way:", effect and effect.two_way and "yes" or "no")
            if effect and (effect.no_move or effect.two_way) then
                if inst and not inst:HasTag("devourer_no_move") then
                    inst:AddTag("devourer_no_move")
                end
            end
            if effect and not effect.no_move then
                -- 仅服务器端执行
                if not GLOBAL.TheWorld.ismastersim then
                    return
                end
                -- 防止重复添加
                if not inst.components.devourer_pack_up then
                    inst:AddComponent("devourer_pack_up")
                end
            end
        end)
    end
end

-- 炮塔材料/能力建筑/扩距建筑现在都在 upgrade_effects 里(建筑带 no_move)，
-- 上面那张表已经负责给它们加 devourer_pack_up 组件或 devourer_no_move 标签。
