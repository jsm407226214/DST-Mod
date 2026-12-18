-- 地图传送：吞噬传送魔杖(telestaff)后解锁。参考小恶魔沃托克斯的地图瞬移——
-- 打开地图时 playercontroller 会置 checkingmapactions，我们在“点的特殊动作”里追加传送动作。
-- 为了不和沃托克斯抢右键：只有在控制面板点过“吞噬者传送”进入传送模式后，地图才会出现这个动作；
-- 关闭地图即解除模式(不做超时)。
local add_configs = require("configs/add_configs")
local add_utils = require("utils/add_utils")

local MOD_NAME = "devourer_pack"
local ACTION_ID = "DP_MAP_TELEPORT"
local SUIT_TIERS = add_configs.suits.magic_suit.tiers

local function T(key, ...)
    local msgs = (STRINGS.DP_DevourerPack and STRINGS.DP_DevourerPack.MAP_TP) or {}
    local text = msgs[key] or key
    if select("#", ...) > 0 and select(1, ...) ~= nil then
        return string.format(text, ...)
    end
    return text
end

local function Say(doer, msg)
    if doer ~= nil and doer:IsValid() and doer.components.talker ~= nil then
        doer.components.talker:Say(msg)
    end
end

-- 客户端回调收不到路由用的 userid，而且布尔值会被序列化丢掉，所以只传数字和字符串
local function NotifyClient(player, mode, reason, amount)
    SendModRPCToClient(CLIENT_MOD_RPC[MOD_NAME]["OnMapTeleportArm"], player.userid,
        mode, tostring(reason or ""), tonumber(amount) or 0)
end

-- 标签由 devourer 组件按 stats.mapteleport 增删，客户端也拿得到
local function CanUse(inst)
    if inst == nil or not inst:IsValid() then
        return false
    end
    if inst:HasTag("mapteleport") then
        return true -- 旧存档可能还挂着标签
    end
    -- 不再给玩家挂标签(省名额)：直接看背包里传送魔杖的吞噬状态
    local pack = add_utils.GetDevourerPack(inst)
    if pack == nil then
        return false
    end
    if TheWorld.ismastersim then
        local dev = pack.components.devourer
        return dev ~= nil and dev.stats ~= nil and dev.stats.mapteleport == true
    end
    local replica = pack.replica ~= nil and pack.replica.devourer or nil
    local effects = replica ~= nil and replica.upgrade_effects or nil
    local effect = effects ~= nil and effects.telestaff or nil
    return effect ~= nil and effect.enab == true
end

-- 传送模式：点按钮开启，关闭地图时取消(两端各自记一份，实体字段不联网)
local function ArmTeleport(inst)
    if inst == nil or not inst:IsValid() then
        return
    end
    inst._dp_tp_armed = true
end

local function ClearTeleportArm(inst)
    if inst == nil or not inst:IsValid() then
        return
    end
    inst._dp_tp_armed = nil
end

-- 服务端：只有装备着背包且已解锁传送时才拿得到 devourer
local function GetServerDevourer(inst)
    if inst == nil or not inst:IsValid() then
        return nil
    end
    local pack = add_utils.GetDevourerPack(inst)
    local devourer = pack and pack.components.devourer or nil
    if devourer == nil or devourer.stats == nil or not devourer.stats.mapteleport then
        return nil
    end
    return devourer
end

-- 紫宝石只认吞噬者背包自己的格子：玩家物品栏和其他容器都不算
local function GetPackContainer(doer)
    local pack = add_utils.GetDevourerPack(doer)
    return pack and pack.components.container or nil
end

local function CountStoredItems(doer, prefab)
    if prefab == nil then
        return 0
    end
    local container = GetPackContainer(doer)
    if container == nil then
        return 0
    end
    local total = 0
    for _, item in pairs(container.slots or {}) do
        if item ~= nil and item.prefab == prefab then
            total = total + (item.components.stackable ~= nil and item.components.stackable:StackSize() or 1)
        end
    end
    return total
end

local function TakeStoredItems(doer, prefab, amount)
    local container = GetPackContainer(doer)
    if container == nil then
        return false
    end
    local matches = {}
    for _, item in pairs(container.slots or {}) do
        if item ~= nil and item.prefab == prefab then
            table.insert(matches, item)
        end
    end
    local taken = 0
    for _, item in ipairs(matches) do
        if taken >= amount or not item:IsValid() then
            break
        end
        local stackable = item.components.stackable
        local have = stackable ~= nil and stackable:StackSize() or 1
        local take = math.min(amount - taken, have)
        if take >= have then
            item:Remove()
        else
            stackable:Get(take):Remove()
        end
        taken = taken + take
    end
    return taken >= amount
