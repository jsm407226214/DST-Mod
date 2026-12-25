GLOBAL.setmetatable(env,{__index=function(t,k) return GLOBAL.rawget(GLOBAL,k) end})
local containers = require("containers")
local devourer_utils = require("devourer_utils")  -- 注意路径要正确

-- 告诉引擎：devourer 组件需要同步到客户端
AddReplicableComponent("devourer")
AddReplicableComponent("devourerhand")

-- 导入配置
modimport("scripts/devourer_tunings.lua")
-- 导入语言
modimport("scripts/language/devourer_language.lua")
-- 导入物品
modimport("scripts/devourer_assets.lua")
-- 导入物品配方
modimport("scripts/devourer_recipes.lua")
-- 导入容器设置
modimport("scripts/devourer_containers.lua")
-- 导入SG
modimport("scripts/devourer_sgs.lua")
-- 导入按键配置
modimport("scripts/devourer_keybind.lua")
-- -- 导入皮肤
modimport("scripts/devourer_skins.lua")
-- 导入猪王重写配置
modimport("scripts/init/pigking.lua")
-- 导入换肤重写配置
modimport("scripts/init/reskin_tool.lua")
-- 导入吞噬者相关物品初始化
modimport("scripts/init/devourer_items.lua")
-- 导入动作
modimport("scripts/devourer_actions.lua")
-- 导入RPC
modimport("scripts/devourer_rpcs.lua")
-- 导入世界的变动
modimport("scripts/init/world.lua")

-- ============================================
-- 测试模块（控制台命令，常驻注册）
-- 调试日志已经搬进手杖控制面板，启动时读不到面板上的选择，所以这里始终加载；
-- 每个命令自己检查 TUNING.DEVOURER_HAND_DEBUG，没开就只提示一句、不执行。
-- ============================================
modimport("scripts/devourer_test.lua")


-- -- 去除护目镜黑边
-- AddClassPostConstruct("widgets/gogglesover", function(self)
--     local oldToggleGoggles = self.ToggleGoggles
--     function self:ToggleGoggles(show, ...)
--         if self.owner and self.owner.replica.inventory and self.owner.replica.inventory:EquipHasTag("devourer_head") then
--             show = false
--         end
--         return oldToggleGoggles(self, show, ...)
--     end
-- end)


--吞噬者手杖只有装备的时候才能切换状态
AddComponentPostInit("spellbook", function(self)
	local oldCanBeUsedBy = self.CanBeUsedBy
	self.CanBeUsedBy=function(self, ...)
		if self.inst and self.inst.prefab=="devourer_hand" and self.inst.replica.equippable then
			return self.inst.replica.equippable:IsEquipped() and self.items ~= nil and #self.items > 0
		end
		if oldCanBeUsedBy then
			return oldCanBeUsedBy(self, ...)
		end
	end
end)

-- 女王火炬暗影退避：让吞噬者手杖也参与官方的 FindClosestQueenTorch 判定
-- (暗影生物退避、方尖碑降下、查理竞技场等效果全部复用官方逻辑)
-- 与吞噬者背包共存：双方各自维护独立光源表，各自用 rawget 链式包装，互不覆盖。
local HandQueenTorchAura = require("components/devourerhand_torch_aura")
local G = GLOBAL
local hand_queen_torch_hook_installed = false
AddSimPostInit(function()
    if hand_queen_torch_hook_installed then return end
    hand_queen_torch_hook_installed = true

    -- rawget 取到的是「此刻」的全局函数：若背包已装过，这里拿到的是背包的包装版，
    -- 于是形成 手杖 -> 背包 -> 官方 的调用链，两个 mod 的光源都能被查到。
    local original_find = rawget(G, "FindClosestQueenTorch")
    local original_find_at = rawget(G, "FindClosestQueenTorchAtXZ")

    G.FindClosestQueenTorchAtXZ = function(x, z)
        local torch = original_find_at and original_find_at(x, z) or nil
        return torch or HandQueenTorchAura.FindClosestAtXZ(x, z)
    end

    G.FindClosestQueenTorch = function(inst)
        local torch = original_find and original_find(inst) or nil
        if torch then return torch end
        -- 官方原版在没有女王火炬时会提前 return nil，我们的补丁为了再查一次自己的光环会继续往下走；
        -- 这里必须自己挡住没有 Transform / 已失效的调用方(_runaway 的 getfn、查理竞技场、夜影怪等都会传实体)
        if inst == nil or inst.Transform == nil then
            return nil
        end
        local x, _, z = inst.Transform:GetWorldPosition()
        return HandQueenTorchAura.FindClosestAtXZ(x, z)
    end
end)

-- 修改官方的逻辑，避免某些报错
AddSimPostInit(function()
    local _old = EntityScript.HasActionComponent
    
    function EntityScript:HasActionComponent(name)
        -- print("Devourer HasActionComponent Check:", name, self and self.prefab or "nil")
        -- 正确调用原方法（保留self传递）
        local ok, ret = pcall(function() 
            return _old(self, name)  -- 注意这里用闭包保留self
        end)
        
		-- print("Devourer HasActionComponent pcall finished")
        if not ok then
            return false
		-- else
		-- 	print("Devourer HasActionComponent ok")
        end
        return ret
    end
end)


-- 1. 确保命名空间存在
local MOD_NAME = "devourer"

