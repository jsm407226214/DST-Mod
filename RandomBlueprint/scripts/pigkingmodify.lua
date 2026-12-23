AddPrefabPostInit("blueprint", function(inst)
    inst:AddComponent("tradable")
    inst.components.tradable.goldvalue = 1
end)

-- 持久化交易蓝图数量
local function OnSave(inst, data)
    data.blueprint_trade_count = inst.blueprint_trade_count or 0
    return data
end

local function OnLoad(inst, data)
    if data then
        inst.blueprint_trade_count = data.blueprint_trade_count or 0
    end
end

-- 蓝图抽取/抛出/未解锁筛选统一使用 RBUtil（scripts/rb_util.lua）
local limit_blueprint_list = {
    "boat_cannon_blueprint",    --大炮套装蓝图
    "dock_woodposts_item_blueprint",    --码头柱蓝图
    "cannonball_rock_item_blueprint",   --炮弹蓝图
    "dock_kit_blueprint",   --码头蓝图
    "turf_monkey_ground_blueprint",     --月亮码头海滩地皮蓝图
    "码头套装蓝图",
    "月亮码头海滩地皮蓝图",
    "大炮套装蓝图",
    "码头桩蓝图",
    "炮弹蓝图",
}

local function ontradeforgold(inst, item, giver)
    AwardPlayerAchievement("pigking_trader", giver)

    local x, y, z = inst.Transform:GetWorldPosition()
    y = 4.5

    local angle
    if giver ~= nil and giver:IsValid() then
        angle = 180 - giver:GetAngleToPoint(x, 0, z)
    else
        local down = TheCamera:GetDownVec()
        angle = math.atan2(down.z, down.x) / DEGREES
        giver = nil
    end

    -- 蓝图交易计数
    inst.blueprint_trade_count = inst.blueprint_trade_count + 1
    local is_guaranteed = inst.blueprint_trade_count % 33 == 0
    local got_reward = false

    local unlocked_blueprint
    local new_bl
    -- 保底机制：每33次必定给未解锁蓝图
    if is_guaranteed and giver ~= nil and giver.components.builder ~= nil then
        new_bl = SpawnPrefab(RBUtil.ChooseUnlockedBlueprint(giver))
        unlocked_blueprint = true
        -- inst.blueprint_trade_count = 0  -- 重置计数器
    elseif math.random() < 0.5 then-- 普通情况：50%概率给蓝图
        new_bl = SpawnPrefab(RBUtil.ChooseRandomBlueprint())
    end
    
    local item_name = item:GetDisplayName() or STRINGS.RB_UnknownItem
    local giver_name = giver and giver:GetDisplayName() or STRINGS.RB_UnknownPlayer
    -- 生成物品
    if new_bl ~= nil then
        new_bl.Transform:SetPosition(x, y, z)
        RBUtil.LaunchItem(new_bl, angle)
        
        local give_item_name = new_bl:GetDisplayName() or STRINGS.RB_UnknownItem
        if unlocked_blueprint then
            TheNet:Announce(STRINGS.RB.GuaranteedUnlock:format(giver_name, item_name, give_item_name))
        else
            TheNet:Announce(giver_name .. STRINGS.RB.KingTradeSuccess:format(item_name) .. give_item_name .. 
            STRINGS.RB.TradeCountNotice:format(inst.blueprint_trade_count % 33))
        end
        inst.sg:GoToState("cointoss")
    else-- 失败
        local reject_msg = string.format(
            STRINGS.RB.PigKingReject[math.random(#STRINGS.RB.PigKingReject)],
            giver_name,
            item_name
        )
        TheNet:Announce(STRINGS.RB.TradeFailFormat .. reject_msg .. 
            STRINGS.RB.TradeCountNotice:format(inst.blueprint_trade_count % 33))
        inst.sg:GoToState("unimpressed")
    end
end

AddPrefabPostInit("pigking", function(inst)
    if inst.components.trader == nil then
        return
    end
    inst.blueprint_trade_count = 0  -- 初始化计数器
    -- 添加保存和加载函数
    inst.OnSave = OnSave
    inst.OnLoad = OnLoad
    local _OnAcceptOld = inst.components.trader.onaccept
    local function OnGetItemFromPlayer(inst, giver, item)
        -- print("Pig King received item from player:", item and item.prefab or "nil")
        if item and item.prefab == "blueprint" then
            inst:DoTaskInTime(2/3, ontradeforgold, item, giver)
        else
            if math.random() < 0.004 * (item and item.components.tradable and item.components.tradable.goldvalue or 0) then
                local x, y, z = inst.Transform:GetWorldPosition()
                y = 4.5
                local angle
                if giver ~= nil and giver:IsValid() then
                    angle = 180 - giver:GetAngleToPoint(x, 0, z)
                else
                    local down = TheCamera:GetDownVec()
                    angle = math.atan2(down.z, down.x) / DEGREES
                    giver = nil
                end
                local new_bl = SpawnPrefab(RBUtil.ChooseRandomBlueprint())
                new_bl.Transform:SetPosition(x, y, z)
                RBUtil.LaunchItem(new_bl, angle)
    
                local item_name = item:GetDisplayName() or STRINGS.RB_UnknownItem
                local giver_name = giver and giver:GetDisplayName() or STRINGS.RB_UnknownPlayer
                local give_item_name = new_bl:GetDisplayName() or STRINGS.RB_UnknownItem
                TheNet:Announce(giver_name .. STRINGS.RB.KingTradeSuccess:format(item_name) .. give_item_name)
            elseif _OnAcceptOld then
                -- 如果不是蓝图，调用原有的交易处理函数
                _OnAcceptOld(inst, giver, item)
            end
        end
    end
    inst.components.trader.onaccept = OnGetItemFromPlayer
end)