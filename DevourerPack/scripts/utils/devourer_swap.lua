-- 吞噬者背包的背上外观 / 外观轮换
local Swap = {}

local add_utils = require("utils/add_utils")

add_utils.debug_print("[DevourerSwap] v2 (ReskinEntity) loaded")

local function Log(fmt, ...)
    local ok, msg = pcall(string.format, fmt, ...)
    add_utils.debug_print("[DevourerSwap] " .. (ok and msg or tostring(fmt)))
end

-- 官方背包类型：基础 swap build、地面 bank、图标名、需要覆盖的符号
Swap.TYPES = {
    backpack     = { base = "swap_backpack",     icon = "backpack",     bank = "backpack1", anim = "anim", symbols = { "swap_body" } },
    krampus_sack = { base = "swap_krampus_sack", icon = "krampus_sack", bank = "backpack1", anim = "anim", symbols = { "backpack", "swap_body" } },
    piggyback    = { base = "swap_piggyback",    icon = "piggyback",    bank = "piggyback", anim = "anim", symbols = { "swap_body" } },
    icepack      = { base = "swap_icepack",      icon = "icepack",      bank = "backpack1", anim = "anim", symbols = { "backpack", "swap_body" } },
    spicepack    = { base = "swap_chefpack",     icon = "spicepack",    bank = "backpack1", anim = "anim", symbols = { "backpack", "swap_body" } },
    seedpouch    = { base = "seedpouch",         icon = "seedpouch",    bank = "seedpouch", anim = "anim", symbols = { "backpack", "swap_body" } },
}

Swap.FALLBACK_ORDER = { "krampus_sack", "piggyback", "icepack", "spicepack", "seedpouch" }

local function IsDevoured(dev, prefab)
    return dev ~= nil and dev.upgrade_effects ~= nil
        and dev.upgrade_effects[prefab] ~= nil and dev.upgrade_effects[prefab].enab == true
end

-- 皮肤可能带 build_name_override(例如复用别的 build)
local function GetSkinBuildName(skin)
    if skin == nil then return nil end
    local ok, build = pcall(GetBuildForItem, skin)
    if ok and type(build) == "string" and build ~= "" then
        return build
    end
    return skin
end