-- 2. 服务端注册客户端请求RPC
AddModRPCHandler(MOD_NAME, "SetControl", function(player, key, value, callback_id)
    devourer_utils.debug_print("[服务端RPC] Devourer收到SetControl请求，player:", player, "，key:", key, "，value:", value, "，callback_id:", callback_id)
    
    -- 基础校验：玩家是否有效
    if not (player and player:IsValid()) then
        devourer_utils.debug_print("[服务端RPC] Devourer玩家无效，拒绝处理")
        return
    end
    
    -- 获取玩家装备的背包
    local devourer_hand, devourer_head, devourer_body = devourer_utils.GetDevourer(player)
    if devourer_hand and devourer_hand.components.devourerhand then
        -- 调用服务端组件的SetControl方法（带权限验证）
        devourer_hand.components.devourerhand:SetControl(key, value, callback_id)
    end
end)

-- 2.5 服务端注册客户端请求全量同步RPC
-- 打开面板时补一次全量：中途加入/重连的客户端可能只收到过增量数据
AddModRPCHandler(MOD_NAME, "RequestFullSync", function(player)
    if not (player and player:IsValid()) then
        return
    end
    local devourer_hand = devourer_utils.GetDevourer(player)
    local comp = devourer_hand and devourer_hand.components.devourerhand
    if comp then
        devourer_utils.debug_print("[服务端RPC] RequestFullSync：补发全量 effects + controls")
        comp:_SyncUpgradeEffects()
        comp:_SyncControlsToReplica()
    else
        devourer_utils.debug_print("[服务端RPC] RequestFullSync：未找到手杖")
    end
end)

-- 3. 客户端注册服务端通知RPC
-- 和吞噬者背包一致：SendModRPCToClient 的第一个可变参数是路由用的 userid，不会传进回调；
-- 布尔值会被序列化丢掉，实体也不能传（传 owner 会导致 Invalid RPC data type、回调永远不触发），
-- 所以服务端统一发 1/0 和基础类型，这里还原成面板用的 result 表
AddClientModRPCHandler(MOD_NAME, "OnControlUpdated", function(success_int, key, value, reason, callback_id)
    if ThePlayer == nil or not ThePlayer:IsValid() then
        return
    end
    local result = {
        success = success_int == 1,
        key = key,
        value = value,
        reason = (reason ~= nil and reason ~= "") and reason or nil,
        callback_id = callback_id
    }
    ThePlayer:PushEvent("devourer_control_updated", result)
end)

-- ============================================================
-- 吞噬者手杖容器允许“从 2 格缩回 1 格”（钓竿容器：海钓 2 格 ↔ 玻璃竿 1 格）
-- 原版 Container:SetNumSlots 有 assert(numslots >= self.numslots)，只允许扩容；
-- 我们切钓竿容器界面时需要收缩，必须在校验前放行（仅对 devourer_hand 生效，其他容器照旧）。
-- 注意：必须在能力勋章等 mod 包装 container 组件之前执行（Devourer 是第一个加载的 mod）。
-- ============================================================
local DevourerContainer = require("components/container")
if DevourerContainer ~= nil and DevourerContainer.SetNumSlots ~= nil and not DevourerContainer._devourer_shrink_patched then
    DevourerContainer._devourer_shrink_patched = true
    local _devourer_old_SetNumSlots = DevourerContainer.SetNumSlots
    DevourerContainer.SetNumSlots = function(self, numslots, ...)
        if numslots < self.numslots
            and self.inst ~= nil
            and self.inst.prefab == "devourer_hand" then
            -- 允许收缩：调用方（tool_UpdateRodContainer）已提前把道具取出并迁移，这里只改槽位数
            self.numslots = numslots
            return
        end
        return _devourer_old_SetNumSlots(self, numslots, ...)
    end
end

-- ============================================================
-- 客户端动作补丁（测试版）
-- 能力勋章月光锤：为吞噬者手杖（锤/多功能工具形态）补上右键 MEDALSPECIALHAMMER 特殊破坏的可用性判定
-- ============================================================
local function DevourerMedalHammerRightClick(inst, doer, target, actions, right)
    if not right or inst == nil or inst.prefab ~= "devourer_hand" or target == nil then
        return
    end
    local action = GLOBAL.ACTIONS ~= nil and GLOBAL.ACTIONS.MEDALSPECIALHAMMER or nil
    -- 用 rawget：没装能力勋章时 TUNING_MEDAL 不存在，直接读全局会在 strict.lua 下报错崩溃
    local tuning = rawget(GLOBAL, "TUNING_MEDAL")
    if action == nil or tuning == nil or tuning.SPECIAL_HAMMER_LOOT == nil then
        return
    end
    if action.priority == nil or action.priority < 10 then
        action.priority = 10
    end
    if inst.net_medal_hammer_ok == nil or not inst.net_medal_hammer_ok:value() then
        return
    end
    local moon = (GLOBAL.TheWorld ~= nil and GLOBAL.TheWorld.state ~= nil and GLOBAL.TheWorld.state.isfullmoon)
        or (doer ~= nil and doer:HasTag("inmoonlight"))
    if not moon then
        return
    end
    if tuning.SPECIAL_HAMMER_LOOT[target.prefab] == nil then
        return
    end
    for i = 1, #actions do
        if actions[i] == action then
            return
        end
    end
    table.insert(actions, action)
end
AddComponentAction("EQUIPPED", "tool", DevourerMedalHammerRightClick)
