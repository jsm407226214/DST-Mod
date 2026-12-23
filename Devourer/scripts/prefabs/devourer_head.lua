-- local devourer_configs = require('devourer_configs')
-- local devourer_utils = require('devourer_utils')
-- local prefab_name = "devourer_head"


-- local function new_drop(inst, owner)
--     if not owner.components.inventory then return end
--     -- 劫持 DropItem
--     if not owner.components.inventory._OriginalDropItem then
--         owner.components.inventory._OriginalDropItem = owner.components.inventory.DropItem
--     end
--     owner.components.inventory.DropItem = function(self, item, wholestack, randomdir, pos, keepoverstacked)
--         -- 检查玩家是否有效且存活
--         if not owner or not owner:IsValid() or owner:HasTag("playerghost")
--             or owner.components.health and (owner.components.health:IsDead() or owner.components.health.currenthealth == 0) or owner._devourer_head_switch_character then
--             return self:_OriginalDropItem(item, wholestack, randomdir, pos, keepoverstacked)
--         end
--         if item and item.prefab == "devourer_head" and item.is_drop then
--             return false -- 阻止掉落
--         end
--         return self:_OriginalDropItem(item, wholestack, randomdir, pos, keepoverstacked)
--     end
--     -- 监听玩家断开连接事件（角色切换时会触发）
--     if not owner._devourer_head_listeners then
--         owner._devourer_head_listeners = {}
--         -- 监听角色切换准备事件
--         owner._devourer_head_listeners.switching = owner:ListenForEvent("ms_playerreroll", function()
--             owner._devourer_head_switch_character = true
--         end)
--     end
-- end

-- -- 清理掉落事件
-- local function cleardrop(inst, owner)
--     inst._is_equipped = false
--      if owner.components.inventory ~= nil and owner.components.inventory._OriginalDropItem then
--         owner.components.inventory.DropItem = owner.components.inventory._OriginalDropItem
--     end
--      -- 清理事件监听器
--     if owner._devourer_head_listeners then
--         for _, listener in pairs(owner._devourer_head_listeners) do
--             if listener then
--                 owner:RemoveEventCallback(listener)
--             end
--         end
--         owner._devourer_head_listeners = nil
--     end
--     -- 清理标记
--     owner._devourer_head_switch_character = nil
-- end

-- local function _base_onequip(inst, owner, symbol_override, swap_hat_override)
--     local skin_build = inst:GetSkinBuild()
--     if skin_build ~= nil then
--         owner:PushEvent("equipskinneditem", inst:GetSkinName())
--         owner.AnimState:OverrideItemSkinSymbol(swap_hat_override or "swap_hat", skin_build, symbol_override or "swap_hat", inst.GUID, inst.tool_skins[inst.tool_type].build or "hat_straw")
--     else
--         owner.AnimState:OverrideSymbol(swap_hat_override or "swap_hat", inst.tool_skins[inst.tool_type].build or "hat_straw", symbol_override or "swap_hat")
--     end

--     if inst.skin_equip_sound and owner.SoundEmitter then
--         owner.SoundEmitter:PlaySound(inst.skin_equip_sound)
--     end
-- end

-- -- do not pass this function to equippable:SetOnEquip as it has different a parameter listing
-- local function _onequip(inst, owner, symbol_override, headbase_hat_override)
--     _base_onequip(inst, owner, symbol_override)

--     owner.AnimState:ClearOverrideSymbol("headbase_hat") --clear out previous overrides
--     if headbase_hat_override ~= nil then
--         local skin_build = owner.AnimState:GetSkinBuild()
--         if skin_build ~= "" then
--             owner.AnimState:OverrideSkinSymbol("headbase_hat", skin_build, headbase_hat_override )
--         else 
--             local build = owner.AnimState:GetBuild()
--             owner.AnimState:OverrideSymbol("headbase_hat", build, headbase_hat_override)
--         end
--     end

--     owner.AnimState:Show("HAT")
--     owner.AnimState:Show("HAIR_HAT")
--     owner.AnimState:Hide("HAIR_NOHAT")
--     owner.AnimState:Hide("HAIR")
--     -- if owner:HasTag("player") then
--     --     owner.AnimState:Hide("HEAD")
--     --     owner.AnimState:Show("HEAD_HAT")
--     -- end

