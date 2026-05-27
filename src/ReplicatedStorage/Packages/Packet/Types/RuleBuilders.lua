--!strict
--!native

local RuleBuilders = {}

function RuleBuilders.fixed(name: string, descriptor: any, bytes: number, readMethod: string, writeMethod: string)
	return function(registry)
		local context = registry.Context
		local readRaw = context[readMethod]
		local writeRaw = context[writeMethod]

		local function readValue()
			return readRaw()
		end

		local function writeValue(value: any)
			context.Allocate(bytes)
			writeRaw(value)
		end

		registry.RegisterType(name, descriptor, readValue, writeValue)
	end
end

function RuleBuilders.staticList(name: string, descriptor: any, values: { any })
	return function(registry)
		local context = registry.Context
		local indices = {}

		for index, value in values do
			indices[value] = index
		end

		local function readValue()
			return values[context.ReadU8()]
		end

		local function writeValue(value: any)
			context.Allocate(1)
			context.WriteU8(indices[value] or 0)
		end

		registry.RegisterType(name, descriptor, readValue, writeValue)
	end
end

return table.freeze(RuleBuilders)
