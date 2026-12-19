-- 初始化组件
local containers = require("containers")
local add_configs = require('configs/add_configs')
local add_utils = require('utils/add_utils')
local sync_codec = require('utils/sync_codec')

local function OnPackLv(inst)
	local devourer = inst.replica.devourer
	local plv_json = devourer._net_devourer_plv:value()
    
    -- 记录接收到的JSON字符串
    add_utils.verbose_print("[OnPackLv] 接收到的JSON:", plv_json)
    
    -- 解析JSON字符串
    local plv_data = json.decode(plv_json) or {}
    -- 配置指纹：两端效果表 prefab 集合不一致时，短名映射会串位，
    -- 宁可不显示也不能把 A 物品的状态写到 B 物品上。
    -- 指纹缺失(nil)同样算不一致 —— 对端是还没更新的旧包，短名是 k1..kN，
    -- 拿新的哈希表去反查会静默错解。
    local sig = plv_data.sig
    plv_data.sig = nil
    if sig ~= add_configs.effects_signature then
        if not devourer.config_mismatch then
            print(string.format("[DevourerPack] ★配置指纹不一致 服务端=%s(nil代表旧版本包) 客户端=%s，已停止解析吞噬数据，请让两端使用同一版本模组",
                tostring(sig), tostring(add_configs.effects_signature)))
        end
        devourer.config_mismatch = true
    else
        devourer.config_mismatch = false
    end
    devourer.packlv = plv_data
	devourer:UpdateWidget()
    inst:PushEvent("devourer_data_updated")
end

local function OnUpgradeEffects(inst)
	local devourer = inst.replica.devourer
    if devourer.config_mismatch then
        return
    end
    local sync_str = devourer._net_devourer_effects:value()
    if sync_str and sync_str ~= "" then
        local ver, sync_data = sync_codec.DecodeEffects(sync_str)
        if ver ~= nil then
            devourer.synced_vers.effects = ver
        end
        -- 转换简写名称为原始prefab名称
        local converted_sync_data = {}
        local received = 0
        for key, effect in pairs(sync_data) do
            received = received + 1
            -- 检查是否是简写名称
            local original_prefab = add_configs.upgrade_effects_by_short_name[key]
            if original_prefab then
                -- 使用原始prefab名称
                converted_sync_data[original_prefab] = effect
                add_utils.verbose_print("[客户端] OnUpgradeEffects: 转换简写key", key, "到原始key", original_prefab)
            else
                -- 不是简写名称，直接使用
                converted_sync_data[key] = effect
                add_utils.verbose_print("[客户端] OnUpgradeEffects: 直接使用原始key", key)
            end
        end
        local applied = 0
        local unknown = 0
        for prefab, effect in pairs(converted_sync_data) do
            if devourer.upgrade_effects[prefab] then
                devourer.upgrade_effects[prefab].enab = effect.e
                if effect.c then
                    devourer.upgrade_effects[prefab].cur = effect.c
                end
                applied = applied + 1
                add_utils.verbose_print("[客户端] OnUpgradeEffects:", prefab, ",enab:", effect.e, ",cur:", effect.c or "nil")
            else
                unknown = unknown + 1
                add_utils.verbose_print("[客户端] OnUpgradeEffects: 本地效果表没有", prefab)
            end
        end
        add_utils.debug_print(string.format("[客户端] 升级数据已同步：收到%d条 应用%d条 本地没有%d条", received, applied, unknown))
        -- 通知控制面板刷新(监听器绑定在背包实体上)
        inst:PushEvent("devourer_data_updated")
    end
end