--     -- if owner:HasTag("player") then
--     --     owner.AnimState:Hide("HEAD")
--     --     owner.AnimState:Show("HEAD_HAT")
--     --     owner.AnimState:Show("HEAD_HAT_NOHELM")
--     --     owner.AnimState:Hide("HEAD_HAT_HELM")
--     -- end
-- end

-- local function _onunequip(inst, owner)
--     local skin_build = inst:GetSkinBuild()
--     if skin_build ~= nil then
--         owner:PushEvent("unequipskinneditem", inst:GetSkinName())
--     end

--     owner.AnimState:ClearOverrideSymbol("headbase_hat") --it might have been overriden by _onequip
--     if owner.components.skinner ~= nil then
--         owner.components.skinner.base_change_cb = owner.old_base_change_cb
--     end

--     owner.AnimState:ClearOverrideSymbol("swap_hat")
--     owner.AnimState:Hide("HAT")
--     owner.AnimState:Hide("HAIR_HAT")
--     owner.AnimState:Show("HAIR_NOHAT")
--     owner.AnimState:Show("HAIR")
--     -- if owner:HasTag("player") then
--     --     owner.AnimState:Show("HEAD")
--     --     owner.AnimState:Hide("HEAD_HAT")
--     -- end

--     if owner:HasTag("player") then
--         owner.AnimState:Show("HEAD")
--         owner.AnimState:Hide("HEAD_HAT")
--         owner.AnimState:Hide("HEAD_HAT_NOHELM")
--         owner.AnimState:Hide("HEAD_HAT_HELM")
--     end
-- end

-- local fullhelm_onequip = function(inst, owner)
--     if owner:HasTag("player") then
--         _base_onequip(inst, owner, nil, "headbase_hat")

--         owner.AnimState:Hide("HAT")
--         owner.AnimState:Hide("HAIR_HAT")
--         owner.AnimState:Hide("HAIR_NOHAT")
--         owner.AnimState:Hide("HAIR")

--         owner.AnimState:Hide("HEAD")
--         owner.AnimState:Show("HEAD_HAT")
--         owner.AnimState:Hide("HEAD_HAT_NOHELM")
--         owner.AnimState:Show("HEAD_HAT_HELM")

--         owner.AnimState:HideSymbol("face")
--         owner.AnimState:HideSymbol("swap_face")
--         owner.AnimState:HideSymbol("beard")
--         owner.AnimState:HideSymbol("cheeks")

--         owner.AnimState:UseHeadHatExchange(true)
--     else
--         _base_onequip(inst, owner)

--         owner.AnimState:Show("HAT")
--         owner.AnimState:Hide("HAIR_HAT")
--         owner.AnimState:Hide("HAIR_NOHAT")
--         owner.AnimState:Hide("HAIR")
--     end
-- end

-- local fullhelm_onunequip = function(inst, owner)
--     _onunequip(inst, owner)

--     if owner:HasTag("player") then
--         owner.AnimState:ShowSymbol("face")
--         owner.AnimState:ShowSymbol("swap_face")
--         owner.AnimState:ShowSymbol("beard")
--         owner.AnimState:ShowSymbol("cheeks")

--         owner.AnimState:UseHeadHatExchange(false)
--     end
-- end
-- local opentop_onequip = function(inst, owner)
--     _base_onequip(inst, owner)

--     owner.AnimState:Show("HAT")
--     owner.AnimState:Hide("HAIR_HAT")
--     owner.AnimState:Show("HAIR_NOHAT")
--     owner.AnimState:Show("HAIR")

--     owner.AnimState:Show("HEAD")
--     owner.AnimState:Hide("HEAD_HAT")
--     owner.AnimState:Hide("HEAD_HAT_NOHELM")
--     owner.AnimState:Hide("HEAD_HAT_HELM")
-- end

-- -- 洞穴花环装备卸下逻辑
-- local rabbit_equip = function(inst, owner)
--     _onequip(inst, owner)
--     if inst.fx then
--         inst.fx:Remove()
--     end
--     inst.fx = SpawnPrefab("rabbithat_fx")
--     inst.fx:AttachToOwner(owner)
--     inst.fx.iswinter:set(inst._iswinter or false)
-- end
-- local rabbit_unequip = function(inst, owner)
--     _onunequip(inst, owner)
--     if inst.fx then
--         inst.fx:Remove()
--         inst.fx = nil
--     end
-- end

