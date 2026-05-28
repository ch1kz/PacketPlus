--!strict

local taskRunner = require(script.Parent.Task)

export type Signal<A... = ()> = {
	type: "Signal",
	previous: Connection<A...>,
	next: Connection<A...>,
	fire: (self: Signal<A...>, A...) -> (),
	connect: (self: Signal<A...>, func: (A...) -> ()) -> Connection<A...>,
	once: (self: Signal<A...>, func: (A...) -> ()) -> Connection<A...>,
	wait: (self: Signal<A...>) -> A...,
}

export type Connection<A... = ()> = {
	type: "Connection",
	previous: Connection<A...>,
	next: Connection<A...>,
	once: boolean,
	callback: ((A...) -> ())?,
	thread: thread?,
	disconnect: (self: Connection<A...>) -> (),
}

local signal = {} :: Signal<...any>
local connection = {} :: Connection<...any>

local function constructor<A...>(): Signal<A...>
	local signalObject = (setmetatable({}, signal) :: any) :: Signal<A...>
	signalObject.previous = signalObject :: any
	signalObject.next = signalObject :: any
	return signalObject
end

signal.__index = signal
signal.type = "Signal"

function signal:connect(func)
	local connectionObject = (setmetatable({}, connection) :: any) :: Connection

	connectionObject.previous = self.previous
	connectionObject.next = self :: any
	connectionObject.once = false
	connectionObject.callback = func

	self.previous.next = connectionObject
	self.previous = connectionObject

	return connectionObject
end

function signal:once(func)
	local connectionObject = (setmetatable({}, connection) :: any) :: Connection

	connectionObject.previous = self.previous
	connectionObject.next = self :: any
	connectionObject.once = true
	connectionObject.callback = func

	self.previous.next = connectionObject
	self.previous = connectionObject

	return connectionObject
end

function signal:wait()
	local connectionObject = (setmetatable({}, connection) :: any) :: Connection

	connectionObject.previous = self.previous
	connectionObject.next = self :: any
	connectionObject.once = true
	connectionObject.thread = coroutine.running()

	self.previous.next = connectionObject
	self.previous = connectionObject

	return coroutine.yield()
end

function signal:fire(...)
	local connectionObject = self.next

	while connectionObject.type == "Connection" do
		if connectionObject.callback then
			taskRunner:defer(connectionObject.callback, ...)
		else
			task.defer(connectionObject.thread :: thread, ...)
		end

		if connectionObject.once then
			connectionObject.previous.next = connectionObject.next
			connectionObject.next.previous = connectionObject.previous
		end

		connectionObject = connectionObject.next
	end
end

connection.__index = connection
connection.type = "Connection"

function connection:disconnect()
	self.previous.next = self.next
	self.next.previous = self.previous
end

return constructor
