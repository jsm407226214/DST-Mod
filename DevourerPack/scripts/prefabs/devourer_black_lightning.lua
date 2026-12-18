-- 纯视觉黑色落雷：炮塔避雷拦截时在炮塔上方播放“雷劈下来”的效果。
-- 官方 lightning 是白蓝色贴图，这里复制一份并在构造时压成黑色(prefab 构造在服务端/客户端各跑一次，颜色两端都生效)。
local BOLT_TINT = { 0.1, 0.09, 0.12 }

local assets = {
    Asset("ANIM", "anim/lightning.zip"),
}

local function fn()
    local inst = CreateEntity()
    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddNetwork()

    inst.Transform:SetScale(2, 2, 2)
    inst.AnimState:SetBloomEffectHandle("shaders/anim.ksh")
    inst.AnimState:SetLightOverride(1)
    inst.AnimState:SetBank("lightning")
    inst.AnimState:SetBuild("lightning")
    inst.AnimState:PlayAnimation("anim")
    inst.AnimState:SetMultColour(BOLT_TINT[1], BOLT_TINT[2], BOLT_TINT[3], 1)

    inst:AddTag("FX")

    inst.entity:SetPristine()
    if not TheWorld.ismastersim then
        return inst
    end

    inst.entity:SetCanSleep(false)
    inst.persists = false
    inst:DoTaskInTime(0.5, inst.Remove)
    return inst
end

return Prefab("devourer_black_lightning", fn, assets)
