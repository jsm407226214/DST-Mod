local devourer_configs = require('devourer_configs')
local devourer_utils = require('devourer_utils')
-- 确保有 table.indexOf 函数
if not table.indexOf then
    table.indexOf = function(t, value)
        for i, v in ipairs(t) do
            if v == value then
                return i
            end
        end
        return nil
    end
end
-- local special_build_hats = {
--     "rabbithat"
-- }
local function Change_Item_Skin(arg1, arg2)
            -- 参数校验与初始化
            if arg1 == nil then return end
            local doer = arg1
            local tarItem = arg2
            if arg2 == nil then
                tarItem = arg1
                doer = TheSim:FindFirstEntityWithTag("player")
            end
            if doer == nil or doer.userid == nil or tarItem == nil then return end

            local function spellCB_next_only(target, caster)
                
                target:DoTaskInTime(0, function()
                    if target:IsValid() then
                        -- 换肤前强制重建可切换列表：存档里保存的 prefab_list 可能是在
                        -- 补白名单之前生成的，不含新登记的物品（如国王魔杖/女王火炬），
                        -- 这里按当前已吞噬(enab) + 最新白名单重新补齐，避免永远切不到。
                        if target.components.devourerhand and target.components.devourerhand.UpdatePrefabList then
                            target.components.devourerhand:UpdatePrefabList()
                        end
                        local tool_type = target.tool_type
                        local tool_prefab = target.tool_skins[tool_type].prefab
                        local prefab_list = {}
                        if target.components.equippable.equipslot == EQUIPSLOTS.HANDS then
                            prefab_list = devourer_utils.FilterPrefabsByToolType(tool_type, target.prefab_list, devourer_configs.tool_skins)
                        else
                            prefab_list = target.prefab_list
                        end
                        print("prefab_list count:",prefab_list and #prefab_list or "nil")
                        local last_skin = target.skinname
                        local userid = caster.userid or ""
                        local current_skin = nil

                        -- 初始化当前Prefab的已尝试列表
                        if target.tool_tried_skin[target.tool_type] == nil then
                            target.tool_tried_skin[target.tool_type] = {}
                        end
                        if target.tool_tried_skin[target.tool_type][tool_prefab] == nil then
                            target.tool_tried_skin[target.tool_type][tool_prefab] = {}
                        end

                        local all_skins_tried = true -- 假设所有皮肤已尝试

                        -- 遍历当前Prefab的所有皮肤
                        if PREFAB_SKINS[tool_prefab] ~= nil then
                            for _, item_type in pairs(PREFAB_SKINS[tool_prefab]) do
                                -- 如果皮肤未被尝试过且玩家拥有
                                if not target.tool_tried_skin[target.tool_type][tool_prefab][item_type] and 
                                    TheInventory:CheckClientOwnership(userid, item_type) then
                                    all_skins_tried = false -- 仍有未尝试的皮肤
                                    current_skin = item_type
                                    target.tool_tried_skin[target.tool_type][tool_prefab][item_type] = true -- 标记为已尝试
                                    break
                                end
                            end
                        end

                        -- 如果所有皮肤均尝试过且无可用项,则切换到下一个物品
                        if all_skins_tried then
                            -- 清除缓存并切换到下一个Prefab
                            target.tool_tried_skin[target.tool_type][tool_prefab] = nil
                            local current_index = table.indexOf(prefab_list, tool_prefab) or 1
                            local next_index = (current_index % #prefab_list) + 1
                            target.tool_skins[target.tool_type].prefab = prefab_list[next_index]
                            tool_prefab = prefab_list[next_index]
                            target.tool_skins[target.tool_type].skin_userid = userid
                            target.tool_skins[target.tool_type].last_skin = last_skin
                            target.tool_skins[target.tool_type].current_skin = nil
                            if target.rabbithat_doidleanims then -- 如果从洞穴花环切换到其他物品，则需要去除掉洞穴花环的对应逻辑
                                devourer_utils.rabbit_skin_remove(target)
                            end
                            -- TheSim:ReskinEntity(target.GUID, curr_skin, nil, nil, userid)
                            -- target.skinname = nil -- 清除当前皮肤名
                            -- 恢复默认外观
                            if target.components.inventoryitem then
                                print("Reskin ChangeImageName tool_prefab", tool_prefab,",next_index:",next_index)
                                target.components.inventoryitem:ChangeImageName(tool_prefab)
                            end
                            if target.components.equippable.equipslot == EQUIPSLOTS.HEAD then
                                if tool_prefab == "rabbithat" then
                                    devourer_utils.rabbit_skin_init(target, caster)
                                elseif tool_prefab == "shadow_thrall_parasitehat" then
                                    local random_hats = {
                                        "mask_sagehat",
                                        "mask_halfwithat",
                                        "mask_toadyhat"
                                    }
                                    local selected_hat = random_hats[math.random(#random_hats)]
                                    local f_name = string.gsub("hat_"..tool_prefab, "hat$", "")  -- 移除末尾的"hat"
                                    target.tool_skins[target.tool_type].build = f_name
                                    local build_name = string.gsub("hat_"..selected_hat, "hat$", "")  -- 移除末尾的"hat"
                                    target.AnimState:SetBank(selected_hat)
                                    target.AnimState:SetBuild(build_name)
                                    print("Reskin Head, prefab:", tool_prefab,",bank:", selected_hat ,",build_name:",build_name)
                                else
                                    local build_name = string.gsub("hat_"..tool_prefab, "hat$", "")  -- 移除末尾的"hat"
                                    target.tool_skins[target.tool_type].build = build_name
                                    target.AnimState:SetBank(tool_prefab)
                                    target.AnimState:SetBuild(build_name)
                                    print("Reskin Head, prefab:", tool_prefab,",build_name:",build_name)
                                end
                                -- target.AnimState:SetBuild(build_name)
                            elseif target.components.equippable.equipslot == EQUIPSLOTS.HANDS then
                                if target.tool_skins[target.tool_type].anim then
                                    target.tool_skins[target.tool_type].anim = nil
                                    target.tool_skins[target.tool_type].loop = nil
                                    target.AnimState:PlayAnimation("idle")
                                end
                                local bank_name = tool_prefab
                                local build_name = tool_prefab
                                local swap_name = "swap_"..build_name
                                if devourer_configs.special_hand_default_skins[tool_prefab] then
                                    local special_hand_default = devourer_configs.special_hand_default_skins[tool_prefab]
                                    if special_hand_default.build then
                                        build_name = special_hand_default.build
                                    end
                                    if special_hand_default.bank then
                                        bank_name = special_hand_default.bank
                                    end
                                    if special_hand_default.swap then
                                        swap_name = special_hand_default.swap
                                    end
                                    if special_hand_default.idle then
                                        target.tool_skins[target.tool_type].anim = special_hand_default.idle
                                    end
                                    if special_hand_default.loop then
                                        target.tool_skins[target.tool_type].loop = special_hand_default.loop
                                    end
                                end
                                target.tool_skins[target.tool_type].bank = bank_name
                                target.tool_skins[target.tool_type].build = build_name
                                target.tool_skins[target.tool_type].swap = swap_name
                                target.AnimState:SetBank(target.tool_skins[target.tool_type].bank)
                                print("Reskin: 已尝试所有皮肤，切换到下一个Prefab:", tool_prefab,",bank_name:",bank_name,",build_name:",build_name,",swap_name:",swap_name)
                                target.AnimState:SetBuild(target.tool_skins[target.tool_type].build)
                                if target.tool_skins[target.tool_type].anim then
                                    target.AnimState:PlayAnimation(target.tool_skins[target.tool_type].anim, target.tool_skins[target.tool_type].loop)
                                end
                            elseif target.components.equippable.equipslot == EQUIPSLOTS.BODY then
                                local build_name = "swap_"..tool_prefab
                                target.tool_skins[target.tool_type].build = build_name
                                print("Reskin BODY")
                                target.AnimState:SetBank(tool_prefab)
                                print("Reskin: 已尝试所有皮肤，切换到下一个Prefab:", tool_prefab,",build_name:",build_name)
                                target.AnimState:SetBuild(build_name)
                            end
                            target.skinname = nil
                            target.skin_build_name = nil
                        else
                            print("Reskin: 切换皮肤:", tool_prefab, ":", last_skin, "->", current_skin or "无可用皮肤")
                            -- 应用新皮肤并更新缓存
                            target.tool_skins[target.tool_type].last_skin = last_skin
                            target.tool_skins[target.tool_type].current_skin = current_skin
                            target.tool_skins[target.tool_type].skin_userid = userid
                            devourer_utils.change_skin(target)
                        end
                    end
                end)
            end

            -- 安全执行
            local flag, error_code = pcall(spellCB_next_only, tarItem, doer)
            if not flag then
                print("Error in Reskin:", error_code)
            end
        end

-- ============================================================
-- 拦截 SpellCaster 的组件方法（CastSpell / CanCast）
-- 神话书说/腌笃鲜等 mod 也会重写清洁扫把的 spellcaster:SetSpellFn / SetCanCastFn，
-- 且它们加载得更晚、不一定链式调用前一个函数，会把本 mod 挂在 spell/can_cast_fn 上的
-- 换肤入口整个覆盖掉（表现为扫把对吞噬者物品没反应）。
-- 把吞噬者物品的判定提高到组件方法层：无论之后谁替换 spell/can_cast_fn 都不受影响。
-- ============================================================
local SpellCaster = require("components/spellcaster")
if SpellCaster ~= nil and not SpellCaster._devourer_reskin_tool_patched then
    SpellCaster._devourer_reskin_tool_patched = true
    local old_CastSpell = SpellCaster.CastSpell
    local old_CanCast = SpellCaster.CanCast

    function SpellCaster:CastSpell(target, pos, doer)
        local inst = self.inst
        if inst ~= nil and inst.prefab == "reskin_tool"
            and target ~= nil and target:HasTag("devourer_item") then
            local ok, err = pcall(Change_Item_Skin, doer, target)
            if not ok then
                print("[Devourer][reskin] Change_Item_Skin error:", err)
            end
            if self.onspellcast ~= nil then
                self.onspellcast(inst, target, pos, doer)
            end
            if inst:IsValid() then
                inst:PushEvent("onspellcast", { target = target, pos = pos, doer = doer })
            end
            return
        end
        return old_CastSpell(self, target, pos, doer)
    end

    function SpellCaster:CanCast(doer, target, pos)
        local inst = self.inst
        if inst ~= nil and inst.prefab == "reskin_tool"
            and target ~= nil and target:HasTag("devourer_item") then
            -- 复用原版 CanCast 的可见/存活等检查，只临时把 can_cast_fn 放行
            local old_fn = self.can_cast_fn
            self.can_cast_fn = function() return true end
            local ok, can_cast, reason = pcall(old_CanCast, self, doer, target, pos)
            self.can_cast_fn = old_fn
            if ok then
                return can_cast, reason
            end
            return false
        end
        return old_CanCast(self, doer, target, pos)
    end
end

AddPrefabPostInit("reskin_tool",
-- 重写清洁扫把
    function(inst)
        print("init reskin_tool")
        if not TheWorld.ismastersim then
            return
        end
        
        --[[
        函数功能：支持多Prefab的皮肤轮换（如 tophat -> footballhat -> tophat -> ...）
        参数说明：
        - arg1: 玩家（doer）或目标物品（tarItem）
        - arg2: 目标物品（若arg1是玩家）
        - prefab_list: 表类型，指定需要轮换的Prefab列表（如 {"tophat", "footballhat"}），这样就可以一个物品切换不同的官方原版物品的皮肤
        ]]
                inst.components.spellcaster.spell_old_devourer = inst.components.spellcaster.spell
        
        inst.components.spellcaster:SetSpellFn(function(tool, target, pos, caster)
            if target and target:HasTag("devourer_item") then
                Change_Item_Skin(caster, target)
                return
            elseif inst.components.spellcaster.spell_old_devourer and tool ~= nil then
                return inst.components.spellcaster.spell_old_devourer(tool, target, pos, caster)
            else
                return
            end
        end)
        
        -- 保存原始函数，不知道为啥，不重写扫树之类的物品就报错，会直接跳过这个，重写之后就正常了
        inst.components.spellcaster.can_cast_fn_old_devourer = inst.components.spellcaster.can_cast_fn
        inst.components.spellcaster:SetCanCastFn(function(doer, target, pos, tool)
            if inst.components.spellcaster.can_cast_fn_old_devourer then
                -- 否则使用原始方法
                return inst.components.spellcaster.can_cast_fn_old_devourer(doer, target, pos, tool)
            else
                return true -- 如果原函数不存在，默认返回true，允许施法（或者根据需要改为false）
            end
        end)
        
    end
)