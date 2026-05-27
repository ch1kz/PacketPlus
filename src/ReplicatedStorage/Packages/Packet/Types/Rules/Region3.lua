--!strict
--!native

return function(registry)
	local context = registry.Context
	local descriptor = ("Region3" :: any) :: Region3

	local function readRegion3(): Region3
		return Region3.new(
			Vector3.new(context.ReadF32(), context.ReadF32(), context.ReadF32()),
			Vector3.new(context.ReadF32(), context.ReadF32(), context.ReadF32())
		)
	end

	local function writeRegion3(value: Region3)
		local halfSize = value.Size / 2
		local minimum = value.CFrame.Position - halfSize
		local maximum = value.CFrame.Position + halfSize

		context.Allocate(24)
		context.WriteF32(minimum.X)
		context.WriteF32(minimum.Y)
		context.WriteF32(minimum.Z)
		context.WriteF32(maximum.X)
		context.WriteF32(maximum.Y)
		context.WriteF32(maximum.Z)
	end

	registry.RegisterType("Region3", descriptor, readRegion3, writeRegion3)
	registry.RegisterAnyAlias(24, "Region3", descriptor)
end
