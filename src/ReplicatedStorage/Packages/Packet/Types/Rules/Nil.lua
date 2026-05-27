--!strict

return function(registry)
	local descriptor = ("Nil" :: any) :: nil

	local function readNil()
		return nil
	end

	local function writeNil(_value: nil)
	end

	registry.RegisterType("Nil", descriptor, readNil, writeNil)
	registry.RegisterAnyAlias(0, "nil", descriptor)
end