end

-- 查不到宝石时把两边内容打出来，便于定位“宝石到底算在哪”
local function LogCostScan(doer, prefab, need)
    local container = GetPackContainer(doer)
    if container == nil then
        add_utils.debug_print("[地图传送] 未找到吞噬者背包容器")
    else
        local parts = {}
        for slot, item in pairs(container.slots or {}) do
            if item ~= nil and item:IsValid() then
                local n = item.components.stackable ~= nil and item.components.stackable:StackSize() or 1
                table.insert(parts, string.format("%s=%s x%d", tostring(slot), tostring(item.prefab), n))
            end
        end
        table.sort(parts)
        add_utils.debug_print(string.format("[地图传送] 背包容器 numslots=%s 需要%s x%d 内容: %s",
            tostring(container.numslots), tostring(prefab), need, table.concat(parts, ", ")))
    end
    local inventory = doer.components.inventory
    if inventory ~= nil then
        local parts = {}
        for slot, item in pairs(inventory.itemslots or {}) do
            if item ~= nil and item:IsValid() then
                table.insert(parts, string.format("%s=%s", tostring(slot), tostring(item.prefab)))
            end
        end
        table.sort(parts)
        add_utils.debug_print("[地图传送] 玩家物品栏: " .. table.concat(parts, ", "))
    end
end

local function CheckAfford(doer, devourer)
    local gem_prefab, gem_amount, sanity_pct, hunger_pct = devourer:GetMapTeleportCost()
    if gem_amount > 0 and CountStoredItems(doer, gem_prefab) < gem_amount then
        LogCostScan(doer, gem_prefab, gem_amount)
        return false, "NO_GEM", gem_amount
    end
    local sanity = doer.components.sanity
    if sanity ~= nil and sanity_pct > 0 and sanity.current - sanity_pct * (sanity.max or 0) < 1 then
        return false, "NO_SANITY"
    end
    local hunger = doer.components.hunger
    if hunger ~= nil and hunger_pct > 0 and hunger.current - hunger_pct * (hunger.max or 0) < 1 then
        return false, "NO_HUNGER"
    end
    return true
end

local function CountMagicSuit(effects)
    local count = 0
    for _, effect in pairs(effects or {}) do
        if effect.enab and (not effect.max or (effect.cur or 0) > 0) and effect.magic_suit then
            count = count + (effect.cur or 1)
        end
    end
    return count
end

local function SumTeleportDiscount(count)
    local discount = 0
    for tier, tierfx in pairs(SUIT_TIERS) do
        if count >= tier and tierfx.teleport_discount ~= nil then
            discount = discount + tierfx.teleport_discount
        end
    end
    return discount
end

-- 服务端读 stats，客户端读 replica(和面板的套装计数口径一致)，两端都要显示消耗
local function GetTeleportCost(inst)
    local cfg = add_configs.map_teleport
    local discount = 0
    local gem_amount = cfg.gem_amount
    local pack = inst ~= nil and add_utils.GetDevourerPack(inst) or nil
    if pack ~= nil then
        local devourer = pack.components.devourer
        if devourer ~= nil and devourer.stats ~= nil then
            return devourer:GetMapTeleportCost()
        end
        local replica = pack.replica ~= nil and pack.replica.devourer or nil
        if replica ~= nil then
            discount = SumTeleportDiscount(CountMagicSuit(replica.upgrade_effects))
            -- 官方 container_replica 只在背包打开时同步格子内容，客户端读的是
            -- inventorybar 重建时缓存的那份标记(改宝石格必须先开背包，缓存不会落后)
            if pack._dp_enchant_purple == true then
                gem_amount = cfg.enchant_gem_amount
                local king_cane = replica.upgrade_effects ~= nil and replica.upgrade_effects.king_cane or nil
                discount = discount + ((king_cane ~= nil and king_cane.enab == true)
                    and cfg.enchant_discount_boosted or cfg.enchant_discount)
            end
        end
    end
    return cfg.gem_prefab, gem_amount,
        math.max(0, cfg.sanity_pct - discount),
        math.max(0, cfg.hunger_pct - discount)
end

