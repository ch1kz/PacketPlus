--!strict

return function(registry)
	local context = registry.context
	local descriptor = ("Instance" :: any) :: Instance

	local function readInstance(): Instance
		return context.readInstance()
	end

	local function writeInstance(value: Instance)
		context.writeInstance(value)
	end

	registry.registerType("Instance", descriptor, readInstance, writeInstance)
	registry.registerAnyAlias(13, "Instance", descriptor)
end
