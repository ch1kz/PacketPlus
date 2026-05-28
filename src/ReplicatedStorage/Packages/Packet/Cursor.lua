--!strict

local types = require(script.Parent.Types)

local defaultBufferBytes = 128

local cursor = {}

function cursor.new(sourceBuffer: buffer?, sourceInstances: { Instance }?, sourceAnyValues: { any }?): types.Cursor
	return {
		buffer = sourceBuffer or buffer.create(defaultBufferBytes),
		bufferLength = if sourceBuffer then buffer.len(sourceBuffer) else defaultBufferBytes,
		bufferOffset = 0,
		instances = sourceInstances or {},
		instancesOffset = 0,
		anyValues = sourceAnyValues or {},
		anyValuesOffset = 0,
	}
end

return table.freeze(cursor)
