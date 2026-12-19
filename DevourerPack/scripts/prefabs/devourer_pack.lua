-- ============================================
-- 吞噬者背包 - 预制件
-- ============================================

local containers = require("containers")
local add_configs = require("configs/add_configs")
local add_utils = require("utils/add_utils")
local queen_torch_aura = require("components/devourer/queen_torch_aura")
local DevourerSwap = require("utils/devourer_swap")

-- ============================================
-- 资源
-- ============================================
local assets = {
    Asset("ANIM", "anim/devourer_pack.zip"),
    Asset("ANIM", "anim/queen_clap_pack.zip"),
    Asset("ANIM", "anim/queen_eat_pack.zip"),
    Asset("ANIM", "anim/elysia_lick_pack.zip"),
    Asset("ANIM", "anim/heart_lick_pack.zip"),
    Asset("ANIM", "anim/backpack.zip"),
    Asset("ANIM", "anim/swap_backpack.zip"),
    Asset("ANIM", "anim/swap_krampus_sack.zip"),
    Asset("ANIM", "anim/swap_piggyback.zip"),
    Asset("ANIM", "anim/piggyback.zip"),
    Asset("ANIM", "anim/swap_icepack.zip"),
    Asset("ANIM", "anim/swap_chefpack.zip"),
    Asset("ANIM", "anim/seedpouch.zip"),
    Asset("ANIM", "anim/tophat_fx.zip"),
    Asset("ANIM", "anim/cane_shadow_fx.zip"),
    Asset("IMAGE", "images/inventoryimages/queen_clap_icon_atlas.tex"),
    Asset("ATLAS", "images/inventoryimages/queen_clap_icon_atlas.xml"),
    Asset("IMAGE", "images/inventoryimages/queen_eat_icon_atlas.tex"),
    Asset("ATLAS", "images/inventoryimages/queen_eat_icon_atlas.xml"),
    Asset("IMAGE", "images/inventoryimages/elysia_lick_icon_atlas.tex"),
    Asset("ATLAS", "images/inventoryimages/elysia_lick_icon_atlas.xml"),
    Asset("IMAGE", "images/inventoryimages/heart_lick_icon_atlas.tex"),
    Asset("ATLAS", "images/inventoryimages/heart_lick_icon_atlas.xml"),
}

-- ============================================
-- 防掉落(强握/强头 + 背包自身保护)
-- ============================================
local function NewDropItem(inst, owner)
    if not owner.components.inventory then return end
    if not owner.components.inventory._OriginalDropItem then
        owner.components.inventory._OriginalDropItem = owner.components.inventory.DropItem
    end
    owner.components.inventory.DropItem = function(self, item, wholestack, randomdir, pos, keepoverstacked)
        if not owner or not owner:IsValid() or owner:HasTag("playerghost")
            or (owner.components.health and (owner.components.health:IsDead() or owner.components.health.currenthealth == 0))
            or owner._devourer_switch_character then
            return self:_OriginalDropItem(item, wholestack, randomdir, pos, keepoverstacked)
        end
        -- 玩家主动丢弃(Shift+右键 / DROP 动作)不受保护
        if owner._devourer_manual_drop then
            return self:_OriginalDropItem(item, wholestack, randomdir, pos, keepoverstacked)
        end
        local dev = inst.components.devourer
        -- 背包自身保护
        if item and item.prefab == "devourer_pack" and item.is_drop and dev.control_switch.StopDrop == 2 then
            inst.components.talker:Say(STRINGS.DP_DevourerPack.DROP.PACK)
            return nil
        end
        -- 投掷武器不受保护
        if item and (item.components.projectile or item.components.oceanthrowable
            or item.components.complexprojectile or item:HasTag("projectile")) then
            return self:_OriginalDropItem(item, wholestack, randomdir, pos, keepoverstacked)
        end
        -- 活体装备不受保护(啜食者、猎犬蝙蝠这类会顶替帽子槽的怪物)：
        -- 官方逻辑靠 DropItem 把它们从身上摘下来(死亡 OnDeath→DropFromOwner、
        -- 顶掉你原来的帽子)，拦下来会让尸体卡在头上、OnUnequip 不触发、
        -- swap_hat 动画残留。只放行“有生命组件的装备”，露西这类普通武器仍受保护。
        if item and item.components.health ~= nil
            and (item:HasTag("monsterhat") or item.components.health:IsDead() or item.components.health.currenthealth <= 0) then
            return self:_OriginalDropItem(item, wholestack, randomdir, pos, keepoverstacked)
        end
        -- 已装备物品保护
        if item and item.components.equippable then
            local slot = item.components.equippable.equipslot
            local equipped = owner.components.inventory:GetEquippedItem(slot)
            if equipped and item:IsValid() and equipped:IsValid() and item.GUID == equipped.GUID then
                if slot == EQUIPSLOTS.HANDS and dev:CheckSuit("stronggrip") and dev.control_switch.StopDrop == 2 then
                    if item.prefab ~= "torch" then
                        inst.components.talker:Say(STRINGS.DP_DevourerPack.DROP.HAND)
                    end
                    return nil
                elseif slot == EQUIPSLOTS.HEAD and dev:CheckSuit("stronghead") and dev.control_switch.StopDrop == 2 then
                    inst.components.talker:Say(STRINGS.DP_DevourerPack.DROP.HEAD)
                    return nil
                end
            end
        end
        return self:_OriginalDropItem(item, wholestack, randomdir, pos, keepoverstacked)
    end
    -- 监听角色切换
    if not owner._devourer_pack_listeners then
        owner._devourer_pack_listeners = {
            switching = owner:ListenForEvent("ms_playerreroll", function()
                owner._devourer_switch_character = true
            end),
        }
    end
