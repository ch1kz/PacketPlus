--!strict
--!native

return function(registry)
	local context = registry.Context
	local descriptor = ("UDim2" :: any) :: UDim2

	local function readUDim2(): UDim2
		return UDim2.new(
			context.ReadS16() / 1000,
			context.ReadS16(),
			context.ReadS16() / 1000,
			context.ReadS16()
		)
	end

	local function writeUDim2(value: UDim2)
		context.Allocate(8)
		context.WriteS16(value.X.Scale * 1000)
		context.WriteS16(value.X.Offset)
		context.WriteS16(value.Y.Scale * 1000)
		context.WriteS16(value.Y.Offset)
	end

	registry.RegisterType("UDim2", descriptor, readUDim2, writeUDim2)
	registry.RegisterAnyAlias(19, "UDim2", descriptor)
end
