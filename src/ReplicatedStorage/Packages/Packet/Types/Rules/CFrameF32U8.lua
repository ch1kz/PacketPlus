--!strict
--!native

local ROTATION_SCALE = 40.58451048843331

return function(registry)
	local context = registry.Context

	local function readCFrameF32U8(): CFrame
		return CFrame.fromEulerAnglesXYZ(
			context.ReadU8() / ROTATION_SCALE,
			context.ReadU8() / ROTATION_SCALE,
			context.ReadU8() / ROTATION_SCALE
		) + Vector3.new(context.ReadF32(), context.ReadF32(), context.ReadF32())
	end

	local function writeCFrameF32U8(value: CFrame)
		local rx, ry, rz = value:ToEulerAnglesXYZ()

		context.Allocate(15)
		context.WriteU8(rx * ROTATION_SCALE + 0.5)
		context.WriteU8(ry * ROTATION_SCALE + 0.5)
		context.WriteU8(rz * ROTATION_SCALE + 0.5)
		context.WriteF32(value.X)
		context.WriteF32(value.Y)
		context.WriteF32(value.Z)
	end

	registry.RegisterType("CFrameF32U8", ("CFrameF32U8" :: any) :: CFrame, readCFrameF32U8, writeCFrameF32U8)
end
