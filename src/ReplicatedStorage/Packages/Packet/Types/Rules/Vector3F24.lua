--!strict
--!native

return function(registry)
	local context = registry.Context

	local function readVector3F24(): Vector3
		return Vector3.new(context.ReadF24(), context.ReadF24(), context.ReadF24())
	end

	local function writeVector3F24(value: Vector3)
		context.Allocate(9)
		context.WriteF24(value.X)
		context.WriteF24(value.Y)
		context.WriteF24(value.Z)
	end

	registry.RegisterType("Vector3F24", ("Vector3F24" :: any) :: Vector3, readVector3F24, writeVector3F24)
end
