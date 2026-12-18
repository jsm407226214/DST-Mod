-- 清洁扫把：吞噬者背包的外观光环
local DevourerSwap = require("utils/devourer_swap")
local add_utils = require("utils/add_utils")

local function Log(fmt, ...)
    local ok, msg = pcall(string.format, fmt, ...)
    add_utils.debug_print("[DevourerSwap] " .. (ok and msg or tostring(fmt)))
end

local function GetOwnerUserid(target, caster)
    if caster ~= nil and caster.userid ~= nil then
        return caster.userid
    end
    local owner = target.components.inventoryitem ~= nil
        and target.components.inventoryitem:GetGrandOwner() or nil
    return owner ~= nil and owner.userid or nil
end

local function GetDisplayName(entry)
    if entry.skin ~= nil then
        return STRINGS.SKIN_NAMES[entry.skin] or entry.skin
    end
    return STRINGS.NAMES[string.upper(entry.prefab)] or entry.prefab
end

local function CycleAppearance(target, caster)
    local dev = target.components.devourer
    if dev == nil then
        Log("Cycle: no devourer component")
        return false
    end

    local userid = GetOwnerUserid(target, caster)
    Log("Cycle: target=%s userid=%s mode=%s", tostring(target.prefab), tostring(userid),
        tostring(TUNING.DEVOURER_ICON))
    if userid == nil then
        Log("Cycle: userid nil")
        return false
    end

    local pool = DevourerSwap.BuildPool(dev, userid)
    if #pool == 0 then
        Log("Cycle: empty pool")
        return false
    end

    local index = 0
    for i, entry in ipairs(pool) do
        if DevourerSwap.EntryEquals(target, entry) then
            index = i
            break
        end
    end
    local next_entry = pool[(index % #pool) + 1]
    Log("Cycle: index=%d/%d -> %s%s", index, #pool, next_entry.prefab,
        next_entry.skin and (":" .. next_entry.skin) or ":default")

    DevourerSwap.SetSaved(target, next_entry, userid)
    if TUNING.DEVOURER_ICON == 0 then
        local ok, err = pcall(DevourerSwap.ApplySelf, target, next_entry, userid)
        if not ok then Log("ApplySelf error: %s", tostring(err)) end
    end
    local owner = target.components.inventoryitem ~= nil
        and target.components.inventoryitem:GetGrandOwner() or nil
    if owner ~= nil and target.components.equippable ~= nil and target.components.equippable:IsEquipped() then
        local ok, err = pcall(DevourerSwap.ApplyWorn, target, owner, next_entry)
        if not ok then Log("ApplyWorn error: %s", tostring(err)) end
    else
        Log("Cycle: not equipped (owner=%s), skip worn", tostring(owner ~= nil))
    end
    if target.components.talker ~= nil then
        target.components.talker:Say(string.format(
            STRINGS.DP_DevourerPack.SWAP_SKIN_SAY or "%s", GetDisplayName(next_entry)))
    end
    return true
end

AddPrefabPostInit("reskin_tool", function(inst)
    if not TheWorld.ismastersim then return end
    local spellcaster = inst.components.spellcaster
    if spellcaster == nil then
        Log("reskin_tool: no spellcaster")
        return
    end

    local old_spell = spellcaster.spell
    spellcaster:SetSpellFn(function(tool, target, pos, caster)
        Log("spell: target=%s tag=%s", tostring(target and target.prefab),
            tostring(target and target:HasTag("devourer_pack")))
        if target ~= nil and target:HasTag("devourer_pack") and target.components.devourer ~= nil then
            if CycleAppearance(target, caster) then
                return true
            end
        end
        return old_spell ~= nil and old_spell(tool, target, pos, caster) or nil
    end)

    local old_can_cast = spellcaster.can_cast_fn
    spellcaster:SetCanCastFn(function(doer, target, pos, tool)
        if target ~= nil and target:HasTag("devourer_pack") then
            Log("can_cast: devourer_pack -> true")
            return true
        end
        local ok, result = true, nil
        if old_can_cast ~= nil then
            ok, result = pcall(old_can_cast, doer, target, pos, tool)
        end
        return ok and result or true
    end)
end)
