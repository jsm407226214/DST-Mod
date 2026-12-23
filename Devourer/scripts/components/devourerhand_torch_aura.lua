-- ============================================
-- 女王火炬暗影退避领域（吞噬者手杖专用）
-- 官方暗影生物、方尖碑、查理竞技场统一通过全局函数
-- FindClosestQueenTorch / FindClosestQueenTorchAtXZ 判断附近是否有女王火炬光源。
-- 这里维护手杖自己的光源表；全局函数的包装在 modmain.lua 中安装。
--
-- 【与吞噬者背包共存】本模块是手杖独立的一份，不 require 背包的同名模块，
-- 双方各维护自己的 sources 表、各自用 rawget 链式包装全局函数。
-- 调用顺序为「后加载的 hook -> 先加载的 hook -> 官方」，任一处有光源都会命中，
-- 因此两个 mod 同时开启时互不覆盖、互不冲突。
-- ============================================

local HandQueenTorchAura = {}

local sources = {}   -- [手杖实体] = 判定中心(装备时是玩家，丢地时是手杖)

function HandQueenTorchAura.Register(inst, center)
    sources[inst] = center
end

function HandQueenTorchAura.Unregister(inst)
    sources[inst] = nil
end

function HandQueenTorchAura.FindClosestAtXZ(x, z)
    local radius_sq = TUNING.QUEEN_TORCH_RADIUS_SQ or (16 * 16)
    local best, best_dsq
    for inst, center in pairs(sources) do
        if inst:IsValid() and center and center:IsValid() and center.Transform ~= nil then
            local cx, _, cz = center.Transform:GetWorldPosition()
            local dx, dz = cx - x, cz - z
            local dsq = dx * dx + dz * dz
            if dsq <= radius_sq and (best_dsq == nil or dsq < best_dsq) then
                best = center
                best_dsq = dsq
            end
        else
            sources[inst] = nil
        end
    end
    return best
end

return HandQueenTorchAura
