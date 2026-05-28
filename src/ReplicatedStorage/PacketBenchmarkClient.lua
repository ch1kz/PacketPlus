--!strict
--!native

local replicatedStorage = game:GetService("ReplicatedStorage")
local runService = game:GetService("RunService")
local stats = game:GetService("Stats")
local workspaceService = game:GetService("Workspace")

local shared = require(replicatedStorage:WaitForChild("PacketBenchmarkShared"))

type Capture = {
	phaseName: string,
	system: string,
	mode: string,
	runId: string,
	scenarioKey: string,
	expectedMessages: number,
	receivedMessages: number,
	payloadKbits: number,
	startAt: number,
	tailSeconds: number,
	maxCaptureSeconds: number,
	baselineSamples: { number },
	baselineKbps: number,
	previousSampleTime: number?,
	previousRawKbps: number,
	previousAdjustedKbps: number,
	peakRawKbps: number,
	peakKbps: number,
	integratedRawTrafficScore: number,
	integratedTrafficScore: number,
	sampleCount: number,
	logicalCompleteAt: number?,
	reported: boolean,
}

local benchmark = {} :: any
benchmark.defaultOptions = shared.defaultOptions

local initialized = false
local activeCapture: Capture? = nil
local preparePhaseRemote: RemoteFunction
local submitResultRemote: RemoteEvent
local remoteEventBaseline: RemoteEvent
local unreliableRemoteEventBaseline: any
local startBenchmarkRemote: RemoteFunction

local function average(values: { number }, fallback: number): number
	if #values == 0 then
		return fallback
	end

	local total = 0

	for _, value in ipairs(values) do
		total += value
	end

	return total / #values
end

local function formatFloat(value: number, digits: number): string
	return string.format("%." .. digits .. "f", value)
end

local function finalizeCapture(capture: Capture, finishedAt: number)
	if capture.reported then
		return
	end

	capture.reported = true

	local logicalCompleteAt = capture.logicalCompleteAt or finishedAt
	if logicalCompleteAt < capture.startAt then
		logicalCompleteAt = capture.startAt
	end

	local deliverySeconds = math.max(0, logicalCompleteAt - capture.startAt)
	local captureSeconds = math.max(0, finishedAt - capture.startAt)
	local rawAverageReceiveKbps = 0
	local averageReceiveKbps = 0

	if captureSeconds > 0 then
		rawAverageReceiveKbps = capture.integratedRawTrafficScore / captureSeconds
		averageReceiveKbps = capture.integratedTrafficScore / captureSeconds
	end

	local messagesPerSecond = 0
	if deliverySeconds > 0 then
		messagesPerSecond = capture.expectedMessages / deliverySeconds
	end

	local densityScore = 0
	if capture.integratedTrafficScore > 0 then
		densityScore = capture.payloadKbits / capture.integratedTrafficScore
	end

	local result = {
		phaseName = capture.phaseName,
		system = capture.system,
		mode = capture.mode,
		runId = capture.runId,
		scenarioKey = capture.scenarioKey,
		deliverySeconds = deliverySeconds,
		captureSeconds = captureSeconds,
		baselineKbps = capture.baselineKbps,
		rawAverageReceiveKbps = rawAverageReceiveKbps,
		rawPeakReceiveKbps = capture.peakRawKbps,
		rawTrafficKbits = capture.integratedRawTrafficScore,
		averageReceiveKbps = averageReceiveKbps,
		peakReceiveKbps = capture.peakKbps,
		estimatedTrafficFromDataReceiveKbps = capture.integratedTrafficScore,
		sampleCount = capture.sampleCount,
		messageCount = capture.expectedMessages,
		receivedMessages = capture.receivedMessages,
		payloadKbits = capture.payloadKbits,
		messagesPerSecond = messagesPerSecond,
		densityScore = densityScore,
	}

	print(string.format(
		"[PacketBenchmark] Client %s %s | delivery=%ss | rawAvg=%s Kbps | adjAvg=%s Kbps | adjTraffic=%s Kbit",
		capture.system,
		capture.mode,
		formatFloat(deliverySeconds, 3),
		formatFloat(rawAverageReceiveKbps, 2),
		formatFloat(averageReceiveKbps, 2),
		formatFloat(capture.integratedTrafficScore, 2)
	))

	activeCapture = nil
	submitResultRemote:FireServer(result)
end

local function markBenchmarkMessage(systemName: string, scenarioKey: string)
	local capture = activeCapture

	if capture == nil then
		return
	end

	if capture.system ~= systemName or capture.scenarioKey ~= scenarioKey then
		return
	end

	if capture.logicalCompleteAt ~= nil then
		return
	end

	capture.receivedMessages += 1

	if capture.receivedMessages >= capture.expectedMessages then
		capture.logicalCompleteAt = math.max(workspaceService:GetServerTimeNow(), capture.startAt)
	end
end

