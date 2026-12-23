AddPrefabPostInit("treasurechest", function(inst)
    if inst.components.container then
        inst.components.container.onopenfn = function (inst)
            if not inst:HasTag("burnt") then
                inst.AnimState:PlayAnimation("open")
        
                if inst.skin_open_sound then
                    inst.SoundEmitter:PlaySound(inst.skin_open_sound)
                else
                    inst.SoundEmitter:PlaySound("dontstarve/wilson/chest_open")
                end
    
                if inst:HasTag("is_trapchest") then --如果有陷阱箱标签
                    inst:DoTaskInTime(1.2, inst.Remove)
                    local x,y,z = inst.Transform:GetWorldPosition()
                    local randomnumber = math.random(1,3)
    
                    if randomnumber == 1 then   --四个嘴哥
                        local num = 4
                        for k = 1, num do
                            local r = 6
                            local angle = k * 2 * PI / num
                            local trap_monster = SpawnPrefab("nightmarebeak")
                            trap_monster.Transform:SetPosition(r*math.cos(angle)+x, 0, r*math.sin(angle)+z)
                        end 
    
                    elseif randomnumber == 2 then   --树根抽打
                        local num = 8
                        for k = 1, num do
                            for r = 2, 6 do
                                local angle = k * 2 * PI / num
                                local trap_monster = SpawnPrefab("deciduous_root")
                                trap_monster.Transform:SetPosition(r*math.cos(angle)+x, 0, r*math.sin(angle)+z)
                            end
                        end
    
                    elseif randomnumber == 3 then   --8个青蛙
                        local num = 8
                        for k = 1, num do
                            local r = 2
                            local angle = k * 2 * PI / num
                            local trap_monster = SpawnPrefab("frog")
                            trap_monster.Transform:SetPosition(r*math.cos(angle)+x, 0, r*math.sin(angle)+z)
                        end 
                    end 
                end
            end
        end
    end
end)

-- 修改麦斯威尔的犬牙陷阱
AddPrefabPostInit("trap_teeth_maxwell", function(inst)
    if TheWorld.ismastersim then --判断是不是主机
        if inst.components.mine then
            inst.components.mine:SetRadius(1.5)
            inst.components.mine:SetTestTimeFn(function()return 0.75 end)
        end
    end
end)