-- -- 麦斯威尔的魔法高礼帽的暗影特效
-- local function top_showfx_equipped(inst, owner)
--     if inst.equip_shadowfx == nil then
--         inst.equip_shadowfx = SpawnPrefab("tophat_shadow_fx")
--     end
--     inst.equip_shadowfx.entity:SetParent(owner.entity)
--     inst.equip_shadowfx.Follower:FollowSymbol(owner.GUID, "swap_hat", 0, -100, 0)
-- end
-- local function top_hidefx(inst)
--     if inst.equip_shadowfx ~= nil then
--         inst.equip_shadowfx:Remove()
--         inst.equip_shadowfx = nil
--     end
-- end
-- local function top_showfx_onground(inst)
--     if inst.equip_shadowfx == nil then
--         inst.equip_shadowfx = SpawnPrefab("tophat_shadow_fx")
--     else
--         inst.equip_shadowfx.Follower:StopFollowing()
--         inst.equip_shadowfx.Transform:SetPosition(0, 0, 0)
--     end
--     inst.equip_shadowfx.entity:SetParent(inst.entity)
-- end

-- local function devourer_onequip(inst, owner, symbol_override, headbase_hat_override)
--     -- 检查是否已经装备（防止五格装备Mod切换其他装备导致的所有装备的onequip都触发导致的重复onequip）
--     if inst._is_equipped then
--         return
--     end
--     inst._is_equipped = true
--     if inst.tool_skins[inst.tool_type].prefab == "lunarplanthat" then
--         fullhelm_onequip(inst, owner)
-- 		if inst.fx ~= nil then
-- 			inst.fx:Remove()
-- 		end
-- 		inst.fx = SpawnPrefab("lunarplanthat_fx")
--         inst.fx.owningitem = inst
-- 		inst.fx:AttachToOwner(owner)
-- 		owner.AnimState:SetSymbolLightOverride("swap_hat", .1)
--     elseif inst.tool_skins[inst.tool_type].prefab == "voidclothhat" then
--         fullhelm_onequip(inst, owner)
-- 		if inst.fx ~= nil then
-- 			inst.fx:Remove()
-- 		end
-- 		inst.fx = SpawnPrefab("voidclothhat_fx")
-- 		inst.fx:AttachToOwner(owner)
--     elseif inst.tool_skins[inst.tool_type].prefab == "inspectacleshat" then
-- 		_onequip(inst, owner)
-- 		if inst.fx then
-- 			inst.fx:Remove()
-- 		end
-- 		inst.fx = SpawnPrefab("inspectacleshat_fx")
-- 		inst.fx:AttachToOwner(owner)
--     elseif inst.tool_skins[inst.tool_type].prefab == "wagpunkhat" then
--         _onequip(inst, owner)
--         inst.fx = SpawnPrefab("wagpunkhat_fx")
--         if inst.fx ~= nil then 
--             inst.fx:AttachToOwner(owner)
--             inst.fx.level:set(1)
--         end
--     elseif inst.tool_skins[inst.tool_type].prefab == "rabbithat" then
--         rabbit_equip(inst, owner)
--     elseif inst.tool_skins[inst.tool_type].prefab == "shadow_thrall_parasitehat" then
--         opentop_onequip(inst, owner)
--         if inst.fx ~= nil then
--             inst.fx:Remove()
--         end
--         inst.fx = SpawnPrefab("shadow_thrall_parasitehat_fx")
--         if inst.fx ~= nil then
--             inst.fx:AttachToOwner(owner)
--         end
--     else
--         _onequip(inst, owner)
--     end
--     top_showfx_equipped(inst, owner)
--     inst.components.devourer:EquipUpdate(inst, owner)
-- end