local function AddType(list, prefab, userid)
    if not Swap.TYPES[prefab] then return end
    table.insert(list, { prefab = prefab, skin = nil })
    local skins = PREFAB_SKINS[prefab] or {}
    local owned = 0
    for _, skin in ipairs(skins) do
        local has = TheInventory:CheckClientOwnership(userid, skin)
        if has then
            owned = owned + 1
            table.insert(list, { prefab = prefab, skin = skin })
        end
        Log("  skin %s owned=%s build=%s", skin, tostring(has), tostring(GetSkinBuildName(skin)))
    end
    Log("type %s: %d skins, %d owned", prefab, #skins, owned)
end

-- 可切换外观：普通背包始终可用；其余类型需吞噬过；皮肤需玩家拥有
function Swap.BuildPool(dev, userid)
    local pool = {}
    Log("BuildPool userid=%s order=%s", tostring(userid),
        table.concat(dev and dev.devour_order or {}, ","))
    AddType(pool, "backpack", userid)

    local seen = { backpack = true }
    for _, prefab in ipairs(dev and dev.devour_order or {}) do
        if not seen[prefab] and Swap.TYPES[prefab] and IsDevoured(dev, prefab) then
            seen[prefab] = true
            AddType(pool, prefab, userid)
        end
    end
    for _, prefab in ipairs(Swap.FALLBACK_ORDER) do
        if not seen[prefab] and IsDevoured(dev, prefab) then
            Log("type %s: devoured (fallback order)", prefab)
            seen[prefab] = true
            AddType(pool, prefab, userid)
        end
    end
    local names = {}
    for _, e in ipairs(pool) do
        table.insert(names, e.prefab .. (e.skin and (":" .. e.skin) or ":default"))
    end
    Log("pool = %s", table.concat(names, ", "))
    return pool
end

function Swap.EntryEquals(inst, entry)
    return entry ~= nil
        and inst._swap_prefab == entry.prefab
        and inst._swap_skin == entry.skin
end

function Swap.GetSaved(inst)
    if inst._swap_prefab == nil then return nil end
    return { prefab = inst._swap_prefab, skin = inst._swap_skin or nil }
end

function Swap.SetSaved(inst, entry, userid)
    inst._swap_prefab = entry and entry.prefab or nil
    inst._swap_skin = entry and entry.skin or nil
    inst.skin_name = entry and entry.skin or nil
    if userid ~= nil then inst._swap_userid = userid end
    Log("SetSaved prefab=%s skin=%s net=%s userid=%s", tostring(inst._swap_prefab), tostring(inst._swap_skin),
        tostring(inst._swap_net ~= nil), tostring(inst._swap_userid))
    if TheWorld.ismastersim and inst._swap_net ~= nil then
        inst._swap_net:set((inst._swap_prefab or "") .. "|" .. (inst._swap_skin or ""))
    end
end

function Swap.GetDef(entry)
    return entry and Swap.TYPES[entry.prefab] or Swap.TYPES.backpack
end

-- ============================================
-- 图标刷新(只处理"换皮后跨世界，装备栏那一格空白")
-- ============================================
-- 正常情况下图标是官方机制在管：TheSim:ReskinEntity 应用皮肤时会走
-- prefabskin.basic_init_fn，里面 inventoryitem:ChangeImageName(皮肤名)，
-- imagename 的 setter 再把 classified.image 这个 net_hash 同步给客户端。
--
-- 但读档/跨世界时皮肤是引擎直接还原到实体上的(背上外观本来就对)，不一定重跑
-- 上面的初始化函数，imagename 可能还停在 prefab 的默认值；客户端重建 HUD 时
-- classified.image 就是 0，ItemTile 读到占位串(FROMNUM)，那一格空白，
-- 又没有后续 imagedirty，只能重新装备一次才恢复。
-- 这里在读档稳定后按官方约定把图标名补一次，并逼出一次 imagedirty。
local function IconExists(name)
    local tex = name .. ".tex"
    local atlas = GetInventoryItemAtlas(tex, true)
    return atlas ~= nil and TheSim:AtlasContains(atlas, tex)
end

-- 官方 basic_init_fn 的约定：图标名就是皮肤名，容器打开时用 xxx_open 变体
local function ResolveSkinIcon(inst, skin)
    if not IconExists(skin) then
        return nil
    end
    local container = inst.components.container
    if container ~= nil and container:IsOpen() and IconExists(skin .. "_open") then
        return skin .. "_open"
    end
    return skin
end

-- entry 用来取当前皮肤；不传时只重推现有图标名
function Swap.ForceIconRefresh(inst, entry)
    if not TheWorld.ismastersim then return end
    local item = inst.components.inventoryitem
    if item == nil then return end

    local image = item.imagename
    if TUNING.DEVOURER_ICON == 0 then
        local skin = entry and entry.skin or nil
        if skin ~= nil and skin ~= "" then
            image = ResolveSkinIcon(inst, skin) or image
        end
    end
    if image == nil or image == "" then
        return
    end

    -- 同值写 net_hash 不会 dirty：先清空、下一帧再写回，逼服务端推一次 imagedirty
    item:ChangeImageName("")
    inst:DoTaskInTime(0, function()
        if not inst:IsValid() then return end
        local item2 = inst.components.inventoryitem
        if item2 ~= nil then
            item2:ChangeImageName(image)
        end
    end)
end

-- 客户端自己设 bank/build：引擎不会把 mod 实体的皮肤同步过来，
-- 热重载看着正常是因为上一次进程设过的 build 还在实体上；整个游戏重启后实体是新建的，
-- 只剩 prefab 里的默认 build，就变回原皮了。拿不到皮肤 build 时退回默认底图，别留空白。
function Swap.ApplySelfClient(inst, prefab, skin)
    local def = Swap.TYPES[prefab]
    if def == nil then
        return false
    end

    inst.AnimState:SetBank(def.bank)
    inst.AnimState:SetBuild(skin ~= nil and skin ~= "" and GetSkinBuildName(skin) or def.base)
    inst.AnimState:PlayAnimation(def.anim)

    -- 图标兜底刷新：跨世界/读档时装备栏那一格可能是在 inventoryitem 的
    -- image/atlas netvar 同步完成之前建的，读到占位串后图标空白且不会自己恢复。
    -- 这里在本客户端补一次 imagechange(ItemTile 监听的就是这个事件)，让它重读一次；
    -- 纯本地事件，不改任何同步值，晚 1 秒是等 netvar 同步稳定。
    if inst.replica.inventoryitem ~= nil then
        inst:DoTaskInTime(1, function()
            if inst:IsValid() then
                inst:PushEvent("imagechange")
            end
        end)
    end
    return true
end

-- 背上外观
function Swap.ClearWorn(owner)
    if owner == nil then return end
    owner.AnimState:ClearOverrideSymbol("swap_body")
    owner.AnimState:ClearOverrideSymbol("backpack")
end

function Swap.ApplyWorn(inst, owner, entry)
    if owner == nil then
        Log("ApplyWorn skipped: owner=nil")
        return
    end
    local def = Swap.GetDef(entry)
    local skin = entry and entry.skin or nil
    local build = GetSkinBuildName(skin)
    Log("ApplyWorn prefab=%s skin=%s build=%s base=%s master=%s",
        tostring(entry and entry.prefab), tostring(skin), tostring(build), def.base,
        tostring(TheWorld.ismastersim))
    if skin ~= nil then
        local ok, err = pcall(function() TheSim:LoadPrefabs({ skin }) end)
        if not ok then Log("LoadPrefabs(%s) failed: %s", skin, tostring(err)) end
    end
    Swap.ClearWorn(owner)
    if skin ~= nil then
        for _, sym in ipairs(def.symbols) do
            Log("  OverrideItemSkinSymbol %s <- %s (%s via %s)", sym, tostring(build), sym, def.base)
            owner.AnimState:OverrideItemSkinSymbol(sym, build, sym, inst.GUID, def.base)
        end
    else
        for _, sym in ipairs(def.symbols) do
            Log("  OverrideSymbol %s <- %s", sym, def.base)
            owner.AnimState:OverrideSymbol(sym, def.base, sym)
        end
    end
end

-- 图标 / 地面外观跟随外观(图标配置 = 0 时)
-- 官方皮肤动画是 .dyn 动态资源，必须用引擎的 ReskinEntity 加载并同步
function Swap.ApplySelf(inst, entry, userid)
    local def = Swap.GetDef(entry)
    local skin = entry and entry.skin or nil
    Log("ApplySelf prefab=%s skin=%s bank=%s base=%s master=%s userid=%s",
        tostring(entry and entry.prefab), tostring(skin), def.bank, def.base,
        tostring(TheWorld.ismastersim), tostring(userid or inst._swap_userid))

    if not TheWorld.ismastersim then
        Log("  client: skip ReskinEntity (engine syncs it)")
        return
    end

    userid = userid or inst._swap_userid
    inst.AnimState:SetBank(def.bank)
    if skin ~= nil then
        -- 换包 bug：这个 pack 在玩家物品栏里但没被装备时，ReskinEntity(…, userid) 会按
        -- (prefab, skin, userid) 走账号皮肤通道，把同一款皮肤刷到玩家实际装备的那个背包上。
        -- 这种状态下只设自己的 build(和客户端 ApplySelfClient 同样的做法)，不碰皮肤通道。
        local ii = inst.components.inventoryitem
        local owner = ii ~= nil and ii:GetGrandOwner() or nil
        local equipped = inst.components.equippable ~= nil and inst.components.equippable:IsEquipped()
        if owner ~= nil and owner:HasTag("player") and not equipped then
            Log("  skip ReskinEntity: 在玩家物品栏但未装备，只设自身 build=%s", tostring(GetSkinBuildName(skin)))
            inst.AnimState:SetBuild(GetSkinBuildName(skin))
        else
            local ok, err = pcall(function()
                TheSim:ReskinEntity(inst.GUID, inst.skinname, skin, nil, userid)
            end)
            if not ok then Log("ReskinEntity error: %s", tostring(err)) end
        end
        inst.AnimState:PlayAnimation(def.anim)
    else
        inst.AnimState:SetBuild(def.base)
        inst.AnimState:PlayAnimation(def.anim)
        local item = inst.components.inventoryitem
        if item ~= nil then
            local atlas = GetInventoryItemAtlas(def.icon, true)
            Log("  default icon image=%s atlas=%s", def.icon, tostring(atlas))
            if atlas ~= nil then item.atlasname = atlas end
            item:ChangeImageName(def.icon)
        end
    end

    local ok, current = pcall(function() return inst.AnimState:GetBuild() end)
    Log("  ReskinEntity done: visible=%s build=%s", tostring(inst.entity:IsVisible()),
        ok and tostring(current) or "n/a")
end

return Swap
