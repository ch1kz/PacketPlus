--!strict
--!native

return function(registry)
	local context = registry.context
	local descriptor = ("Vector3F32" :: any) :: Vector3

	local function readVector3F32(): Vector3
		return Vector3.new(context.readF32(), context.readF32(), context.readF32())
	end

	local function writeVector3F32(value: Vector3)
		context.allocate(12)
		context.writeF32(value.X)
		context.writeF32(value.Y)
		context.writeF32(value.Z)
	end

	registry.registerType("Vector3F32", descriptor, readVector3F32, writeVector3F32)
	registry.registerAnyAlias(22, "Vector3", descriptor)
end
