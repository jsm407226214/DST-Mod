-- -- 初始化组件
-- local containers = require("containers")
-- -- local devourer_body_upgrade = TUNING.DEVOURER_BODY_UPGRADE
-- local devourer_configs = require('devourer_configs')
-- local devourer_utils = require('devourer_utils')

-- local function OnPackLv(inst)
-- 	local devourer = inst.replica.devourer
-- 	local plv = devourer._net_devourer_plv:value()
--     devourer.packlv.x = bit.band(plv, 15)
--     devourer.packlv.y = bit.rshift(plv, 4)
-- 	devourer:UpdateWidget()
-- end

-- local function OnUpgradeEffects(inst)
-- 	local devourer = inst.replica.devourer
--     local json_data = devourer._net_devourer_effects:value()
--     if json_data and json_data ~= "" then
--         local sync_data = json.decode(json_data) or {}
--         for prefab, effect in pairs(sync_data) do
--             if devourer.upgrade_effects[prefab] then
--                 devourer.upgrade_effects[prefab].enab = effect.e
--                 if effect.c then
--                     devourer.upgrade_effects[prefab].cur = effect.c
--                 end
--             end
--             devourer_utils.debug_print("[客户端] OnUpgradeEffects:", prefab,",enab:", effect.enab or "nil",",cur:", effect.cur or "nil",",dev.cur:", devourer.upgrade_effects[prefab].cur or "nil")
--         end
--         -- for prefab, effect in pairs(devourer.upgrade_effects) do
--         --     effect.enab = json_data[prefab] and json_data[prefab].enab or false
--         --     if json_data[prefab] and json_data[prefab].cur then
--         --         effect.cur = json_data[prefab] and json_data[prefab].cur
--         --     end
--         -- end
--         devourer_utils.debug_print("[客户端] 升级数据已同步")
--     end
-- end

-- local Devourer = Class(function(self, inst)
--     self.inst = inst
-- 	self.packlv = Vector3(1, 1, 1)
--     self.upgrade_effects = devourer_utils.deepcopy(devourer_configs.upgrade_effects)
--     self._net_devourer_plv = net_byte(self.inst.GUID, "devourer.plv", "devourer_plv_dirty")
--     self._net_devourer_effects = net_string(inst.GUID, "devourer.upgrade_effects", "devourer_effects_dirty")

-- 	if not TheWorld.ismastersim then
--         inst:ListenForEvent("devourer_plv_dirty", function() OnPackLv(inst) end)
--         inst:ListenForEvent("devourer_effects_dirty", function() OnUpgradeEffects(inst) end)
--     end
-- end, nil, {})

-- function Devourer:_SyncUpgradeEffects(sync_data)
--     if not sync_data or type(sync_data) ~= "table" then return end
--     local string_data = json.encode(sync_data) -- 把table转成字符串，用于数据同步
--     -- -- 直接修改仅本人客户端有用，但是其他玩家看不到，所以需要NetVar同步,直接改是1对1，NetVar是1对多（自己+其他玩家的客户端）
-- 	local devourer = self.inst.replica.devourer
--     for prefab, effect in pairs(sync_data) do
--         if devourer.upgrade_effects[prefab] then
--             devourer.upgrade_effects[prefab].enab = effect.e
--             if effect.c then
--                 devourer.upgrade_effects[prefab].cur = effect.c
--             end
--         end
--         devourer_utils.debug_print("[客户端] OnUpgradeEffects:", prefab,",enab:", effect.enab or "nil",",cur:", effect.cur or "nil",",dev.cur:", devourer.upgrade_effects[prefab].cur or "nil")
--     end
--     devourer._net_devourer_effects:set(string_data)
-- end

-- function Devourer:CheckEnable(prefab)
--     return self and self.upgrade_effects and self.upgrade_effects[prefab] and self.upgrade_effects[prefab].enab or false
-- end

-- function Devourer:Check(item)
--     if TheWorld.ismastersim then
--         return self.inst.components.devourer:Check(item)
--     end
--     -- 初始日志：记录检查开始和传入的物品信息
--     devourer_utils.debug_print("[Replica Check] 开始检查物品是否可吞噬")
--     devourer_utils.debug_print(string.format("  传入物品: %s", tostring(item and item.prefab or "nil")))

