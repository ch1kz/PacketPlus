--!strict
--!native

return function(registry)
	local context = registry.Context

	local function readVector3S16(): Vector3
		return Vector3.new(context.ReadS16(), context.ReadS16(), context.ReadS16())
	end

	local function writeVector3S16(value: Vector3)
		context.Allocate(6)
		context.WriteS16(value.X)
		context.WriteS16(value.Y)
		context.WriteS16(value.Z)
	end

	registry.RegisterType("Vector3S16", ("Vector3S16" :: any) :: Vector3, readVector3S16, writeVector3S16)
end
