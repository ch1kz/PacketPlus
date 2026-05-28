--!strict

export type TypeRegistry = {
	context: any,
	types: { [string]: any },
	reads: { [any]: () -> any },
	writes: { [any]: (any) -> () },
	anyReads: { [number]: () -> any },
	anyWrites: { [string]: (any) -> () },
	arrayTypeMarker: {},
	mapTypeMarker: {},
	structTypeMarker: {},
	optionalTypeMarker: {},
	orTypeMarker: {},
	enumTypeMarker: {},
	registerType: (name: string, descriptor: any, read: (() -> any)?, write: ((any) -> ())?) -> (),
	registerAny: (typeId: number, valueType: string?, read: () -> any, write: ((any) -> ())?) -> (),
	registerAnyAlias: (typeId: number, valueType: string, descriptor: any) -> (),
}

local registryModule = {}

function registryModule.new(context: any): TypeRegistry
	local registry = {
		context = context,
		types = {},
		reads = {},
		writes = {},
		anyReads = {},
		anyWrites = {},
		arrayTypeMarker = {},
		mapTypeMarker = {},
		structTypeMarker = {},
		optionalTypeMarker = {},
		orTypeMarker = {},
		enumTypeMarker = {},
	} :: any

	local function registerType(name: string, descriptor: any, read: (() -> any)?, write: ((any) -> ())?)
		registry.types[name] = descriptor

		if read ~= nil then
			registry.reads[descriptor] = read
		end

		if write ~= nil then
			registry.writes[descriptor] = write
		end
	end

	local function registerAny(typeId: number, valueType: string?, read: () -> any, write: ((any) -> ())?)
		registry.anyReads[typeId] = read

		if valueType ~= nil and write ~= nil then
			registry.anyWrites[valueType] = write
		end
	end

	local function registerAnyAlias(typeId: number, valueType: string, descriptor: any)
		local read = registry.reads[descriptor]
		local write = registry.writes[descriptor]

		if read == nil or write == nil then
			error("Any alias is missing descriptor codec: " .. tostring(descriptor), 2)
		end

		local function readAlias()
			return read()
		end

		local function writeAlias(value: any)
			context.allocate(1)
			context.writeU8(typeId)
			write(value)
		end

		registerAny(typeId, valueType, readAlias, writeAlias)
	end

	registry.registerType = registerType
	registry.registerAny = registerAny
	registry.registerAnyAlias = registerAnyAlias

	return registry
end

return table.freeze(registryModule)