local function OnUpgradeShows(inst)
	local devourer = inst.replica.devourer
    if devourer.config_mismatch then
        return
    end
    local sync_str = devourer._net_devourer_shows:value()
    if sync_str and sync_str ~= "" then
        local ver, sync_data = sync_codec.DecodeShows(sync_str)
        if ver ~= nil then
            devourer.synced_vers.shows = ver
        end
        local received = 0
        local applied = 0
        for key, effect in pairs(sync_data) do
            received = received + 1
            local prefab = add_configs.upgrade_effects_by_short_name[key] or key
            if devourer.upgrade_effects[prefab] then -- 传过来的参数没有mod和event，不能用这个判断，需要使用replica的来判断
                devourer.upgrade_effects[prefab].show = effect.s
                applied = applied + 1
                add_utils.verbose_print("[客户端] OnUpgradeShows:", prefab, ",show:", effect.s)
            end
        end
        add_utils.debug_print(string.format("[客户端] 显示数据已同步：收到%d条 应用%d条", received, applied))
        inst:PushEvent("devourer_data_updated")
    end
end

local function OnUpgradeControls(inst)
    local devourer = inst.replica.devourer
    local sync_str = devourer._net_devourer_controls:value()
    if sync_str and sync_str ~= "" then
        local ver, sync_data = sync_codec.DecodeControls(sync_str)
        if ver ~= nil then
            devourer.synced_vers.controls = ver
        end
        devourer.control_switch = sync_data
        -- 日志开关是全局的：客户端那边 debug_print 读的也是 TUNING.DEVOURER_DEBUG。
        -- 只让服务端进入调试状态的话，client_log 里会一片空白，两份日志的时间线
        -- 对不上，反而更难查。
        TUNING.DEVOURER_DEBUG = (tonumber(sync_data.DebugLog) == 2)
        add_utils.debug_print("[客户端] 控制数据已全量同步到客户端")
        inst:PushEvent("devourer_data_updated")
    end
end

local Devourer = Class(function(self, inst)
    self.inst = inst
    self.maxlevel = 3
	self.packlv = {
        level = TUNING.DEVOURER_PACK_DEFAULT_LEVEL,
        -- 与服务端 Devourer:OnInit() 保持一致：netvar 还没同步过来之前，
        -- 客户端自己 GetSlot() 会用到这个初值，写成 1 会平白多算一行格子。
        extra_rows = 0,
        fire = 0,
        ice = 0,
        repair = 0
    }
    self.upgrade_effects = add_utils.deepcopy(add_configs.upgrade_effects)
    -- 初始化配置数据(写死，无需外部传入)
    local config_control_data = STRINGS.DEVOURER_CONTROLS or {}
    -- 存储当前值(基于default初始化)
    self.control_switch = {}
    for key, cfg in pairs(config_control_data) do
        self.control_switch[key] = cfg.default
    end
    -- 三条通道各自已应用的同步版本号(服务端每条通道单独计数，见 components/devourer.lua)
    self.synced_vers = { effects = 0, shows = 0, controls = 0 }
    -- 初始化event和mod状态，将从服务端同步
    self._net_devourer_plv = net_string(self.inst.GUID, "devourer.plv", "devourer_plv_dirty")
    self._net_devourer_effects = net_string(inst.GUID, "devourer.upgrade_effects", "devourer_effects_dirty")
    self._net_devourer_shows = net_string(inst.GUID, "devourer.upgrade_shows", "devourer_shows_dirty")
    self._net_devourer_controls = net_string(inst.GUID, "devourer.controls", "devourer_controls_dirty")

	if not TheWorld.ismastersim then
        inst:ListenForEvent("devourer_plv_dirty", function() OnPackLv(inst) end)
        inst:ListenForEvent("devourer_effects_dirty", function() OnUpgradeEffects(inst) end)
        inst:ListenForEvent("devourer_shows_dirty", function() OnUpgradeShows(inst) end)
        inst:ListenForEvent("devourer_controls_dirty", function() OnUpgradeControls(inst) end)
    end
end, nil, {})