end

--[[
    强制移除装备并掉落物品的通用方法
    
    参数:
        inst - 物品实例(被装备的物品)
        owner - 装备者(玩家)
        equip_slot - 装备槽位(如 EQUIPSLOTS.HANDS, EQUIPSLOTS.HEAD, EQUIPSLOTS.BODY)
        message_key - 提示文字的字符串key(可选)
        play_sound - 是否播放音效(可选，默认true)
        play_animation - 是否播放受击动画(可选，默认true)
]]
local function ForceUnequipAndDrop(drop_pack, existing_pack, message_key, play_sound, play_animation)
    -- 获取物品所有者
    local owner = drop_pack.components.inventoryitem and drop_pack.components.inventoryitem.owner
    if not owner or not owner:IsValid() then return end
    play_sound = play_sound ~= nil and play_sound or true
    play_animation = play_animation ~= nil and play_animation or true
    if message_key == nil then
        message_key = STRINGS.DP_DevourerPack.DROP.ToPack
    end

    -- 使用 DoTaskInTime(0) 延迟一帧执行，确保操作完成后再处理
    drop_pack:DoTaskInTime(0, function()
        -- 获取装备槽位
        local equip_slot = drop_pack.components.equippable and drop_pack.components.equippable.equipslot or nil
        
        -- 检查物品是否已装备
        local is_equipped = equip_slot and owner.components.inventory:GetEquippedItem(equip_slot) == drop_pack
        
        if is_equipped then
            -- 已装备：先卸下，再尝试放回背包，最后掉落
            owner.components.inventory:Unequip(equip_slot)
            -- local was_given = owner.components.inventory:GiveItem(inst)
            local was_given = false
            if not was_given then
                if owner.components.inventory._OriginalDropItem then
                    owner.components.inventory:_OriginalDropItem(drop_pack)
                else
                    owner.components.inventory:DropItem(drop_pack)
                end
            end
        else
            -- 未装备(在物品栏中)：直接掉落
            if owner.components.inventory._OriginalDropItem then
                owner.components.inventory:_OriginalDropItem(drop_pack, true, true, owner:GetPosition())
            else
                owner.components.inventory:DropItem(drop_pack, true, true, owner:GetPosition())
            end
        end
        
        -- 显示提示文字
        if message_key ~= nil and owner.components.talker ~= nil then
            existing_pack.components.talker:Say(message_key)
        end
        
        -- 播放音效
        if play_sound then
            owner.SoundEmitter:PlaySound("dontstarve_DLC001/common/HUD_hot_level1")
        end
        
        -- 播放受击动画
        if play_animation and owner.sg ~= nil then
            owner.sg:GoToState("hit")
        end
    end)
