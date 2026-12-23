-- -- local assets =
-- -- {
-- --     Asset("ANIM", "anim/devourer_pack.zip"),
-- --     Asset("ANIM", "anim/swap_devourer_pack.zip"),
-- --     -- 背包边框UI，直接用坎普斯的，所以不需要了
-- --     -- Asset("ANIM", "anim/ui_devourer_pack.zip"),
-- -- }

-- local containers = require("containers")
-- local assets =
-- {
--     Asset("ANIM", "anim/devourer_pack.zip"),
--     Asset("ANIM", "anim/devourer_cats.zip"),
--     -- Asset("ANIM", "anim/swap_krampus_sack.zip"),
--     Asset("IMAGE", "images/inventoryimages/devourer_pack.tex"),
--     Asset("ATLAS", "images/inventoryimages/devourer_pack.xml"),

--     Asset("IMAGE", "images/inventoryimages/devourer_cats.tex"),
--     Asset("ATLAS", "images/inventoryimages/devourer_cats.xml"),
-- }

-- -- local devourer_body_upgrade = TUNING.DEVOURER_BODY_UPGRADE
-- local devourer_configs = require('devourer_configs')
-- local devourer_utils = require('devourer_utils')
-- local PLAYER_SKIN_CACHE = {} -- 全局玩家皮肤缓存表

-- local function NewDropItem(inst, owner)
--     if not owner.components.inventory then return end
--     -- 劫持 DropItem
--     if not owner.components.inventory._OriginalDropItem then
--         owner.components.inventory._OriginalDropItem = owner.components.inventory.DropItem
--     end
--     owner.components.inventory.DropItem = function(self, item, wholestack, randomdir, pos, keepoverstacked)
--         -- 检查玩家是否有效且存活
--         if not owner or not owner:IsValid() or owner:HasTag("playerghost")
--             or owner.components.health and (owner.components.health:IsDead() or owner.components.health.currenthealth == 0) or owner._devourer_body_switch_character then
--             return self:_OriginalDropItem(item, wholestack, randomdir, pos, keepoverstacked)
--         end
--         if item and item.prefab == "devourer_body" and item.is_drop then
--             return false -- 阻止掉落
--         end
--         return self:_OriginalDropItem(item, wholestack, randomdir, pos, keepoverstacked)
--     end
--     -- 监听玩家断开连接事件（角色切换时会触发）
--     if not owner._devourer_body_listeners then
--         owner._devourer_body_listeners = {}
--         -- 监听角色切换准备事件
--         owner._devourer_body_listeners.switching = owner:ListenForEvent("ms_playerreroll", function()
--             owner._devourer_body_switch_character = true
--         end)
--     end
-- end

