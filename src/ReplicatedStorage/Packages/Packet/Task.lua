--!strict

export type Task = {
	Type: "Task",
	Spawn: (self: Task, func: (...any) -> (), ...any) -> thread,
	Defer: (self: Task, func: (...any) -> (), ...any) -> thread,
	Delay: (self: Task, duration: number, func: (...any) -> (), ...any) -> thread,
}

local Task = {} :: Task
local threads = {} :: { thread }

local function Call(func: (...any) -> (), ...)
	func(...)
	table.insert(threads, coroutine.running())
end

local function Thread()
	while true do
		Call(coroutine.yield())
	end
end

Task.Type = "Task"

function Task:Spawn(func, ...)
	return task.spawn(table.remove(threads) or task.spawn(Thread), func, ...)
end

function Task:Defer(func, ...)
	return task.defer(table.remove(threads) or task.spawn(Thread), func, ...)
end

function Task:Delay(duration, func, ...)
	return task.delay(duration, table.remove(threads) or task.spawn(Thread), func, ...)
end

return Task