end

-- 各皮肤地面动画的显示缩放(素材绘制尺寸不同，用于与官方背包大小对齐)
local SKIN_ANIM_SCALE = {
    heart_lick_pack = 1.6,
    elysia_lick_pack = 1.45,
}

-- ============================================
-- 背上外观：暗影特效 / 走路拖尾
-- ============================================
local TRAIL_FLAGS = { "shadowtrail", "canetrail" }

local function EnsureShadowFx(inst)
    if not TheWorld.ismastersim then return end
    if inst._shadowfx ~= nil and inst._shadowfx:IsValid() then return end
    -- 官方暗影迷雾(黑色)：UI/地面/背上统一用官方原色
    inst._shadowfx = SpawnPrefab("tophat_shadow_fx")
    if inst._shadowfx == nil then
        add_utils.debug_print("[外观] tophat_shadow_fx 生成失败，跳过暗影特效")
        return
    end
    inst._shadowfx.entity:SetParent(inst.entity)
    inst._shadowfx.Transform:SetPosition(0, 0, 0)
end

local function ShadowToGround(inst)
    if not TheWorld.ismastersim or inst._shadowfx == nil or not inst._shadowfx:IsValid() then return end
    inst._shadowfx.Follower:StopFollowing()
    inst._shadowfx.entity:SetParent(inst.entity)
    inst._shadowfx.Transform:SetPosition(0, 0, 0)
end

local function ShadowToOwner(inst, owner)
    EnsureShadowFx(inst)
    if not TheWorld.ismastersim or inst._shadowfx == nil or not inst._shadowfx:IsValid() then return end
    inst._shadowfx.entity:SetParent(owner.entity)
    inst._shadowfx.Follower:FollowSymbol(owner.GUID, "swap_body", 0, 0, 0)
end

local function CaneDoTrail(inst)
    local owner = inst.components.inventoryitem and inst.components.inventoryitem:GetGrandOwner()
    if owner == nil or not owner.entity:IsVisible() then return end
    -- 只在实际移动时留下拖尾
    if owner.sg == nil or not owner.sg:HasStateTag("moving") then return end

    local x, y, z = owner.Transform:GetWorldPosition()
    local theta = -owner.Transform:GetRotation() * DEGREES
    local speed = owner.components.locomotor:GetRunSpeed() * .1
    x = x + speed * math.cos(theta)
    z = z + speed * math.sin(theta)
    local mounted = owner.components.rider ~= nil and owner.components.rider:IsRiding()
    local offset = FindValidPositionByFan(
        math.random() * TWOPI,
        (mounted and 1 or .5) + math.random() * .5,
        4,
        function(o)
            local pt = Vector3(x + o.x, 0, z + o.z)
            return TheWorld.Map:IsPassableAtPoint(pt:Get())
                and not TheWorld.Map:IsPointNearHole(pt)
                and #TheSim:FindEntities(pt.x, 0, pt.z, .7, nil, nil, TRAIL_FLAGS) <= 0
        end
    )
    if offset ~= nil then
        SpawnPrefab("cane_ancient_fx").Transform:SetPosition(x + offset.x, 0, z + offset.z)
    end
end

local function StartTrail(inst)
    if not TheWorld.ismastersim or inst._trailtask ~= nil then return end
    inst._trailtask = inst:DoPeriodicTask(6 * FRAMES, CaneDoTrail, 2 * FRAMES)
end

local function StopTrail(inst)
    if inst._trailtask ~= nil then
        inst._trailtask:Cancel()
        inst._trailtask = nil
    end
end

