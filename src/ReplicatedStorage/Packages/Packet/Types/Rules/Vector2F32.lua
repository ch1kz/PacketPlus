--!strict
--!native

return function(registry)
	local context = registry.context
	local descriptor = ("Vector2F32" :: any) :: Vector2

	local function readVector2F32(): Vector2
		return Vector2.new(context.readF32(), context.readF32())
	end

	local function writeVector2F32(value: Vector2)
		context.allocate(8)
		context.writeF32(value.X)
		context.writeF32(value.Y)
	end

	registry.registerType("Vector2F32", descriptor, readVector2F32, writeVector2F32)
	registry.registerAnyAlias(21, "Vector2", descriptor)
end
