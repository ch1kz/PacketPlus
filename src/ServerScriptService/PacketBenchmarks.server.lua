--!strict
--!native

local players = game:GetService("Players")
local replicatedStorage = game:GetService("ReplicatedStorage")
local workspaceService = game:GetService("Workspace")

local shared = require(replicatedStorage:WaitForChild("PacketBenchmarkShared"))

local remotesFolder = replicatedStorage:FindFirstChild(shared.remoteFolderName)
if remotesFolder == nil then
	remotesFolder = Instance.new("Folder")
	remotesFolder.Name = shared.remoteFolderName
	remotesFolder.Parent = replicatedStorage
end

local function getOrCreateRemote(name: string, className: string): Instance
	local remote = remotesFolder:FindFirstChild(name)

	if remote == nil then
		remote = Instance.new(className)
		remote.Name = name
		remote.Parent = remotesFolder
	end

	return remote
end

local preparePhaseRemote = getOrCreateRemote(shared.prepareFunctionName, "RemoteFunction") :: RemoteFunction
local submitResultRemote = getOrCreateRemote(shared.resultEventName, "RemoteEvent") :: RemoteEvent
local remoteEventBaseline = getOrCreateRemote(shared.remoteEventName, "RemoteEvent") :: RemoteEvent
local unreliableRemoteEventBaseline = getOrCreateRemote(shared.unreliableRemoteEventName, "UnreliableRemoteEvent") :: any
local startBenchmarkRemote = getOrCreateRemote(shared.startFunctionName, "RemoteFunction") :: RemoteFunction

print("[PacketBenchmark] Server initialized; call PacketBenchmarkClient.run(...) from the client")

type PhaseResult = {
	phaseName: string,
	system: string,
	mode: string,
	runId: string,
	scenarioKey: string?,
	deliverySeconds: number,
	captureSeconds: number,
	baselineKbps: number,
	rawAverageReceiveKbps: number?,
	rawPeakReceiveKbps: number?,
	rawTrafficKbits: number?,
	averageReceiveKbps: number,
	peakReceiveKbps: number,
	estimatedTrafficFromDataReceiveKbps: number,
	sampleCount: number,
	messageCount: number?,
	receivedMessages: number?,
	payloadKbits: number?,
	messagesPerSecond: number?,
	densityScore: number?,
}

local phaseResultsByPlayer: { [Player]: { [string]: PhaseResult } } = {}
local benchmarkInProgress = false

local function formatFloat(value: number, digits: number): string
	return string.format("%." .. digits .. "f", value)
end

local function formatPercent(value: number): string
	return formatFloat(value, 2) .. "%"
end

local function formatOptionalPercent(value: number?): string
	if value == nil then
		return "n/a"
	end

	return formatPercent(value)
end

