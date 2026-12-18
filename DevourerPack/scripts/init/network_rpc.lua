-- 网络 RPC 注册：吞噬者背包控制面板通信

local add_utils = require("utils/add_utils")
local MOD_NAME = "devourer_pack"

-- 服务端：接收客户端控制请求
AddModRPCHandler(MOD_NAME, "SetControl", function(player, key, value, callback_id, is_hotkey)
    add_utils.debug_print("[服务端RPC] SetControl", player, key, value, callback_id, is_hotkey)
    if not (player and player:IsValid()) then return end

    local devourer_pack = add_utils.GetDevourerPack(player)
    if devourer_pack and devourer_pack.components.devourer then
        devourer_pack.components.devourer:SetControl(key, value, callback_id, is_hotkey)
    end
end)

-- 服务端：客户端打开面板/重新装备后请求一次全量同步
-- 中途加入或重连的客户端只收到最后一次增量，打开面板时补一次全量。
-- 客户端会带上它三条通道各自已应用的版本号，三个都对得上就直接跳过(少发一次全量)。
AddModRPCHandler(MOD_NAME, "RequestFullSync", function(player, effects_ver, shows_ver, controls_ver)
    add_utils.debug_print("[服务端RPC] RequestFullSync", player, effects_ver, shows_ver, controls_ver)
    if not (player and player:IsValid()) then return end

    local devourer_pack = add_utils.GetDevourerPack(player)
    local devourer = devourer_pack and devourer_pack.components.devourer
    if devourer then
        if devourer:SyncVersionsMatch(effects_ver, shows_ver, controls_ver) then
            add_utils.debug_print("[服务端RPC] RequestFullSync: 版本一致，跳过全量")
            return
        end
        devourer:_SyncUpgradeEffects()
        devourer:_SyncModsndEventsShow()
        devourer:_SyncControlsToReplica()
        add_utils.debug_print("[DevourerPack] RequestFullSync: full sync sent to " .. tostring(player.name or player.userid))
    else
        add_utils.debug_print("[服务端RPC] RequestFullSync: 未找到已装备的吞噬者背包")
    end
end)

-- 服务端：接收客户端功能切换快捷键请求
AddModRPCHandler(MOD_NAME, "SwitchControlFunction", function(player)
    add_utils.debug_print("[服务端RPC] SwitchControlFunction", player)
    if not (player and player:IsValid()) then return end

    local devourer_pack = add_utils.GetDevourerPack(player)
    if devourer_pack and devourer_pack.components.devourer then
        devourer_pack.components.devourer:SwitchControlFunction()
    end
end)

-- 服务端：接收客户端功能执行快捷键请求
AddModRPCHandler(MOD_NAME, "ExecuteControlFunction", function(player)
    add_utils.debug_print("[服务端RPC] ExecuteControlFunction", player)
    if not (player and player:IsValid()) then return end

    local devourer_pack = add_utils.GetDevourerPack(player)
    if devourer_pack and devourer_pack.components.devourer then
        devourer_pack.components.devourer:ExecuteControlFunction()
    end
end)

-- 客户端：接收服务端控制更新通知
-- 注意：SendModRPCToClient 的第一个可变参数是路由用的 userid，不会传进回调；
-- 而且布尔值会被序列化丢掉，所以这里统一收 1/0，实体也不能传(之前传 owner 导致回调永远不触发)。
AddClientModRPCHandler(MOD_NAME, "OnControlUpdated", function(success_int, key, value, reason, callback_id)
    if ThePlayer == nil or not ThePlayer:IsValid() then
        return
    end
    local result = {
        success = success_int == 1,
        key = key,
        value = value,
        reason = (reason ~= nil and reason ~= "") and reason or nil,
        callback_id = callback_id,
    }
    ThePlayer:PushEvent("devourer_control_updated", result)
end)