local function preparePhase(payload: any): boolean
	if type(payload) ~= "table" then
		return false
	end

	local phaseName = payload.phaseName
	local systemName = payload.system
	local modeName = payload.mode
	local runId = payload.runId
	local scenarioKey = payload.scenarioKey
	local expectedMessages = payload.expectedMessages
	local payloadKbits = payload.payloadKbits
	local startAt = payload.startAt

	if
		type(phaseName) ~= "string"
		or type(systemName) ~= "string"
		or type(modeName) ~= "string"
		or type(runId) ~= "string"
		or type(scenarioKey) ~= "string"
		or type(expectedMessages) ~= "number"
		or type(payloadKbits) ~= "number"
		or type(startAt) ~= "number"
	then
		return false
	end

	activeCapture = {
		phaseName = phaseName,
		system = systemName,
		mode = modeName,
		runId = runId,
		scenarioKey = scenarioKey,
		expectedMessages = expectedMessages,
		receivedMessages = 0,
		payloadKbits = payloadKbits,
		startAt = startAt,
		tailSeconds = if type(payload.tailSeconds) == "number" then payload.tailSeconds else shared.defaultOptions.trailingCaptureSeconds,
		maxCaptureSeconds = if type(payload.maxCaptureSeconds) == "number" then payload.maxCaptureSeconds else shared.defaultOptions.phaseMaxCaptureSeconds,
		baselineSamples = {},
		baselineKbps = 0,
		previousSampleTime = nil,
		previousRawKbps = 0,
		previousAdjustedKbps = 0,
		peakRawKbps = 0,
		peakKbps = 0,
		integratedRawTrafficScore = 0,
		integratedTrafficScore = 0,
		sampleCount = 0,
		logicalCompleteAt = nil,
		reported = false,
	}

	return true
end

local function onHeartbeat()
	local capture = activeCapture

	if capture == nil or capture.reported then
		return
	end

	local now = workspaceService:GetServerTimeNow()
	local receiveKbps = stats.DataReceiveKbps

	if now < capture.startAt then
		table.insert(capture.baselineSamples, receiveKbps)
		return
	end

	if capture.previousSampleTime == nil then
		capture.baselineKbps = average(capture.baselineSamples, receiveKbps)
		capture.previousSampleTime = now
		capture.previousRawKbps = receiveKbps
		capture.previousAdjustedKbps = math.max(0, receiveKbps - capture.baselineKbps)
		capture.peakRawKbps = receiveKbps
		capture.peakKbps = capture.previousAdjustedKbps
		capture.sampleCount = 1
	else
		local adjustedKbps = math.max(0, receiveKbps - capture.baselineKbps)
		local deltaTime = now - (capture.previousSampleTime :: number)

		if deltaTime > 0 then
			capture.integratedRawTrafficScore += (capture.previousRawKbps + receiveKbps) * 0.5 * deltaTime
			capture.integratedTrafficScore += (capture.previousAdjustedKbps + adjustedKbps) * 0.5 * deltaTime
		end

		capture.previousSampleTime = now
		capture.previousRawKbps = receiveKbps
		capture.previousAdjustedKbps = adjustedKbps
		capture.peakRawKbps = math.max(capture.peakRawKbps, receiveKbps)
		capture.peakKbps = math.max(capture.peakKbps, adjustedKbps)
		capture.sampleCount += 1
	end

	if capture.logicalCompleteAt ~= nil and now >= capture.logicalCompleteAt + capture.tailSeconds then
		finalizeCapture(capture, now)
	elseif capture.logicalCompleteAt == nil and now >= capture.startAt + capture.maxCaptureSeconds then
		finalizeCapture(capture, now)
	end
end

local function initialize()
	if initialized then
		return
	end

	if not runService:IsClient() then
		error("PacketBenchmarkClient can only run on the client", 2)
	end

	initialized = true

	local remotesFolder = replicatedStorage:WaitForChild(shared.remoteFolderName)
	preparePhaseRemote = remotesFolder:WaitForChild(shared.prepareFunctionName) :: RemoteFunction
	submitResultRemote = remotesFolder:WaitForChild(shared.resultEventName) :: RemoteEvent
	remoteEventBaseline = remotesFolder:WaitForChild(shared.remoteEventName) :: RemoteEvent
	unreliableRemoteEventBaseline = remotesFolder:WaitForChild(shared.unreliableRemoteEventName)
	startBenchmarkRemote = remotesFolder:WaitForChild(shared.startFunctionName) :: RemoteFunction

	preparePhaseRemote.OnClientInvoke = preparePhase

	for _, scenario in shared.getScenarios() do
		local scenarioKey = scenario.key

		scenario.packet.onClientEvent:connect(function(_messageIndex)
			markBenchmarkMessage("Packet", scenarioKey)
		end)
	end

	remoteEventBaseline.OnClientEvent:Connect(function(scenarioKey: string, _messageIndex: number, ...)
		if type(scenarioKey) ~= "string" then
			return
		end

		markBenchmarkMessage("RemoteEvent", scenarioKey)
	end)

	unreliableRemoteEventBaseline.OnClientEvent:Connect(function(scenarioKey: string, _messageIndex: number, ...)
		if type(scenarioKey) ~= "string" then
			return
		end

		markBenchmarkMessage("UnreliableRemoteEvent", scenarioKey)
	end)

	runService.Heartbeat:Connect(onHeartbeat)
	print("[PacketBenchmark] Client module initialized")
end

function benchmark.run(options: any?): (boolean, string?)
	initialize()

	local ok, message = startBenchmarkRemote:InvokeServer(options or {})

	if ok then
		print("[PacketBenchmark] Started")
	else
		warn("[PacketBenchmark] " .. tostring(message))
	end

	return ok, message
end

function benchmark.resolveOptions(options: any?): { [string]: any }
	return shared.resolveOptions(options)
end

function benchmark.getScenarios(options: any?): { any }
	return shared.getScenarios(shared.resolveOptions(options))
end

return benchmark