local function padRight(value: string, width: number): string
	if #value >= width then
		return value
	end

	return value .. string.rep(" ", width - #value)
end

local function padLeft(value: string, width: number): string
	if #value >= width then
		return value
	end

	return string.rep(" ", width - #value) .. value
end

local function renderTable(headers: { string }, rows: { { string } }): string
	local widths = table.create(#headers)

	for index, header in ipairs(headers) do
		widths[index] = #header
	end

	for _, row in ipairs(rows) do
		for index, cell in ipairs(row) do
			widths[index] = math.max(widths[index], #cell)
		end
	end

	local function makeBorder(): string
		local parts = table.create(#widths)

		for index, width in ipairs(widths) do
			parts[index] = string.rep("-", width + 2)
		end

		return "+" .. table.concat(parts, "+") .. "+"
	end

	local function makeRow(row: { string }, alignRight: { [number]: boolean }?): string
		local parts = table.create(#row)

		for index, cell in ipairs(row) do
			if alignRight ~= nil and alignRight[index] then
				parts[index] = " " .. padLeft(cell, widths[index]) .. " "
			else
				parts[index] = " " .. padRight(cell, widths[index]) .. " "
			end
		end

		return "|" .. table.concat(parts, "|") .. "|"
	end

	local numericColumns = {}
	for index = 3, #headers do
		numericColumns[index] = true
	end

	local lines = { makeBorder(), makeRow(headers), makeBorder() }

	for _, row in ipairs(rows) do
		table.insert(lines, makeRow(row, numericColumns))
	end

	table.insert(lines, makeBorder())

	return table.concat(lines, "\n")
end

local function printTable(title: string, headers: { string }, rows: { { string } })
	print(string.format("[PacketBenchmark] %s\n%s", title, renderTable(headers, rows)))
end

local function calculateLossPercent(result: PhaseResult): number
	local expectedMessages = result.messageCount or 0

	if expectedMessages <= 0 then
		return 0
	end

	local receivedMessages = result.receivedMessages or 0
	return math.max(0, 1 - receivedMessages / expectedMessages) * 100
end

local function calculateNetworkCoveragePercent(result: PhaseResult): number
	local payloadKbits = result.payloadKbits or 0

	if payloadKbits <= 0 then
		return 0
	end

	return result.estimatedTrafficFromDataReceiveKbps / payloadKbits * 100
end

local function calculateRawNetworkCoveragePercent(result: PhaseResult): number
	local payloadKbits = result.payloadKbits or 0

	if payloadKbits <= 0 then
		return 0
	end

	return (result.rawTrafficKbits or 0) / payloadKbits * 100
end

local function getNetworkMeterStatus(result: PhaseResult): string
	local coverage = calculateNetworkCoveragePercent(result)

	if result.estimatedTrafficFromDataReceiveKbps <= 0 or result.peakReceiveKbps <= 0 then
		return "zero"
	end

	if coverage < 1 then
		return "low"
	end

	if coverage > 250 then
		return "high"
	end

	return "ok"
end

local function canCompareAdjustedTraffic(packetResult: PhaseResult, remoteResult: PhaseResult): boolean
	return getNetworkMeterStatus(packetResult) == "ok" and getNetworkMeterStatus(remoteResult) == "ok"
end

local function waitForServerTime(targetServerTime: number)
	while workspaceService:GetServerTimeNow() < targetServerTime do
		task.wait()
	end
end

local function clearPhaseResult(player: Player, phaseName: string)
	local playerResults = phaseResultsByPlayer[player]

	if playerResults ~= nil then
		playerResults[phaseName] = nil
	end
end

local function waitForPhaseResult(player: Player, phaseName: string, timeoutSeconds: number): PhaseResult
	local deadline = os.clock() + timeoutSeconds

	while os.clock() < deadline do
		local playerResults = phaseResultsByPlayer[player]

		if playerResults ~= nil then
			local result = playerResults[phaseName]

			if result ~= nil then
				return result
			end
		end

		task.wait(0.05)
	end

	error(string.format("[PacketBenchmark] Timed out while waiting for '%s' result", phaseName))
end

local function preparePhase(
	player: Player,
	phaseName: string,
	systemName: string,
	scenario,
	messageCount: number,
	payloadKbits: number,
	options
): number
	clearPhaseResult(player, phaseName)

	local startAt = workspaceService:GetServerTimeNow() + options.leadingBaselineSeconds
	local payload = {
		phaseName = phaseName,
		system = systemName,
		mode = scenario.label,
		runId = shared.createRunId(systemName),
		scenarioKey = scenario.key,
		expectedMessages = messageCount,
		payloadKbits = payloadKbits,
		startAt = startAt,
		tailSeconds = options.trailingCaptureSeconds,
		maxCaptureSeconds = options.phaseMaxCaptureSeconds,
	}

	local ok, response = pcall(function()
		return preparePhaseRemote:InvokeClient(player, payload)
	end)

	if not ok then
		error(string.format("[PacketBenchmark] Failed to prepare phase '%s': %s", phaseName, tostring(response)))
	end

	if response ~= true then
		error(string.format("[PacketBenchmark] Client rejected phase '%s'", phaseName))
	end

	return startAt
end

local function comparePacketPhase(packetResult: PhaseResult, remoteResult: PhaseResult, label: string): { string }
	local speedDelta: number? = nil
	if remoteResult.deliverySeconds > 0 then
		speedDelta = (1 - packetResult.deliverySeconds / remoteResult.deliverySeconds) * 100
	end

	local rawTrafficDelta: number? = nil
	local remoteRawTraffic = remoteResult.rawTrafficKbits or 0
	if remoteRawTraffic > 0 then
		rawTrafficDelta = (1 - (packetResult.rawTrafficKbits or 0) / remoteRawTraffic) * 100
	end

	local adjustedTrafficDelta: number? = nil
	if canCompareAdjustedTraffic(packetResult, remoteResult) and remoteResult.estimatedTrafficFromDataReceiveKbps > 0 then
		adjustedTrafficDelta = (1 - packetResult.estimatedTrafficFromDataReceiveKbps / remoteResult.estimatedTrafficFromDataReceiveKbps) * 100
	end

	local payloadDelta: number? = nil
	local remotePayloadKbits = remoteResult.payloadKbits or 0
	if remotePayloadKbits > 0 then
		payloadDelta = (1 - (packetResult.payloadKbits or 0) / remotePayloadKbits) * 100
	end

	local densityDelta: number? = nil
	local remoteDensity = remoteResult.densityScore or 0
	if canCompareAdjustedTraffic(packetResult, remoteResult) and remoteDensity > 0 then
		densityDelta = ((packetResult.densityScore or 0) / remoteDensity - 1) * 100
	end

	local lossDelta = calculateLossPercent(packetResult) - calculateLossPercent(remoteResult)

	return {
		label,
		formatOptionalPercent(speedDelta),
		formatOptionalPercent(rawTrafficDelta),
		formatOptionalPercent(adjustedTrafficDelta),
		formatOptionalPercent(payloadDelta),
		formatOptionalPercent(densityDelta),
		formatPercent(lossDelta),
	}
end

local function printCodecProfileTable(scenarios: { any }, codecProfiles: { any })
	local rows = {}

	for index, scenario in scenarios do
		local profile = codecProfiles[index]
		local encodeMs = if profile.codecProfiled == false then "raw" else formatFloat(profile.encodeSeconds * 1000, 2)
		local decodeMs = if profile.codecProfiled == false then "raw" else formatFloat(profile.decodeSeconds * 1000, 2)
		local encodeRate = if profile.codecProfiled == false then "raw" else formatFloat(profile.encodeMessagesPerSecond, 0)
		local decodeRate = if profile.codecProfiled == false then "raw" else formatFloat(profile.decodeMessagesPerSecond, 0)

		table.insert(rows, {
			scenario.label,
			tostring(profile.messageCount),
			formatFloat(profile.packetBytesPerMessage, 2),
			formatFloat(profile.remoteBytesPerMessage, 2),
			formatPercent(profile.sizeReductionPercent),
			formatFloat(profile.packetKbits, 2),
			formatFloat(profile.remoteKbits, 2),
			encodeMs,
			decodeMs,
			encodeRate,
			decodeRate,
		})
	end

	printTable("Codec Profile (local Packet encode/decode)", {
		"Payload",
		"Msgs",
		"Packet B/msg",
		"Remote B/msg",
		"Size Saved",
		"Packet Kbit",
		"Remote Kbit",
		"Encode ms",
		"Decode ms",
		"Enc msg/s",
		"Dec msg/s",
	}, rows)
end

local function printPacketBenchmarkTables(
	titlePrefix: string,
	scenarios: { any },
	packetResults: { PhaseResult },
	remoteResults: { PhaseResult }
)
	local deliveryRows = {}
	local networkRows = {}
	local comparisonRows = {}

	for index, scenario in scenarios do
		local packetResult = packetResults[index]
		local remoteResult = remoteResults[index]

		table.insert(deliveryRows, {
			packetResult.system,
			scenario.label,
			tostring(packetResult.messageCount or 0),
			tostring(packetResult.receivedMessages or 0),
			formatPercent(calculateLossPercent(packetResult)),
			formatFloat(packetResult.deliverySeconds, 3),
			formatFloat(packetResult.messagesPerSecond or 0, 1),
		})

		table.insert(deliveryRows, {
			remoteResult.system,
			scenario.label,
			tostring(remoteResult.messageCount or 0),
			tostring(remoteResult.receivedMessages or 0),
			formatPercent(calculateLossPercent(remoteResult)),
			formatFloat(remoteResult.deliverySeconds, 3),
			formatFloat(remoteResult.messagesPerSecond or 0, 1),
		})

		table.insert(networkRows, {
			packetResult.system,
			scenario.label,
			formatFloat(packetResult.captureSeconds, 3),
			tostring(packetResult.sampleCount),
			formatFloat(packetResult.baselineKbps, 2),
			formatFloat(packetResult.rawAverageReceiveKbps or 0, 2),
			formatFloat(packetResult.rawPeakReceiveKbps or 0, 2),
			formatFloat(packetResult.rawTrafficKbits or 0, 2),
			formatFloat(packetResult.averageReceiveKbps, 2),
			formatFloat(packetResult.peakReceiveKbps, 2),
			formatFloat(packetResult.estimatedTrafficFromDataReceiveKbps, 2),
			formatFloat(packetResult.payloadKbits or 0, 2),
			formatPercent(calculateNetworkCoveragePercent(packetResult)),
			formatPercent(calculateRawNetworkCoveragePercent(packetResult)),
			getNetworkMeterStatus(packetResult),
			formatFloat(packetResult.densityScore or 0, 2),
		})

		table.insert(networkRows, {
			remoteResult.system,
			scenario.label,
			formatFloat(remoteResult.captureSeconds, 3),
			tostring(remoteResult.sampleCount),
			formatFloat(remoteResult.baselineKbps, 2),
			formatFloat(remoteResult.rawAverageReceiveKbps or 0, 2),
			formatFloat(remoteResult.rawPeakReceiveKbps or 0, 2),
			formatFloat(remoteResult.rawTrafficKbits or 0, 2),
			formatFloat(remoteResult.averageReceiveKbps, 2),
			formatFloat(remoteResult.peakReceiveKbps, 2),
			formatFloat(remoteResult.estimatedTrafficFromDataReceiveKbps, 2),
			formatFloat(remoteResult.payloadKbits or 0, 2),
			formatPercent(calculateNetworkCoveragePercent(remoteResult)),
			formatPercent(calculateRawNetworkCoveragePercent(remoteResult)),
			getNetworkMeterStatus(remoteResult),
			formatFloat(remoteResult.densityScore or 0, 2),
		})

		table.insert(comparisonRows, comparePacketPhase(packetResult, remoteResult, scenario.label))
	end

	printTable(titlePrefix .. " Delivery Results", {
		"System",
		"Payload",
		"Sent",
		"Recv",
		"Loss",
		"Delivery(s)",
		"Msg/s",
	}, deliveryRows)

	printTable(titlePrefix .. " Network Capture", {
		"System",
		"Payload",
		"Capture(s)",
		"Samples",
		"Base Kbps",
		"Raw Avg",
		"Raw Peak",
		"Raw Kbit",
		"Adj Avg",
		"Adj Peak",
		"Adj Kbit",
		"Payload Kbit",
		"Adj Cover",
		"Raw Cover",
		"Meter",
		"Density",
	}, networkRows)

	printTable(titlePrefix .. " Comparison (Packet vs Roblox remote)", {
		"Payload",
		"Speed Delta",
		"Raw Traffic Delta",
		"Adj Traffic Delta",
		"Payload Delta",
		"Density Delta",
		"Loss Delta",
	}, comparisonRows)
end

local function sendPacketScenario(player: Player, scenario, messageCount: number)
	for index = 1, messageCount do
		local payload = table.pack(scenario.makePayload(index))
		scenario.packet:fireClient(player, table.unpack(payload, 1, payload.n))
	end
end

local function sendRemoteScenario(player: Player, scenario, messageCount: number)
	local remote = if scenario.unreliable == true then unreliableRemoteEventBaseline else remoteEventBaseline

	for index = 1, messageCount do
		local payload = table.pack(scenario.makePayload(index))
		remote:FireClient(player, scenario.key, table.unpack(payload, 1, payload.n))
	end
end

local function getRemoteSystemName(scenario): string
	return if scenario.unreliable == true then "UnreliableRemoteEvent" else "RemoteEvent"
end

local function runShortBurst(player: Player, scenarios: { any }, options): ({ PhaseResult }, { PhaseResult })
	local packetResults = {}
	local remoteResults = {}

	for index, scenario in scenarios do
		local packetPayloadKbits = shared.measurePacketPayloadBytes(scenario, options.messageCount) * 8 / 1000

		print(string.format("[PacketBenchmark] Starting Packet phase for %s", scenario.label))
		local packetStartAt = preparePhase(player, "packet_" .. scenario.key, "Packet", scenario, options.messageCount, packetPayloadKbits, options)
		waitForServerTime(packetStartAt)
		sendPacketScenario(player, scenario, options.messageCount)
		packetResults[index] = waitForPhaseResult(player, "packet_" .. scenario.key, options.resultTimeoutSeconds)

		task.wait(1)

		local remotePayloadKbits = shared.estimateRemotePayloadBytes(scenario, options.messageCount) * 8 / 1000

		local remoteSystemName = getRemoteSystemName(scenario)

		print(string.format("[PacketBenchmark] Starting %s phase for %s", remoteSystemName, scenario.label))
		local remoteStartAt = preparePhase(player, "remote_" .. scenario.key, remoteSystemName, scenario, options.messageCount, remotePayloadKbits, options)
		waitForServerTime(remoteStartAt)
		sendRemoteScenario(player, scenario, options.messageCount)
		remoteResults[index] = waitForPhaseResult(player, "remote_" .. scenario.key, options.resultTimeoutSeconds)

		task.wait(1)
	end

	return packetResults, remoteResults
end

local function runNetworkStress(player: Player, scenarios: { any }, codecProfiles: { any }, options): ({ PhaseResult }, { PhaseResult })
	local packetStressResults = {}
	local remoteStressResults = {}

	for index, scenario in scenarios do
		local codecProfile = codecProfiles[index]
		local stressMessageCount = shared.getNetworkStressMessageCount(codecProfile.packetBytesPerMessage, options)
		local packetPayloadKbits = shared.measurePacketPayloadBytes(scenario, stressMessageCount) * 8 / 1000
		local remotePayloadKbits = shared.estimateRemotePayloadBytes(scenario, stressMessageCount) * 8 / 1000

		print(string.format(
			"[PacketBenchmark] Starting Packet network stress for %s (%d messages)",
			scenario.label,
			stressMessageCount
		))

		local packetStartAt = preparePhase(
			player,
			"stress_packet_" .. scenario.key,
			"Packet",
			scenario,
			stressMessageCount,
			packetPayloadKbits,
			options
		)
		waitForServerTime(packetStartAt)
		sendPacketScenario(player, scenario, stressMessageCount)
		packetStressResults[index] = waitForPhaseResult(player, "stress_packet_" .. scenario.key, options.resultTimeoutSeconds)

		task.wait(1)

		print(string.format(
			"[PacketBenchmark] Starting %s network stress for %s (%d messages)",
			getRemoteSystemName(scenario),
			scenario.label,
			stressMessageCount
		))

		local remoteSystemName = getRemoteSystemName(scenario)
		local remoteStartAt = preparePhase(
			player,
			"stress_remote_" .. scenario.key,
			remoteSystemName,
			scenario,
			stressMessageCount,
			remotePayloadKbits,
			options
		)
		waitForServerTime(remoteStartAt)
		sendRemoteScenario(player, scenario, stressMessageCount)
		remoteStressResults[index] = waitForPhaseResult(player, "stress_remote_" .. scenario.key, options.resultTimeoutSeconds)

		task.wait(1)
	end

	return packetStressResults, remoteStressResults
end

local function runPacketBenchmark(player: Player, options)
	local scenarios = shared.getScenarios(options)

	if #scenarios == 0 then
		warn("[PacketBenchmark] No scenarios matched the requested filter")
		return
	end

	local codecProfiles = {}

	if options.runCodecProfile or options.runNetworkStress then
		for index, scenario in scenarios do
			print(string.format("[PacketBenchmark] Profiling local codec for %s", scenario.label))
			codecProfiles[index] = shared.profilePacketCodec(scenario, options.codecProfileCount)
		end
	end

	if options.runCodecProfile then
		printCodecProfileTable(scenarios, codecProfiles)
	end

	if options.runShortBurst then
		local packetResults, remoteResults = runShortBurst(player, scenarios, options)
		printPacketBenchmarkTables("Short Burst", scenarios, packetResults, remoteResults)
	end

	if options.runNetworkStress then
		print("[PacketBenchmark] Starting network stress phases")
		local packetStressResults, remoteStressResults = runNetworkStress(player, scenarios, codecProfiles, options)
		printPacketBenchmarkTables("Network Stress", scenarios, packetStressResults, remoteStressResults)
	end
end

local function runBenchmarkForPlayer(player: Player, rawOptions: any?)
	local options = shared.resolveOptions(rawOptions)

	if not options.runCodecProfile and not options.runShortBurst and not options.runNetworkStress then
		warn("[PacketBenchmark] Nothing to run: all phases are disabled")
		return
	end

	if options.startDelaySeconds > 0 then
		task.wait(options.startDelaySeconds)
	end

	if player.Parent ~= players then
		return
	end

	print("[PacketBenchmark] Settling baseline before measured phases")
	task.wait(1.5)

	runPacketBenchmark(player, options)
end

submitResultRemote.OnServerEvent:Connect(function(player: Player, result: any)
	if type(result) ~= "table" or type(result.phaseName) ~= "string" then
		return
	end

	local playerResults = phaseResultsByPlayer[player]

	if playerResults == nil then
		playerResults = {}
		phaseResultsByPlayer[player] = playerResults
	end

	playerResults[result.phaseName] = result :: PhaseResult
end)

startBenchmarkRemote.OnServerInvoke = function(player: Player, options: any?)
	if benchmarkInProgress then
		return false, "benchmark already running"
	end

	benchmarkInProgress = true

	task.spawn(function()
		local ok, errorMessage = pcall(runBenchmarkForPlayer, player, options)
		benchmarkInProgress = false

		if not ok then
			warn(string.format("[PacketBenchmark] Failed: %s", tostring(errorMessage)))
		end
	end)

	return true, "started"
end

players.PlayerRemoving:Connect(function(player: Player)
	phaseResultsByPlayer[player] = nil
end)