-- ============================================
-- 装备 / 卸下
-- ============================================
local function onequip(inst, owner)
    if inst._is_equipped then return end
    -- 检查玩家是否已经有其他吞噬者背包(排除当前物品)
    local existing_pack = add_utils.GetDevourerPack(owner, inst)
    if existing_pack then
        -- 强制卸下当前吞噬者背包(如果已装备)或直接掉落(如果在物品栏)
        ForceUnequipAndDrop(inst, existing_pack)
        return
    end
    inst._is_equipped = true
    NewDropItem(inst, owner)

    -- 背上外观：使用已选中的官方背包外观(默认普通背包)
    local entry = DevourerSwap.GetSaved(inst) or { prefab = "backpack" }
    add_utils.debug_print("[DevourerSwap] onequip entry="..tostring(entry.prefab)..":"..tostring(entry.skin).." mode="..tostring(TUNING.DEVOURER_ICON))
    DevourerSwap.SetSaved(inst, entry, owner.userid)
    if TUNING.DEVOURER_ICON == 0 then
        local oks, errs = pcall(DevourerSwap.ApplySelf, inst, entry, owner.userid)
        if not oks then print("[DevourerSwap] onequip ApplySelf error: "..tostring(errs)) end
    end
    local okw, errw = pcall(DevourerSwap.ApplyWorn, inst, owner, entry)
    if not okw then print("[DevourerSwap] onequip ApplyWorn error: "..tostring(errw)) end
    ShadowToOwner(inst, owner)
    StartTrail(inst)

    if inst.is_loaded then
        inst.components.devourer:EquipUpdate(inst, owner)
    end

    -- 重装备时自动恢复猪人召唤
    local dev = inst.components.devourer
    if dev and (dev.control_switch.PigSummon or 1) >= 2
        and not (dev.pig_state.pig and dev.pig_state.pig:IsValid()) then
        dev:Summon()
    end

    -- 新背包先修正布局再打开，避免闪烁 36 格
    if not inst.is_create then
        inst.is_create = true
        dev:SetPackState()
    end

    -- 装备时补一次全量同步(中途加入的客户端不会收到历史增量)
    if TheWorld.ismastersim and dev then
        dev:_SyncUpgradeEffects()
        dev:_SyncModsndEventsShow()
        dev:_SyncControlsToReplica()
    end

    inst.components.container:Open(owner)

    if dev then
        dev:UpdateTorchAura()
    end
end

local function onunequip(inst, owner)
    inst._is_equipped = false
    if owner.components.inventory and owner.components.inventory._OriginalDropItem then
        owner.components.inventory.DropItem = owner.components.inventory._OriginalDropItem
    end
    if owner._devourer_pack_listeners then
        for _, listener in pairs(owner._devourer_pack_listeners) do
            if listener then owner:RemoveEventCallback(listener) end
        end
        owner._devourer_pack_listeners = nil
    end
    owner._devourer_switch_character = nil
    DevourerSwap.ClearWorn(owner)
    StopTrail(inst)
    ShadowToGround(inst)

    if inst.is_loaded then
        inst.components.devourer:UnEquipUpdate(inst, owner)
    end
    inst.components.container:Close(owner)

    if inst.components.devourer then
        inst.components.devourer:UpdateTorchAura()
    end
end

-- ============================================
-- 容器音效
-- ============================================
local function OnOpen(inst, doer)
    local sound = inst.skin_name and SKIN_SOUND_FX[inst.skin_name] and SKIN_SOUND_FX[inst.skin_name].open_ui
        or (inst.components.container.widget and inst.components.container.widget.opensound)
        or (inst.components.container:IsSideWidget() and "dontstarve/wilson/backpack_open")
        or "dontstarve/HUD/Together_HUD/container_open"
    inst.SoundEmitter:PlaySound(sound)
end

local function OnClose(inst, doer)
    local sound = inst.skin_name and SKIN_SOUND_FX[inst.skin_name] and SKIN_SOUND_FX[inst.skin_name].close_ui
        or (inst.components.container.widget and inst.components.container.widget.closesound)
        or (inst.components.container:IsSideWidget() and "dontstarve/wilson/backpack_close")
        or "dontstarve/HUD/Together_HUD/container_close"
    inst.SoundEmitter:PlaySound(sound)
end