local function IsNotBlocked(pt)
    return TheWorld.Map ~= nil
        and TheWorld.Map:IsPassableAtPoint(pt:Get())
        and not TheWorld.Map:IsGroundTargetBlocked(pt)
end

local function CanTeleportTo(inst, pt)
    local x, y, z = inst.Transform:GetWorldPosition()
    return IsNotBlocked(pt) and IsTeleportingPermittedFromPointToPoint(x, y, z, pt.x, pt.y, pt.z)
end

local MapTeleport = Action({
    rmb = true,
    instant = true,
    map_only = true,
    closes_map = true,
    invalid_hold_action = true,
    mount_valid = true,
})
MapTeleport.id = ACTION_ID
-- 地图上的动作名用的是 str(strfn 不参与显示)，这里取本地化文案
MapTeleport.str = (STRINGS.DP_DevourerPack and STRINGS.DP_DevourerPack.MAP_TP
    and STRINGS.DP_DevourerPack.MAP_TP.ACTION) or "Devourer Teleport"
-- 地图上的点和人物隔着整张图，不能做“先走到目标再执行”的校验
MapTeleport.customarrivecheck = function() return true end

MapTeleport.strfn = function(act)
    if not CanUse(act and act.doer) then
        return T("ACTION")
    end
    local _, gem_amount, sanity_pct, hunger_pct = GetTeleportCost(act.doer)
    local sp = math.floor(sanity_pct * 100 + 0.5)
    local hp = math.floor(hunger_pct * 100 + 0.5)
    if gem_amount <= 0 then
        return T("ACTION_COST_NO_GEM", sp, hp)
    end
    return T("ACTION_COST", gem_amount, sp, hp)
end

-- playercontroller 在地图选点时会调用它确认落点，返回修正后的坐标
MapTeleport.maponly_checkvalidpos_fn = function(act)
    local doer = act.doer
    if not CanUse(doer) then
        return false
    end
    if doer._dp_tp_armed ~= true then
        add_utils.debug_print("[地图传送] 校验落点被拒：传送模式已解除")
        return false
    end
    local pt = act:GetActionPoint()
    if pt == nil or not CanTeleportTo(doer, pt) then
        return false, "NOTARGET"
    end
    return true, nil, pt.x, pt.z
end

MapTeleport.fn = function(act)
    if not TheWorld.ismastersim then
        return false
    end

    local doer = act.doer
    -- 必须在传送模式内(面板点过、且没关过地图/没传送成功过)，否则一次都不给传
    if doer == nil or not doer:IsValid() or doer._dp_tp_armed ~= true then
        add_utils.debug_print("[地图传送] 拒绝：不在传送模式内(已关过地图或已传送过一次)")
        return false
    end
    local devourer = GetServerDevourer(doer)
    if not CanUse(doer) or devourer == nil then
        add_utils.debug_print("[地图传送] 拒绝：背包已卸下或传送未解锁")
        return false
    end

    local pt = act:GetActionPoint()
    if pt == nil or not CanTeleportTo(doer, pt) then
        Say(doer, T("BLOCKED"))
        return false
    end

    local affordable, reason, reason_arg = CheckAfford(doer, devourer)
    if not affordable then
        Say(doer, T(reason, reason_arg))
        return false
    end

    local gem_prefab, gem_amount, sanity_pct, hunger_pct = devourer:GetMapTeleportCost()
    local sanity = doer.components.sanity
    local hunger = doer.components.hunger
    local sanity_cost = sanity ~= nil and sanity_pct * (sanity.max or 0) or 0
    local hunger_cost = hunger ~= nil and hunger_pct * (hunger.max or 0) or 0

    if gem_amount > 0 then
        TakeStoredItems(doer, gem_prefab, gem_amount)
    end
    if sanity_cost > 0 then
        sanity:DoDelta(-sanity_cost)
    end
    if hunger_cost > 0 then
        hunger:DoDelta(-hunger_cost)
    end

    ClearTeleportArm(doer)

    local from_x, from_y, from_z = doer.Transform:GetWorldPosition()
    doer.Physics:Teleport(pt.x, 0, pt.z)
    doer:PushEvent("teleported")

    local backfx = SpawnPrefab("sand_puff_large_back")
    if backfx ~= nil then
        backfx.Transform:SetPosition(from_x, from_y - .1, from_z)
    end
    local frontfx = SpawnPrefab("sand_puff_large_front")
    if frontfx ~= nil then
        frontfx.Transform:SetPosition(pt.x, 0, pt.z)
    end
    if doer.SoundEmitter ~= nil then
        doer.SoundEmitter:PlaySound("dontstarve/common/staffteleport")
    end

    add_utils.debug_print(string.format("[地图传送] %s -> (%.1f, %.1f) 消耗%d宝石/%d%%精神/%d%%饥饿",
        tostring(doer.name or doer.userid), pt.x, pt.z, gem_amount,
        math.floor(sanity_pct * 100 + 0.5), math.floor(hunger_pct * 100 + 0.5)))
    NotifyClient(doer, 0, "", 0)
    return true