-- local function RefreshSkinCache(owner)
--     if not owner or not owner.userid then return {"default"} end
--     local krampus_sack_skins = PREFAB_SKINS["krampus_sack"] and #PREFAB_SKINS["krampus_sack"] or 0
--     local backpack_skins = PREFAB_SKINS["backpack"] and #PREFAB_SKINS["backpack"] or 0
--     -- 检查或创建玩家专属缓存
--     if PLAYER_SKIN_CACHE[owner.userid] and #PLAYER_SKIN_CACHE[owner.userid] >= (1 + krampus_sack_skins + backpack_skins) then
--         return PLAYER_SKIN_CACHE[owner.userid] -- 如果缓存存在且皮肤数量正确
--     end
--     PLAYER_SKIN_CACHE[owner.userid] = {"default"}
--     for _, skin_type in pairs(PREFAB_SKINS["krampus_sack"] or {}) do
--         if TheInventory:CheckClientOwnership(owner.userid, skin_type) then
--             table.insert(PLAYER_SKIN_CACHE[owner.userid], skin_type)
--         end
--     end
--     for _, skin_type in pairs(PREFAB_SKINS["backpack"] or {}) do
--         if TheInventory:CheckClientOwnership(owner.userid, skin_type) then
--             table.insert(PLAYER_SKIN_CACHE[owner.userid], skin_type)
--         end
--     end
--     return PLAYER_SKIN_CACHE[owner.userid]
-- end
-- -- 装备函数
-- local function onequip(inst, owner)
--      -- 检查是否已经装备（防止五格装备Mod切换其他装备导致的所有装备的onequip都触发导致的重复onequip）
--     if inst._is_equipped then
--         return
--     end
--     inst._is_equipped = true
--     NewDropItem(inst, owner) -- 劫持掉落函数，防止掉落背包
--     -- 获取该玩家专属的皮肤列表
--     local available_skins = RefreshSkinCache(owner)
--     local target_type = available_skins[math.random(#available_skins)]
--     devourer_utils:debug_print("onequip: Selected skin type:", target_type, "for owner:", owner and owner.userid or "nil")
--     -- 应用选中的皮肤
--     if target_type == "default" then
--         -- 初始皮肤：使用 OverrideSymbol
--         owner.AnimState:OverrideSymbol("backpack", "swap_krampus_sack", "backpack")
--         owner.AnimState:OverrideSymbol("swap_body", "swap_krampus_sack", "swap_body")
--     else
--         -- 其他皮肤：使用 OverrideItemSkinSymbol
--         owner.AnimState:OverrideItemSkinSymbol("backpack", target_type, "backpack", inst.GUID, "swap_krampus_sack")
--         owner.AnimState:OverrideItemSkinSymbol("swap_body", target_type, "swap_body", inst.GUID, "swap_krampus_sack")
--         inst.skin_name = target_type
--     end
    
--     -- local skin_build = inst:GetSkinBuild()
--     -- if skin_build ~= nil then
--     --     owner:PushEvent("equipskinneditem", inst:GetSkinName())
--     --     owner.AnimState:OverrideItemSkinSymbol("backpack", skin_build, "backpack", inst.GUID, "swap_devourer_body" )
--     --     owner.AnimState:OverrideItemSkinSymbol("swap_body", skin_build, "swap_body", inst.GUID, "swap_devourer_body" )
--     -- else
--     --     owner.AnimState:OverrideSymbol("backpack", "swap_devourer_body", "backpack")
--     --     owner.AnimState:OverrideSymbol("swap_body", "swap_devourer_body", "swap_body")
--     -- end

--     if inst.is_loaded then
--         inst.components.devourer:EquipUpdate(inst, owner)
--     end
--     inst.components.container:Open(owner)
-- end

-- -- 卸下函数
-- local function onunequip(inst, owner)
--     inst._is_equipped = false
--      if owner.components.inventory ~= nil and owner.components.inventory._OriginalDropItem then
--         owner.components.inventory.DropItem = owner.components.inventory._OriginalDropItem
--     end
--      -- 清理事件监听器
--     if owner._devourer_body_listeners then
--         for _, listener in pairs(owner._devourer_body_listeners) do
--             if listener then
--                 owner:RemoveEventCallback(listener)
--             end
--         end
--         owner._devourer_body_listeners = nil
--     end
--     -- 清理标记
--     owner._devourer_body_switch_character = nil
--     -- owner._is_disconnecting = nil

--     owner.AnimState:ClearOverrideSymbol("swap_body")
--     owner.AnimState:ClearOverrideSymbol("backpack")
    
--     -- local skin_build = inst:GetSkinBuild()
--     -- if skin_build ~= nil then
--     --     owner:PushEvent("unequipskinneditem", inst:GetSkinName())
--     -- end
--     -- owner.AnimState:ClearOverrideSymbol("swap_body")
--     -- owner.AnimState:ClearOverrideSymbol("backpack")

--     if inst.is_loaded then
--         inst.components.devourer:UnEquipUpdate(inst, owner)
--     end
--     inst.components.container:Close(owner)
-- end

-- local function OnOpen(inst, doer)
--     -- 获取正确的音效路径
--     local sound = inst.skin_name and SKIN_SOUND_FX[inst.skin_name] and SKIN_SOUND_FX[inst.skin_name].open_ui
--                 or (inst.components.container.widget and inst.components.container.widget.opensound)
--                 or (inst.components.container:IsSideWidget() and "dontstarve/wilson/backpack_open")
--                 or "dontstarve/HUD/Together_HUD/container_open"
--     -- 播放音效（使用背包自身的SoundEmitter，兼容客户端和服务端）
--     inst.SoundEmitter:PlaySound(sound)
-- end

-- local function OnClose(inst, doer)
--     -- 获取正确的音效路径
--     local sound = inst.skin_name and SKIN_SOUND_FX[inst.skin_name] and SKIN_SOUND_FX[inst.skin_name].close_ui
--                 or (inst.components.container.widget and inst.components.container.widget.closesound)
--                 or (inst.components.container:IsSideWidget() and "dontstarve/wilson/backpack_close")
--                 or "dontstarve/HUD/Together_HUD/container_close"
--     -- 播放音效
--     inst.SoundEmitter:PlaySound(sound)
-- end

-- -- 防偷窃(只能针对火药猴，普通猴子是偷地上背包，如果背包在地上，nosteal是不起作用的，水獭是偷吃的，也无视nosteal)
-- local function ItemGained(inst, data)
--     if data ~= nil and data.item ~= nil then
--         data.item:AddTag("nosteal")
--         -- if data.item.prefab == "wortox_soul" and inst.components.devourer.stats.stacksize and data.item.components.stackable then
--         --     data.item.components.stackable.maxsize = math.huge
--         -- end
--     end
-- end
-- local function ItemLost(inst, data)
--     if data ~= nil and data.prev_item ~= nil then
--         data.prev_item:RemoveTag("nosteal")
--         -- if data.prev_item.prefab == "wortox_soul" and data.item.components.stackable and data.prev_item.components.stackable.maxsize > TUNING.WORTOX_MAX_SOULS then
--         --     data.prev_item.components.stackable.maxsize = TUNING.WORTOX_MAX_SOULS
--         -- end
--     end
-- end
    
-- local function OnSave(inst, data)
--     if not data then
--         data = {}
--     end
--     data.is_create = inst.is_create or false -- 是否是创建时的背包
--     data.is_drop = inst.is_drop or false
    
--     -- local pig = inst:GetPig()
--     -- print("OnSave pig:",pig and pig.GUID or "nil")
--     -- if pig ~= nil then
--     --     data.pig_record = pig:GetSaveRecord() -- 保存牛的完整状态
--     -- end
-- end

-- local function OnLoad(inst, data)
--     if data then
--         inst.is_create = data.is_create or false -- 是否是创建时的背包
--         inst.is_drop = data.is_drop or false
--         -- print("OnLoad data.pig_record:",data.pig_record or "nil")
--         -- if data.pig_record ~= nil then
--         --     local pig = SpawnSaveRecord(data.pig_record) -- 从存档恢复牛
--         --     print("OnLoad data.pig:",pig and pig.GUID or "nil")
--         --     inst.components.devourer.pig = pig
--         -- end
--     end
-- end

-- local function fn()
--     local inst = CreateEntity() -- 创建实体
--     inst.slot_type = EQUIPSLOTS.BODY
--     inst.entity:AddTransform() -- 添加变换组件，一般只需要添加组件就行了
--     inst.entity:AddAnimState() -- 添加动画组件
--     inst.entity:AddNetwork() -- 添加网络组件
--     inst.entity:AddSoundEmitter()
--     -- 设置小地图显示
--     inst.entity:AddMiniMapEntity()
-- 	inst.MiniMapEntity:SetIcon("devourer_pack.tex")
--     inst.MiniMapEntity:SetEnabled(true)

--     MakeInventoryPhysics(inst) -- 设置物品拥有一般物品栏物体的物理特性，这是一个系统封装好的函数，内部已经含有对物理引擎的设置
    
--     local devourer_icon = devourer_configs.mod_icon[TUNING.DEVOURER_ICON]
--     -- 设置背包在地上的样式
--     inst.AnimState:SetBank(devourer_icon)
--     inst.AnimState:SetBuild(devourer_icon)
--     -- inst.AnimState:SetBank("devourer_body")
--     -- inst.AnimState:SetBuild("devourer_body")
--     inst.AnimState:PlayAnimation("idle")
    
--     inst.foleysound = "dontstarve/movement/foley/krampuspack"

--     -- 添加背包的标签
--     inst:AddTag("backpack")
--     -- 添加专属标签，用于动作判断
--     inst:AddTag("devourer_body")
--     -- 防止偷窃，譬如恶液
--     inst:AddTag("nosteal")
--     local swap_data = {bank = "backpack1", anim = "anim"}
--     MakeInventoryFloatable(inst, "med", 0.1, 0.65, nil, nil, swap_data)
--     -- 以下这几句是设置网络状态的
--     inst.entity:SetPristine() 
--     inst:AddComponent("talker")
-- 	inst.baselv = Vector3(2, 7, 1)

--     -- 客户端监听数据变化
--     if not TheWorld.ismastersim then
--         return inst
--     end

--     ---------------------- 通用组件 -------------------------
--     inst:AddComponent("named")
--     inst.components.named:SetName(STRINGS.NAMES.DEVOURER_BODY_NAMES[1])
--     -- 可检查
--     inst:AddComponent("inspectable")
--     inst:AddComponent("inventoryitem")
--     -- 不可放入物品栏
--     -- inst.components.inventoryitem.cangoincontainer = false
--     -- 设置物品栏图片文档。官方内置的物体有默认的图片文档，所以不需要设置这一项，但自己额外添加的物体使用自己的图片文档，就应该设置这一项
--     -- 如果需要引用官方的贴图，要么就是下载官方图片然后自己生成tex和xml文件，然后和引用自己的一样图片一样用下面的方法

--     -- 下面两个都需要设置，尤其是和背包名字不一样的皮肤
--     inst.components.inventoryitem.imagename = devourer_icon -- 设置物品栏图片的名称
--     inst.components.inventoryitem.atlasname = "images/inventoryimages/" .. devourer_icon .. ".xml" -- 设置物品栏图片的文档路径

--     -- inst.components.inventoryitem.atlasname = "images/inventoryimages/devourer_pack.xml"
--     -- -- 要么直接引用官方的图片
--     -- inst.components.inventoryitem.atlas ="images/inventoryimages.xml" -- 引用官方的图片路径
--     -- inst.components.inventoryitem:ChangeImageName("krampus_sack") -- 引用图片的名称，直接物品的代码名称即可
--     -- -- 修改物品栏图片设置以使用官方坎普斯背包的贴图
--     -- inst.components.inventoryitem.atlasname = "images/inventoryimages1.xml"  -- 官方贴图集
--     -- inst.components.inventoryitem.imagename = "krampus_sack"  -- 官方图片名称

        
--     -- inst:AddComponent("migrationpetowner")
--     -- inst.components.migrationpetowner:SetPetFn(function()
--     --     return inst.components.devourer_summon and inst.components.devourer_summon:GetPet()
--     -- end)

--     -- inst:AddComponent("devourer_summon")
--     inst:AddComponent("container")
--     inst:AddComponent("devourer")
--     inst.components.container:WidgetSetup("devourer_body") -- 设置容器的布局
-- 	inst.components.container.onopenfn = OnOpen
-- 	inst.components.container.onclosefn = OnClose

--     -- -- 这里处理猴子和水獭偷地上背包的东西（水獭偷食物这个不好处理，先搁置）
--     -- local _oldRemoveItem = inst.components.container.RemoveItem
--     inst._laststealresTime = 0  -- 记录上次说话时间
--     inst._laststealres = nil
--     -- 监听 onitemstolen 事件（猴子偷窃必触发）
--     inst:ListenForEvent("onitemstolen", function(inst, data)
--         -- 1. 检查是否是猴子/水獭偷窃
--         if data.thief and (data.thief.prefab == "monkey" or data.thief.prefab == "otter") then
--             -- 2. 说话冷却期检查（避免刷屏）
--             local currentTime = GetTime()
--             if currentTime - (inst._laststealresTime or 0) >= 5 then
--                 inst:DoTaskInTime(0.1, function()
--                     inst.components.talker:Say(STRINGS.DP_DEVOURER_HAND.STEAL_RES)
--                     inst._laststealresTime = currentTime
--                 end)
--             end
--             -- -- 3. 立即把物品放回背包(食物会报错，水獭必偷食物，所以必报错)
--             -- if data.item and data.item:IsValid() then
               
--             --         if data.item.replica and data.item.replica.classified then
--             --             inst.components.container:GiveItem(data.item)
--             --         end
--             -- end
--         end
--     end)

--     -- 可装备
--     inst:AddComponent("equippable")
--     inst.components.equippable.equipslot = EQUIPSLOTS.BACK or EQUIPSLOTS.BODY
--     inst.components.equippable:SetOnEquip(onequip) -- 设置装备时的回调函数
--     inst.components.equippable:SetOnUnequip(onunequip) -- 设置卸载时的回调函数

--     inst:ListenForEvent("itemlose", ItemLost)
--     inst:ListenForEvent("itemget", ItemGained)
    
--     -- inst._OnPlayerDesmounted = OnPlayerDesmounted
--     -- inst.OnPlayerDespawned = OnPlayerDespawned

--     inst:AddComponent("leader")

--     -- inst:AddComponent("migrationpetowner")
--     -- inst.components.migrationpetowner:SetPetFn(GetAlivePig)
    
--     inst.OnSave = OnSave
--     inst.OnLoad = OnLoad
--     -- inst.GetPig = GetPig

--     inst:DoTaskInTime(0.03, function()
--         inst.is_drop = true
--         if not inst.is_create and inst.components.devourer and inst.replica.devourer and inst.components.container then
--             inst.components.devourer:SetPackLv()
--             inst.is_create = true -- 标记为已创建
--         end
--     end)

--     inst:DoTaskInTime(1, function()
--         inst.is_loaded = true
--         local owner = inst.components.inventoryitem and inst.components.inventoryitem.owner
--         devourer_utils.debug_print("延迟一秒加载装备事件，owner：", owner ~= nil and "存在携带者" or "不存在携带者")
--         if owner then
--             inst.components.devourer:EquipUpdate(inst, owner)
--         end
--     end)
--     return inst
-- end

-- return Prefab("devourer_body", fn, assets)