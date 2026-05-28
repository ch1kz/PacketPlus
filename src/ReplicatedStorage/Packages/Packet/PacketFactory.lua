--!strict

local packetModule = require(script.Parent.Packet)
local packetRegistry = require(script.Parent.PacketRegistry)
local parameterBuilder = require(script.Parent.ParameterBuilder)
local runtime = require(script.Parent.Runtime)
local signal = require(script.Parent.Signal)
local types = require(script.Parent.Types)

export type PacketConfig = {
	name: string,
	raw: boolean?,
	unreliable: boolean?,
	rateLimit: number?,
	debug: boolean?,
	arguments: any?,
	response: any?,
}

local packetFactory = {}

local descriptorMarkers = {
	types.arrayTypeMarker,
	types.mapTypeMarker,
	types.structTypeMarker,
	types.optionalTypeMarker,
	types.orTypeMarker,
	types.enumTypeMarker,
}

local allowedConfigKeys = {
	name = true,
	raw = true,
	unreliable = true,
	rateLimit = true,
	debug = true,
	arguments = true,
	response = true,
}

local function create<A..., B...>(
	name: string,
	isRaw: boolean,
	isUnreliable: boolean,
	rateLimit: number?,
	debug: boolean,
	parameters: { any }
): packetModule.Packet<A..., B...>
	local packet = packetRegistry.get(name) :: packetModule.Packet<A..., B...>?

	if packet ~= nil then
		if packet.isRaw ~= isRaw or packet.isUnreliable ~= isUnreliable or packet.rateLimit ~= rateLimit then
			error("Packet '" .. name .. "' was already created with a different serialization mode", 3)
		end

		if debug then
			packet.debug = true
		end

		return packet
	end

	packet = packetModule.new(name)
	packet.isRaw = isRaw
	packet.isUnreliable = isUnreliable
	packet.rateLimit = rateLimit
	packet.debug = debug

	if packet.isRaw and parameters.n > 0 then
		error("Raw packets do not accept serialized parameters", 3)
	end

	local attributesRemote = runtime.getAttributesRemote(packet.isRaw, packet.isUnreliable)

	if runtime.isServer() then
		packetRegistry.assignServerId(name, packet, attributesRemote)
		packet.onServerEvent = signal() :: signal.Signal<(Player, A...)>
	else
		local packetId = attributesRemote:GetAttribute(name)
		packetRegistry.replacePacketId(packet, if type(packetId) == "number" then packetId else nil)
		packet.onClientEvent = signal() :: signal.Signal<A...>
	end

	if packet.isRaw then
		packet.reads = {}
		packet.writes = {}
	else
		packet.reads, packet.writes = parameterBuilder.parametersToFunctions(parameters)
	end

	packetRegistry.set(packet.name, packet)

	return packet
end

local function packDescriptorList(value: any): { any }
	if value == nil then
		return table.pack()
	end

	if type(value) == "table" then
		for _, marker in descriptorMarkers do
			if rawget(value, marker) == true then
				return table.pack(value)
			end
		end

		local packedLength = rawget(value, "n")

		if type(packedLength) == "number" then
			local packed = table.create(packedLength)

			for index = 1, packedLength do
				packed[index] = value[index]
			end

			packed.n = packedLength
			return packed
		end

		local arrayLength = #value

		if arrayLength > 0 then
			local packed = table.create(arrayLength)

			for index = 1, arrayLength do
				packed[index] = value[index]
			end

			packed.n = arrayLength
			return packed
		end
	end

	return table.pack(value)
end

local function packResponseDescriptorList(value: any): { any }?
	if value == nil then
		return nil
	end

	if value == true then
		return table.pack()
	end

	return packDescriptorList(value)
end

local function validateConfig(config: PacketConfig)
	for key in (config :: any) do
		if key == "arg" or key == "args" then
			error("Packet config uses 'arguments' now; replace '" .. key .. "' with 'arguments'", 3)
		end

		if allowedConfigKeys[key] ~= true then
			error("Unknown packet config field '" .. tostring(key) .. "'", 3)
		end
	end
end

local function readConfig(config: PacketConfig): (string, boolean, boolean, number?, boolean, { any }, { any }?)
	validateConfig(config)

	if type(config.name) ~= "string" then
		error("Packet config requires a string name", 3)
	end

	local raw = config.raw == true
	local unreliable = config.unreliable == true
	local rateLimit = config.rateLimit
	local debug = config.debug == true

	if rateLimit ~= nil then
		if type(rateLimit) ~= "number" or rateLimit <= 0 or rateLimit ~= rateLimit then
			error("Packet config rateLimit must be a positive number", 3)
		end

		rateLimit = math.floor(rateLimit)
	end

	local parameters = packDescriptorList(config.arguments)
	local responseParameters = packResponseDescriptorList(config.response)

	if raw and responseParameters ~= nil and responseParameters.n > 0 then
		error("Raw packet response cannot define serialized parameters", 3)
	end

	return config.name, raw, unreliable, rateLimit, debug, parameters, responseParameters
end

function packetFactory.constructor<A..., B...>(_: any, config: PacketConfig, ...: any): packetModule.Packet<A..., B...>
	if select("#", ...) > 0 or type(config) ~= "table" then
		error("Packet must be created with a config table: packet({ name = \"name\", arguments = { ... } })", 2)
	end

	local name, raw, unreliable, rateLimit, debug, parameters, responseParameters = readConfig(config)
	local packet = create(name, raw, unreliable, rateLimit, debug, parameters)

	if responseParameters ~= nil then
		packetModule.setResponse(packet, table.unpack(responseParameters, 1, responseParameters.n))
	end

	return packet
end

return table.freeze(packetFactory)
