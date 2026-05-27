--!strict

local Packet = require(script.Parent.Packet)
local PacketRegistry = require(script.Parent.PacketRegistry)
local ParameterBuilder = require(script.Parent.ParameterBuilder)
local Runtime = require(script.Parent.Runtime)
local Signal = require(script.Parent.Signal)
local Types = require(script.Parent.Types)

export type PacketConfig = {
	name: string,
	raw: boolean?,
	unreliable: boolean?,
	rateLimit: number?,
	debug: boolean?,
	arg: any?,
	args: any?,
	response: any?,
}

local PacketFactory = {}

local descriptorMarkers = {
	Types.ArrayTypeMarker,
	Types.MapTypeMarker,
	Types.OptionalTypeMarker,
	Types.OrTypeMarker,
	Types.EnumTypeMarker,
}

local function create<A..., B...>(
	name: string,
	isRaw: boolean,
	isUnreliable: boolean,
	rateLimit: number?,
	debug: boolean,
	parameters: { any }
): Packet.Packet<A..., B...>
	local packet = PacketRegistry.get(name) :: Packet.Packet<A..., B...>?

	if packet ~= nil then
		if packet.IsRaw ~= isRaw or packet.IsUnreliable ~= isUnreliable or packet.RateLimit ~= rateLimit then
			error("Packet '" .. name .. "' was already created with a different serialization mode", 3)
		end

		if debug then
			packet.Debug = true
		end

		return packet
	end

	packet = Packet.new(name)
	packet.IsRaw = isRaw
	packet.IsUnreliable = isUnreliable
	packet.RateLimit = rateLimit
	packet.Debug = debug

	if packet.IsRaw and parameters.n > 0 then
		error("Raw packets do not accept serialized parameters", 3)
	end

	local attributesRemote = Runtime.getAttributesRemote(packet.IsRaw, packet.IsUnreliable)

	if Runtime.isServer() then
		PacketRegistry.assignServerId(name, packet, attributesRemote)
		packet.OnServerEvent = Signal() :: Signal.Signal<(Player, A...)>
	else
		local packetId = attributesRemote:GetAttribute(name)
		PacketRegistry.replacePacketId(packet, if type(packetId) == "number" then packetId else nil)
		packet.OnClientEvent = Signal() :: Signal.Signal<A...>
	end

	if packet.IsRaw then
		packet.Reads = {}
		packet.Writes = {}
	else
		packet.Reads, packet.Writes = ParameterBuilder.parametersToFunctions(parameters)
	end

	PacketRegistry.set(packet.Name, packet)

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

local function readConfig(config: PacketConfig): (string, boolean, boolean, number?, boolean, { any }, { any }?)
	if type(config.name) ~= "string" then
		error("Packet config requires a string name", 3)
	end

	local raw = config.raw == true
	local unreliable = config.unreliable == true
	local rateLimit = config.rateLimit
	local debug = config.debug == true
	local hasArg = config.arg ~= nil
	local hasArgs = config.args ~= nil

	if hasArg and hasArgs then
		error("Packet config cannot use both arg and args", 3)
	end

	if rateLimit ~= nil then
		if type(rateLimit) ~= "number" or rateLimit <= 0 or rateLimit ~= rateLimit then
			error("Packet config rateLimit must be a positive number", 3)
		end

		rateLimit = math.floor(rateLimit)
	end

	local parameters = if hasArg then table.pack(config.arg) else packDescriptorList(config.args)
	local responseParameters = packResponseDescriptorList(config.response)

	if raw and responseParameters ~= nil and responseParameters.n > 0 then
		error("Raw packet response cannot define serialized parameters", 3)
	end

	return config.name, raw, unreliable, rateLimit, debug, parameters, responseParameters
end

function PacketFactory.constructor<A..., B...>(_: any, config: PacketConfig, ...: any): Packet.Packet<A..., B...>
	if select("#", ...) > 0 or type(config) ~= "table" then
		error("Packet must be created with a config table: Packet({ name = \"Name\", args = { ... } })", 2)
	end

	local name, raw, unreliable, rateLimit, debug, parameters, responseParameters = readConfig(config)
	local packet = create(name, raw, unreliable, rateLimit, debug, parameters)

	if responseParameters ~= nil then
		Packet.setResponse(packet, table.unpack(responseParameters, 1, responseParameters.n))
	end

	return packet
end

return table.freeze(PacketFactory)
