--!strict
--!native

return function(registry)
	local context = registry.Context
	local descriptor = ("Vector3F32" :: any) :: Vector3

	local function readVector3F32(): Vector3
		return Vector3.new(context.ReadF32(), context.ReadF32(), context.ReadF32())
	end

	local function writeVector3F32(value: Vector3)
		context.Allocate(12)
		context.WriteF32(value.X)
		context.WriteF32(value.Y)
		context.WriteF32(value.Z)
	end

	registry.RegisterType("Vector3F32", descriptor, readVector3F32, writeVector3F32)
	registry.RegisterAnyAlias(22, "Vector3", descriptor)
end
