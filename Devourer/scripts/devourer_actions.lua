-- 系统定义的场景有5个，分别使用不同的参数

-- SCENE：参数inst, doer, actions, right。这一场景指的是在游戏主界面上对着实体的操作。比如右键点击收获浆果。
-- USEITEM：参数inst, doer, target, actions, right。这一场景是选取一件物品，再点击地图上的东西或装备栏的物品，比如给篝火添加燃料
-- POINT：参数inst, doer, pos, actions, right。这一场景指的是对地图上任意一点执行的操作，比如装备传送法杖后，你可以右键点击地板，传送过去。
-- EQUIPPED：参数inst, doer, target, actions, right。这一场景指的是装备了一件物品后，可以实施的操作，比如装备斧头后可以砍树。
-- INVENTORY：参数inst, doer, actions, right。这一场景是点击物品栏执行的操作。比如右键点击物品栏里的木甲，就会自动装备到身上。
-- ISVALID：参数inst, action, right。这个不是定义的场景，是用于检测动作是否合法的，我们可以忽略它。

local require = require
local devourer_configs = require('devourer_configs')
local devourer_utils = require('devourer_utils')

local devourer_devour_action = function(actionid, actionstr, actionfn, actionconfig, actionsg, testtype, testcomponent, testfn)
    local act = Action(actionconfig)
    act.id = actionid
    act.str = actionstr
    act.fn = actionfn
    AddAction(act)
    AddComponentAction(testtype, testcomponent, testfn)

    AddStategraphActionHandler("wilson",ActionHandler(ACTIONS[actionid], actionsg))
    AddStategraphActionHandler("wilson_client",ActionHandler(ACTIONS[actionid], actionsg))
end
local actionList = {
    {
        actionid = "DEVOUR_REPAIR",
        actionstr = STRINGS.DP_DEVOUR_ACTION.REPAIR,
        actionfn = function(act)
            local target = act.target -- 目标（吞噬者物品）
            local inst = act.invobject -- 物品（修复材料）
            local doer = act.doer -- 执行者（玩家）
            -- devourer_utils.debug_print("Action DEVOUR_REPAIR, target:", target and target.prefab or "nil", ",inst:",inst and inst.prefab or "nil",",doer:",doer and doer.prefab or "nil")
            -- 验证必需数据
            if not (target and inst and doer) then
                return false
            end
            -- 检查必需函数
            if target.components.finiteuses and target.components.finiteuses:GetPercent() < 1 then
                local repair = inst.components.devourer_repair and inst.components.devourer_repair.repair or 0.01 -- 获取对应修复值，为空则默认1%
                local new_percent = math.min(target.components.finiteuses:GetPercent() + repair, 1) -- 计算后的新耐久度，最高100%，也就是1
                target.components.finiteuses:SetPercent(new_percent) -- 设置最新的耐久度
                if inst.components.stackable and inst.components.stackable:StackSize() > 1 then
                    inst.components.stackable:Get(1):Remove()  -- 移除1个用于修复
                else
                    inst:Remove()  -- 非堆叠物品直接销毁
                end
                return true
            end
            return false
        end,
        actionconfig = {priority = 99, mount_valid = true},
        actionsg = "give",
        testtype = "USEITEM",
        testcomponent = "devourer_repair",
        testfn = function(inst, doer, target, actions, right)
            if target:HasTag("devourer_repair") and target:HasTag("no_full") then
                table.insert(actions, ACTIONS.DEVOUR_REPAIR)
            end
        end
    },
    {
        actionid = "DEVOUR",
        actionstr = STRINGS.DP_DEVOUR_ACTION.DEVOUR,
        actionfn = function(act)
            -- 验证必需组件
            local target = act.target -- 目标（升级物品）
            local inst = act.invobject -- 物品（吞噬者物品）
            local doer = act.doer -- 执行者（玩家）
            devourer_utils.debug_print("Action DEVOUR, target:", target and target.prefab or "nil", ",inst:",inst and inst.prefab or "nil",",doer:",doer and doer.prefab or "nil")
            -- 验证必需数据
            if not (target and inst and doer) then
                return false
            end
            local devourer
            if inst:HasTag("devourer_hand") then
                devourer = inst.components.devourerhand
            elseif inst:HasTag("devourer_body") then
                devourer = inst.components.devourerbody
            elseif inst:HasTag("devourer_head") then
                devourer = inst.components.devourerhead
            end
            -- 检查必需函数
            if not (devourer and devourer.OnDevourer) then
                devourer_utils.debug_print("No OnDevourer")
                return false
            end
            -- 执行升级
            -- 【服务端逻辑】决定你“点完后这个功能（升级/消耗/属性变化）最终能不能成功”
            local success = devourer:OnDevourer(target)
            return success
        end,
        actionconfig = {priority = 99, mount_valid = true},
        actionsg = "give",
        testtype = "USEITEM",
        testcomponent = "devourerup", -- 这个组件没啥用，就是专门用于吞噬物品显示，因为真正的吞噬组件，分为了三个，hand，head，body，所以用这个统一，免得弄三个同样的action
        testfn = function(inst, doer, target, actions, right)
            devourer_utils.debug_print("Action TEST DEVOUR, target:", target and target.prefab or "nil", ",inst:",inst and inst.prefab or "nil",",doer:",doer and doer.prefab or "nil")
            if target:HasTag("devourer_material") then -- 判断是否有吞噬者升级材料标签
                -- devourer_utils.debug_print("devourer_material action")
                local check -- UI判定用 replica（CanDevourer）
                -- 【客户端逻辑】决定你“能不能看到/点到这个按钮”
                local devourer
                if inst:HasTag("devourer_hand") then
                    -- devourer_utils.debug_print("action devourer_hand")
                    devourer = inst.replica.devourerhand
                elseif inst:HasTag("devourer_body") then
                    devourer_utils.debug_print("action devourer_body")
                    devourer = inst.replica.devourerbody
                elseif inst:HasTag("devourer_head") then
                    devourer_utils.debug_print("action devourer_head")
                    devourer = inst.replica.devourerhead
                end
                if devourer and devourer.CanDevourer then
                    check = devourer:CanDevourer(target)
                end
                if check then
                    table.insert(actions, ACTIONS.DEVOUR)
                end
            end
        end
    },
    {
        actionid = "DEVOUR_TIP",
        actionstr = STRINGS.DP_DEVOUR_ACTION.TIP,
        actionfn = function(act)
            local target = act.target -- 目标（吞噬者物品）
            local inst = act.invobject -- 物品（提示材料）
            local doer = act.doer -- 执行者（玩家）
            devourer_utils.debug_print("Action DEVOUR_TIP, target:", target and target.prefab or "nil", ",inst:",inst and inst.prefab or "nil",",doer:",doer and doer.prefab or "nil")
            -- 验证必需数据
            if not (target and inst and doer) then
                devourer_utils.debug_print("DEVOUR_TIP error 1")
                return false
            end
            local devourer
            if target:HasTag("devourer_hand") then
                devourer = target.components.devourerhand
            elseif target:HasTag("devourer_body") then
                devourer = target.components.devourerbody
            elseif target:HasTag("devourer_head") then
                devourer = target.components.devourerhead
            end
            -- 检查必需函数
            if not (devourer and devourer.DevourerTip) then
                devourer_utils.debug_print("DEVOUR_TIP error 2")
                return false
            end
            local success = devourer:DevourerTip(inst)
            return success
        end,
        actionconfig = {priority = 99, mount_valid = true},
        actionsg = "give",
        testtype = "USEITEM",
        testcomponent = "devourer_tip",
        testfn = function(inst, doer, target, actions, right)
            if target:HasTag("devourer_tip") then
                table.insert(actions, ACTIONS.DEVOUR_TIP)
            end
        end
    },
    -- 可以继续添加其他动作...
}
for _,v in pairs(actionList) do
    devourer_devour_action(v.actionid, v.actionstr, v.actionfn, v.actionconfig, v.actionsg, v.testtype, v.testcomponent, v.testfn)
