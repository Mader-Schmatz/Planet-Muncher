--!strict
--!native
--!optimize 2
-- Lossless save format for the fill levels of a plot. No Roblox APIs.
--
-- Header: version u8, chunks per axis 3 x u8, changed chunk count u16.
-- Per changed chunk: index u16, mode u8, payload.
--   EATEN  no payload, every voxel is air
--   SPARSE 2 bits per voxel (full, air, partial), then one byte per partial voxel
--   RAW    one byte per voxel
-- Untouched chunks are not stored.

local ChunkMask = {}

local FORMAT_VERSION = 1
local CHUNK = 8
local CHUNK_VOXELS = CHUNK ^ 3
local HEADER_BYTES = 6
local CHUNK_HEADER_BYTES = 3
local STATE_BYTES = CHUNK_VOXELS / 4

local MODE_EATEN = 1
local MODE_SPARSE = 2
local MODE_RAW = 3

local STATE_FULL = 0
local STATE_AIR = 1
local STATE_PARTIAL = 2

local FULL_LEVEL = 255

ChunkMask.CHUNK = CHUNK

export type Size = { sizeX: number, sizeY: number, sizeZ: number }

function ChunkMask.chunkCount(size: Size): number
	return (size.sizeX / CHUNK) * (size.sizeY / CHUNK) * (size.sizeZ / CHUNK)
end

-- First voxel of a chunk.
function ChunkMask.chunkOrigin(size: Size, chunk: number): (number, number, number)
	local countX, countZ = size.sizeX / CHUNK, size.sizeZ / CHUNK
	return (chunk % countX) * CHUNK, (chunk // (countX * countZ)) * CHUNK, (chunk // countX % countZ) * CHUNK
end

local function readChunk(levels: buffer, size: Size, chunk: number, target: buffer): (number, number)
	local x0, y0, z0 = ChunkMask.chunkOrigin(size, chunk)
	local full, air = 0, 0
	local cursor = 0
	for y = y0, y0 + CHUNK - 1 do
		for z = z0, z0 + CHUNK - 1 do
			local row = x0 + size.sizeX * (z + size.sizeZ * y)
			for offset = 0, CHUNK - 1 do
				local level = buffer.readu8(levels, row + offset)
				buffer.writeu8(target, cursor, level)
				cursor += 1
				if level == FULL_LEVEL then
					full += 1
				elseif level == 0 then
					air += 1
				end
			end
		end
	end
	return full, air
end

function ChunkMask.encode(levels: buffer, size: Size): buffer
	local chunks = ChunkMask.chunkCount(size)
	local out = buffer.create(HEADER_BYTES + chunks * (CHUNK_HEADER_BYTES + CHUNK_VOXELS))
	local scratch = buffer.create(CHUNK_VOXELS)
	local cursor = HEADER_BYTES
	local stored = 0

	for chunk = 0, chunks - 1 do
		local full, air = readChunk(levels, size, chunk, scratch)
		if full == CHUNK_VOXELS then
			continue
		end
		stored += 1
		buffer.writeu16(out, cursor, chunk)
		local modeAt = cursor + 2
		cursor += CHUNK_HEADER_BYTES

		local partial = CHUNK_VOXELS - full - air
		if air == CHUNK_VOXELS then
			buffer.writeu8(out, modeAt, MODE_EATEN)
		elseif STATE_BYTES + partial < CHUNK_VOXELS then
			buffer.writeu8(out, modeAt, MODE_SPARSE)
			local levelAt = cursor + STATE_BYTES
			for group = 0, STATE_BYTES - 1 do
				local packed = 0
				for slot = 0, 3 do
					local level = buffer.readu8(scratch, group * 4 + slot)
					local state = STATE_FULL
					if level == 0 then
						state = STATE_AIR
					elseif level ~= FULL_LEVEL then
						state = STATE_PARTIAL
						buffer.writeu8(out, levelAt, level)
						levelAt += 1
					end
					packed += state * 4 ^ slot
				end
				buffer.writeu8(out, cursor + group, packed)
			end
			cursor = levelAt
		else
			buffer.writeu8(out, modeAt, MODE_RAW)
			buffer.copy(out, cursor, scratch)
			cursor += CHUNK_VOXELS
		end
	end

	buffer.writeu8(out, 0, FORMAT_VERSION)
	buffer.writeu8(out, 1, size.sizeX / CHUNK)
	buffer.writeu8(out, 2, size.sizeY / CHUNK)
	buffer.writeu8(out, 3, size.sizeZ / CHUNK)
	buffer.writeu16(out, 4, stored)

	local result = buffer.create(cursor)
	buffer.copy(result, 0, out, 0, cursor)
	return result
end

-- Returns the levels and the changed chunks. Errors on damaged data, so a broken save is never half loaded.
function ChunkMask.decode(data: buffer, size: Size): (buffer, { number })
	local length = buffer.len(data)
	assert(length >= HEADER_BYTES, "hole data too short")
	assert(buffer.readu8(data, 0) == FORMAT_VERSION, "unknown hole format")
	assert(
		buffer.readu8(data, 1) == size.sizeX / CHUNK
			and buffer.readu8(data, 2) == size.sizeY / CHUNK
			and buffer.readu8(data, 3) == size.sizeZ / CHUNK,
		"hole data has another plot size"
	)

	local levels = buffer.create(size.sizeX * size.sizeY * size.sizeZ)
	buffer.fill(levels, 0, FULL_LEVEL)
	local changed: { number } = {}
	local scratch = buffer.create(CHUNK_VOXELS)
	local chunks = ChunkMask.chunkCount(size)
	local cursor = HEADER_BYTES
	local previous = -1

	for _ = 1, buffer.readu16(data, 4) do
		assert(cursor + CHUNK_HEADER_BYTES <= length, "hole data truncated")
		local chunk = buffer.readu16(data, cursor)
		local mode = buffer.readu8(data, cursor + 2)
		cursor += CHUNK_HEADER_BYTES
		assert(chunk > previous and chunk < chunks, "invalid chunk index")
		previous = chunk

		if mode == MODE_EATEN then
			buffer.fill(scratch, 0, 0)
		elseif mode == MODE_SPARSE then
			local levelAt = cursor + STATE_BYTES
			assert(levelAt <= length, "hole data truncated")
			for group = 0, STATE_BYTES - 1 do
				local packed = buffer.readu8(data, cursor + group)
				for slot = 0, 3 do
					local state = packed % 4
					packed //= 4
					local level = FULL_LEVEL
					if state == STATE_AIR then
						level = 0
					elseif state == STATE_PARTIAL then
						assert(levelAt < length, "hole data truncated")
						level = buffer.readu8(data, levelAt)
						levelAt += 1
					end
					buffer.writeu8(scratch, group * 4 + slot, level)
				end
			end
			cursor = levelAt
		elseif mode == MODE_RAW then
			assert(cursor + CHUNK_VOXELS <= length, "hole data truncated")
			buffer.copy(scratch, 0, data, cursor, CHUNK_VOXELS)
			cursor += CHUNK_VOXELS
		else
			error("unknown chunk mode")
		end

		local x0, y0, z0 = ChunkMask.chunkOrigin(size, chunk)
		for y = 0, CHUNK - 1 do
			for z = 0, CHUNK - 1 do
				local row = x0 + size.sizeX * (z0 + z + size.sizeZ * (y0 + y))
				buffer.copy(levels, row, scratch, CHUNK * (z + CHUNK * y), CHUNK)
			end
		end
		table.insert(changed, chunk)
	end
	assert(cursor == length, "hole data has extra bytes")
	return levels, changed
end

return ChunkMask
