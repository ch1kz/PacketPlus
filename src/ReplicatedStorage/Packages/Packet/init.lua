--!strict

--[[
	Signed:
		S8   1 byte   minimum: -128          maximum: 127
		S16  2 bytes  minimum: -32768        maximum: 32767
		S24  3 bytes  minimum: -8388608      maximum: 8388607
		S32  4 bytes  minimum: -2147483648   maximum: 2147483647

	Unsigned:
		U8   1 byte   minimum: 0             maximum: 255
		U16  2 bytes  minimum: 0             maximum: 65535
		U24  3 bytes  minimum: 0             maximum: 16777215
		U32  4 bytes  minimum: 0             maximum: 4294967295

	Floating-point types

		F16  2 bytes  exact integer range: +/-2048              finite range: +/-65520
		F24  3 bytes  exact integer range: +/-262144            finite range: +/-4294959104
		F32  4 bytes  exact integer range: +/-16777216          finite range: +/-170141183460469231731687303715884105728
		F64  8 bytes  exact integer range: +/-9007199254740992  finite range: huge
]]

local Packet = require(script.Packet)
local PacketFactory = require(script.PacketFactory)
local Runtime = require(script.Runtime)
local Types = require(script.Types)

export type Packet<A... = (), B... = ()> = Packet.Packet<A..., B...>
export type Config = PacketFactory.PacketConfig

type t = {
	globalDebug: boolean,
	debug: any,
	Optional: (valueType: any) -> any,
	Or: (...any) -> any,
	Enum: (enumType: any) -> EnumItem,
	Map: (keyType: any, valueType: any) -> any,
	Array: (valueType: any) -> any,
	Nil: nil,

	NumberS8: number,
	NumberS16: number,
	NumberS24: number,
	NumberS32: number,

	NumberU8: number,
	NumberU16: number,
	NumberU24: number,
	NumberU32: number,

	NumberF16: number,
	NumberF24: number,
	NumberF32: number,
	NumberF64: number,

	String: string,
	StringLong: string,

	Buffer: buffer,
	BufferLong: buffer,

	Instance: Instance,

	Boolean8: boolean,

	NumberRange: NumberRange,
	BrickColor: BrickColor,
	Color3: Color3,
	UDim: UDim,
	UDim2: UDim2,
	Rect: Rect,

	Vector2S16: Vector2,
	Vector2F24: Vector2,
	Vector2F32: Vector2,

	Vector3S16: Vector3,
	Vector3F24: Vector3,
	Vector3F32: Vector3,

	NumberU4: { number },

	BooleanNumber: { Boolean: boolean, Number: number },
	Boolean1: { boolean },

	CFrameF24U8: CFrame,
	CFrameF32U8: CFrame,
	CFrameF32U16: CFrame,

	Region3: Region3,

	NumberSequence: NumberSequence,
	ColorSequence: ColorSequence,

	Characters: string,

	EnumItem: EnumItem,

	Any: any,
}

Runtime.start()

local exports = table.clone(Types.Types) :: t
exports.debug = Runtime.debug

return setmetatable(exports, {
	__call = PacketFactory.constructor,
	__index = function(_, key)
		if key == "globalDebug" then
			return Runtime.debug.global
		end

		return nil
	end,
	__newindex = function(_, key, value)
		if key == "globalDebug" then
			Runtime.debug.global = value == true
			return
		end

		rawset(exports, key, value)
	end,
})
