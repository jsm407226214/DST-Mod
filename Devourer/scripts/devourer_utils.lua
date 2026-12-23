local utils = {}
function utils.debug_print(...)
    -- 调试日志：手杖面板「控制 → 调试日志」实时改 TUNING.DEVOURER_HAND_DEBUG（不写存档）
    -- 初始值来自模组设置 devourer_body_debug。
    -- 刻意不读背包的 TUNING.DEVOURER_DEBUG，两个 mod 同时开也各管各的。
    if TUNING.DEVOURER_HAND_DEBUG then
        print(...)
    end
end

-- 判断调试日志是否开着（控制台测试命令用，直接读同一个标志）
function utils.IsDebugEnabled()
    return TUNING.DEVOURER_HAND_DEBUG == true
end

function utils.deepcopy(object)
    local lookup_table = {}
    local function _copy(object)
        if type(object) ~= "table" then
            return object
        elseif lookup_table[object] then
            return lookup_table[object]
        end
        local new_table = {}
        lookup_table[object] = new_table
        for index, value in pairs(object) do
            new_table[_copy(index)] = _copy(value)
        end
        return setmetatable(new_table, getmetatable(object))
    end
    return _copy(object)
end

-- 浅拷贝（只复制第一层）
function utils.ShallowCopy(original)
    if type(original) ~= "table" then return original end
    local copy = {}
    for k, v in pairs(original) do
        copy[k] = v
    end
    return copy
end

-- 合并多个表（覆盖式）
function utils.MergeTables(...)
    local result = {}
    for i = 1, select('#', ...) do
        local t = select(i, ...)
        if t then
            for k, v in pairs(t) do
                result[k] = v
            end
        end
    end
    return result
end


function utils.GetDevourer(player)
    if not player or not player:HasTag("player") then
        utils.debug_print("GetDevourer: 无效的玩家实体")
        return nil
    end

    -- 客户端通过 inventoryreplica 获取装备数据（服务端仍用 inventory 组件）
    local inventory = nil
    if TheWorld.ismastersim then  -- 服务端逻辑
        inventory = player.components.inventory
        if not inventory then
            utils.debug_print("GetDevourer: 服务端未找到 inventory")
            return nil
        end
    else  -- 客户端逻辑（使用副本组件）
        inventory = player.replica.inventory
        if not inventory then
            utils.debug_print("GetDevourer: 客户端未找到 inventoryreplica")
            return nil
        end
    end
    local devourer_hand = nil
    local devourer_head = nil
    local devourer_body = nil

    -- 检查装备栏（服务端和客户端的装备栏获取方式不同）
    if inventory then
        -- 服务端：直接访问 equipslots
        if TheWorld.ismastersim then
			print("GetDevourer: 进入服务端逻辑")
            if inventory.equipslots then
                for _, item in pairs(inventory.equipslots) do
                    if item and item.prefab == "devourer_hand" then
                        devourer_hand = item
                    elseif item and item.prefab == "devourer_head" then
                        devourer_head = item
                    elseif item and item.prefab == "devourer_body" then
                        devourer_body = item
                    end
                end
            end
        else
            -- -- 客户端：通过副本组件的 GetEquippedItem 方法获取装备（按装备槽位）
            -- -- 装备槽位对应：EQUIPSLOTS.BODY（身体）、EQUIPSLOTS.HEAD（头部）等，根据你的背包实际槽位修改
            -- local equip_slot = EQUIPSLOTS.BODY  -- 假设你的背包装备在身体槽位
            -- local item = inventory:GetEquippedItem(equip_slot)
            -- if item and item.prefab == "devourer_pack" then
            --     return item
            -- end
			print("GetDevourer: 进入客户端逻辑")
            for _, slot in pairs(EQUIPSLOTS) do
                local item = inventory:GetEquippedItem(slot)
                print("GetDevourer: 检查槽位", slot, "对应的装备:", item and item.prefab or "nil")
                if item and item.prefab == "devourer_hand" then
                    devourer_hand = item
                elseif item and item.prefab == "devourer_head" then
                    devourer_head = item
                elseif item and item.prefab == "devourer_body" then
                    devourer_body = item
                end
            end
        end
    else
        utils.debug_print("GetDevourer: 未找到装备栏组件")
    end

    return devourer_hand, devourer_head, devourer_body
