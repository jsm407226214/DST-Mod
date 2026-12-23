local containers = require("containers")

--------------------------------------------------------------------------
--[[ 容器数据设定 ]]
--------------------------------------------------------------------------
local params = {}
params.devourer_body = {
    widget = {
        slotpos = {},
        animbank = "ui_krampusbag_2x8",
        animbuild = "ui_krampusbag_2x8",
        pos = Vector3(-5, -130, 0),
    },
    issidewidget = true,
    type = "pack",
    openlimit = 1,
}
for y = 0, 8 do
    table.insert(params.devourer_body.widget.slotpos, Vector3(-162, -75 * y + 240, 0))
    table.insert(params.devourer_body.widget.slotpos, Vector3(-162 + 75, -75 * y + 240, 0))
    table.insert(params.devourer_body.widget.slotpos, Vector3(-162 + 150, -75 * y + 240, 0))
end



-- --------------------------------------------------------------------------
-- --[[ 吞噬者手杖的海钓竿容器 ]]
-- --------------------------------------------------------------------------

-- params.devourer_hand =
-- {
--     widget =
--     {
--         slotpos =
--         {
--             Vector3(0,   32 + 4,  0),
--             Vector3(0, -(32 + 4), 0),
--         },
--         slotbg =
--         {
--             { image = "fishing_slot_bobber.tex" },
--             { image = "fishing_slot_lure.tex" },
--         },
--         animbank = "ui_cookpot_1x2",
--         animbuild = "ui_cookpot_1x2",
--         pos = Vector3(0, 60, 0),
--     },
--     acceptsstacks = false,
--     usespecificslotsforitems = true,
--     type = "hand_inv",
--     excludefromcrafting = true,
-- }

-- function params.devourer_hand.itemtestfn(container, item, slot)
-- 	return (slot == nil and (item:HasTag("oceanfishing_bobber") or item:HasTag("oceanfishing_lure")))
-- 		or (slot == 1 and item:HasTag("oceanfishing_bobber"))
-- 		or (slot == 2 and item:HasTag("oceanfishing_lure"))
-- end

--------------------------------------------------------------------------
--[[ 布局注册到容器里面，就是把2x2,3x3什么的布局和对应的key绑定在一起，key不能重复，否则会报错 ]]
--------------------------------------------------------------------------
for k, v in pairs(params) do
    containers.params[k] = v
    --更新容器格子数量的最大值
    containers.MAXITEMSLOTS = math.max(containers.MAXITEMSLOTS, 27)
end


params = nil