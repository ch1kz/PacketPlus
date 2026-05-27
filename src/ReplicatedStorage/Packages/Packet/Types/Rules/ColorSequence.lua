--!strict
--!native

return function(registry)
	local context = registry.Context
	local descriptor = ("ColorSequence" :: any) :: ColorSequence

	local function readColorSequence(): ColorSequence
		local length = context.ReadU8()
		local keypoints = table.create(length)

		for _ = 1, length do
			table.insert(keypoints, ColorSequenceKeypoint.new(
				context.ReadU8() / 255,
				Color3.fromRGB(context.ReadU8(), context.ReadU8(), context.ReadU8())
			))
		end

		return ColorSequence.new(keypoints)
	end

	local function writeColorSequence(value: ColorSequence)
		local length = #value.Keypoints

		context.Allocate(1 + length * 4)
		context.WriteU8(length)

		for _, keypoint in value.Keypoints do
			context.WriteU8(keypoint.Time * 255 + 0.5)
			context.WriteU8(keypoint.Value.R * 255 + 0.5)
			context.WriteU8(keypoint.Value.G * 255 + 0.5)
			context.WriteU8(keypoint.Value.B * 255 + 0.5)
		end
	end

	registry.RegisterType("ColorSequence", descriptor, readColorSequence, writeColorSequence)
	registry.RegisterAnyAlias(26, "ColorSequence", descriptor)
end