end
--[[作者:风铃
版本:v0.2
需要的自提
]]
--调用示例 获取upvalue
--[[
	local upvaluehelper = require "utils/upvaluehelp"
	local containers = require "containers"
	local params = upvaluehelper.Get(containers.widgetsetup,"params")  --获取containers.widgetsetup的名为 params的upvalue 必须在containers.widgetsetup 或者他调用的程序里使用到了 params 
	if params then
		params.cookpot.itemtestfn = function() ... end					--因为返回值是表 可以直接操作 否则需要使用Set
	end
]]--
local visit = {}    --保存已经访问的 防止有嵌套
local visitnum = 0
local function TryToClose(name,value,level)
    if name  or value then      --一旦有返回值了 代表找到了 
        visit = {}
        visitnum = 0
        return value
    end
    if level == 1 then          --只有没找到才会执行到这儿
        visit = {}
        visitnum = 0
    end
end
function utils.Get(fn,name,file)	
    local level = visitnum + 1
	if type(fn) ~= "function" then TryToClose(nil,nil,level) return end
    if visit[fn] then TryToClose(nil,nil,level) return end      --已访问过就返回
    visit[fn] = 1
    visitnum = visitnum + 1
    local i = 1
	while true do
		local upname,upvalue = debug.getupvalue(fn,i)
        if not upname then break end    --已经没了 跳出
		if upname and upname == name then
			if file and type(file) == "string" then			--限定文件 防止被别人提前hook导致取错
				local fninfo = debug.getinfo(fn)
				if fninfo.source and fninfo.source:match(file) then
					return TryToClose(upname,upvalue,level)
				end
			else
				return TryToClose(upname,upvalue,level)
			end
		end
		if upvalue and type(upvalue) == "function" and not visit[upvalue] then  --没有访问过的
			local upupvalue  = Get(upvalue,name,file) --找不到就递归查找
			if upupvalue then return TryToClose(name,upupvalue,level) end
		end
        i = i + 1
	end
    TryToClose(nil,nil,level)   --都没找到也要清除缓存
end

--调用示例 设置upvalue
--[[
local upvaluehelper = require "utils/upvaluehelp"
	local containers = require "containers"
	local newtable = {}
	local params = upvaluehelper.Set(containers.widgetsetup,"params",newtable)  --获取containers.widgetsetup的名为 params的upvalue 

]]--

function utils.Set(fn,name,set,file)
    local level = visitnum + 1
    if type(fn) ~= "function" then TryToClose(nil,nil,level) return end
    if visit[fn] then TryToClose(nil,nil,level) return end      --已访问过就返回
    visit[fn] = 1
    visitnum = visitnum + 1
    local i = 1
	while true do
		local upname,upvalue = debug.getupvalue(fn,i)
        if not upname then break end    --已经没了 退出
		if upname and upname == name then
			if file and type(file) == "string" then			--限定文件 防止被别人提前hook导致取错
				local fninfo = debug.getinfo(fn)
				if fninfo.source and fninfo.source:match(file) then
					return TryToClose(debug.setupvalue(fn,i,set),nil,level)
				end
			else
				return TryToClose(debug.setupvalue(fn,i,set),nil,level)
			end
		end
		if upvalue and type(upvalue) == "function" and not visit[upvalue] then
			local upupvalue  = Set(upvalue,name,set,file) --找不到就递归查找
			if upupvalue then return TryToClose(upupvalue,nil,level) end
		end
        i = i + 1
	end
    TryToClose(nil,nil,level)   --都没找到也要清除缓存
