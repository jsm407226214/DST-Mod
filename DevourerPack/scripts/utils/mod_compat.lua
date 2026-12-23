-- ============================================
-- 第三方模组存在性探测(不看 mod id，只看我们实际用到的内容是否注册)
--   UM(永不妥协)：独占 prefab snowpile(雪堆)、hound_lightning(雷暴闪电团)
--   BWB(深埋之下)：独占 prefab spore_toad(毒蕈孢子)、cyanamulet(净化护符)
-- PrefabExists 是运行期查询(Prefabs 表在开机时把包括模组在内的 prefab 都注册完)，
-- 第一次探到 false 不缓存(避免被过早调用锁死)，只缓存 true。
-- ============================================
local ModCompat = {}

local um_cached = false
local bwb_cached = false

function ModCompat.HasUncompromising()
    if um_cached then
        return true
    end
    if PrefabExists == nil then
        return false
    end
    um_cached = PrefabExists("snowpile") or PrefabExists("hound_lightning")
    return um_cached
end

function ModCompat.HasBWB()
    if bwb_cached then
        return true
    end
    if PrefabExists == nil then
        return false
    end
    bwb_cached = PrefabExists("spore_toad") or PrefabExists("cyanamulet")
    return bwb_cached
end

return ModCompat