-- local function devourer_onunequip(inst, owner)
--     cleardrop(inst, owner)
--     if inst.tool_skins[inst.tool_type].prefab == "lunarplanthat" then
-- 		fullhelm_onunequip(inst, owner)
-- 		if inst.fx ~= nil then
-- 			inst.fx:Remove()
-- 			inst.fx = nil
-- 		end
-- 		owner.AnimState:SetSymbolLightOverride("swap_hat", 0)
--     elseif inst.tool_skins[inst.tool_type].prefab == "voidclothhat" then
-- 		fullhelm_onunequip(inst, owner)
-- 		if inst.fx ~= nil then
-- 			inst.fx:Remove()
-- 			inst.fx = nil
-- 		end
--     elseif inst.tool_skins[inst.tool_type].prefab == "inspectacleshat" then
--         _onunequip(inst, owner)
-- 		if inst.fx then
-- 			inst.fx:Remove()
-- 			inst.fx = nil
-- 		end
--     elseif inst.tool_skins[inst.tool_type].prefab == "wagpunkhat" then
-- 		_onunequip(inst, owner)
--         if inst.fx ~= nil then
--             inst.fx:Remove()
--             inst.fx = nil
--         end
--     elseif inst.tool_skins[inst.tool_type].prefab == "rabbithat" then
--         rabbit_unequip(inst, owner)
--     elseif inst.tool_skins[inst.tool_type].prefab == "shadow_thrall_parasitehat" then
-- 		_onunequip(inst, owner)
--         if inst.fx ~= nil then
--             inst.fx:Remove()
--             inst.fx = nil
--         end
--     else
--         _onunequip(inst, owner)
--     end
--     if inst:IsInLimbo() then
--         top_hidefx(inst)
--     else
--         top_showfx_onground(inst)
--     end
--     inst.components.devourer:UnEquipUpdate(inst, owner)
-- end
-- local function top_onstartusing(inst, doer)
-- end

-- local function top_onstopusing(inst, doer)
-- end

-- local function top_enterlimbo(inst, owner)
--     if not inst.components.equippable:IsEquipped() then
--         top_hidefx(inst)
--     end
-- end

-- local function top_exitlimbo(inst)
--     if not inst.components.equippable:IsEquipped() then
--         top_showfx_onground(inst)
--     end
-- end

-- ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

-- -- local function DeletFX(inst)
-- --     if inst._star_door then
-- --         inst._star_door:PushEvent("Set",{
-- --             disappear_anim_speed_mult = 30,
-- --             disappear = true
-- --         })
-- --         inst._star_door = nil
-- --     end
-- -- end
-- -- local function SpawnFX(inst)
-- --     if inst._star_door then
-- --         inst._star_door:Remove()
-- --         inst._star_door = nil
-- --     end
-- --     local owner = inst.npc_base_lib:Get_Owner()
-- --     if owner == nil then
-- --         return
-- --     end
-- --     local pt = Vector3(inst.Transform:GetWorldPosition())
-- --     local fx = SpawnPrefab("npc_fx_star_door")
-- --     -- local fx = owner:SpawnChild("npc_fx_star_door")
-- --     fx:PushEvent("Set",{
-- --             pt = pt,
-- --             scale = Vector3(2,2,2),
-- --             appear = true,

-- --             appear_anim_speed_mult = 30,
-- --             idle_anim_speed_mult = 5,
-- --             disappear_anim_speed_mult = 30,

-- --             layer = LAYER_WORLD_BACKGROUND,
-- --             orientation = ANIM_ORIENTATION.OnGround,
-- --             sort = 0,
-- --         })
    
-- --     inst._star_door = fx
-- --     fx.check_player_task = fx:DoPeriodicTask(0.5,function()
-- --         if inst.npc_base_lib:Distance_Targets(fx,inst) > 2.5 and fx.check_player_task then
-- --             fx.check_player_task:Cancel()
-- --             fx.check_player_task = nil
-- --             DeletFX(inst)
-- --             if inst.components.container and inst.components.container:IsOpen() then
-- --                 inst.components.container:Close()
-- --                 local owner = inst.npc_base_lib:Get_Owner()
-- --                 if owner and owner:HasTag("player") then
-- --                     onequip(inst,owner)
-- -- 		            owner:PushEvent("equip", { item = inst, eslot = EQUIPSLOTS.HEAD})

-- --                 end
-- --             end
-- --         end        
-- --     end)
-- -- end

-- ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
-- ----- 添加和注册容器界面
-- local function container_Widget_change(theContainer)
--     -----------------------------------------------------------------------------------
--     ----- 容器界面名 --- 要独特一点，避免冲突
--     local container_widget_name = "devourer_head_widget"

--     -----------------------------------------------------------------------------------
--     ----- 检查和注册新的容器界面
--     local all_container_widgets = require("containers")
--     local params = all_container_widgets.params
--     if params[container_widget_name] == nil then
--         params[container_widget_name] = {
--             widget =
--             {
--                 slotpos = {},
--                 -- ui_fish_box_3x4
--                 -- ui_fish_box_5x4
--                 -- ui_beard_2x1
--                 -- ui_chest_2x2
--                 -- ui_bundle_2x2
--                 -- ui_dragonflyfurnace_2x2
--                 animbank = "ui_bundle_2x2",
--                 animbuild = "ui_bundle_2x2",
--                 pos = Vector3(0, 220, 0),
--                 side_align_tip = 160,
--             },
--             type = "chest",
--             acceptsstacks = true,                
--         }

--         for y = 2.5, -0.5, -1 do
--             for x = -1, 3 do
--                 table.insert(params[container_widget_name].widget.slotpos, Vector3(75 * x - 75 * 2 + 75, 75 * y - 75 * 2 + 75, 0))
--             end
--         end
--         ------------------------------------------------------------------------------------------
--         ---- item test
--             params[container_widget_name].itemtestfn =  function(container_com, item, slot)
--                 return container_com and container_com.inst and item ~= container_com.inst
--             end
--         ------------------------------------------------------------------------------------------
--     end

--     theContainer:WidgetSetup(container_widget_name)
--     ------------------------------------------------------------------------
-- end
-- local function devourer_container_before_not_ismastersim_return(inst)
--     ------ 添加背包container组件    --- 必须在 SetPristine 之后，
--     -- local container_WidgetSetup = "wobysmall"
--     if TheWorld.ismastersim then
--         inst:AddComponent("container")
--         inst.components.container.openlimit = 1  ---- 限制1个人打开
--         -- inst.components.container:WidgetSetup(container_WidgetSetup)
--         container_Widget_change(inst.components.container)
--     else
--         inst.OnEntityReplicated = function(inst)
--             container_Widget_change(inst.replica.container)
--         end
--     end
-- end

-- ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
-- ----- 保存
-- local function OnSave(inst, data)
--     if not data then
--         data = {}
--     end
--     data.prefab_list = inst.prefab_list
--     data.tool_tried_skin = inst.tool_tried_skin or {} -- 这里保存已经切换过的皮肤

--     data.tool_type = inst.tool_type -- 这里保存当前切换的工具的名称
--     data.tool_skins = inst.tool_skins or {} -- 这里保存工具对应的皮肤
-- end
-- -- 加载
-- local function OnLoad(inst, data)
--     if data then
--         if data.prefab_list then
--             inst.prefab_list = data.prefab_list
--         end
--         inst.tool_tried_skin = data.tool_tried_skin or {} -- 这里保存已经切换过的皮肤