end

local function FunctionTest(fn,file,test,source,listener)
	if fn and type(fn) ~= "function" then return false end
	local data = debug.getinfo(fn)
	if file and type(file) == "string" then		--文件名判定
		local matchstr = "/"..file..".lua" 
		if not data.source or not data.source:match(matchstr) then
			return false
		end
	end
	if test and type(test) == "function" and  not test(data,source,listener) then return false end	--测试通过
	return true
end

--调用示例 获取指定事件的函数 并移除
--[[
	local upvaluehelper = require "utils/upvaluehelp"
	local fn = upvaluehelper.GetEventHandle(TheWorld,"ms_lightwildfireforplayer","components/wildfires")
	
	
	if fn then
		TheWorld:RemoveEventCallback("ms_lightwildfireforplayer",fn)
	end
	
]]--

function utils.GetEventHandle(inst,event,file,test)
	if type(inst) == "table" then
		if inst.event_listening and inst.event_listening[event] then		--遍历他在监听的事件 我在监听谁
			local listenings = inst.event_listening[event]
			for listening,fns in pairs(listenings) do		--遍历被监听者
				if fns and type(fns)=="table" then
					for _,fn in pairs(fns) do
						if FunctionTest(fn,file,test,listening,inst) then	--寻找成功就返回
							return fn
						end
					end
				end
			end
		end
	
	
		if inst.event_listeners and inst.event_listeners[event] then	--遍历监听他的事件的	谁在监听我
			local listeners = inst.event_listeners[event]
			for listener,fns in pairs(listeners) do		--遍历监听者
				if fns and type(fns)=="table" then
					for _,fn in pairs(fns) do
						if FunctionTest(fn,file,test,inst,listener) then	--寻找成功就返回
							return fn
						end
					end
				end
			end
		end
	end
end

function utils.MakeUnlimitStackSize(inst)
    if not TheWorld.ismastersim then return end
    if inst.components.stackable and inst.components.inventoryitem and inst.components.inventoryitem.canonlygoinpocket then
        inst.components.stackable:SetIgnoreMaxSize(true)
        inst.components.stackable.SetIgnoreMaxSize = nilfn
    end
end

function utils.GetPrefabStr(prefab)
	return prefab and STRINGS.DEVOURER_ITEM[prefab] or {}
end


local rabbit_idleanims = function(inst)
    if inst.rabbithat_doidleanims then
        local r = math.random(9)
        if r < 7 then
            inst.AnimState:PlayAnimation("anim")
        elseif r == 8 then
            inst.AnimState:PlayAnimation("lookdown_pre")
            for i = 1, math.random(2) do
                inst.AnimState:PushAnimation("lookdown_loop", false)
            end
            inst.AnimState:PushAnimation("lookdown_pst", false)
        else -- r == 9
            inst.AnimState:PlayAnimation("lookup_pre")
            for i = 1, math.random(2) do
                inst.AnimState:PushAnimation("lookup_loop", false)
            end
            inst.AnimState:PushAnimation("lookup_pst", false)
        end
    end
end
local rabbit_BecomeRabbit = function(inst)
    inst._wintertask = nil
    inst._iswinter = nil
    inst.AnimState:SetBuild("rabbit_build")
    inst.components.inventoryitem:ChangeImageName("rabbithat")
    if inst.fx then
        inst.fx.iswinter:set(false)
    end
end
local rabbit_BecomeWinterRabbit = function(inst)
    inst._wintertask = nil
    inst._iswinter = true
    inst.AnimState:SetBuild("rabbit_winter_build")
    inst.components.inventoryitem:ChangeImageName("rabbithat_winter")
    if inst.fx then
        inst.fx.iswinter:set(true)
    end
