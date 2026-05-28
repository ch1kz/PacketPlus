--!strict
--!native

local httpService = game:GetService("HttpService")
local replicatedStorage = game:GetService("ReplicatedStorage")

local packetPackage = replicatedStorage:WaitForChild("Packages"):WaitForChild("Packet")
local packet = require(packetPackage)
local packetTypes = packet

local shared = {}

shared.remoteFolderName = "PacketBenchmarkRemotes"
shared.prepareFunctionName = "PreparePhase"
shared.resultEventName = "SubmitPhaseResult"
shared.remoteEventName = "RemoteEventBaseline"
shared.unreliableRemoteEventName = "UnreliableRemoteEventBaseline"
shared.startFunctionName = "StartBenchmark"

shared.defaultOptions = table.freeze({
	leadingBaselineSeconds = 1.1,
	trailingCaptureSeconds = 0.9,
	phaseMaxCaptureSeconds = 8,
	resultTimeoutSeconds = 25,
	startDelaySeconds = 1.5,
	messageCount = 720,
	codecProfileCount = 1000,
	networkStressTargetKbits = 512,
	networkStressMaxMessages = 4096,
	runCodecProfile = true,
	runShortBurst = true,
	runNetworkStress = true,
})

local function optionNumber(source: any, key: string, defaultValue: number, minimum: number): number
	local value = source[key]

	if type(value) ~= "number" or value ~= value then
		return defaultValue
	end

	return math.max(minimum, value)
end

local function optionInteger(source: any, key: string, defaultValue: number, minimum: number): number
	return math.floor(optionNumber(source, key, defaultValue, minimum))
end

local function optionBoolean(source: any, key: string, defaultValue: boolean): boolean
	local value = source[key]
	return if type(value) == "boolean" then value else defaultValue
end

local function buildScenarioSet(values: any): { [string]: boolean }?
	if type(values) ~= "table" then
		return nil
	end

	local scenarioSet = {}

	for _, value in values do
		if type(value) == "string" then
			scenarioSet[value] = true
		end
	end

	return if next(scenarioSet) == nil then nil else scenarioSet
end

function shared.resolveOptions(options: any?): { [string]: any }
	local source: any = if type(options) == "table" then options else {}
	local defaults = shared.defaultOptions
	local messageCount = optionInteger(source, "messageCount", defaults.messageCount, 1)
	local networkStressMaxMessages = optionInteger(source, "networkStressMaxMessages", defaults.networkStressMaxMessages, 1)

	return {
		leadingBaselineSeconds = optionNumber(source, "leadingBaselineSeconds", defaults.leadingBaselineSeconds, 0),
		trailingCaptureSeconds = optionNumber(source, "trailingCaptureSeconds", defaults.trailingCaptureSeconds, 0),
		phaseMaxCaptureSeconds = optionNumber(source, "phaseMaxCaptureSeconds", defaults.phaseMaxCaptureSeconds, 0.1),
		resultTimeoutSeconds = optionNumber(source, "resultTimeoutSeconds", defaults.resultTimeoutSeconds, 1),
		startDelaySeconds = optionNumber(source, "startDelaySeconds", defaults.startDelaySeconds, 0),
		messageCount = messageCount,
		codecProfileCount = optionInteger(source, "codecProfileCount", defaults.codecProfileCount, 1),
		networkStressTargetKbits = optionNumber(source, "networkStressTargetKbits", defaults.networkStressTargetKbits, 1),
		networkStressMaxMessages = math.max(messageCount, networkStressMaxMessages),
		runCodecProfile = optionBoolean(source, "runCodecProfile", defaults.runCodecProfile),
		runShortBurst = optionBoolean(source, "runShortBurst", defaults.runShortBurst),
		runNetworkStress = optionBoolean(source, "runNetworkStress", defaults.runNetworkStress),
		scenarioSet = buildScenarioSet(source.scenarios),
	}
end

function shared.createRunId(systemName: string): string
	return string.format("%s_%s", string.lower(systemName), httpService:GenerateGUID(false))
end

local function colorFromIndex(index: number): Color3
	return Color3.fromRGB(
		(index * 53) % 255,
		(80 + index * 71) % 255,
		(140 + index * 37) % 255
	)