-- ============================================
-- 防偷窃(火药猴 nosteal 标记)
-- ============================================
local function ItemGained(inst, data)
    if data and data.item and not data.item:HasTag("nosteal") then
        data.item:AddTag("nosteal")
        data.item._devourer_nosteal = true
    end
    -- 附魔格子：物品放入背包立即刷新当前附魔宝石(避免10秒轮询延迟)
    if inst.components.devourer and inst.components.devourer.RefreshEnchantGem then
        inst.components.devourer:RefreshEnchantGem()
    end
end

local function ItemLost(inst, data)
    if data and data.prev_item and data.prev_item._devourer_nosteal then
        data.prev_item:RemoveTag("nosteal")
    end
    -- 附魔格子：物品移出背包立即刷新(取消附魔)
    if inst.components.devourer and inst.components.devourer.RefreshEnchantGem then
        inst.components.devourer:RefreshEnchantGem()
    end
end

-- ============================================
-- 存档 / 读档(entity 层，早于组件 OnLoad)
-- ============================================
local function OnSave(inst, data)
    if not data then data = {} end
    data.is_create = inst.is_create or false
    data.is_drop = inst.is_drop or false
    if inst.components.devourer then
        data.packlv = inst.components.devourer.packlv
    end
    data.swap_prefab = inst._swap_prefab
    data.swap_skin = inst._swap_skin
    data.swap_userid = inst._swap_userid
end

local function OnLoad(inst, data)
    if not data then return end
    inst.is_create = data.is_create or false
    inst.is_drop = data.is_drop or false
    inst._swap_prefab = data.swap_prefab
    inst._swap_skin = data.swap_skin
    inst._swap_userid = data.swap_userid
    if inst._swap_net ~= nil then
        inst._swap_net:set((inst._swap_prefab or "") .. "|" .. (inst._swap_skin or ""))
    end
    if TUNING.DEVOURER_ICON == 0 then
        -- 皮肤要等库存挂接完成后再应用：OnLoad 这一刻 pack 还没有 owner(物品先加载、
        -- 玩家库存后接上)，ApplySelf 里"在玩家物品栏但没被装备"的守卫永远判不出来，
        -- 于是 ReskinEntity 会按 userid 把皮肤刷到玩家实际装备的那个背包上。
        inst:DoTaskInTime(0.5, function()
            local entry = DevourerSwap.GetSaved(inst) or { prefab = "backpack" }
            local ok, err = pcall(DevourerSwap.ApplySelf, inst, entry, inst._swap_userid)
            if not ok then print("[DevourerSwap] OnLoad ApplySelf(延迟) error: "..tostring(err)) end
        end)
    end

    -- 换皮后跨世界/读档，装备栏那一格会空白：引擎还原了皮肤外观但没重跑皮肤初始化，
    -- inventoryitem.imagename 停在默认值、图标 netvar 是 0，客户端只能读到占位串。
    -- 等读档稳定后按当前皮肤把图标补一次，并逼出一次 imagedirty 让格子重读。
    inst:DoTaskInTime(1, function()
        if not inst:IsValid() then return end
        local entry = DevourerSwap.GetSaved(inst) or { prefab = "backpack" }
        local ok, err = pcall(DevourerSwap.ForceIconRefresh, inst, entry)
        if not ok then print("[DevourerSwap] OnLoad ForceIconRefresh error: "..tostring(err)) end
    end)
    if data.packlv and inst.components.devourer then
        local dev = inst.components.devourer
        if not dev then return end
        -- 兼容旧存档 key 名(x/y → level/extra_rows，注意 Lua 中 0 是真值)
        dev.packlv.level = data.packlv.level or data.packlv.x or 1
        dev.packlv.extra_rows = data.packlv.extra_rows or data.packlv.y or 0
        dev.packlv.fire = data.packlv.fire or 0
        dev.packlv.ice = data.packlv.ice or 0
        dev.packlv.repair = data.packlv.repair or 0
        dev:SetPackState()
    end
end

