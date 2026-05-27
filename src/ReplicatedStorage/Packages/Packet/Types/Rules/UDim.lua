--!strict
--!native

return function(registry)
	local context = registry.Context
	local descriptor = ("UDim" :: any) :: UDim

	local function readUDim(): UDim
		return UDim.new(context.ReadS16() / 1000, context.ReadS16())
	end

	local function writeUDim(value: UDim)
		context.Allocate(4)
		context.WriteS16(value.Scale * 1000)
		context.WriteS16(value.Offset)
	end

	registry.RegisterType("UDim", descriptor, readUDim, writeUDim)
	registry.RegisterAnyAlias(18, "UDim", descriptor)
end
