-- NNUE_Loader.lua
-- Loads LNNUE-CHUNKS-1 tensors (see tools/convert_chunks.py) from a manifest + binary chunks.
--
-- STATUS: NOT TESTED IN A ROBLOX RUNTIME. The integer decoding in this file was
-- unit-tested in plain Lua with synthetic data (see docs/final-integration-report.md).
-- Transport is injected by the caller:
--   executor/HttGet environments: fetchBinary = function(url) return game:HttpGet(url, true) end
--   official Roblox client:       fetchBinary = function(url) return HttpService:GetAsync(url, true) end
-- NOTE: this decode-only loader is kept for reference/testing. Production
-- inference lives in NNUE_Inference.lua (same directory), which keeps the
-- payload as a binary string instead of decoding to number tables, and is
-- embedded into RoChess.lua. It was validated bit-exactly against Stockfish.

local NNUE_Loader = {}

local function readU16LE(s, i)
	local b1, b2 = string.byte(s, i, i + 1)
	return b1 + b2 * 256
end

local function readI16LE(s, i)
	local v = readU16LE(s, i)
	if v >= 32768 then
		v = v - 65536
	end
	return v
end

local function readI32LE(s, i)
	local b1, b2, b3, b4 = string.byte(s, i, i + 3)
	local v = b1 + b2 * 256 + b3 * 65536 + b4 * 16777216
	if v >= 2147483648 then
		v = v - 4294967296
	end
	return v
end

-- Decode `count` little-endian signed integers starting at byte offset `offset` (0-based) in `s`.
function NNUE_Loader.decodeInts(s, dtype, offset, count)
	local out = {}
	if dtype == "int8" then
		for k = 1, count do
			local b = string.byte(s, offset + k)
			if b >= 128 then
				b = b - 256
			end
			out[k] = b
		end
	elseif dtype == "int16" then
		for k = 1, count do
			out[k] = readI16LE(s, offset + (k - 1) * 2 + 1)
		end
	elseif dtype == "int32" then
		for k = 1, count do
			out[k] = readI32LE(s, offset + (k - 1) * 4 + 1)
		end
	else
		error("NNUE_Loader: unsupported dtype " .. tostring(dtype))
	end
	return out
end

-- manifest: decoded manifest table.
-- fetchChunk(fileName) -> binary string for that chunk.
-- Returns map tensorName -> { dtype=..., shape={...}, data={flat numbers} }.
function NNUE_Loader.loadTensors(manifest, fetchChunk)
	assert(manifest and manifest.format == "LNNUE-CHUNKS-1", "NNUE_Loader: bad manifest format")
	local parts = {}
	for _, chunk in ipairs(manifest.chunks) do
		local data = fetchChunk(chunk.file)
		assert(type(data) == "string", "NNUE_Loader: chunk fetch returned non-string for " .. tostring(chunk.file))
		parts[#parts + 1] = data
	end
	local payload = table.concat(parts)
	assert(#payload == manifest.total_size, "NNUE_Loader: payload size mismatch")

	local tensors = {}
	for _, t in ipairs(manifest.tensors) do
		local count = 1
		for _, d in ipairs(t.shape) do
			count = count * d
		end
		assert(count == t.elements, "NNUE_Loader: shape/elements mismatch for " .. tostring(t.name))
		tensors[t.name] = {
			dtype = t.dtype,
			shape = t.shape,
			data = NNUE_Loader.decodeInts(payload, t.dtype, t.offset, count),
		}
	end
	return tensors
end

-- Convenience: fetch manifest JSON text, decode it with the caller's JSON decoder
-- (HttpService:JSONDecode in Roblox), then load all tensors.
function NNUE_Loader.loadFromUrls(manifestUrl, baseUrl, fetchText, fetchBinary, jsonDecode)
	assert(type(fetchText) == "function" and type(fetchBinary) == "function" and type(jsonDecode) == "function",
		"NNUE_Loader: fetchText, fetchBinary and jsonDecode functions are required")
	local manifest = jsonDecode(fetchText(manifestUrl))
	return NNUE_Loader.loadTensors(manifest, function(file)
		return fetchBinary(baseUrl .. file)
	end)
end

return NNUE_Loader
