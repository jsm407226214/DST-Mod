-- ============================================
-- 女王火炬暗影退避领域
-- 官方暗影生物、方尖碑、查理竞技场统一通过全局函数
-- FindClosestQueenTorch / FindClosestQueenTorchAtXZ 判断附近是否有女王火炬光源。
-- 这里维护背包光源表；全局函数的包装在 modmain.lua 中安装。
-- ============================================

local QueenTorchAura = {}

local sources = {}   -- [背包实体] = 判定中心(装备时是玩家，丢地时是背包)

function QueenTorchAura.Register(inst, center)
    sources[inst] = center
end

function QueenTorchAura.Unregister(inst)
    sources[inst] = nil
end

function QueenTorchAura.FindClosestAtXZ(x, z)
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

return QueenTorchAura