function Devourer:_SyncUpgradeEffects(sync_data, ver)
    if not sync_data or type(sync_data) ~= "table" then return end
    local string_data = sync_codec.EncodeEffects(ver, sync_data) -- 紧凑编码，头部带这条通道的版本号
    -- -- 直接修改仅本人客户端有用，但是其他玩家看不到，所以需要NetVar同步,直接改是1对1，NetVar是1对多(自己+其他玩家的客户端)
	local devourer = self.inst.replica.devourer
    -- 直接使用传入的数据更新本地表(可能包含简写名称)
    local received = 0
    local applied = 0
    for key, effect in pairs(sync_data) do
        received = received + 1
        -- 检查是否是简写名称
        local prefab = add_configs.upgrade_effects_by_short_name[key] or key
        if devourer.upgrade_effects[prefab] then
            devourer.upgrade_effects[prefab].enab = effect.e
            if effect.c then
                devourer.upgrade_effects[prefab].cur = effect.c
            end
            applied = applied + 1
            add_utils.verbose_print("[主机] _SyncUpgradeEffects:", prefab, ",enab:", effect.e, ",cur:", effect.c or "nil")
        end
    end
    add_utils.debug_print(string.format("[主机] _SyncUpgradeEffects: 收到%d条 应用%d条", received, applied))
    -- 主机不会收到自己的 dirty 事件，这里直接把版本号记下来，面板才不会再要一次全量
    if ver ~= nil then
        devourer.synced_vers.effects = ver
    end
    devourer._net_devourer_effects:set(string_data)
end

function Devourer:_SyncUpgradeShows(sync_data, ver)
    if not sync_data or type(sync_data) ~= "table" then return end
    local string_data = sync_codec.EncodeShows(ver, sync_data) -- 紧凑编码，头部带这条通道的版本号
    -- -- 直接修改仅本人客户端有用，但是其他玩家看不到，所以需要NetVar同步,直接改是1对1，NetVar是1对多(自己+其他玩家的客户端)
	local devourer = self.inst.replica.devourer
    local received = 0
    local applied = 0
    for key, effect in pairs(sync_data) do
        received = received + 1
        local prefab = add_configs.upgrade_effects_by_short_name[key] or key
        if devourer.upgrade_effects[prefab] then -- 传过来的参数没有mod和event，不能用这个判断，需要使用replica的来判断
            devourer.upgrade_effects[prefab].show = effect.s
            applied = applied + 1
            add_utils.verbose_print("[主机] _SyncUpgradeShows:", prefab, ",show:", effect.s)
        end
    end
    add_utils.debug_print(string.format("[主机] _SyncUpgradeShows: 收到%d条 应用%d条", received, applied))
    if ver ~= nil then
        devourer.synced_vers.shows = ver
    end
    devourer._net_devourer_shows:set(string_data)
end

function Devourer:_SyncControls(sync_data, ver)
    local string_data = sync_codec.EncodeControls(ver, sync_data) -- 紧凑编码，头部带这条通道的版本号
    -- -- 直接修改仅本人客户端有用，但是其他玩家看不到，所以需要NetVar同步,直接改是1对1，NetVar是1对多(自己+其他玩家的客户端)
	local devourer = self.inst.replica.devourer
    -- 主机不会收到自己的 dirty 事件(见构造函数里只在非主机注册的 OnUpgradeControls 监听)，
    -- 必须像 _SyncUpgradeEffects / _SyncUpgradeShows 那样，把本次开关值直接写进主机自己的 replica；
    -- 否则主机重开面板读到的永远是构造时的默认值(例如电击默认 2=开启)，要再点一下才真的切过去。
    if sync_data ~= nil and type(sync_data) == "table" then
        local copied = {}
        for key, value in pairs(sync_data) do
            copied[key] = tonumber(value) or 0
        end
        devourer.control_switch = copied
        TUNING.DEVOURER_DEBUG = (tonumber(copied.DebugLog) == 2)
        self.inst:PushEvent("devourer_data_updated")
    end
    if ver ~= nil then
        devourer.synced_vers.controls = ver
    end
    devourer._net_devourer_controls:set(string_data)
end