end

local function vectorFromIndex(index: number, scalar: number): Vector3
	return Vector3.new(
		((index % 5) - 2) * scalar,
		((index % 3) - 1) * scalar * 0.5,
		(((index + 2) % 7) - 3) * scalar
	)
end

local function makeU16PairPayload(index: number)
	return index, (index * 17) % 65535, (index * 97) % 65535
end

local function estimateU16PairRemoteBytes(_index: number): number
	return 24
end

local function makeVectorPayload(index: number)
	return index, vectorFromIndex(index + 300, 1.75)
end

local function estimateVectorRemoteBytes(_index: number): number
	return 20
end

local function makeStringPayload(index: number)
	return index, string.format("Packet benchmark payload %04d / density-check", index)
end

local function estimateStringRemoteBytes(index: number): number
	local _, payload = makeStringPayload(index)
	return 8 + #payload
end

local function makeTransformPayload(index: number)
	local rotation = (index % 48) / 256
	local position = Vector3.new((index % 12) * 3, 26 + (index % 5), math.floor(index / 12) * 2)

	return index,
		CFrame.fromEulerAnglesXYZ(rotation, rotation * 0.5, rotation * 0.25) + position,
		colorFromIndex(index + 220),
		index % 2 == 0
end

local function estimateTransformRemoteBytes(_index: number): number
	return 69
end

local function makeArrayPayload(index: number)
	local values = table.create(16)

	for offset = 1, 16 do
		values[offset] = (index * 13 + offset * 7) % 65535
	end

	return index, values
end

local function estimateArrayRemoteBytes(_index: number): number
	return 136
end

local function makePackedBitsPayload(index: number)
	return index,
		{
			index % 2 == 0,
			index % 3 == 0,
			index % 4 == 0,
			index % 5 == 0,
			index % 6 == 0,
			index % 7 == 0,
			index % 8 == 0,
			index % 9 == 0,
		},
		{ index % 16, (index * 7) % 16 }
end

local function estimatePackedBitsRemoteBytes(_index: number): number
	return 80
end

local characterCodes = {
	"AB12cd",
	"Spawn01",
	"User42",
	"Dot.77",
}

