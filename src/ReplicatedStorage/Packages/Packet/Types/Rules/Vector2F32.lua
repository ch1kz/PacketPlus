--!strict
--!native

return function(registry)
	local context = registry.Context
	local descriptor = ("Vector2F32" :: any) :: Vector2

	local function readVector2F32(): Vector2
		return Vector2.new(context.ReadF32(), context.ReadF32())
	end

	local function writeVector2F32(value: Vector2)
		context.Allocate(8)
		context.WriteF32(value.X)
		context.WriteF32(value.Y)
	end

	registry.RegisterType("Vector2F32", descriptor, readVector2F32, writeVector2F32)
	registry.RegisterAnyAlias(21, "Vector2", descriptor)
end
