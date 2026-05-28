--!strict
--!optimize 2

local bufferContext = require(script.BufferContext)
local registryModule = require(script.Registry)

export type Cursor = bufferContext.Cursor

local registry = registryModule.new(bufferContext)
local rulesFolder = script:WaitForChild("Rules")

for _, module in pairs(rulesFolder:GetChildren()) do
	if module:IsA("ModuleScript") then
		require(module)(registry)
	end
end

return table.freeze({
	importCursor = bufferContext.importCursor,
	exportCursor = bufferContext.exportCursor,
	truncate = bufferContext.truncate,
	ended = bufferContext.ended,
	arrayTypeMarker = registry.arrayTypeMarker,
	mapTypeMarker = registry.mapTypeMarker,
	structTypeMarker = registry.structTypeMarker,
	optionalTypeMarker = registry.optionalTypeMarker,
	orTypeMarker = registry.orTypeMarker,
	enumTypeMarker = registry.enumTypeMarker,
	types = registry.types,
	reads = registry.reads,
	writes = registry.writes,
})