--         inst.tool_type = data.tool_type -- 这里保存当前切换的工具的名称
--         inst.tool_skins = data.tool_skins or {} -- 这里保存工具对应的皮肤
--         if inst.tool_skins[inst.tool_type].prefab and inst.components.inventoryitem then
--             inst.components.inventoryitem:ChangeImageName(inst.tool_skins[inst.tool_type].prefab)
--         end
--         -- 因为我这里涉及到多个物品的皮肤，所以需要加载的时候恢复下
--         if inst.tool_skins[inst.tool_type].current_skin and inst.tool_skins[inst.tool_type].userid then
--             TheSim:ReskinEntity(inst.GUID, inst.tool_skins[inst.tool_type].last_skin, inst.tool_skins[inst.tool_type].current_skin, nil, inst.tool_skins[inst.tool_type].skin_userid)
--         elseif inst.tool_skins[inst.tool_type].prefab then
--             local current_prefab = inst.tool_skins[inst.tool_type].prefab
--             if current_prefab == "rabbithat" then
--                 devourer_utils.rabbit_skin_init(inst)
--             elseif current_prefab == "shadow_thrall_parasitehat" then
--                 local random_hats = {
--                     "mask_sagehat",
--                     "mask_halfwithat",
--                     "mask_toadyhat"
--                 }
--                 local selected_hat = random_hats[math.random(#random_hats)]
--                 local build_name = string.gsub("hat_"..selected_hat, "hat$", "")  -- 移除末尾的"hat"
--                 inst.AnimState:SetBank(selected_hat)
--                 inst.AnimState:SetBuild(build_name)
--             else
--                 inst.AnimState:SetBank(current_prefab)
--                 inst.AnimState:SetBuild(inst.tool_skins[inst.tool_type].build)
--             end
--         end
--     end
-- end

-- ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
-- local function fn()
--     local inst = CreateEntity()
--     inst.slot_type = EQUIPSLOTS.HEAD
--     inst.entity:AddTransform()
--     inst.entity:AddAnimState()
--     inst.entity:AddSoundEmitter()
--     inst.entity:AddNetwork()

--     MakeInventoryPhysics(inst)

--     inst.AnimState:SetBank("strawhat")
--     inst.AnimState:SetBuild("hat_straw")
--     inst.AnimState:PlayAnimation("anim")

--     inst:AddTag("hat")
--     inst:AddTag("nosteal")
--     -- inst:AddTag("waterproofer")
--     -- inst:AddTag("fridge")
--     inst:AddTag("devourer_item") -- 吞噬者物品

--     inst.entity:SetPristine()
--     devourer_container_before_not_ismastersim_return(inst)
--     -- inst.prefab_list = {"strawhat", "flowerhat", "earmuffshat"}
--     inst.prefab_list = {
--         "strawhat", "flowerhat", "earmuffshat", -- 初始的制作材料的三个物品
--     }
--     if not TheWorld.ismastersim then
--         return inst
--     end

--     inst.tool_type = "default"
--     inst.tool_skins = {
--         default = {
--             prefab = "strawhat",
--             bank = "strawhat",
--             build = "hat_straw",
--             anim = "anim",
--             swap = nil,
--             last_skin = nil,
--             current_skin = nil,
--             skin_userid = nil,
--         }
--     }
--     inst.tool_tried_skin = {}

--     inst.components.container.canbeopened = false
--     -- inst.npc_base_lib:Add_Reskin_Event()

--     -- inst.components.named:SetName(STRINGS.NAMES.DEVOURER_BODY_NAMES[1])
--     inst:AddComponent("inspectable")
--     inst:AddComponent("named")
--     inst:AddComponent("inventoryitem")
--     inst.components.inventoryitem:ChangeImageName("strawhat")

--     local prefab_str = devourer_utils.GetPrefabStr(prefab_name)
--     inst.components.named:SetName(prefab_str.NAME or "未知装备")
--     STRINGS.CHARACTERS.GENERIC.DESCRIBE[string.upper(prefab_name)] = prefab_str.INSPECT_DESC or "未知描述"  --人物检查的描述

--     inst:AddComponent("equippable")
--     inst.components.equippable:SetOnEquip(devourer_onequip)
--     inst.components.equippable:SetOnUnequip(devourer_onunequip)
--     inst.components.equippable.equipslot = EQUIPSLOTS.HEAD
--     -- inst.components.equippable.dapperness = -TUNING.CRAZINESS_MED*2
--     inst.components.equippable.dapperness = 0
--     inst.components.equippable.is_magic_dapperness = true

--     -- inst:AddComponent("waterproofer")
--     -- inst.components.waterproofer:SetEffectiveness(TUNING.WATERPROOFNESS_SMALL*3)

--     -- -------------------------------------------------------------------------
--     -- -- -- 在物品栏里带特效的图标需要这个组件
--     inst:AddComponent("magiciantool")
--     inst.components.magiciantool:SetOnStartUsingFn(top_onstartusing)
--     inst.components.magiciantool:SetOnStopUsingFn(top_onstopusing)
--     inst:ListenForEvent("enterlimbo", top_enterlimbo)
--     inst:ListenForEvent("exitlimbo", top_exitlimbo)
--     -- -------------------------------------------------------------------------

--     -- 吞噬组件
--     inst:AddComponent("devourer")

--     local owner = inst.components.equippable:IsEquipped() and inst.components.inventoryitem.owner or nil
--     if owner ~= nil then
--         top_showfx_equipped(inst, owner)
--     elseif not inst:IsInLimbo() then
--         top_showfx_onground(inst)
--     end
--     -----------------------------------------------------------------------------
--     -- inst.components.container.canbeopened = false
--     inst:ListenForEvent("equipped",function(inst,_table)
--         -- inst.components.container.canbeopened = true
--         if _table and _table.owner and _table.owner:HasTag("player") and _table.owner.components.playercontroller then
--             local owner = _table.owner
--             -- inst:AddComponent("npc_components_magic_item")
--             inst.components.container.canbeopened = true
            
--             -- owner:ListenForEvent("newstate",inst.__cursed_monkey_sg_new_state_task)

--             -- ---------------------------------------------------------------------------
--             -- ---- 处理玩家打开帽子期间，又穿戴了另外一个帽子，导致奇怪的显示问题。
            
--             -- owner.npc_base_lib._______npc_magic_tophat_event = owner.npc_base_lib._______npc_magic_tophat_event or function(owner,_cmd_table)
--             --     -- print("info _______npc_magic_tophat_event",_cmd_table and _cmd_table.eslot)
--             --     if owner and owner.sg and _cmd_table and _cmd_table.item and _cmd_table.item == inst and not owner.sg:HasStateTag("dead") then
--             --         -- owner:DoTaskInTime(0,function()
--             --             owner.sg:GoToState("idle")
--             --         -- end)
--             --         owner:RemoveEventCallback("unequip",owner.npc_base_lib._______npc_magic_tophat_event)
--             --     end
--             -- end
--             -- owner:ListenForEvent("unequip",owner.npc_base_lib._______npc_magic_tophat_event)
--             -- ---------------------------------------------------------------------------
--         end
--     end)
--     inst:ListenForEvent("unequipped",function(inst,_table)
--         -- inst.components.container.canbeopened = false  
--         if _table and _table.owner and _table.owner:HasTag("player") and _table.owner.components.playercontroller then
--             local owner = _table.owner
--             if  owner.sg and not ( owner.sg:HasStateTag("busy") or owner.sg:HasStateTag("doing") or  owner.sg:HasStateTag("dead")  ) then
--                 owner.sg:GoToState("idle")
--             end
--             -- owner:RemoveEventCallback("newstate",inst.__cursed_monkey_sg_new_state_task)

--         end
--         -- inst:RemoveComponent("npc_components_magic_item")
--         inst.components.container.canbeopened = false
--         inst.components.container:Close()
--     end)
--     -- -- 如果变成猴子了，脱下帽子放到身上
--     -- inst.__cursed_monkey_sg_new_state_task = function(player, state_data)
--     --     local monkey_state = {
--     --         ["changetomonkey"] = true,
--     --         ["changetomonkey_pst"] = true,
--     --         ["changefrommonkey"] = true,
--     --         ["changefrommonkey_pst"] = true,
--     --     }
--     --     if type(state_data) == "table" and monkey_state[state_data.statename] then
--     --         player.components.inventory:Unequip(EQUIPSLOTS.HEAD)
--     --         player.components.inventory:GiveItem(inst)
--     --     end
--     -- end

--     -- inst:ListenForEvent("onopen",SpawnFX)
--     -- inst:ListenForEvent("onclose",DeletFX)
--     -- 建造的时候，如果是第一次建造，播放提示语
--     -- inst.OnBuiltFn = function(inst, builder)
--     --     if builder and builder.npc_everything_data and builder.npc_everything_data:Get("npc_item_magic_tophat.first_time_buy_announce") ~= true then
--     --         builder.npc_base_lib:Wisper(GetStringsTable().announce)
--     --         builder.npc_everything_data:Set("npc_item_magic_tophat.first_time_buy_announce",true)
--     --     end
--     -- end
--     -----------------------------------------------------------------------------
    
--     inst.OnSave = OnSave
--     inst.OnLoad = OnLoad
    
--     MakeHauntableLaunch(inst)

--     inst:DoTaskInTime(0.03, function()
--         inst.is_drop = true
--     end)

--     return inst
-- end

-- return Prefab(prefab_name, fn)