end

AddAction(MapTeleport)

AddComponentPostInit("playeractionpicker", function(picker)
    if picker._dp_mapteleport_patched then
        return
    end
    picker._dp_mapteleport_patched = true

    local base_get_point_special_actions = picker.GetPointSpecialActions
    picker.GetPointSpecialActions = function(self, pos, useitem, right, usereticulepos)
        local actions, pos2 = base_get_point_special_actions(self, pos, useitem, right, usereticulepos)
        if right and useitem == nil and actions ~= nil
            and self.inst.checkingmapactions == true and self.inst._dp_tp_armed == true
            and CanUse(self.inst) then
            -- 必须插在最前面：GetMapActions 遇到第一个非 map_only 动作就不再往下挑了
            local target_pos = pos or self.inst.checkingmapactions_pos
            table.insert(actions, 1, BufferedAction(self.inst, nil, ACTIONS[ACTION_ID], nil, target_pos))
        end
        return actions, pos2
    end
end)

-- 面板“吞噬者传送”按钮 → 服务端校验 → 两端进入传送模式并拉起地图(关图时解除)
AddModRPCHandler(MOD_NAME, "ArmMapTeleport", function(player)
    local devourer = GetServerDevourer(player)
    if not CanUse(player) or devourer == nil then
        add_utils.debug_print("[地图传送] 拒绝进入模式：未解锁或未装备背包")
        return
    end
    local affordable, reason, reason_arg = CheckAfford(player, devourer)
    if not affordable then
        add_utils.debug_print(string.format("[地图传送] 拒绝进入模式：%s arg=%s", tostring(reason), tostring(reason_arg)))
        Say(player, T(reason, reason_arg))
        NotifyClient(player, 0, reason, reason_arg)
        return
    end
    ArmTeleport(player)
    NotifyClient(player, 1, "", 0)
end)

AddClientModRPCHandler(MOD_NAME, "OnMapTeleportArm", function(mode, reason, amount)
    local player = ThePlayer
    if player == nil or not player:IsValid() then
        return
    end
    if mode == 1 then
        ArmTeleport(player)
        if player.HUD ~= nil and player.HUD.controls ~= nil then
            player.HUD.controls:ShowMap()
        end
        return
    end
    ClearTeleportArm(player)
    if reason ~= nil and reason ~= "" then
        local panel = player.HUD ~= nil and player.HUD.devourerpack_control_panel or nil
        if panel ~= nil and panel.ShowMapTeleportReason ~= nil then
            panel:ShowMapTeleportReason(reason, amount)
        end
    end
end)

-- 服务端：客户端关掉地图时解除传送模式
AddModRPCHandler(MOD_NAME, "ClearMapTeleportArm", function(player)
    ClearTeleportArm(player)
end)

-- 关闭地图 = 退出传送模式(不靠超时)
-- ⚠ 必须延后一帧清标志：mapscreen 的点击顺序是 PopScreen() → OnMapAction()，
--   而 OnMapAction 里会再跑一次 GetMapActions/RemapMapAction(校验 _dp_tp_armed)，
--   当场清掉的话这一下点击就被自己取消了(表现为“提示有、点了不传送”)。
AddClassPostConstruct("screens/mapscreen", function(screen)
    if screen._dp_tp_close_patched then
        return
    end
    screen._dp_tp_close_patched = true

    local base_ondestroy = screen.OnDestroy
    screen.OnDestroy = function(self, ...)
        if ThePlayer ~= nil and ThePlayer:IsValid() and ThePlayer._dp_tp_armed == true then
            ThePlayer:DoTaskInTime(0, function(inst)
                if inst._dp_tp_armed ~= true then
                    return
                end
                ClearTeleportArm(inst)
                SendModRPCToServer(MOD_RPC[MOD_NAME]["ClearMapTeleportArm"])
            end)
        end
        return base_ondestroy(self, ...)
    end
end)