--     -- 检查物品和升级效果表是否存在
--     local upgrade_effects = self.inst.replica.devourer.upgrade_effects
--     if item and item.prefab and upgrade_effects and upgrade_effects[item.prefab] and upgrade_effects[item.prefab].show then
--         local tempcheck = upgrade_effects[item.prefab]
--         devourer_utils.debug_print(string.format(" [Replica Check] %s: max=%s, current=%s, enab=%s, show=%s", item.prefab,
--             tostring(tempcheck.max),
--             tostring(tempcheck.cur),
--             tostring(tempcheck.enab),
--             tostring(tempcheck.show)))
            
--         if item.prefab == "nightmarefuel" then
--             local current_lv = self.packlv.x >= 3
--             local lunar_open = current_lv and self.upgrade_effects.alterguardianhat and self.upgrade_effects.alterguardianhat.enab 
--                 and self.upgrade_effects.lunar_seed and self.upgrade_effects.lunar_seed.enab and self.upgrade_effects.lunar_seed.cur >= 5 or false
--             local zero_open = self:CheckEnable("purpleamulet")
--             if not lunar_open and not zero_open then
--                 return false
--             end
--         end

--         if item.prefab == "pigskin" then
--             local pig_open = self:CheckEnable("pig_coin")
--             if not pig_open then
--                 return false
--             end
--         end

--         if tempcheck.max ~= nil then
--             -- 有数量限制的升级材料检查
--             local result = tempcheck.max > tempcheck.cur
--             devourer_utils.debug_print(string.format("[Replica Check] 检查结果: max:%s , current:%s" ,tempcheck.max ,tempcheck.cur))
--             return result
--         else
--             -- 无数量限制的检查
--             devourer_utils.debug_print("  处理无数量限制的材料...")
--             local result = tempcheck.enab ~= true
--             devourer_utils.debug_print(string.format("[Replica Check] 检查结果: enab:%s" ,tostring(tempcheck.enab)))
--             return result
--         end
--     end

--     -- 默认情况日志
--     if not item then
--         devourer_utils.debug_print("[Replica Check] 检查失败: 物品对象为nil")
--     elseif not item.prefab then
--         devourer_utils.debug_print("[Replica Check] 检查失败: 物品prefab为nil")
--     elseif not self.upgrade_effects then
--         devourer_utils.debug_print("[Replica Check] 检查失败: upgrade_effects表为nil")
--     elseif not self.upgrade_effects[item.prefab] then
--         devourer_utils.debug_print(string.format("[Replica Check] 检查失败: 物品%s不在升级效果表中", item.prefab))
--     elseif not self.upgrade_effects[item.prefab].show then
--         devourer_utils.debug_print(string.format("[Replica Check] 检查失败: 物品%s的Show字段为false", item.prefab))
--     end

--     return false
-- end

-- function Devourer:GetLv()
-- 	return self.packlv.x, self.packlv.y, self.packlv.z
-- end

-- function Devourer:SetPackLv(packlv)
--     self.packlv = packlv
--     local plv = self.packlv.x + bit.lshift(self.packlv.y, 4)
--     self._net_devourer_plv:set(plv)
-- end

-- local function ModCompat(container, widget)
-- 	container.widget = widget

