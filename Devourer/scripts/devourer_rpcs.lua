
--吞噬者手杖功能切换
--注意：mod RPC 不能直接传实体（会触发 Invalid RPC data type），
--客户端只传工具名，服务端按玩家当前装备的手杖来执行切换
AddModRPCHandler("Devourer_RPC", "HandToolSwitch",
	function(player, name)
		if not (player and player:IsValid()) then return end
		local inv = player.components.inventory
		local hand = inv and inv:GetEquippedItem(EQUIPSLOTS.HANDS)
		if hand and hand.components.devourerhand and hand.components.devourerhand.SwitchTool then
			hand.components.devourerhand:SwitchTool(name)
		end
	end
)