end



local old_usespellbook_strfn=ACTIONS.USESPELLBOOK.strfn
local old_closespellbook_strfn=ACTIONS.CLOSESPELLBOOK.strfn
local old_fill_strfn=ACTIONS.FILL.strfn
local old_fill_ocean_strfn=ACTIONS.FILL_OCEAN.strfn
local old_actions = {
    {-- 吞噬者装备的特殊技能轮盘显示
		switch = true,
		id = "USESPELLBOOK",
		actiondata = {
			strfn = function(act)
				return act.invobject ~= nil and act.invobject.prefab == "devourer_hand" and "DEVOURER_HAND" or old_usespellbook_strfn(act)
			end,
		},
	},
	--关闭快捷轮盘
	{
		switch = true,
		id = "CLOSESPELLBOOK",
		actiondata = {
			strfn = function(act)
				return act.invobject ~= nil and act.invobject.prefab == "devourer_hand" and "DEVOURER_HAND" or old_usespellbook_strfn(act)
			end,
		},
	},
	-- {
	-- 	switch = true,
	-- 	id = "FILL",
	-- 	actiondata = {
	-- 		strfn = function(act)
	-- 			return act.invobject ~= nil and act.invobject.prefab == "devourer_hand" and STRINGS.ACTIONS_DEVOURER_HAND_FILL or old_fill_strfn(act)
	-- 		end
	-- 	},
	-- },
	-- {
	-- 	switch = true,
	-- 	id = "FILL_OCEAN",
	-- 	actiondata = {
	-- 		strfn = function(act)
	-- 			return act.invobject ~= nil and act.invobject.prefab == "devourer_hand" and STRINGS.ACTIONS_DEVOURER_HAND_FILL or old_fill_ocean_strfn(act)
	-- 		end
	-- 	},
	-- },
}


--修改老动作
for _,act in pairs(old_actions) do
    if act.switch then 
        local action = GLOBAL.ACTIONS[act.id]
        if act.actiondata then
            for k,data in pairs(act.actiondata) do
                action[k] = data
            end
        end
        if act.state then
            local testfn = act.state.testfn
            AddStategraphPostInit("wilson", function(sg)
                local old_handler = sg.actionhandlers[action].deststate
                sg.actionhandlers[action].deststate = function(inst, action, ...)
                    if testfn and testfn(inst,action) and act.state.deststate then
                        return act.state.deststate(inst,action)
                    end
                    return old_handler(inst, action, ...)
                end
            end)
            if act.state.client_testfn then
                testfn = act.state.client_testfn
            end
            AddStategraphPostInit("wilson_client", function(sg)
                local old_handler = sg.actionhandlers[action].deststate
                sg.actionhandlers[action].deststate = function(inst, action, ...)
                    if testfn and testfn(inst,action) and act.state.deststate then
                        return act.state.deststate(inst,action)
                    end
                    return old_handler(inst, action, ...)
                end
            end)
        end
    end
end