local function DoHurtSound(inst)
    if inst.hurtsoundoverride ~= nil then
        inst.SoundEmitter:PlaySound(inst.hurtsoundoverride, nil, inst.hurtsoundvolume)
    elseif not inst:HasTag("mime") then
        inst.SoundEmitter:PlaySound((inst.talker_path_override or "dontstarve/characters/")..(inst.soundsname or inst.prefab).."/hurt", nil, inst.hurtsoundvolume)
    end
end
AddStategraphPostInit("wilson", function(sg)
    --受击无硬直
    local eve1 = sg.events["attacked"]
    if eve1 then
        local event_fn_attacked = eve1.fn
        eve1.fn = function(inst, data, ...)
            if not inst.components.health:IsDead() and not inst.sg:HasStateTag("drowning") then
                if not inst.sg:HasStateTag("sleeping") then --睡袋貌似有自己的特殊机制
                    
                    if inst:HasTag("overlord") then
                        inst.SoundEmitter:PlaySound("dontstarve/wilson/hit")
                        DoHurtSound(inst)
                        return
                    end
                end
            end
            return event_fn_attacked(inst, data, ...)
        end
    end

	-- -- 多功能工具，自动切换工具形态
	-- local tool_states = {
	-- 	, -- 丢失鱼竿的动作
	-- }
    local loserod = "loserod"
    if sg.states.loserod then
        local oldonenter = sg.states.loserod.onenter
        sg.states.loserod.onenter = function(inst, ...)
            if inst.components.inventory then
                local equippedTool = inst.components.inventory:GetEquippedItem(EQUIPSLOTS.HANDS)
                if equippedTool and equippedTool.prefab == "devourer_hand" then
                    if equippedTool.components.finiteuses then
                        equippedTool.components.finiteuses:Use(TUNING.DEVOURER.HAND.CONSUME.LOSEROD) -- 消耗耐久
                    end
                    if equippedTool.components.fishingrod then
                        equippedTool.components.fishingrod:Release()
                    end
                    inst.AnimState:PlayAnimation("fish_nocatch")
                    return
                end
            end
            if oldonenter then
                oldonenter(inst, ...)
            end
        end
    end
    
	-- -- 多功能工具，自动切换工具形态
	-- local tool_states = {
	-- 	"chop_start",--砍树
	-- 	"mine_start",--挖矿
	-- 	"dig_start",--铲
	-- 	"hammer_start",--锤
	-- 	"bugnet_start",--捕捉
    --     -- "scythe", -- 镰刀
    --     -- "fishing_pre", -- 钓鱼
    --     -- "oceanfishing_cast", -- 海钓
	-- }
	-- for i, v in ipairs(tool_states) do
	-- 	if sg.states[v] then
	-- 		local oldonenter = sg.states[v].onenter
	-- 		sg.states[v].onenter = function(inst, ...)
	-- 			if inst.medal_multi_use_tool and inst.components.inventory then
	-- 				local handitem = inst.components.inventory:GetEquippedItem(EQUIPSLOTS.HANDS)
	-- 				if handitem and handitem.prefab == "devourer_hand" and handitem.ResetToolAnim then
	-- 					handitem:ResetToolAnim(i)
	-- 				end
	-- 			end
	-- 			if oldonenter then
	-- 				oldonenter(inst, ...)
	-- 			end
	-- 		end
	-- 	end
	-- end

end)