local function makeCharactersPayload(index: number)
	return index, characterCodes[(index - 1) % #characterCodes + 1]
end

local function estimateCharactersRemoteBytes(index: number): number
	local _, payload = makeCharactersPayload(index)
	return 8 + #payload
end

local enumValues = {
	Enum.Material.Plastic,
	Enum.Material.Grass,
	Enum.Material.Metal,
	Enum.Material.Neon,
}

local function makeEnumPayload(index: number)
	return index, enumValues[(index - 1) % #enumValues + 1]
end

local function estimateEnumRemoteBytes(_index: number): number
	return 16
end

local function makeAnyPayload(index: number)
	local variant = index % 4

	if variant == 0 then
		return index, {
			active = index % 2 == 0,
			kind = "move",
			value = index % 65535,
		}
	end

	if variant == 1 then
		return index, vectorFromIndex(index + 700, 0.75)
	end

	if variant == 2 then
		return index, string.format("tag%03d", index % 1000)
	end

	return index, (index * 37) % 65535
end

local function estimateAnyRemoteBytes(_index: number): number
	return 72
end

local scenarioDefinitions = {
	{
		key = "u16_pair",
		label = "NumberU16 x3",
		packet = packet({
			name = "PacketBenchmark.U16Pair",
			arguments = { packetTypes.NumberU16, packetTypes.NumberU16, packetTypes.NumberU16 },
		}),
		makePayload = makeU16PairPayload,
		estimateRemoteBytes = estimateU16PairRemoteBytes,
	},
	{
		key = "vector3_f32",
		label = "Vector3F32",
		packet = packet({
			name = "PacketBenchmark.Vector3F32",
			arguments = { packetTypes.NumberU16, packetTypes.Vector3F32 },
		}),
		makePayload = makeVectorPayload,
		estimateRemoteBytes = estimateVectorRemoteBytes,
	},
	{
		key = "string_long",
		label = "StringLong",
		packet = packet({
			name = "PacketBenchmark.StringLong",
			arguments = { packetTypes.NumberU16, packetTypes.StringLong },
		}),
		makePayload = makeStringPayload,
		estimateRemoteBytes = estimateStringRemoteBytes,
	},
	{
		key = "transform",
		label = "CFrame+Color+Bool",
		packet = packet({
			name = "PacketBenchmark.Transform",
			arguments = { packetTypes.NumberU16, packetTypes.CFrameF32U16, packetTypes.Color3, packetTypes.Boolean8 },
		}),
		makePayload = makeTransformPayload,
		estimateRemoteBytes = estimateTransformRemoteBytes,
	},
	{
		key = "u16_array",
		label = "Array<NumberU16>",
		packet = packet({
			name = "PacketBenchmark.U16Array",
			arguments = { packetTypes.NumberU16, packetTypes.array(packetTypes.NumberU16) },
		}),
		makePayload = makeArrayPayload,
		estimateRemoteBytes = estimateArrayRemoteBytes,
	},
	{
		key = "packed_bits",
		label = "Boolean1+NumberU4",
		packet = packet({
			name = "PacketBenchmark.PackedBits",
			arguments = { packetTypes.NumberU16, packetTypes.Boolean1, packetTypes.NumberU4 },
		}),
		makePayload = makePackedBitsPayload,
		estimateRemoteBytes = estimatePackedBitsRemoteBytes,
	},
	{
		key = "characters",
		label = "Characters",
		packet = packet({
			name = "PacketBenchmark.Characters",
			arguments = { packetTypes.NumberU16, packetTypes.Characters },
		}),
		makePayload = makeCharactersPayload,
		estimateRemoteBytes = estimateCharactersRemoteBytes,
	},
	{
		key = "enum_item",
		label = "EnumItem",
		packet = packet({
			name = "PacketBenchmark.EnumItem",
			arguments = { packetTypes.NumberU16, packetTypes.EnumItem },
		}),
		makePayload = makeEnumPayload,
		estimateRemoteBytes = estimateEnumRemoteBytes,
	},
	{
		key = "any_mixed",
		label = "Any mixed",
		packet = packet({
			name = "PacketBenchmark.AnyMixed",
			arguments = { packetTypes.NumberU16, packetTypes.Any },
		}),
		makePayload = makeAnyPayload,
		estimateRemoteBytes = estimateAnyRemoteBytes,
	},
	{
		key = "unreliable_vector3_f32",
		label = "Unreliable Vector3F32",
		packet = packet({
			name = "PacketBenchmark.UnreliableVector3F32",
			unreliable = true,
			arguments = { packetTypes.NumberU16, packetTypes.Vector3F32 },
		}),
		unreliable = true,
		makePayload = makeVectorPayload,
		estimateRemoteBytes = estimateVectorRemoteBytes,
	},
	{
		key = "raw_transform",
		label = "Raw CFrame+Color+Bool",
		packet = packet({
			name = "PacketBenchmark.RawTransform",
			raw = true,
		}),
		raw = true,
		makePayload = makeTransformPayload,
		estimateRemoteBytes = estimateTransformRemoteBytes,
	},
	{
		key = "raw_unreliable_vector3",
		label = "Raw Unreliable Vector3",
		packet = packet({
			name = "PacketBenchmark.RawUnreliableVector3",
			raw = true,
			unreliable = true,
		}),
		raw = true,
		unreliable = true,
		makePayload = makeVectorPayload,
		estimateRemoteBytes = estimateVectorRemoteBytes,
	},
}

function shared.getScenarios(options: any?): { any }
	local scenarioSet = if type(options) == "table" then (options :: any).scenarioSet else nil

	if scenarioSet == nil then
		return scenarioDefinitions
	end

	local scenarios = {}

	for _, scenario in scenarioDefinitions do
		if scenarioSet[scenario.key] == true or scenarioSet[scenario.label] == true then
			table.insert(scenarios, scenario)
		end
	end

	return scenarios
end

function shared.measurePacketPayloadBytes(scenario, count: number?): number
	local totalBytes = 0
	local messageCount = count or shared.defaultOptions.messageCount

	for index = 1, messageCount do
		local payload = table.pack(scenario.makePayload(index))
		if scenario.raw == true then
			totalBytes += 1 + scenario.estimateRemoteBytes(index)
		else
			local serializedBuffer = scenario.packet:serialize(table.unpack(payload, 1, payload.n))
			totalBytes += 1 + buffer.len(serializedBuffer)
		end
	end

	return totalBytes
end

function shared.estimateRemotePayloadBytes(scenario, count: number?): number
	local totalBytes = 0
	local messageCount = count or shared.defaultOptions.messageCount

	for index = 1, messageCount do
		totalBytes += scenario.estimateRemoteBytes(index)
	end

	return totalBytes
end

function shared.profilePacketCodec(scenario, count: number?)
	local messageCount = count or shared.defaultOptions.codecProfileCount

	if scenario.raw == true then
		local remoteBytes = shared.estimateRemotePayloadBytes(scenario, messageCount)

		return {
			messageCount = messageCount,
			packetBytes = remoteBytes,
			remoteBytes = remoteBytes,
			packetBytesPerMessage = remoteBytes / messageCount,
			remoteBytesPerMessage = remoteBytes / messageCount,
			packetKbits = remoteBytes * 8 / 1000,
			remoteKbits = remoteBytes * 8 / 1000,
			sizeReductionPercent = 0,
			encodeSeconds = 0,
			decodeSeconds = 0,
			encodeMessagesPerSecond = 0,
			decodeMessagesPerSecond = 0,
			codecProfiled = false,
		}
	end

	local payloads = table.create(messageCount)

	for index = 1, messageCount do
		payloads[index] = table.pack(scenario.makePayload(index))
	end

	local serializedBuffers = table.create(messageCount)
	local serializedInstances = table.create(messageCount)
	local packetBytes = 0
	local encodeStartedAt = os.clock()

	for index = 1, messageCount do
		local payload = payloads[index]
		local serializedBuffer, instances = scenario.packet:serialize(table.unpack(payload, 1, payload.n))

		serializedBuffers[index] = serializedBuffer
		serializedInstances[index] = instances
		packetBytes += 1 + buffer.len(serializedBuffer)
	end

	local encodeSeconds = os.clock() - encodeStartedAt
	local decodeStartedAt = os.clock()

	for index = 1, messageCount do
		scenario.packet:deserialize(serializedBuffers[index], serializedInstances[index])
	end

	local decodeSeconds = os.clock() - decodeStartedAt
	local remoteBytes = shared.estimateRemotePayloadBytes(scenario, messageCount)
	local encodeMessagesPerSecond = if encodeSeconds > 0 then messageCount / encodeSeconds else 0
	local decodeMessagesPerSecond = if decodeSeconds > 0 then messageCount / decodeSeconds else 0
	local packetBytesPerMessage = packetBytes / messageCount
	local remoteBytesPerMessage = remoteBytes / messageCount
	local sizeReductionPercent = 0

	if remoteBytes > 0 then
		sizeReductionPercent = (1 - packetBytes / remoteBytes) * 100
	end

	return {
		messageCount = messageCount,
		packetBytes = packetBytes,
		remoteBytes = remoteBytes,
		packetBytesPerMessage = packetBytesPerMessage,
		remoteBytesPerMessage = remoteBytesPerMessage,
		packetKbits = packetBytes * 8 / 1000,
		remoteKbits = remoteBytes * 8 / 1000,
		sizeReductionPercent = sizeReductionPercent,
		encodeSeconds = encodeSeconds,
		decodeSeconds = decodeSeconds,
		encodeMessagesPerSecond = encodeMessagesPerSecond,
		decodeMessagesPerSecond = decodeMessagesPerSecond,
		codecProfiled = true,
	}
end

function shared.getNetworkStressMessageCount(packetBytesPerMessage: number, options: any?): number
	local resolvedOptions = shared.resolveOptions(options)

	if packetBytesPerMessage <= 0 then
		return resolvedOptions.messageCount
	end

	local targetBytes = resolvedOptions.networkStressTargetKbits * 1000 / 8
	local targetMessages = math.ceil(targetBytes / packetBytesPerMessage)

	return math.clamp(targetMessages, resolvedOptions.messageCount, resolvedOptions.networkStressMaxMessages)
end

return shared
