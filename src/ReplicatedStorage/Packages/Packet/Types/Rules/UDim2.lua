--!strict
--!native

return function(registry)
	local context = registry.context
	local descriptor = ("UDim2" :: any) :: UDim2

	local function readUDim2(): UDim2
		return UDim2.new(
			context.readS16() / 1000,
			context.readS16(),
			context.readS16() / 1000,
			context.readS16()
		)
	end

	local function writeUDim2(value: UDim2)
		context.allocate(8)
		context.writeS16(value.X.Scale * 1000)
		context.writeS16(value.X.Offset)
		context.writeS16(value.Y.Scale * 1000)
		context.writeS16(value.Y.Offset)
	end

	registry.registerType("UDim2", descriptor, readUDim2, writeUDim2)
	registry.registerAnyAlias(19, "UDim2", descriptor)
end
