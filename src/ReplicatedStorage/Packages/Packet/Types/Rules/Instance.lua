--!strict

return function(registry)
	local context = registry.Context
	local descriptor = ("Instance" :: any) :: Instance

	local function readInstance(): Instance
		return context.ReadInstance()
	end

	local function writeInstance(value: Instance)
		context.WriteInstance(value)
	end

	registry.RegisterType("Instance", descriptor, readInstance, writeInstance)
	registry.RegisterAnyAlias(13, "Instance", descriptor)
end
