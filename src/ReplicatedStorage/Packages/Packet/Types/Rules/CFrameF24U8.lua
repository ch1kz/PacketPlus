--!strict
--!native

local ROTATION_SCALE = 40.58451048843331

return function(registry)
	local context = registry.Context

	local function readCFrameF24U8(): CFrame
		return CFrame.fromEulerAnglesXYZ(
			context.ReadU8() / ROTATION_SCALE,
			context.ReadU8() / ROTATION_SCALE,
			context.ReadU8() / ROTATION_SCALE
		) + Vector3.new(context.ReadF24(), context.ReadF24(), context.ReadF24())
	end

	local function writeCFrameF24U8(value: CFrame)
		local rx, ry, rz = value:ToEulerAnglesXYZ()

		context.Allocate(12)
		context.WriteU8(rx * ROTATION_SCALE + 0.5)
		context.WriteU8(ry * ROTATION_SCALE + 0.5)
		context.WriteU8(rz * ROTATION_SCALE + 0.5)
		context.WriteF24(value.X)
		context.WriteF24(value.Y)
		context.WriteF24(value.Z)
	end

	registry.RegisterType("CFrameF24U8", ("CFrameF24U8" :: any) :: CFrame, readCFrameF24U8, writeCFrameF24U8)
end