-- 	container:SetNumSlots(widget.slotpos ~= nil and #widget.slotpos or 0)

-- 	if container.classified and container.classified.InitializeSlots and container.GetNumSlots then
-- 		container.classified:InitializeSlots(container:GetNumSlots())
-- 	end
-- end

-- local function GetOffset(slotpos, blv, sep)
-- 	--local SEP = issidewidget and 75 or 80
-- 	local mid_pt = -(slotpos[1] + slotpos[#slotpos]) / 2

-- 	local wide_original = (blv.x - 1) * sep.x
-- 	local wide_now = slotpos[#slotpos].x - slotpos[1].x
-- 	local hight_original = (blv.y - 1) * sep.y
-- 	local hight_now = slotpos[1].y - slotpos[#slotpos].y

-- 	local scale = Vector3(1,1)
-- 	if wide_now > 0 and wide_original > 0 then
-- 		scale.x = RoundBiasedDown((wide_original / wide_now), 2)
-- 	end
-- 	if hight_now > 0 and hight_original > 0 then
-- 		scale.y = RoundBiasedDown((hight_original / hight_now), 2)
-- 	end

-- 	return mid_pt, scale
-- end

-- function Devourer:GetSlot()
--     local lv_x, lv_y_old, lv_z = self:GetLv()
--     local slot_set = devourer_configs.pack_slot_set[TUNING.DEVOURER_BODY_MAX_SLOTS]
--     local lv_y = math.min(lv_x + lv_y_old, slot_set.y)   -- 这里是为了避免旧档2*9导致最终变成3*10，超过饥荒联机版的格子最大数限制
--     if lv_x >= 3 then
--         lv_x = math.min(3, slot_set.x)
--     else
--         lv_x = math.min(2, slot_set.x)
--     end
--     return lv_x, lv_y, lv_z
-- end

-- local params = {}
-- function Devourer:UpdateWidget()
-- 	local container = self.inst.replica.container
-- 	if container == nil then return end
    
--     local lv_x, lv_y, lv_z = self:GetSlot()
-- 	local widget = setmetatable({}, {__index = container.widget})
-- 	local lv_code = lv_x + bit.lshift(lv_y, 6)

--     if params[self.inst.prefab] == nil then
--         params[self.inst.prefab] = {}
--     end

--     if widget.slotbg ~= nil and widget.slotbg[1] ~= nil then
--         local generic = widget.slotbg[1]
--         for k, v in pairs(widget.slotbg) do
--             if v.image ~= generic.image or v.atlas ~= generic.atlas then
--                 generic = nil
--             end
--         end
--         --container.widget.slotbg.generic = generic
--         if generic then
--             widget.slotbg = generic
--             widget.slotbg.generic = true
--         end
--     end

--     -- 我这里直接用固定的坎普斯背包的这些参数    
--     local sep = Vector3(75.00, 75.00, 0.00)
--     local shift_offset = Vector3(124.50, -15.00, -0.00)
--     local scale_offset = Vector3(1.00, 1.00, 0.00)

--     widget.pos = Vector3(0, widget.pos.y, 0)
--     widget.pos.x = math.floor((self.inst.baselv.x - lv_x) * 23) - 92

--     local lv_x_fix = (lv_x > self.inst.baselv.x) and (lv_x - self.inst.baselv.x) or 0
--     local lv_y_fix = lv_x_fix > 0 and (-8 * lv_x_fix) or ((lv_x > 1) and (lv_x-1) * 3 or 0)
--     -- x轴，负数为右移背景，正数为左移背景
--     widget.bgshift = Vector3(lv_x / self.inst.baselv.x * shift_offset.x + lv_y_fix, lv_y / self.inst.baselv.y * shift_offset.y + 100 + lv_y * 0.5, 1)
--     widget.bgscale = Vector3(lv_x / self.inst.baselv.x * scale_offset.x - (lv_x_fix * 0.1), lv_y / self.inst.baselv.y * scale_offset.y, 1)

--     local init_x = -(lv_x + 1) * math.floor(sep.x / 2)
--     local init_y = -(lv_y + 1) * math.floor(sep.y / 2)
    
--     local current_slots = self.inst.replica.container and self.inst.replica.container.GetNumSlots and self.inst.replica.container:GetNumSlots() 
--         or self.inst.components.container and self.inst.components.container.GetNumSlots and self.inst.components.container:GetNumSlots() 
--         or 14
--     devourer_utils.debug_print("[Devourer:UpdateWidget] 当前格子数: ", current_slots, " 预期格子数: ", lv_x * lv_y)

--     widget.slotpos = {}
--     for y = lv_y, 1, -1 do
--         for x = 1, lv_x do
--             table.insert(widget.slotpos, Vector3(x * sep.x + init_x, y * sep.y + init_y + 100, 0))
--         end
--     end

--     -- if lv_code ~= 0 then
--     --     params[self.inst.prefab][lv_code] = widget
--     -- end

-- 	-- if lv_z > 1 then
-- 	-- 	local slotpos_ref = widget.slotpos
-- 	-- 	widget = setmetatable({slotpos = {}}, {__index = widget})

-- 	-- 	for z = 1, lv_z do
-- 	-- 		for _, pos in pairs(slotpos_ref) do
-- 	-- 			table.insert(widget.slotpos, pos)
-- 	-- 		end
-- 	-- 	end
-- 	-- end

-- 	ModCompat(container, widget)
-- end

-- return Devourer