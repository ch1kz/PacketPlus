--!strict
--!native

return function(registry)
	local context = registry.Context
	local descriptor = ("NumberSequence" :: any) :: NumberSequence

	local function readNumberSequence(): NumberSequence
		local length = context.ReadU8()
		local keypoints = table.create(length)

		for _ = 1, length do
			table.insert(keypoints, NumberSequenceKeypoint.new(
				context.ReadU8() / 255,
				context.ReadU8() / 255,
				context.ReadU8() / 255
			))
		end

		return NumberSequence.new(keypoints)
	end

	local function writeNumberSequence(value: NumberSequence)
		local length = #value.Keypoints

		context.Allocate(1 + length * 3)
		context.WriteU8(length)

		for _, keypoint in value.Keypoints do
			context.WriteU8(keypoint.Time * 255 + 0.5)
			context.WriteU8(keypoint.Value * 255 + 0.5)
			context.WriteU8(keypoint.Envelope * 255 + 0.5)
		end
	end

	registry.RegisterType("NumberSequence", descriptor, readNumberSequence, writeNumberSequence)
	registry.RegisterAnyAlias(25, "NumberSequence", descriptor)
end
