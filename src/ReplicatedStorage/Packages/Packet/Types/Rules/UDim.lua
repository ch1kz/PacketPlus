--!strict
--!native

return function(registry)
	local context = registry.context
	local descriptor = ("UDim" :: any) :: UDim

	local function readUDim(): UDim
		return UDim.new(context.readS16() / 1000, context.readS16())
	end

	local function writeUDim(value: UDim)
		context.allocate(4)
		context.writeS16(value.Scale * 1000)
		context.writeS16(value.Offset)
	end

	registry.registerType("UDim", descriptor, readUDim, writeUDim)
	registry.registerAnyAlias(18, "UDim", descriptor)
end
