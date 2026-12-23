local FarmTiller = require("components/farmtiller")
local DevourerFarmTiller = Class(FarmTiller, function(self, inst)
    FarmTiller._ctor(self, inst)
end)

-- 重写Till方法，实现3x3耕地
function DevourerFarmTiller:Till(pt, doer)
    local success = false
    
    -- 获取鼠标指向的中心点
    local center_x, center_z = TheWorld.Map:GetTileCenterPoint(pt.x, 0, pt.z)
    
    -- 3x3耕地的偏移量
    local offsets = {
        {0, 0},  -- 中心
        {0, 1},  -- 上
        {1, 1},  -- 右上
        {1, 0},  -- 右
        {1, -1}, -- 右下
        {0, -1}, -- 下
        {-1, -1},-- 左下
        {-1, 0}, -- 左
        {-1, 1}, -- 左上
    }
    
    -- 计算耕地消耗
    local consumption = 1
    if self.inst.components.finiteuses then
        local current_uses = self.inst.components.finiteuses:GetUses()
        if current_uses < #offsets then
            -- 如果耐久不够，只耕能耕的地块
            consumption = math.min(current_uses, #offsets)
        end
    end
    
    -- 执行3x3耕地
    for i = 1, consumption do
        local offset = offsets[i]
        local till_x = center_x + offset[1] * TILE_SCALE
        local till_z = center_z + offset[2] * TILE_SCALE
        local till_pt = Vector3(till_x, 0, till_z)
        
        if TheWorld.Map:CanTillSoilAtPoint(till_pt.x, 0, till_pt.z, false) then
            TheWorld.Map:CollapseSoilAtPoint(till_pt.x, 0, till_pt.z)
            SpawnPrefab("farm_soil").Transform:SetPosition(till_pt:Get())
            success = true
        end
    end
    
    if success and doer ~= nil then
        doer:PushEvent("tilling")
    end
    
    return success
end

return DevourerFarmTiller