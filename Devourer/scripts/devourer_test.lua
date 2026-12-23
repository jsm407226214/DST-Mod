-- 吞噬者手杖 - 测试模块
-- 使用方式：按 ~ 打开控制台，输入：
--   c_devourerhandall   手杖吞噬全部可吞噬物品（属性直接拉满）
--
-- 前提：调试日志开着（模组设置「调试日志」→ 开启，或手杖控制面板「控制 → 调试日志」）。
-- 没开时命令不执行，只提示一句。原因：命令内部几乎全是 debug_print，
-- 开关没开时一个字节都不会输出，看起来就像"命令坏了"。
--
-- 注意：这是给主机/单机用的，本质是直接改服务端组件数据，
-- 纯客户端连别人服务器时改了不会生效。

local devourer_utils = require("devourer_utils")

-- 取玩家手上装备的吞噬者手杖
local function get_hand()
    local player = ConsoleCommandPlayer()
    if not player then return nil, "找不到玩家" end
    local hand = player.components.inventory
        and player.components.inventory:GetEquippedItem(EQUIPSLOTS.HANDS)
    if not hand or not hand.components.devourerhand then
        return nil, "手上没有装备吞噬者手杖"
    end
    return hand, nil
end

-- 把所有升级条目翻成"已吞噬"，有上限的直接拉满
local function devour_all(comp)
    local count, skip = 0, 0
    for prefab, effect in pairs(comp.upgrade_effects) do
        if effect.enab then
            skip = skip + 1
        else
            effect.enab = true
            count = count + 1
        end
        -- 有上限的条目必须连 cur 一起拉满：Upgrade 里算的是 value * cur，
        -- 只翻 enab、cur 还是 0 的话，这些物品等于白吞
        if effect.max ~= nil then
            effect.cur = effect.max
        end
        devourer_utils.debug_print(string.format("[c_devourerhandall] %s enab=%s cur=%s max=%s",
            prefab, tostring(effect.enab), tostring(effect.cur), tostring(effect.max)))
    end
    return count, skip
end

-- 打印关键战斗数值（读的是重算后的 stats，以及组件上真正生效的值）
local function print_combat_stats(comp, hand)
    local stats = comp.stats or {}
    local base = TUNING.DEVOURER.HAND.DAMAGE or 0
    local damage = base + (stats.damage or 0)
    local spdamage = stats.spdamage or 0
    local extmult = stats.externaldamage or 0
    local vs_shadow = stats.damagetype_shadow or 0
    local vs_lunar = stats.damagetype_lunar or 0

    -- 阵营增伤的倍率会被武器套装翻倍（AddWeapon 里的逻辑）
    local weapon_set_moon = comp:CheckSuit("lunar_weapon")
    local weapon_set_shadow = comp:CheckSuit("shadow_weapon")
    if weapon_set_moon then vs_shadow = vs_shadow * 2 end
    if weapon_set_shadow then vs_lunar = vs_lunar * 2 end

    local range = stats.attack_range or 0
    local lifesteal = stats.bloodsucking or 0

    devourer_utils.debug_print(string.format(
        "[c_devourerhandall] 伤害=%.0f (基础%d+额外%.0f) 位面=%.0f 额外倍率=+%.0f%%",
        damage, base, stats.damage or 0, spdamage, extmult * 100))
    devourer_utils.debug_print(string.format(
        "[c_devourerhandall] 对暗影=%.0f%% 对月亮=%.0f%% (月亮武器套装=%s 暗影武器套装=%s)",
        vs_shadow * 100, vs_lunar * 100, tostring(weapon_set_moon), tostring(weapon_set_shadow)))
    devourer_utils.debug_print(string.format(
        "[c_devourerhandall] 攻击距离=+%.1f 吸血=%.1f%% 百分比伤害=%.2f%% (每5秒一次)",
        range, lifesteal * 100, (stats.predamage or 0) * 100))

    -- 组件上真正生效的值，用来核对 stats 有没有真的落到武器上
    local weapon = hand.components.weapon
    local pd = hand.components.planardamage
    local dtb = hand.components.damagetypebonus
    devourer_utils.debug_print(string.format(
        "[c_devourerhandall] 组件实际: weapon.damage=%s planardamage=%s range=%s 阵营加成=%s 外部倍率=%s",
        tostring(weapon and weapon.damage),
        tostring(pd and pd:GetBaseDamage()),
        tostring(weapon and weapon.attackrange),
        dtb ~= nil and "已挂载" or "无",
        tostring(hand.components.inventoryitem.owner ~= nil
            and hand.components.inventoryitem.owner.components.combat ~= nil
            and hand.components.inventoryitem.owner.components.combat.externaldamagemultipliers
            and hand.components.inventoryitem.owner.components.combat.externaldamagemultipliers:Get() or nil)))
end

-- 吞噬全部可吞噬物品
GLOBAL.c_devourerhandall = function()
    local hand, err = get_hand()
    if err then
        devourer_utils.debug_print("[c_devourerhandall] " .. err)
        return
    end
    local comp = hand.components.devourerhand

    local total = 0
    for _ in pairs(comp.upgrade_effects) do total = total + 1 end
    devourer_utils.debug_print(string.format("[c_devourerhandall] upgrade_effects 总key数=%d", total))

    local count, skip = devour_all(comp)
    devourer_utils.debug_print(string.format("[c_devourerhandall] 新启用=%d 已启用跳过=%d",
        count, skip))

    -- 重建皮肤/工具白名单 → 重算属性（Upgrade 内部会刷装备、轮盘、光源、暗影退避）
    comp:UpdatePrefabList()
    devourer_utils.debug_print("[c_devourerhandall] UpdatePrefabList 完成, 调用 Upgrade...")
    comp:Upgrade()
    devourer_utils.debug_print("[c_devourerhandall] Upgrade 完成")

    if TheWorld.ismastersim then
        comp:_SyncUpgradeEffects()        -- 全量下发吞噬列表/效果页
        comp:_SyncControlsToReplica()     -- 控制开关一并下发
    end

    print_combat_stats(comp, hand)

    TheNet:Announce(string.format("[测试] 吞噬者手杖已吞噬全部物品(%d个)", count))
end

-- ============================================================
-- 开关门控
-- 调试日志有两个入口：模组设置「调试日志」（进游戏时的初始值）+ 手杖控制面板
-- 「控制 → 调试日志」（仅本次游戏有效，不进存档）。所以这份文件必须常驻加载，
-- 命令自己检查开关：没开只提示一句，不执行。
-- ============================================================
local DEBUG_ONLY_COMMANDS = {
    "c_devourerhandall",
}
for _, name in ipairs(DEBUG_ONLY_COMMANDS) do
    local fn = GLOBAL[name]
    if type(fn) == "function" then
        GLOBAL[name] = function(...)
            if not devourer_utils.IsDebugEnabled() then
                print("[Devourer] 调试日志没开：模组设置 → 调试日志，"
                    .. "或手杖控制面板 → 控制 → 调试日志")
                return
            end
            return fn(...)
        end
    end
end

devourer_utils.debug_print("[Devourer] 测试模块已加载：c_devourerhandall")