end
local rabbit_OnIsWinter = function(inst, iswinter)
    if inst._wintertask then
        inst._wintertask:Cancel()
        inst._wintertask = nil
    end
    if iswinter then
        if not inst._iswinter then
            inst._wintertask = inst:DoTaskInTime(math.random() * 0.5, rabbit_BecomeWinterRabbit)
        end
    elseif inst._iswinter then
        inst._wintertask = inst:DoTaskInTime(math.random() * 0.5, rabbit_BecomeRabbit)
    end
end
local rabbit_ShouldSleep = function(inst)
    return not inst.components.inventoryitem:IsHeld() and DefaultSleepTest(inst)
end
local rabbit_ShouldWake = function(inst)
    return inst.components.inventoryitem:IsHeld() or DefaultWakeTest(inst)
end
local rabbit_gotosleep = function(inst)
    if not inst.components.inventoryitem:IsHeld() and
        not (	inst.AnimState:IsCurrentAnimation("sleep_pre") or
                inst.AnimState:IsCurrentAnimation("sleep_loop")
            )
    then
        inst.AnimState:PlayAnimation("sleep_pre")
        inst.AnimState:PushAnimation("sleep_loop")
        inst.rabbithat_doidleanims = false
    end
end
local rabbit_onwakeup = function(inst)
    if not inst.components.inventoryitem:IsHeld() and
        (	inst.AnimState:IsCurrentAnimation("sleep_pre") or
            inst.AnimState:IsCurrentAnimation("sleep_loop")
        )
    then
        inst.AnimState:PlayAnimation("sleep_pst")
        inst.AnimState:PushAnimation("anim", false)
        inst.rabbithat_doidleanims = true
    end
end
local rabbit_topocket = function(inst)
    inst.components.sleeper:WakeUp()
    if not inst.AnimState:IsCurrentAnimation("anim") then
        inst.AnimState:PlayAnimation("anim")
        inst.rabbithat_doidleanims = true
    end
end
local rabbit_OnEntityWake = function(inst)
    inst:WatchWorldState("iswinter", rabbit_OnIsWinter)
    if inst._wintertask then
        inst._wintertask:Cancel()
        inst._wintertask = nil
    end
    if TheWorld.state.iswinter then
        if not inst._iswinter then
            rabbit_BecomeWinterRabbit(inst)
        end
    elseif inst._iswinter then
        rabbit_BecomeRabbit(inst)
    end
end
local rabbit_OnEntitySleep = function(inst)
    inst:StopWatchingWorldState("iswinter", rabbit_OnIsWinter)
    if inst._wintertask then
        inst._wintertask:Cancel()
        inst._wintertask = nil
    end
end
local rabbit_SanityChange = function(inst)

end
function utils.rabbit_skin_init(inst, owner)
    if TheWorld.state.iswinter then
		rabbit_BecomeWinterRabbit(inst)
    else
        rabbit_BecomeRabbit(inst)
    end
	inst.AnimState:AddOverrideBuild("hat_rabbit")
    inst.AnimState:SetClientsideBuildOverride("insane", "rabbit_build", "beard_monster")
    inst.AnimState:SetClientsideBuildOverride("insane", "rabbit_winter_build", "beard_monster")
    inst:SetClientSideInventoryImageOverride("insane", "rabbithat.tex", "rabbithat_beard_monster.tex")
    inst:SetClientSideInventoryImageOverride("insane", "rabbithat_winter.tex", "rabbithat_beard_monster.tex")
	if owner and owner:HasTag("player") then
		inst:DoPeriodicTask(0.5, function()
			local isinsane = owner.replica.sanity and 
							owner.replica.sanity:GetPercentNetworked() <= TUNING.BEARDLING_SANITY or false
			inst:SetClientSideInventoryImageOverrideFlag("insane", isinsane)
    		inst.AnimState:SetClientSideBuildOverrideFlag("insane", isinsane)
		end)
	end

	inst:AddComponent("sleeper")
	inst.components.sleeper.watchlight = true
	inst.components.sleeper:SetSleepTest(rabbit_ShouldSleep)
	inst.components.sleeper:SetWakeTest(rabbit_ShouldWake)
	inst.rabbit_gotosleep = rabbit_gotosleep
	inst:ListenForEvent("gotosleep", inst.rabbit_gotosleep)
	inst.rabbit_onwakeup = rabbit_onwakeup
	inst:ListenForEvent("onwakeup", inst.rabbit_onwakeup)
	inst.rabbit_topocket = rabbit_topocket
	inst:ListenForEvent("onputininventory", inst.rabbit_topocket)
	inst.rabbithat_doidleanims = true
	inst.rabbit_idleanims = rabbit_idleanims
	inst:ListenForEvent("animqueueover", inst.rabbit_idleanims)

	inst.OnEntityWake = rabbit_OnEntityWake
	inst.OnEntitySleep = rabbit_OnEntitySleep