function Devourer:CheckEnable(prefab)
    return self and self.upgrade_effects and self.upgrade_effects[prefab] and self.upgrade_effects[prefab].enab or false
end

function Devourer:Check(item)
    if TheWorld.ismastersim then
        return self.inst.components.devourer:Check(item)
    end
    -- 这个函数在悬停、右键、动作校验里会被反复调用，一次检查只留一行结果
    local function reject(reason)
        add_utils.debug_print(string.format("[Replica Check] %s → 否(%s)",
            tostring(item and item.prefab or "nil"), reason))
        return false
    end

    add_utils.verbose_print("[Replica Check] 开始检查物品是否可吞噬", tostring(item and item.prefab or "nil"))

    -- 炮塔相关物品(炮塔本体、材料、能力建筑、扩距建筑)都已在 upgrade_effects 里登记，
    -- 统一走下面的普通判定：有没有绑炮塔不再影响能不能吞
    -- 检查物品和升级效果表是否存在
    local upgrade_effects = self.upgrade_effects
    -- 原本show字段也过滤，现在去掉，因为show只是控制UI显示的，不应该影响功能判断
    if item and item.prefab and upgrade_effects and upgrade_effects[item.prefab] then
        local tempcheck = upgrade_effects[item.prefab]
        add_utils.verbose_print(string.format(" [Replica Check] %s: max=%s, cur=%s, enab=%s, show=%s", item.prefab,
            tostring(tempcheck.max),
            tostring(tempcheck.cur),
            tostring(tempcheck.enab),
            tostring(tempcheck.show)))

        if item.prefab == "nightmarefuel" then
            local current_lv = self.packlv.level >= 3
            local lunar_open = current_lv and self.upgrade_effects.alterguardianhat and self.upgrade_effects.alterguardianhat.enab 
                and self.upgrade_effects.lunar_seed and self.upgrade_effects.lunar_seed.enab and self.upgrade_effects.lunar_seed.cur >= 5 or false
            local zero_open = self:CheckEnable("purpleamulet")
            if not lunar_open and not zero_open then
                return reject("需要3级+月岩或零精神")
            end
        end

        if tempcheck.except then
            local except_open = self:CheckEnable(tempcheck.except)
            if except_open then
                return reject("与" .. tostring(tempcheck.except) .. "互斥")
            end
        end

        -- 声明式前置吞噬(与服务端 Check 一致)：比如炮塔材料要先有炮塔
        if tempcheck.pre_devour then
            local pre = upgrade_effects[tempcheck.pre_devour]
            if pre == nil or pre.enab ~= true then
                return reject("前置 " .. tostring(tempcheck.pre_devour) .. " 还没吞噬")
            end
        end

        if item.prefab == "pigskin" then
            local pig_open = self:CheckEnable("pig_coin")
            if not pig_open then
                return reject("未吞噬金币")
            end
        end

        local result
        if tempcheck.max ~= nil then
            -- 有数量限制的升级材料检查
            result = tempcheck.max > tempcheck.cur
        else
            -- 无数量限制的检查
            result = tempcheck.enab ~= true
        end
        add_utils.debug_print(string.format("[Replica Check] %s → %s(max=%s cur=%s enab=%s)", item.prefab,
            result and "是" or "否", tostring(tempcheck.max), tostring(tempcheck.cur), tostring(tempcheck.enab)))
        return result
    end

    -- 默认情况日志
    if not item then
        return reject("物品对象为nil")
    elseif not item.prefab then
        return reject("物品prefab为nil")
    elseif not self.upgrade_effects then
        return reject("upgrade_effects表为nil")
    elseif not self.upgrade_effects[item.prefab] then
        return reject("不在升级效果表中")
    elseif not self.upgrade_effects[item.prefab].show then
        return reject("Show字段为false")
    end

    return false
end

function Devourer:GetLv()
	return self.packlv.level, self.packlv.extra_rows, self.packlv.fire, self.packlv.ice, self.packlv.repair
end

