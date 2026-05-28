--!strict
--!native

return function(registry)
	local context = registry.context

	local function readVector3S16(): Vector3
		return Vector3.new(context.readS16(), context.readS16(), context.readS16())
	end

	local function writeVector3S16(value: Vector3)
		context.allocate(6)
		context.writeS16(value.X)
		context.writeS16(value.Y)
		context.writeS16(value.Z)
	end

	registry.registerType("Vector3S16", ("Vector3S16" :: any) :: Vector3, readVector3S16, writeVector3S16)
end