-- ============================================
-- 预制件工厂
-- ============================================
local function fn()
    local inst = CreateEntity()
    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddNetwork()
    inst.entity:AddSoundEmitter()
    inst.entity:AddMiniMapEntity()
    inst.MiniMapEntity:SetIcon("queen_clap_icon_1.tex")
    inst.MiniMapEntity:SetEnabled(true)

    MakeInventoryPhysics(inst)

    -- 旧存档可能还存着已移除的图标选项，无效时回退到默认
    local icon_id = TUNING.DEVOURER_ICON
    if icon_id ~= 0 and add_configs.mod_icon[icon_id] == nil then
        icon_id = 1
    end
    local icon_follow = (icon_id == 0)

    local devourer_icon, devourer_build, icon_anim
    if icon_follow then
        -- 图标/地面跟随清洁扫把选中的官方外观；读档后再按存档覆盖
        devourer_icon = "backpack"
        inst.AnimState:SetBank("backpack1")
        inst.AnimState:SetBuild("swap_backpack")
        inst.AnimState:PlayAnimation("anim")
    else
        devourer_icon = add_configs.mod_icon[icon_id]
        devourer_build = add_configs.mod_icon_build[icon_id] or devourer_icon
        icon_anim = add_configs.mod_icon_anim[icon_id]
        if icon_anim then
            devourer_icon = icon_anim.frames[1]
        end
        inst.AnimState:SetBank(devourer_build)
        inst.AnimState:SetBuild(devourer_build)
        inst.AnimState:PlayAnimation("idle", true)
        -- 各皮肤地面显示缩放(素材绘制尺寸不同，与官方背包对齐)
        local anim_scale = SKIN_ANIM_SCALE[devourer_build]
        if anim_scale then
            inst.AnimState:SetScale(anim_scale, anim_scale, anim_scale)
        end
    end
    inst.foleysound = "dontstarve/movement/foley/krampuspack"

    inst:AddTag("backpack")
    inst:AddTag("devourer_pack")
    inst:AddTag("nosteal")  -- 火药猴禁止偷窃标记
    inst:AddTag("donotautopick") -- 禁止自动拾取

    MakeInventoryFloatable(inst, "med", 0.1, 0.65, nil, nil, { bank = "backpack1", anim = "anim" })

    -- 外观同步(图标配置 0 时，地面/图标跟随清洁扫把)
    inst._swap_net = net_string(inst.GUID, "devourer_pack.swap", "devourerswapdirty")

    inst.entity:SetPristine()

    local function OnSwapSkinDirty(inst)
        if inst._swap_net == nil then return end
        local raw = inst._swap_net:value()
        add_utils.debug_print("[DevourerSwap] net dirty mode="..tostring(TUNING.DEVOURER_ICON).." raw="..tostring(raw))
        if TUNING.DEVOURER_ICON ~= 0 then return end
        local sep = string.find(raw, "|", 1, true)
        if sep == nil then return end
        local prefab = string.sub(raw, 1, sep - 1)
        local skin = string.sub(raw, sep + 1)
        DevourerSwap.ApplySelfClient(inst, prefab, skin)
    end
    inst:ListenForEvent("devourerswapdirty", OnSwapSkinDirty)

    inst:AddComponent("talker")
    inst.baselv = Vector3(2, 7, 1)

    if not TheWorld.ismastersim then
        -- 首次进世界时 net 值是随实体一起复制过来的，不会触发 dirty 事件，
        -- 所以要在复制完成时补一次，否则皮肤只有热重载能保住
        inst.OnEntityReplicated = function(self)
            OnSwapSkinDirty(self)
        end
        return inst
    end

    -- ---- 基础组件 ----
    inst:AddComponent("named")
    inst.components.named:SetName(STRINGS.NAMES.DEVOURER_PACK_NAMES[1])
    inst:AddComponent("inspectable")

    -- ---- 物品栏 ----
    local inventoryitem = inst:AddComponent("inventoryitem")
    -- inventoryitem.canonlygoinpocket = true -- 这个不起作用，先不删吧
    inventoryitem:SetOnPutInInventoryFn(function(item, owner)
        item.prevcontainer = nil
        item.prevslot = nil

        if inst.components.devourer then
            inst.components.devourer:UpdateTorchAura()
            -- 放进物品栏(不是穿在身上)：风之力悬浮/标签、暗影香炉吸引影怪都要撤掉
            inst.components.devourer:UpdateWindForceTag()
            inst.components.devourer:UpdateShadowLureTag()
        end
        
        -- 不允许放入非玩家容器
        if owner and not owner:HasTag("player") then
            inst:DoTaskInTime(0, function()
                local drop_pos = owner:GetPosition()
                local grand = owner.components.inventoryitem and owner.components.inventoryitem:GetGrandOwner()
                if grand and grand:HasTag("player") then
                    drop_pos = grand:GetPosition()
                end
                if owner.components.container then
                    local removed = owner.components.container:RemoveItem(item)
                    if removed then
                        removed.components.inventoryitem:OnRemoved()
                        removed.Transform:SetPosition(drop_pos:Get())
                        removed.components.inventoryitem:OnDropped(true)
                    end
                elseif owner.components.inventory then
                    local removed = owner.components.inventory:RemoveItem(item)
                    if removed then
                        removed.components.inventoryitem:OnRemoved()
                        removed.Transform:SetPosition(drop_pos:Get())
                        removed.components.inventoryitem:OnDropped(true)
                    end
                end
                inst.components.talker:Say(STRINGS.DP_DevourerPack.DROP.ToPack)
            end)
            return
        end
        
        -- 禁止玩家持有多个吞噬者背包
        if owner and owner:HasTag("player") then
            local existing_pack = add_utils.GetDevourerPack(owner, item)
            if existing_pack then
                inst:DoTaskInTime(0, function()
                    inst.components.talker:Say(STRINGS.DP_DevourerPack.DROP.REPEAT)
                    -- 使用原始的 DropItem 方法，绕过防丢弃保护
                    if owner.components.inventory._OriginalDropItem then
                        owner.components.inventory:_OriginalDropItem(item, true, true, owner:GetPosition())
                    else
                        owner.components.inventory:DropItem(item, true, true, owner:GetPosition())
                    end
                end)
                return
            end
        end
    end)

    inventoryitem:SetOnDroppedFn(function()
        if inst.components.devourer then
            inst.components.devourer:UpdateTorchAura()
            -- 丢到地上(不再穿着)：撤掉风之力悬浮/标签和 shadowlure，避免人还飘着/包还引怪
            inst.components.devourer:UpdateWindForceTag()
            inst.components.devourer:UpdateShadowLureTag()
        end
    end)

    inst.components.inventoryitem.imagename = devourer_icon
    if icon_anim then
        inst.components.inventoryitem.atlasname = icon_anim.atlas
    elseif icon_follow then
        inst.components.inventoryitem.atlasname = GetInventoryItemAtlas(devourer_icon, true)
    else
        inst.components.inventoryitem.atlasname = "images/inventoryimages/" .. devourer_icon .. ".xml"
    end

    -- 帧动画图标：物品栏 ItemTile 监听 imagechange 事件，切换 imagename 即可刷新
    if icon_anim then
        local frame = 1
        inst:DoPeriodicTask(icon_anim.interval or 0.1, function()
            local item = inst.components.inventoryitem
            if item and item.owner then
                frame = frame % #icon_anim.frames + 1
                item:ChangeImageName(icon_anim.frames[frame])
            end
        end)
    end

    -- ---- 容器 + 吞噬者组件 ----
    inst:AddComponent("container")
    inst:AddComponent("devourer")
    inst.components.container:WidgetSetup("devourer_pack")
    inst.components.container.onopenfn = OnOpen
    inst.components.container.onclosefn = OnClose

    
    -- 灵魂罐功能由 devourer 组件按条件管理(devourer.lua 的 EquipUpdate)：
    -- 仅 wortox 且吞过灵魂罐(stats.souljar)才加 souljar 标签。
    -- 这里不能无条件加：souljar 标签会让原版 OpenContainer 判定要求
    -- wortox_souljar_1 天赋，没点天赋的玩家右键背包会被拦("那不是我的灵魂")。
    inst.components.inventoryitem.canonlygoinpocket = true
    inst.components.container:EnableInfiniteStackSize(true) -- 开启无限堆叠，这是为了重启服务器不丢东西，实际有组件管理

    -- 新造的背包没有存档，Devourer:OnLoad 不会执行，上面这个开关就没人收，
    -- 结果一出生就是无限堆叠。等一帧(读档是同步的、早于这里)再按 stats 同步一次：
    -- 读档路径 _loaded 已置位，跳过；空背包由 SyncStackSize 关掉。
    -- 只在容器为空时动手：EnableInfiniteStackSize(false) 会把超量堆叠掉出来，
    -- 有东西就说明可能是某种读档路径，交给 Upgrade 处理，别在这里掉玩家的东西。
    if TheWorld.ismastersim then
        inst:DoTaskInTime(0, function()
            local dev = inst.components.devourer
            local container = inst.components.container
            if inst:IsValid() and dev ~= nil and container ~= nil
                and not dev._loaded and next(container.slots) == nil then
                dev:SyncStackSize()
            end
        end)
    end

    -- 猴子/水獭偷窃提示(冷却 5 秒)
    inst._laststealresTime = 0
    inst:ListenForEvent("onitemstolen", function(inst, data)
        if data.thief and (data.thief.prefab == "monkey" or data.thief.prefab == "otter") then
            local now = GetTime()
            if now - (inst._laststealresTime or 0) >= 5 then
                inst:DoTaskInTime(0.1, function()
                    inst.components.talker:Say(STRINGS.DP_DevourerPack.STEAL_RES)
                end)
                inst._laststealresTime = now
            end
        end
    end)

    -- ---- 可装备 ----
    inst:AddComponent("equippable")
    inst.components.equippable.equipslot = EQUIPSLOTS.BACK or EQUIPSLOTS.BODY
    inst.components.equippable:SetOnEquip(onequip)
    inst.components.equippable:SetOnUnequip(onunequip)

    -- 禁止装备第二个吞噬者背包
    local orig_IsRestricted = inst.components.equippable.IsRestricted
    inst.components.equippable.IsRestricted = function(self, target)
        if orig_IsRestricted(self, target) then return true end
        if target and target:HasTag("player") and target.components.inventory then
            for _, v in pairs(target.components.inventory.itemslots) do
                if v.prefab == inst.prefab and v.GUID ~= inst.GUID then return true end
            end
        end
        return false
    end

    -- ---- 事件 ----
    inst:ListenForEvent("itemlose", ItemLost)
    inst:ListenForEvent("itemget", ItemGained)
    inst:AddComponent("leader")
    inst.OnSave = OnSave
    inst.OnLoad = OnLoad

    -- ---- 延迟初始化 ----
    -- 新背包首次装备时修正布局
    inst:DoTaskInTime(0.03, function()
        inst.is_drop = true
        if not inst.is_create and inst.components.devourer and inst.replica.devourer
            and inst.components.container then
            inst.components.devourer:SetPackState()
            inst.is_create = true
        end
    end)

    -- 1 秒后触发装备更新(等待 owner 绑定)
    inst:DoTaskInTime(1, function()
        inst.is_loaded = true
        -- 必须"真的被装备"才往玩家身上挂效果：包只是放在物品栏里时
        -- inventoryitem.owner 同样是玩家，之前缺这道门禁，读档 1 秒后
        -- 就把整套背包属性挂到了玩家身上(血/反伤/电击/回血/无敌生效、防御不生效)
        local equippable = inst.components.equippable
        if equippable == nil or not equippable:IsEquipped() then
            add_utils.debug_print("[DevourerSwap] 延迟装备更新跳过：背包未被装备")
            return
        end
        local owner = inst.components.inventoryitem and inst.components.inventoryitem.owner
        if owner then
            inst.components.devourer:EquipUpdate(inst, owner)
        end
    end)

    inst:DoTaskInTime(0, function()
        if inst:IsValid() then
            EnsureShadowFx(inst)
        end
    end)

    inst.OnRemoveEntity = function(inst)
        queen_torch_aura.Unregister(inst)
        StopTrail(inst)
        if inst._shadowfx ~= nil and inst._shadowfx:IsValid() then
            inst._shadowfx:Remove()
            inst._shadowfx = nil
        end
    end

    return inst
end

return Prefab("devourer_pack", fn, assets)
