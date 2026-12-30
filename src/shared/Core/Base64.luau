--!strict
--!native
--!optimize 2
-- Base64 for buffers, so hole data can be stored as a DataStore string. No Roblox APIs.

local Base64 = {}

local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local PAD = string.byte("=")

local ENCODE = buffer.fromstring(ALPHABET)
local DECODE = buffer.create(256)
buffer.fill(DECODE, 0, 255)
for value = 0, 63 do
	buffer.writeu8(DECODE, buffer.readu8(ENCODE, value), value)
end

function Base64.encode(data: buffer): string
	local length = buffer.len(data)
	local out = buffer.create(math.ceil(length / 3) * 4)
	local cursor = 0
	for at = 0, length - 1, 3 do
		local b1 = buffer.readu8(data, at)
		local b2 = if at + 1 < length then buffer.readu8(data, at + 1) else 0
		local b3 = if at + 2 < length then buffer.readu8(data, at + 2) else 0
		local bits = b1 * 65536 + b2 * 256 + b3
		buffer.writeu8(out, cursor, buffer.readu8(ENCODE, bits // 262144))
		buffer.writeu8(out, cursor + 1, buffer.readu8(ENCODE, bits // 4096 % 64))
		buffer.writeu8(out, cursor + 2, if at + 1 < length then buffer.readu8(ENCODE, bits // 64 % 64) else PAD)
		buffer.writeu8(out, cursor + 3, if at + 2 < length then buffer.readu8(ENCODE, bits % 64) else PAD)
		cursor += 4
	end
	return buffer.tostring(out)
end

function Base64.decode(text: string): buffer
	local source = buffer.fromstring(text)
	local length = buffer.len(source)
	assert(length % 4 == 0, "invalid base64 length")
	local padding = 0
	if length > 0 and buffer.readu8(source, length - 1) == PAD then
		padding = if buffer.readu8(source, length - 2) == PAD then 2 else 1
	end
	local outLength = length / 4 * 3 - padding
	local out = buffer.create(outLength)
	local cursor = 0
	for at = 0, length - 1, 4 do
		local bits = 0
		for offset = 0, 3 do
			local value = 0
			if at + offset < length - padding then
				value = buffer.readu8(DECODE, buffer.readu8(source, at + offset))
				assert(value < 64, "invalid base64 character")
			end
			bits = bits * 64 + value
		end
		for shift = 0, 2 do
			if cursor < outLength then
				buffer.writeu8(out, cursor, bits // 256 ^ (2 - shift) % 256)
				cursor += 1
			end
		end
	end
	return out
end

return Base64