end
function utils.rabbit_skin_remove(inst)
    -- inst.AnimState:SetBuild("rabbit_build")
    -- inst.AnimState:AddOverrideBuild("hat_rabbit")
	inst.AnimState:PlayAnimation("anim") -- 这里需要设置下，不然洞穴花环会变成其他的PlayAnimation，导致切换成其他皮肤读取不到对应的图片而显示出错
	-- 去掉对应的监听
	inst:HasClientSideInventoryImageOverrides()
	if inst.components.sleeper then
		inst:RemoveComponent("sleeper")
	end
	if inst.rabbit_gotosleep then
		inst:RemoveEventCallback("gotosleep", inst.rabbit_gotosleep)
		inst.rabbit_gotosleep = nil
	end
	if inst.rabbit_onwakeup then
		inst:RemoveEventCallback("onwakeup", inst.rabbit_onwakeup)
		inst.rabbit_onwakeup = nil
	end
	if inst.rabbit_topocket then
		inst:RemoveEventCallback("onputininventory", inst.rabbit_topocket)
		inst.rabbit_topocket = nil
	end
	if inst.rabbit_idleanims then
		inst:RemoveEventCallback("animqueueover", inst.rabbit_idleanims)
		inst.rabbit_idleanims = nil
	end
	inst.rabbithat_doidleanims = false -- 兔子醒的时候是否播放闲置动画（左顾右盼之类的）
	inst.OnEntityWake = nil
	inst.OnEntitySleep = nil
    rabbit_OnEntitySleep(inst) -- 取消任务
end

function utils.change_skin(inst)
    -- 一个神奇的报错，给传送魔杖换皮肤的时候（只限皮肤）如果没有传送组件blink，就会报错，所以在换肤这里添加组件
    local skin = inst.tool_skins[inst.tool_type]
    if skin.prefab == "orangestaff" then
        -- 移除原版组件（如果已存在）
        if not inst.components.blinkstaff then
            inst:AddComponent("blinkstaff")
        end
    end
    print("change_skin to", skin.last_skin, skin.current_skin, skin.skin_userid)
    TheSim:ReskinEntity(inst.GUID, skin.last_skin, skin.current_skin, nil, skin.skin_userid)
    if skin.prefab == "orangestaff" then
        -- 移除原版组件（如果已存在并且没有开启传送功能）
        if inst.components.blinkstaff and not (inst.components.devourerhand and inst.components.devourerhand.stats and inst.components.devourerhand.stats.orangestaff) then
            target:RemoveComponent("blinkstaff")
        end
    end
