-- ============================================
-- 风之力悬浮滑行：跑动时把玩家动画换成官方「附魔的女巫扫帚」的悬浮跑动动画
-- (run_witchbroom_loop：腿蜷起不摆动，官方美术)，不动坐标/物理。
--
-- 为什么不直接进官方 run_flyingbroom 状态：那个状态在 ConfigureRunState 里会重新检查
-- inventory:EquipHasTag("flyingbroom")，我们没拿扫帚，会被立刻踢回普通 run；
-- 而且它还会关道路加速、退出时移除 notraptrigger。只在 run 状态里换动画更干净。
--
-- 服务端和客户端都打(服务端决定其他人看到的动画，客户端决定自己预测的动画)。
-- ============================================
local GLIDE_ANIM = "run_witchbroom_loop"
local RUN_ANIM = "run"

local function ApplyGlideAnim(inst)
    if inst.AnimState == nil then
        return
    end
    if inst:HasTag("dp_wind_hover") then
        if not inst.AnimState:IsCurrentAnimation(GLIDE_ANIM) then
            inst.AnimState:PlayAnimation(GLIDE_ANIM, true)
            inst.sg:SetTimeout(inst.AnimState:GetCurrentAnimationLength())
        end
    elseif inst.AnimState:IsCurrentAnimation(GLIDE_ANIM) then
        -- 风之力关了/卸包了：立刻换回普通跑步动画
        inst.AnimState:PlayAnimation(RUN_ANIM, true)
        inst.sg:SetTimeout(inst.AnimState:GetCurrentAnimationLength())
    end
end

local function PatchSG(sg)
    local st = sg ~= nil and sg.states ~= nil and sg.states["run"] or nil
    if st == nil then
        return
    end
    if st.onenter ~= nil then
        local old_onenter = st.onenter
        st.onenter = function(inst, ...)
            old_onenter(inst, ...)
            ApplyGlideAnim(inst)
        end
    end
    if st.onupdate ~= nil then
        local old_onupdate = st.onupdate
        st.onupdate = function(inst, ...)
            old_onupdate(inst, ...)
            ApplyGlideAnim(inst)
        end
    end
    if st.ontimeout ~= nil then
        local old_ontimeout = st.ontimeout
        st.ontimeout = function(inst, ...)
            old_ontimeout(inst, ...)
            ApplyGlideAnim(inst)
        end
    end
end

AddStategraphPostInit("wilson", PatchSG)
AddStategraphPostInit("wilson_client", PatchSG)