function Devourer:SetPackState(packlv)
    -- 更新本地packlv
    self.packlv = packlv
    -- 附带配置指纹，客户端据此判断两端效果表是否一致(见 OnPackLv)
    local payload = {}
    for k, v in pairs(packlv) do
        payload[k] = v
    end
    payload.sig = add_configs.effects_signature
    local plv_json = json.encode(payload)
    -- 记录JSON字符串
    add_utils.verbose_print("[Replica SetPackState] 生成的JSON:", plv_json)
    self._net_devourer_plv:set(plv_json)
end

local function ModCompat(container, widget)
	container.widget = widget

	container:SetNumSlots(widget.slotpos ~= nil and #widget.slotpos or 0)

	if container.classified and container.classified.InitializeSlots and container.GetNumSlots then
        local num_slots = container:GetNumSlots()
        add_utils.debug_print("ModCompat: 更新格子数量:", num_slots)
		container.classified:InitializeSlots(num_slots)
	end
end

function Devourer:GetSlot()
    local level, extra_rows, lv_fire, lv_ice, lv_repair = self:GetLv() -- level:背包等级，extra_rows:额外行数
    local slot_set = add_configs.pack_slot_set[TUNING.DEVOURER_PACK_MAX_SLOTS]
    -- 列数受到最大格子限制，总列数是 初始列数 + x + y之和，请注意饥荒官方背包格子最大数有限制，超过会报错
    local base_cols = TUNING.DEVOURER_PACK_BASE_ROWS
    local lv_y = math.min(base_cols + (level - 1) + extra_rows, slot_set.y) -- 受到最终列数限制
    -- 初始列数是2，等级2增加行数，等级3增加列数，所以需要判断是否大于2,1级2级都是2列，3级是3列
    level = math.min(level >= 3 and 3 or 2, slot_set.x) -- 行数受到最大行数限制
    add_utils.debug_print("[Replica GetSlot]: level", level, "extra_rows", extra_rows,"base_cols", base_cols, 
        "lv_y", lv_y, "lv_fire", lv_fire, "lv_ice", lv_ice, "lv_repair", lv_repair)
    return level, lv_y, lv_fire, lv_ice, lv_repair
end

local params = {}
function Devourer:UpdateWidget(lv_x_p, lv_y_p, lv_fire_p, lv_ice_p, lv_repair_p)
	local container = self.inst.replica.container
	if container == nil then return end

	-- 布局必须"每个背包实例各推各的"，不能靠装备槽状态来拦。
	-- 这里 container.widget 会被换成 setmetatable({}, {__index=...}) 的实例级新表，
	-- _numslots 也是 replica 的实例字段，改自己的不会污染别的包。
	-- 旧版守卫(只有本地玩家装备中的那个包才能推)会让第二个包、以及放在物品栏里
	-- 操作眼骨/发光物品的那个包直接 return，于是它一直停在 WidgetSetup 给的共享默认
	-- 36 格布局，打开就是 4x9。所以这里一律按本实例自己的 packlv 推。
	-- 满级判定必须用 GetSlot() 的原始值：lv_x_p 是服务端已经算好(满级时已改成 4 列)
	-- 再传过来的，如果拿它去判断 lv_x==3 会永远不成立，宝石格背景就不设，
	-- 表现为 4x9 背包但宝石格是普通空格。
	local glv_x, glv_y, glv_fire, glv_ice, glv_repair = self:GetSlot()
	local lv_x, lv_y, lv_fire, lv_ice, lv_repair = glv_x, glv_y, glv_fire, glv_ice, glv_repair
    lv_x = lv_x_p or lv_x
    lv_y = lv_y_p or lv_y
    lv_fire = lv_fire_p or lv_fire
    lv_ice = lv_ice_p or lv_ice
    lv_repair = lv_repair_p or lv_repair
	-- 复用同一张实例表：每次吞噬/开关都会走 UpdateWidget，若每次都新建
	-- setmetatable({}, {__index = container.widget})，__index 链会一层层累积。
	-- 首次以当时的 container.widget 为原型(保留其它 mod 对 animbank 等的替换)。
	local widget = container.widget
	if widget == nil or not widget._dp_layout then
		widget = setmetatable({}, {__index = widget})
		widget._dp_layout = true
	else
		-- 复用上一次的表，slotbg 里还留着特殊格({image,atlas})，
		-- 不清掉会让下面的"单图通用背景"分支把整张 slotbg 换成单个元素
		widget.slotbg = nil
	end

    if params[self.inst.prefab] == nil then
        params[self.inst.prefab] = {}
    end

    if widget.slotbg ~= nil and widget.slotbg[1] ~= nil then
        local generic = widget.slotbg[1]
        for k, v in pairs(widget.slotbg) do
            if v.image ~= generic.image or v.atlas ~= generic.atlas then
                generic = nil
            end
        end
        --container.widget.slotbg.generic = generic
        if generic then
            widget.slotbg = generic
            widget.slotbg.generic = true
        end
    end

    -- 我这里直接用固定的坎普斯背包的这些参数    
    local sep = Vector3(75.00, 75.00, 0.00)

    -- 背包达到最大格子，等级达到3级，特殊格子效果全部解锁，则增加第四排格子，变成4*9格子背包
    local is_max_slots = glv_x==3 and glv_y==9 and self.packlv.level==3
        and glv_fire >= 1 and glv_ice >= 1 and glv_repair >= 3
    if is_max_slots then
        lv_x = 4
    end

    widget.pos = Vector3(0, widget.pos.y, 0)
    widget.pos.x = math.floor((self.inst.baselv.x - lv_x) * 23) - 92

    local init_x = -(lv_x + 1) * math.floor(sep.x / 2)
    local init_y = -(lv_y + 1) * math.floor(sep.y / 2)

    widget.slotpos = {}
    for y = lv_y, 1, -1 do
        for x = 1, lv_x do
            table.insert(widget.slotpos, Vector3(x * sep.x + init_x, y * sep.y + init_y + 100, 0))
        end
    end
    
    -- 动态设置特殊格子背景
    widget.slotbg = {}

    local num_slots = #widget.slotpos
    local repair_slot = num_slots       -- 倒数第1个格子，预留给修理格，1级效果
    local heating_slot = num_slots - 1  -- 倒数第2个格子，预留给加热格，2级效果
    local cooling_slot = num_slots - 2  -- 倒数第3个格子，预留给制冷格，3级效果
    local enchant_slot = num_slots - 3  -- 倒数第4个格子，预留给宝石格，满级解锁
    -- 使用新的fire、ice、repair字段进行判断
    -- 修复格：等级>=1并且repair>=1
    if self.packlv.level >= 1 and lv_repair >= 1 then
        widget.slotbg[repair_slot] = { image = "slot_bg_tool.tex", atlas = "images/slot_bg_tool.xml" }
    end
    -- 加热格：等级>=2并且fire>=1
    if self.packlv.level >= 2 and lv_fire >= 1 then
        widget.slotbg[heating_slot] = { image = "slot_bg_fire.tex", atlas = "images/slot_bg_fire.xml" }
    end
    -- 冰冻格：等级>=3并且ice>=1
    if self.packlv.level >= 3 and lv_ice >= 1 then
        widget.slotbg[cooling_slot] = { image = "slot_bg_snow.tex", atlas = "images/slot_bg_snow.xml" }
    end
    -- 宝石格(附魔)：满级第四排解锁后才有
    if is_max_slots then
        widget.slotbg[enchant_slot] = { image = "slot_bg_alchemy.tex", atlas = "images/slot_bg_alchemy.xml" }
    end

	ModCompat(container, widget)
	-- 标记"本实例已按自己的 packlv 推过布局"：UI 打开时用它判断要不要兜底补推
	self._layout_pushed = true
end

return Devourer