end
function utils.FilterPrefabsByToolType(tool_type, prefab_list, tool_skins)
    local filtered_prefabs = {}

    print("FilterPrefabsByToolType tool_type:",tool_type)
    if tool_type == "weapon" then
        -- 排除所有在 tool_skins 里存在的 prefab
        local all_tool_skins = {}
        for _, skins in pairs(tool_skins) do
            for prefab, _ in pairs(skins) do
                all_tool_skins[prefab] = true
            end
        end

        for _, prefab in ipairs(prefab_list) do
            if not all_tool_skins[prefab] then
                table.insert(filtered_prefabs, prefab)
            end
        end
    else
        -- 获取该 tool_type 的 skins
        local allowed_skins = tool_skins[tool_type] or {}

        -- 只返回 prefab_list 里同时存在于 allowed_skins 的 prefab
        for _, prefab in ipairs(prefab_list) do
            if allowed_skins[prefab] then
                table.insert(filtered_prefabs, prefab)
            end
        end
    end

    return filtered_prefabs
end

-- 根据name获取对应的工具数据
function utils.GetToolDataByName(data, name)
    for _, tool in ipairs(data) do
        if tool.name == name then
            return tool  -- 找到匹配的name，返回对应的数据
        end
    end
    return nil  -- 如果没有找到，返回nil
end

-- 获取随机坐标（用于随机事件的随机地点）从npc陪你玩模组获取的代码
-- mainland_only=true 时排除月岛/猴岛/隐士岛等外岛（官方 not_mainland 标签）
function utils.GetRandomPoint(caster, teleportee, target_in_ocean, mainland_only)
    if teleportee == nil then
        teleportee = caster
    end
    if target_in_ocean then
        local pt = TheWorld.Map:FindRandomPointInOcean(20)
        if pt ~= nil then
            return pt
        end
        local from_pt = teleportee:GetPosition()
        local offset = FindSwimmableOffset(from_pt, math.random() * 2 * PI, 90, 16)
                        or FindSwimmableOffset(from_pt, math.random() * 2 * PI, 60, 16)
                        or FindSwimmableOffset(from_pt, math.random() * 2 * PI, 30, 16)
                        or FindSwimmableOffset(from_pt, math.random() * 2 * PI, 15, 16)
        if offset ~= nil then
            return from_pt + offset
        end
        return teleportee:GetPosition()
    else
        local centers = {}
        local fallback = {}
        for i, node in ipairs(TheWorld.topology.nodes) do
            if TheWorld.Map:IsPassableAtPoint(node.x, 0, node.y) and node.type ~= NODE_TYPE.SeparatedRoom then
                local pos = {x = node.x, z = node.y}
                table.insert(fallback, pos)
                -- 官方用 not_mainland 标记月岛/猴岛/隐士岛等外岛，随机事件只应落在主大陆
                if not mainland_only or node.tags == nil or not table.contains(node.tags, "not_mainland") then
                    table.insert(centers, pos)
                end
            end
        end
        if #centers == 0 then
            centers = fallback -- 极端世界没有主大陆节点时兜底，避免完全不生成
        end
        if #centers > 0 then
            local pos = centers[math.random(#centers)]
            return Point(pos.x, 0, pos.z)
        else
            return caster:GetPosition()
        end
    end
end

function utils.CheckSuit(suits, suitKey, currentCount) -- 检查套装是否启用
    -- 检查套装配置是否存在
    local requiredCount = suits and suits[suitKey]
    if not requiredCount or not currentCount then
        return false
    end
    -- 最终判断
    local result = (currentCount >= requiredCount)
    return result
end

-- function utils.Update_SpellBook(inst, all_effects, added_effects, tool_spellbook) -- 检查套装是否启用
--     inst.spell_list = added_effects
--     print("Update_SpellBook all_effects:",#all_effects)
--     local new_spells = {}
--     for name, value in ipairs(all_effects) do
--         if type(name) ~= "string" then
--             name = value
--         end
--         print("Update_SpellBook name:",name)
--         if table.contains(added_effects, name) then
--             local tool_info = utils.GetToolDataByName(tool_spellbook, name)
--             table.insert(new_spells, tool_info)
--         end
--     end
--     print("Update_SpellBook new_spells:",#new_spells)
-- 	inst.components.spellbook:SetItems(new_spells) -- 设置工具切换轮盘
-- end

-- 返回模块
return utils