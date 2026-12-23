local devourer_world_event = Class(function(self, inst)
    self.inst = inst
    self.event_data = {}
    self.inst.devourer_world_event = self
end)

function devourer_world_event:Set(event_key, event_value)
    if event_key then
        self.event_data[event_key] = event_value
    end
end

function devourer_world_event:Get(event_key)
    if event_key then
        if self.event_data[event_key] then
            return self.event_data[event_key]
        else
            return nil
        end
    end
end
------------------------------------------------------------------------------------------------------------------------------
function devourer_world_event:OnSave()
    local data =
    {
        event_data = self.event_data
    }

    return next(data) ~= nil and data or nil
end

function devourer_world_event:OnLoad(data)
    if data.event_data then
        self.event_data = data.event_data
    end
end

return devourer_world_event