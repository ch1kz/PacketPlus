--!strict
--!native

local ROTATION_SCALE = 10430.219195527361

return function(registry)
	local context = registry.Context
	local descriptor = ("CFrameF32U16" :: any) :: CFrame

	local function readCFrameF32U16(): CFrame
		return CFrame.fromEulerAnglesXYZ(
			context.ReadU16() / ROTATION_SCALE,
			context.ReadU16() / ROTATION_SCALE,
			context.ReadU16() / ROTATION_SCALE
		) + Vector3.new(context.ReadF32(), context.ReadF32(), context.ReadF32())
	end

	local function writeCFrameF32U16(value: CFrame)
		local rx, ry, rz = value:ToEulerAnglesXYZ()

		context.Allocate(18)
		context.WriteU16(rx * ROTATION_SCALE + 0.5)
		context.WriteU16(ry * ROTATION_SCALE + 0.5)
		context.WriteU16(rz * ROTATION_SCALE + 0.5)
		context.WriteF32(value.X)
		context.WriteF32(value.Y)
		context.WriteF32(value.Z)
	end

	registry.RegisterType("CFrameF32U16", descriptor, readCFrameF32U16, writeCFrameF32U16)
	registry.RegisterAnyAlias(23, "CFrame", descriptor)
end
