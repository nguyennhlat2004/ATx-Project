-- =====================================================================
--  NNUE inference (Stockfish 19 net, exact port - see nnue-pipeline/)
--  Weights are downloaded at runtime from this repo:
--    nnue-pipeline/chunks/manifest.json + chunk_0000.bin .. chunk_0109.bin
--  (110 chunks, ~115MB total, LNNUE-CHUNKS-1 format). While downloading
--  (or if the download fails) the engine falls back to the built-in
--  material+PST evaluation and the status line says so loudly.
-- =====================================================================
local NNUE = (function()
-- NNUE_Inference.lua
-- Exact Stockfish 19 NNUE inference (net nn-1a298aa575a0) in pure Lua/Luau.
--
-- Semantics mirror sf_19 source (scalar/native order) and were validated
-- bit-exactly against Stockfish and the Python reference (nnue_ref.py):
--   features   HalfKAv2_hm (PSQ 22528) + FullThreats (59808) + PP_3Wide (4560)
--   transformer acc = biases + sum(feature rows); pair-product /512; PSQT diff/2
--   stack       fc0 1024->32 [SqrClippedReLU(wsb=7) | ClippedReLU(wsb=7)] 64
--               fc1 64->32   [SqrClippedReLU(wsb=6) | ClippedReLU(wsb=6)] -> concat 128
--               fc2 128->1 + skip (fc0[30]-fc0[31]); positional = trunc(fwd*9600/16384)
--   value       trunc(psqt/16) + trunc(positional/16), side-to-move internal units
--
-- Weights stay in one concatenated binary string (the LNNUE-CHUNKS-1 payload);
-- rows are read on demand with string.byte. Only small tensors (biases, FC
-- layers) are decoded into Lua tables at init. The FT accumulator (+PSQT) is
-- maintained incrementally: refresh() rebuilds it, sync() diffs feature lists.
--
-- Board format (bd): table indexed by square 0..63 (a1=0 .. h8=63);
--   bd[sq] = pc encoded as color*8+type, type: P=1 N=2 B=3 R=4 Q=5 K=6,
--   color 0 = white, 1 = black; 0/nil = empty.
--
-- Transport is injected: the caller downloads the manifest + chunks, builds
-- the payload string, and calls NNUE.init(payload, offsets) where offsets maps
-- tensor name -> 0-based byte offset (from the manifest).

local NNUE = {}

-- ============================ constants ============================
local L1 = 1024
local PSQT_BUCKETS = 8
local THREAT_DIMS = 59808
local PAIR_DIMS = 4560
local PSQ_DIMS = 22528

local function ptype(pc) return pc % 8 end
local function pcolor(pc) return pc >= 8 and 1 or 0 end

-- HalfKA PSI tables, indexed [persp 0/1][pc]
local PSI = {
  { [1]=0, [2]=128, [3]=256, [4]=384, [5]=512, [6]=640,
    [9]=64, [10]=192, [11]=320, [12]=448, [13]=576, [14]=640 },
  { [1]=64, [2]=192, [3]=320, [4]=448, [5]=576, [6]=640,
    [9]=0, [10]=128, [11]=256, [12]=384, [13]=512, [14]=640 },
}
local KB_VAL = {
  28,29,30,31,31,30,29,28,
  24,25,26,27,27,26,25,24,
  20,21,22,23,23,22,21,20,
  16,17,18,19,19,18,17,16,
  12,13,14,15,15,14,13,12,
   8, 9,10,11,11,10, 9, 8,
   4, 5, 6, 7, 7, 6, 5, 4,
   0, 1, 2, 3, 3, 2, 1, 0,
} -- indexed 1..64 (square+1)

-- xor with k in {0,7,56,63}: flips file (k%8==7) and/or rank (k>=8)
local function applyXor(sq, k)
  if k == 0 then return sq end
  local f = sq % 8
  local r = (sq - f) / 8
  if k % 8 == 7 then f = 7 - f end
  if k >= 8 then r = 7 - r end
  return r * 8 + f
end

local function hkOrient(ksq) -- HalfKA OrientTBL: file a-d -> 7, e-h -> 0
  return (ksq % 8) < 4 and 7 or 0
end
local function ftOrient(ksq) -- FullThreats OrientTBL: file a-d -> 0, e-h -> 7
  return (ksq % 8) <= 3 and 0 or 7
end

local function hkIndex(persp, sq, pc, ksq)
  local flip = 56 * persp
  return applyXor(applyXor(sq, hkOrient(ksq)), flip)
      + PSI[persp + 1][pc]
      + KB_VAL[applyXor(ksq, flip) + 1] * 704
end

-- ============================ attack tables ============================
local KNIGHT_D = {{1,2},{2,1},{-1,2},{-2,1},{1,-2},{2,-1},{-1,-2},{-2,-1}}
local KING_D = {{1,0},{-1,0},{0,1},{0,-1},{1,1},{1,-1},{-1,1},{-1,-1}}
local DIAG_D = {{1,1},{1,-1},{-1,1},{-1,-1}}
local STR_D = {{1,0},{-1,0},{0,1},{0,-1}}

local function pseudoAttacks(pc, sq)
  local pt = ptype(pc)
  local f = sq % 8
  local r = (sq - f) / 8
  local out = {}
  local n = 0
  local function push(nf, nr)
    if nf >= 0 and nf < 8 and nr >= 0 and nr < 8 then
      n = n + 1
      out[n] = nr * 8 + nf
    end
  end
  if pt == 1 then
    local dr = pcolor(pc) == 0 and 1 or -1
    push(f - 1, r + dr)
    push(f + 1, r + dr)
  elseif pt == 2 then
    for i = 1, 8 do push(f + KNIGHT_D[i][1], r + KNIGHT_D[i][2]) end
  elseif pt == 6 then
    for i = 1, 8 do push(f + KING_D[i][1], r + KING_D[i][2]) end
  else
    local dirs = (pt == 3) and DIAG_D or (pt == 4) and STR_D or nil
    local function ray(dirs, nd)
      for i = 1, nd do
        local df, dr = dirs[i][1], dirs[i][2]
        local nf, nr = f + df, r + dr
        while nf >= 0 and nf < 8 and nr >= 0 and nr < 8 do
          n = n + 1
          out[n] = nr * 8 + nf
          nf = nf + df
          nr = nr + dr
        end
      end
    end
    if dirs then
      ray(dirs, 4)
    else -- queen
      ray(DIAG_D, 4)
      ray(STR_D, 4)
    end
  end
  return out
end

local ALL_PIECES = {1, 2, 3, 4, 5, 6, 9, 10, 11, 12, 13, 14}
local NUM_VALID = { [1]=4, [2]=10, [3]=8, [4]=8, [5]=10,
                    [9]=4, [10]=10, [11]=8, [12]=8, [13]=10 }
local MAP = {
  {-1, 0,-1, 1,-1,-1},
  { 0, 1, 2, 3, 4,-1},
  { 0, 1, 2, 3,-1,-1},
  { 0, 1, 2, 3,-1,-1},
  { 0, 1, 2, 3, 4,-1},
  {-1,-1,-1,-1,-1,-1},
}

-- Threat tables: OFFSETS[pc][from], LUT1[ao][bo] = {v_from<to, v_from>=to}, LUT2[ao][from][to]
local OFFSETS, LUT1, LUT2 = {}, {}, {}
do
  local PA = {}
  for _, pc in ipairs(ALL_PIECES) do
    PA[pc] = {}
    for sq = 0, 63 do PA[pc][sq] = pseudoAttacks(pc, sq) end
  end
  local cumOffT, cumPieceOff, cumulative = {}, {}, 0
  for _, pc in ipairs(ALL_PIECES) do
    OFFSETS[pc] = {}
    local cum = 0
    local pt = ptype(pc)
    for fo = 0, 63 do
      OFFSETS[pc][fo] = cum
      if pt ~= 1 then
        cum = cum + #PA[pc][fo]
      elseif fo >= 8 and fo <= 55 then
        cum = cum + #PA[pc][fo]
      end
    end
    cumPieceOff[pc] = cum
    cumOffT[pc] = cumulative
    cumulative = cumulative + (NUM_VALID[pc] or 0) * cum
  end
  assert(cumulative == THREAT_DIMS, "threat dims mismatch")
  for _, ao in ipairs(ALL_PIECES) do
    LUT1[ao] = {}
    local at = ptype(ao)
    for _, bo in ipairs(ALL_PIECES) do
      local bt = ptype(bo)
      local sameType = at == bt
      local enemy = sameType and ((ao >= 8) ~= (bo >= 8))
      local semi = sameType and (enemy or at ~= 1)
      local m = MAP[at][bt]
      local excl = m < 0
      local feat = cumOffT[ao] + (pcolor(bo) * ((NUM_VALID[ao] or 0) / 2) + m) * cumPieceOff[ao]
      LUT1[ao][bo] = {
        excl and THREAT_DIMS or feat,
        (excl or semi) and THREAT_DIMS or feat,
      }
    end
  end
  for _, pc in ipairs(ALL_PIECES) do
    LUT2[pc] = {}
    for fo = 0, 63 do
      local lst = PA[pc][fo]
      local row = {}
      for to = 0, 63 do
        local c = 0
        for i = 1, #lst do
          if lst[i] < to then c = c + 1 end
        end
        row[to] = c
      end
      LUT2[pc][fo] = row
    end
  end
end

local function threatIndex(persp, attacker, from, to, attacked, ksq)
  local ori = ftOrient(ksq)
  if persp == 1 then ori = ori + 56 end -- ori is 0 or 7; xor with 56 == +56
  local fo = applyXor(from, ori)
  local toO = applyXor(to, ori)
  local ao, bo = attacker, attacked
  if persp == 1 then
    ao = ao >= 8 and ao - 8 or ao + 8
    bo = bo >= 8 and bo - 8 or bo + 8
  end
  local lut = LUT1[ao][bo]
  local i1 = (fo < toO) and lut[2] or lut[1]
  if i1 >= THREAT_DIMS then return nil end
  return i1 + OFFSETS[ao][fo] + LUT2[ao][fo][toO]
end

-- ============================ payload access ============================
local PAYLOAD = nil
local O = {} -- tensor name -> 1-based byte offset in PAYLOAD
local FT_BIAS = nil -- table 1..1024
local STACKS = nil -- [1..8] of {fc0b, fc0w[32][1024], fc1b, fc1w[32][64], fc2b, fc2w[128]}

local function readI32(pos)
  local b1, b2, b3, b4 = string.byte(PAYLOAD, pos, pos + 3)
  local v = b1 + b2 * 256 + b3 * 65536 + b4 * 16777216
  if v >= 2147483648 then v = v - 4294967296 end
  return v
end

local function readI16(pos)
  local b1, b2 = string.byte(PAYLOAD, pos, pos + 1)
  local v = b1 + b2 * 256
  if v >= 32768 then v = v - 65536 end
  return v
end

local S8 = {}
for i = 0, 255 do S8[i] = i >= 128 and (i - 256) or i end

local function rowI8signed(pos, count)
  local t = {string.byte(PAYLOAD, pos, pos + count - 1)}
  for j = 1, count do t[j] = S8[t[j]] end
  return t
end

-- acc[j] += sign * row (1024 int8 at byte pos)
local function addRowI8(acc, pos, sign)
  local t = {string.byte(PAYLOAD, pos, pos + 1023)}
  if sign > 0 then
    for j = 1, 1024 do acc[j] = acc[j] + S8[t[j]] end
  else
    for j = 1, 1024 do acc[j] = acc[j] - S8[t[j]] end
  end
end

-- acc[j] += sign * row (1024 int16 at byte pos)
local function addRowI16(acc, pos, sign)
  local t = {string.byte(PAYLOAD, pos, pos + 2047)}
  if sign > 0 then
    for j = 1, 1024 do
      local v = t[2 * j - 1] + t[2 * j] * 256
      if v >= 32768 then v = v - 65536 end
      acc[j] = acc[j] + v
    end
  else
    for j = 1, 1024 do
      local v = t[2 * j - 1] + t[2 * j] * 256
      if v >= 32768 then v = v - 65536 end
      acc[j] = acc[j] - v
    end
  end
end

-- psqt8[b] += sign * the 8 int32 PSQT values at byte pos
local function addPsqt8(psqt8, pos, sign)
  local t = {string.byte(PAYLOAD, pos, pos + 31)}
  for b = 1, 8 do
    local k = (b - 1) * 4
    local v = t[k + 1] + t[k + 2] * 256 + t[k + 3] * 65536 + t[k + 4] * 16777216
    if v >= 2147483648 then v = v - 4294967296 end
    if sign > 0 then psqt8[b] = psqt8[b] + v else psqt8[b] = psqt8[b] - v end
  end
end

-- ============================ state ============================
local ST = {
  acc = { {}, {} },        -- [persp+1][1..1024]
  psqt = { {}, {} },       -- [persp+1][1..8]
  lists = { nil, nil },    -- [persp+1] = {psq=..., thr=..., pair=...}
  pieceCount = 0,
  material = 0,
  valid = false,
}
for p = 1, 2 do
  for j = 1, 1024 do ST.acc[p][j] = 0 end
  for b = 1, 8 do ST.psqt[p][b] = 0 end
end

local function applyFeature(persp, setName, f, sign)
  local p = persp + 1
  if setName == "psq" then
    addRowI16(ST.acc[p], O["ft.psq_weights"] + f * 2048, sign)
    addPsqt8(ST.psqt[p], O["ft.psqt"] + f * 32, sign)
  elseif setName == "thr" then
    addRowI8(ST.acc[p], O["ft.threat_weights"] + f * 1024, sign)
    addPsqt8(ST.psqt[p], O["ft.threat_psqt"] + f * 32, sign)
  else -- pair: f is global index (with THREAT_DIMS base)
    local lf = f - THREAT_DIMS
    addRowI8(ST.acc[p], O["ft.pair_weights"] + lf * 1024, sign)
    addPsqt8(ST.psqt[p], O["ft.pair_psqt"] + lf * 32, sign)
  end
end

-- Applies the diff oldList -> newList. If recAdd/recRem are given, appends
-- every applied feature index so the change can be replayed inversely.
local function diffApply(persp, setName, oldList, newList, recAdd, recRem)
  local cnt = {}
  for i = 1, #oldList do
    local f = oldList[i]
    cnt[f] = (cnt[f] or 0) + 1
  end
  for i = 1, #newList do
    local f = newList[i]
    local c = cnt[f]
    if c and c > 0 then
      cnt[f] = c - 1
    else
      applyFeature(persp, setName, f, 1)
      if recAdd then recAdd[#recAdd + 1] = f end
    end
  end
  for f, c in pairs(cnt) do
    for _ = 1, c do
      applyFeature(persp, setName, f, -1)
      if recRem then recRem[#recRem + 1] = f end
    end
  end
end

-- ============================ extraction ============================
local MAT_W = { [1]=1, [2]=3, [3]=3, [4]=5, [5]=9 }

local function extract(bd)
  local pieces = {}
  local np = 0
  local ksq = {}
  local cnt, material = 0, 0
  for sq = 0, 63 do
    local pc = bd[sq]
    if pc and pc ~= 0 then
      np = np + 1
      pieces[np] = {sq, pc}
      cnt = cnt + 1
      local pt = ptype(pc)
      if pt == 6 then
        ksq[pcolor(pc)] = sq
      else
        material = material + MAT_W[pt]
      end
    end
  end

  local lists = { {}, {} }
  for p = 0, 1 do lists[p + 1] = {psq = {}, thr = {}, pair = {}} end

  -- PSQ features
  for i = 1, np do
    local sq, pc = pieces[i][1], pieces[i][2]
    for p = 0, 1 do
      local l = lists[p + 1].psq
      l[#l + 1] = hkIndex(p, sq, pc, ksq[p])
    end
  end

  -- target test helpers
  local function isPawnTarget(pc) local t = ptype(pc); return t == 2 or t == 4 end
  local function isMinorTarget(pc) local t = ptype(pc); return t >= 1 and t <= 4 end
  local function isQueenTarget(pc) local t = ptype(pc); return t >= 1 and t <= 5 end

  -- threats
  for i = 1, np do
    local sq, pc = pieces[i][1], pieces[i][2]
    local pt = ptype(pc)
    local f = sq % 8
    local r = (sq - f) / 8
    if pt == 1 then
      local dr = pcolor(pc) == 0 and 1 or -1
      for df = -1, 1, 2 do
        local nf, nr = f + df, r + dr
        if nf >= 0 and nf < 8 and nr >= 0 and nr < 8 then
          local to = nr * 8 + nf
          local attacked = bd[to]
          if attacked and attacked ~= 0 and isPawnTarget(attacked) then
            for p = 0, 1 do
              local idx = threatIndex(p, pc, sq, to, attacked, ksq[p])
              if idx then
                local l = lists[p + 1].thr
                l[#l + 1] = idx
              end
            end
          end
        end
      end
    elseif pt >= 2 and pt <= 5 then
      local queenSet = (pt == 2 or pt == 5)
      local function consider(to)
        local attacked = bd[to]
        if not attacked or attacked == 0 then return end
        if queenSet then
          if not isQueenTarget(attacked) then return end
        else
          if not isMinorTarget(attacked) then return end
        end
        for p = 0, 1 do
          local idx = threatIndex(p, pc, sq, to, attacked, ksq[p])
          if idx then
            local l = lists[p + 1].thr
            l[#l + 1] = idx
          end
        end
      end
      if pt == 2 then
        for i2 = 1, 8 do
          local nf, nr = f + KNIGHT_D[i2][1], r + KNIGHT_D[i2][2]
          if nf >= 0 and nf < 8 and nr >= 0 and nr < 8 then consider(nr * 8 + nf) end
        end
      else
        local function ray(dirs)
          for i2 = 1, 4 do
            local df, dr = dirs[i2][1], dirs[i2][2]
            local nf, nr = f + df, r + dr
            while nf >= 0 and nf < 8 and nr >= 0 and nr < 8 do
              local to = nr * 8 + nf
              consider(to)
              if bd[to] and bd[to] ~= 0 then break end
              nf = nf + df
              nr = nr + dr
            end
          end
        end
        if pt == 3 then ray(DIAG_D)
        elseif pt == 4 then ray(STR_D)
        else ray(DIAG_D); ray(STR_D) end
      end
    end
  end

  -- pawn pairs
  local pawns = {}
  local nwn = 0
  for i = 1, np do
    local sq, pc = pieces[i][1], pieces[i][2]
    if ptype(pc) == 1 then
      nwn = nwn + 1
      pawns[nwn] = {sq % 8, pcolor(pc), sq}
    end
  end
  for p = 0, 1 do
    local ori = ftOrient(ksq[p])
    if p == 1 then ori = ori + 56 end
    local l = lists[p + 1].pair
    for i = 1, nwn do
      local fi, ci, si = pawns[i][1], pawns[i][2], pawns[i][3]
      local ida = 48 * ((ci == p) and 0 or 1) + (applyXor(si, ori) - 8)
      for j = i + 1, nwn do
        local fj, cj, sj = pawns[j][1], pawns[j][2], pawns[j][3]
        if math.abs(fi - fj) <= 1 then
          local idb = 48 * ((cj == p) and 0 or 1) + (applyXor(sj, ori) - 8)
          local hi, lo = ida, idb
          if idb > ida then hi, lo = idb, ida end
          l[#l + 1] = THREAT_DIMS + hi * (hi - 1) / 2 + lo
        end
      end
    end
  end

  return lists, cnt, material
end

-- ============================ public API ============================
function NNUE.init(payload, offsets0)
  assert(type(payload) == "string", "NNUE.init: payload must be a string")
  PAYLOAD = payload
  O = {}
  for name, off in pairs(offsets0) do O[name] = off + 1 end
  -- FT biases
  FT_BIAS = {}
  local bp = O["ft.biases"]
  for j = 1, 1024 do FT_BIAS[j] = readI16(bp + (j - 1) * 2) end
  -- stack FC tables
  STACKS = {}
  for s = 0, 7 do
    local pre = "stack" .. s .. "."
    local fc0b, fc1b = {}, {}
    for o = 1, 32 do
      fc0b[o] = readI32(O[pre .. "fc0.biases"] + (o - 1) * 4)
      fc1b[o] = readI32(O[pre .. "fc1.biases"] + (o - 1) * 4)
    end
    local fc0w = {}
    for o = 1, 32 do
      fc0w[o] = rowI8signed(O[pre .. "fc0.weights"] + (o - 1) * 1024, 1024)
    end
    local fc1w = {}
    for o = 1, 32 do
      fc1w[o] = rowI8signed(O[pre .. "fc1.weights"] + (o - 1) * 64, 64)
    end
    local fc2w = rowI8signed(O[pre .. "fc2.weights"], 128)
    STACKS[s + 1] = {
      fc0b = fc0b, fc0w = fc0w,
      fc1b = fc1b, fc1w = fc1w,
      fc2b = readI32(O[pre .. "fc2.biases"]),
      fc2w = fc2w,
    }
  end
  NNUE.ready = true
  ST.valid = false
end

function NNUE.refresh(bd)
  if not NNUE.ready then return false end
  for p = 1, 2 do
    local acc = ST.acc[p]
    for j = 1, 1024 do acc[j] = FT_BIAS[j] end
    for b = 1, 8 do ST.psqt[p][b] = 0 end
  end
  local lists, cnt, material = extract(bd)
  for p = 0, 1 do
    local L = lists[p + 1]
    for i = 1, #L.psq do applyFeature(p, "psq", L.psq[i], 1) end
    for i = 1, #L.thr do applyFeature(p, "thr", L.thr[i], 1) end
    for i = 1, #L.pair do applyFeature(p, "pair", L.pair[i], 1) end
  end
  ST.lists = lists
  ST.pieceCount = cnt
  ST.material = material
  ST.valid = true
  return true
end

-- Incrementally updates the accumulator to match bd. Returns a change
-- record that NNUE.undoSync() can replay to restore the previous state
-- (no re-extraction needed on the way back, e.g. search unmake).
function NNUE.sync(bd)
  if not NNUE.ready then return nil end
  if not ST.valid then
    NNUE.refresh(bd)
    return { full = true }
  end
  local lists, cnt, material = extract(bd)
  local rec = {
    full = false,
    oldLists = ST.lists,
    prevCount = ST.pieceCount,
    prevMaterial = ST.material,
    added = { {psq = {}, thr = {}, pair = {}}, {psq = {}, thr = {}, pair = {}} },
    removed = { {psq = {}, thr = {}, pair = {}}, {psq = {}, thr = {}, pair = {}} },
  }
  for p = 0, 1 do
    local oldL, newL = ST.lists[p + 1], lists[p + 1]
    local ra, rr = rec.added[p + 1], rec.removed[p + 1]
    diffApply(p, "psq", oldL.psq, newL.psq, ra.psq, rr.psq)
    diffApply(p, "thr", oldL.thr, newL.thr, ra.thr, rr.thr)
    diffApply(p, "pair", oldL.pair, newL.pair, ra.pair, rr.pair)
  end
  ST.lists = lists
  ST.pieceCount = cnt
  ST.material = material
  return rec
end

function NNUE.undoSync(rec)
  if not rec then return end
  if rec.full then
    ST.valid = false
    ST.lists = {nil, nil}
    return
  end
  for p = 0, 1 do
    local ra, rr = rec.added[p + 1], rec.removed[p + 1]
    for i = 1, #ra.psq do applyFeature(p, "psq", ra.psq[i], -1) end
    for i = 1, #ra.thr do applyFeature(p, "thr", ra.thr[i], -1) end
    for i = 1, #ra.pair do applyFeature(p, "pair", ra.pair[i], -1) end
    for i = 1, #rr.psq do applyFeature(p, "psq", rr.psq[i], 1) end
    for i = 1, #rr.thr do applyFeature(p, "thr", rr.thr[i], 1) end
    for i = 1, #rr.pair do applyFeature(p, "pair", rr.pair[i], 1) end
  end
  ST.lists = rec.oldLists
  ST.pieceCount = rec.prevCount
  ST.material = rec.prevMaterial
end

local function tdiv(a, b)
  local q = math.floor(math.abs(a) / math.abs(b))
  if (a < 0) ~= (b < 0) then return -q end
  return q
end

local TBUF = {}
for j = 1, 1024 do TBUF[j] = 0 end
local NZL = {}
local F0, F1, CONCAT = {}, {}, {}
for j = 1, 128 do CONCAT[j] = 0 end

-- forward pass; stm = 0 (white) or 1 (black). Returns internal units (stm-relative).
function NNUE.evaluate(stm)
  if not NNUE.ready or not ST.valid then return nil end
  local bucket = math.floor((ST.pieceCount - 1) / 4)
  local psqt = tdiv(ST.psqt[stm + 1][bucket + 1] - ST.psqt[2 - stm][bucket + 1], 2)

  local orders = {stm, 1 - stm}
  local nnz = 0
  for pidx = 0, 1 do
    local acc = ST.acc[orders[pidx + 1] + 1]
    local base = pidx * 512
    for j = 1, 512 do
      local s0 = acc[j]
      if s0 < 0 then s0 = 0 elseif s0 > 255 then s0 = 255 end
      local s1 = acc[j + 512]
      if s1 < 0 then s1 = 0 elseif s1 > 255 then s1 = 255 end
      local tv = math.floor(s0 * s1 / 512)
      local idx = base + j
      TBUF[idx] = tv
      if tv ~= 0 then
        nnz = nnz + 1
        NZL[nnz] = idx
      end
    end
  end

  local st = STACKS[bucket + 1]
  local fc0w, fc0b = st.fc0w, st.fc0b
  for o = 1, 32 do
    local row = fc0w[o]
    local s = fc0b[o]
    for k = 1, nnz do
      local j = NZL[k]
      s = s + row[j] * TBUF[j]
    end
    F0[o] = s
  end
  for i = 1, 32 do
    local x = F0[i]
    local sq = math.floor((x * x) / 2097152) -- >> 21
    CONCAT[i] = sq > 127 and 127 or sq
    local c = math.floor(x / 128) -- arithmetic >> 7
    CONCAT[32 + i] = c < 0 and 0 or (c > 127 and 127 or c)
  end
  local fc1w, fc1b = st.fc1w, st.fc1b
  for o = 1, 32 do
    local row = fc1w[o]
    local s = fc1b[o]
    for j = 1, 64 do s = s + row[j] * CONCAT[j] end
    F1[o] = s
  end
  for i = 1, 32 do
    local x = F1[i]
    local sq = math.floor((x * x) / 524288) -- >> 19
    CONCAT[64 + i] = sq > 127 and 127 or sq
    local c = math.floor(x / 64) -- arithmetic >> 6
    CONCAT[96 + i] = c < 0 and 0 or (c > 127 and 127 or c)
  end
  local fwd = st.fc2b + (F0[31] - F0[32]) -- skip: fc0_out[30] - fc0_out[31] (0-based)
  local fc2w = st.fc2w
  for j = 1, 128 do fwd = fwd + fc2w[j] * CONCAT[j] end
  local positional = tdiv(fwd * 9600, 16384)
  return tdiv(psqt, 16) + tdiv(positional, 16)
end

-- Stockfish to_cp conversion (win-rate model anchor a from material count).
function NNUE.toCp(v, material)
  local m = material
  if m < 17 then m = 17 elseif m > 78 then m = 78 end
  m = m / 58
  local a = (((-142.72052667 * m + 372.35176398) * m - 340.71073572) * m + 415.23490212)
  local cp
  if v >= 0 then
    cp = math.floor(100 * v / a + 0.5)
  else
    cp = -math.floor(-100 * v / a + 0.5)
  end
  if cp > 30000 then cp = 30000 elseif cp < -30000 then cp = -30000 end
  return cp
end

function NNUE.stateMaterial()
  return ST.material
end

-- Convert an engine 0x88 board (B[sq88], +white/-black, types 1..6) into bd64
-- written into scratch (table indexed 0..63). Returns scratch.
function NNUE.board64From88(B, scratch)
  scratch = scratch or {}
  for sq = 0, 63 do scratch[sq] = 0 end
  for sq88 = 0, 119 do
    if sq88 % 16 < 8 then
      local p = B[sq88]
      if p and p ~= 0 then
        local sq64 = math.floor(sq88 / 16) * 8 + (sq88 % 16)
        scratch[sq64] = (p > 0) and p or (8 - p)
      end
    end
  end
  return scratch
end

-- Debug info for tests.
function NNUE.debugCounts()
  if not ST.lists[1] then return nil end
  local out = {}
  for p = 1, 2 do
    local L = ST.lists[p]
    out[p] = {psq = #L.psq, thr = #L.thr, pair = #L.pair}
  end
  out.pieceCount = ST.pieceCount
  out.material = ST.material
  out.payloadLen = PAYLOAD and #PAYLOAD or -1
  return out
end

return NNUE
end)()

local E = (function()
  local band = bit32.band
  local V = { 0, 100, 320, 330, 500, 900, 20000 }
  local MATE = 100000
  local INF = 1000000000
  local NOFF = { 33, 31, 18, 14, -14, -18, -31, -33 }
  local KOFF = { 17, 16, 15, 1, -1, -15, -16, -17 }
  local RDIR = { 16, -16, 1, -1 }
  local BDIR = { 15, 17, -15, -17 }
  local QDIR = { 16, -16, 1, -1, 15, 17, -15, -17 }
  local CM = {}
  for i = 0, 127 do CM[i] = 15 end
  CM[4] = 12 CM[7] = 14 CM[0] = 13 CM[116] = 3 CM[119] = 11 CM[112] = 7
  local PST = {
    { 0, 0, 0, 0, 0, 0, 0, 0, 5, 10, 10, -20, -20, 10, 10, 5, 5, -5, -10, 0, 0, -10, -5, 5, 0, 0, 0, 20, 20, 0, 0, 0, 5, 5, 10, 25, 25, 10, 5, 5, 10, 10, 20, 30, 30, 20, 10, 10, 50, 50, 50, 50, 50, 50, 50, 50, 0, 0, 0, 0, 0, 0, 0, 0 },
    { -50, -40, -30, -30, -30, -30, -40, -50, -40, -20, 0, 0, 0, 0, -20, -40, -30, 0, 10, 15, 15, 10, 0, -30, -30, 5, 15, 20, 20, 15, 5, -30, -30, 0, 15, 20, 20, 15, 0, -30, -30, 5, 10, 15, 15, 10, 5, -30, -40, -20, 0, 5, 5, 0, -20, -40, -50, -40, -30, -30, -30, -30, -40, -50 },
    { -20, -10, -10, -10, -10, -10, -10, -20, -10, 0, 0, 0, 0, 0, 0, -10, -10, 0, 5, 10, 10, 5, 0, -10, -10, 5, 5, 10, 10, 5, 5, -10, -10, 0, 10, 10, 10, 10, 0, -10, -10, 10, 10, 10, 10, 10, 10, -10, -10, 5, 0, 0, 0, 0, 5, -10, -20, -10, -10, -10, -10, -10, -10, -20 },
    { 0, 0, 0, 5, 5, 0, 0, 0, 5, 10, 10, 10, 10, 10, 10, 5, -5, 0, 0, 0, 0, 0, 0, -5, -5, 0, 0, 0, 0, 0, 0, -5, -5, 0, 0, 0, 0, 0, 0, -5, -5, 0, 0, 0, 0, 0, 0, -5, -5, 0, 0, 0, 0, 0, 0, -5, 0, 0, 0, 0, 0, 0, 0, 0 },
    { -20, -10, -10, -5, -5, -10, -10, -20, -10, 0, 0, 0, 0, 0, 0, -10, -10, 0, 5, 5, 5, 5, 0, -10, -5, 0, 5, 5, 5, 5, 0, -5, 0, 0, 5, 5, 5, 5, 0, -5, -10, 5, 5, 5, 5, 5, 0, -10, -10, 0, 5, 0, 0, 0, 0, -10, -20, -10, -10, -5, -5, -10, -10, -20 },
    { 20, 30, 10, 0, 0, 10, 30, 20, 20, 20, 0, 0, 0, 0, 0, 20, -10, -20, -20, -20, -20, -20, -20, -10, -20, -30, -30, -40, -40, -30, -30, -20, -30, -40, -40, -50, -50, -40, -40, -30, -30, -40, -40, -50, -50, -40, -40, -30, -30, -40, -40, -50, -50, -40, -40, -30, -30, -40, -40, -50, -50, -40, -40, -30 }
  }

  local B = {}
  local turn, castling, epSq, kw, kb
  local stC, stE, stW, stB, stM, stCap, stTop, stZH, stZL, stNN
  local nodes, deadline, timeUp
  local bx = bit32.bxor
  local ZPh, ZPl, ZCh, ZCl, ZEh, ZEl = {}, {}, {}, {}, {}, {}
  local ZSH, ZSL = 0, 0
  local zh, zl = 0, 0
  do
    local function rk() return math.random(0, 2147483647) end
    for p = -6, 6 do
      ZPh[p] = {} ZPl[p] = {}
      if p ~= 0 then
        for sq = 0, 119 do
          if sq % 16 < 8 then ZPh[p][sq] = rk() ZPl[p][sq] = rk() end
        end
      end
    end
    for c = 0, 15 do ZCh[c] = rk() ZCl[c] = rk() end
    for e = 0, 8 do ZEh[e] = rk() ZEl[e] = rk() end
    ZSH = rk() ZSL = rk()
  end

  local TTSz = 131072
  local TTM = TTSz - 1
  local TThh, TTll, TTdd, TTff, TTss, TTmm = {}, {}, {}, {}, {}, {}
  -- Xoa TT khi doi che do eval: diem TT tinh bang material lam nhiem search NNUE va nguoc lai.
  local function ttClear()
    for i = 1, TTSz do TThh[i] = -1 end
  end
  local PKh, PKl = {}, {}

  local function hashSync()
    local ch, cl = 0, 0
    for sq = 0, 119 do
      if sq % 16 < 8 then
        local p = B[sq]
        if p ~= 0 then ch = bx(ch, ZPh[p][sq]) cl = bx(cl, ZPl[p][sq]) end
      end
    end
    ch = bx(ch, ZCh[castling]) cl = bx(cl, ZCl[castling])
    local ei = epSq >= 0 and epSq % 16 + 1 or 0
    ch = bx(ch, ZEh[ei]) cl = bx(cl, ZEl[ei])
    if turn < 0 then ch = bx(ch, ZSH) cl = bx(cl, ZSL) end
    local ok = ch == zh and cl == zl
    zh = ch zl = cl
    return ok
  end

  local function nullMat()
    for sq = 0, 119 do
      if sq % 16 < 8 then
        local p = B[sq]
        if p ~= 0 then
          local a = p > 0 and p or -p
          if a >= 2 and a <= 5 and (p > 0) == (turn > 0) then return true end
        end
      end
    end
    return false
  end

  local function passedPawn(sq, white)
    local f = sq % 16
    local r = math.floor(sq / 16)
    for ff = f - 1, f + 1 do
      if ff >= 0 and ff < 8 then
        if white then
          for rr = r + 1, 6 do
            if B[rr * 16 + ff] == -1 then return false end
          end
        else
          for rr = 0, r - 1 do
            if B[rr * 16 + ff] == 1 then return false end
          end
        end
      end
    end
    return true
  end

  local function on(s)
    return s >= 0 and s < 120 and s % 16 < 8
  end

  local function reset()
    for i = 0, 127 do B[i] = 0 end
    turn = 1 castling = 15 epSq = -1 kw = 4 kb = 116
    stC = {} stE = {} stW = {} stB = {} stM = {} stCap = {} stZH = {} stZL = {} stNN = {} stTop = 0
    nodes = 0 timeUp = false
  end
  reset()

  -- NNUE glue: keep the incremental accumulator in sync with B (0x88 board).
  local nnueBd = {}
  local nnueLive = false -- accumulator valid (refreshed at least once)?
  local nnueOn = false -- snapshot in think(): use NNUE eval for this search?
  local lastNnueOn = false -- che do eval cua lan think truoc (TT chi dung lai khi khong doi che do)
  local nnueDirty = false -- B changed since accumulator was last synced?
  local function nnueLazySync()
    if nnueDirty then
      NNUE.board64From88(B, nnueBd)
      NNUE.sync(nnueBd)
      nnueDirty = false
    end
  end
  local function nnueRefresh()
    NNUE.board64From88(B, nnueBd)
    NNUE.refresh(nnueBd)
    nnueLive = true
    nnueDirty = false
  end

  local function sqName(s)
    return string.sub("abcdefgh", s % 16 + 1, s % 16 + 1) .. tostring(math.floor(s / 16) + 1)
  end

  local function fromFen(fen)
    reset()
    local parts = {}
    for w in string.gmatch(fen or "", "%S+") do parts[#parts + 1] = w end
    local rows = {}
    if parts[1] then
      for r in string.gmatch(parts[1], "[^/]+") do rows[#rows + 1] = r end
    end
    local mapv = { p = 1, n = 2, b = 3, r = 4, q = 5, k = 6 }
    for ri = 1, math.min(#rows, 8) do
      local rank = 8 - ri
      local file = 0
      for ch in string.gmatch(rows[ri], ".") do
        if ch >= "1" and ch <= "8" then
          file = file + tonumber(ch)
        else
          local lower = string.lower(ch)
          local v = mapv[lower]
          if v then
            local sq = rank * 16 + file
            if file < 8 then
              B[sq] = ch == lower and -v or v
              if v == 6 then
                if ch == lower then kb = sq else kw = sq end
              end
            end
          end
          file = file + 1
        end
      end
    end
    if parts[2] == "b" then turn = -1 end
    castling = 0
    if parts[3] and parts[3] ~= "-" then
      if string.find(parts[3], "K", 1, true) then castling = castling + 1 end
      if string.find(parts[3], "Q", 1, true) then castling = castling + 2 end
      if string.find(parts[3], "k", 1, true) then castling = castling + 4 end
      if string.find(parts[3], "q", 1, true) then castling = castling + 8 end
    end
    epSq = -1
    if parts[4] and parts[4] ~= "-" and #parts[4] >= 2 then
      local f = string.find("abcdefgh", string.sub(parts[4], 1, 1))
      local r = tonumber(string.sub(parts[4], 2))
      if f and r then epSq = (r - 1) * 16 + (f - 1) end
    end
    if B[4] ~= 6 then castling = band(castling, 12) end
    if B[7] ~= 4 then castling = band(castling, 14) end
    if B[0] ~= 4 then castling = band(castling, 13) end
    if B[116] ~= -6 then castling = band(castling, 3) end
    if B[119] ~= -4 then castling = band(castling, 11) end
    if B[112] ~= -4 then castling = band(castling, 7) end
    if NNUE.ready then nnueRefresh() else nnueLive = false end
    hashSync()
  end

  local function attacked(sq, by)
    if by > 0 then
      local a = sq - 15
      if on(a) and B[a] == 1 then return true end
      local a2 = sq - 17
      if on(a2) and B[a2] == 1 then return true end
    else
      local a = sq + 15
      if on(a) and B[a] == -1 then return true end
      local a2 = sq + 17
      if on(a2) and B[a2] == -1 then return true end
    end
    for i = 1, 8 do
      local t = sq + NOFF[i]
      if on(t) and B[t] == 2 * by then return true end
    end
    for i = 1, 8 do
      local t = sq + KOFF[i]
      if on(t) and B[t] == 6 * by then return true end
    end
    for i = 1, 4 do
      local d = RDIR[i]
      local t = sq + d
      while on(t) do
        local p = B[t]
        if p ~= 0 then
          if p == 4 * by or p == 5 * by then return true end
          break
        end
        t = t + d
      end
    end
    for i = 1, 4 do
      local d = BDIR[i]
      local t = sq + d
      while on(t) do
        local p = B[t]
        if p ~= 0 then
          if p == 3 * by or p == 5 * by then return true end
          break
        end
        t = t + d
      end
    end
    return false
  end

  local function mk(f, t, pt, capT, pr, fl)
    return f + t * 128 + pt * 16384 + capT * 131072 + pr * 1048576 + fl * 8388608
  end

  local function gen(capsOnly)
    local out = {}
    local n = 0
    local s = turn
    for sq = 0, 119 do
      if sq % 16 < 8 then
        local p = B[sq]
        if p ~= 0 and (p > 0) == (s > 0) then
          local pt = p > 0 and p or -p
          if pt == 1 then
            local fwd = sq + 16 * s
            local promo = (s > 0 and fwd >= 112) or (s < 0 and fwd <= 7)
            if B[fwd] == 0 and not capsOnly then
              if promo then
                n = n + 1 out[n] = mk(sq, fwd, 1, 0, 5, 0)
                n = n + 1 out[n] = mk(sq, fwd, 1, 0, 2, 0)
                n = n + 1 out[n] = mk(sq, fwd, 1, 0, 4, 0)
                n = n + 1 out[n] = mk(sq, fwd, 1, 0, 3, 0)
              else
                n = n + 1 out[n] = mk(sq, fwd, 1, 0, 0, 0)
              end
              local startR = false
              if s > 0 then
                if sq >= 16 and sq <= 23 then startR = true end
              else
                if sq >= 96 and sq <= 103 then startR = true end
              end
              if startR and B[fwd + 16 * s] == 0 then
                n = n + 1 out[n] = mk(sq, fwd + 16 * s, 1, 0, 0, 2)
              end
            end
            for di = 1, 2 do
              local d = di == 1 and 15 * s or 17 * s
              local t = sq + d
              if on(t) then
                local tp = B[t]
                if tp ~= 0 and (tp > 0) ~= (s > 0) then
                  local ct = tp > 0 and tp or -tp
                  if promo then
                    n = n + 1 out[n] = mk(sq, t, 1, ct, 5, 0)
                    n = n + 1 out[n] = mk(sq, t, 1, ct, 2, 0)
                    n = n + 1 out[n] = mk(sq, t, 1, ct, 4, 0)
                    n = n + 1 out[n] = mk(sq, t, 1, ct, 3, 0)
                  else
                    n = n + 1 out[n] = mk(sq, t, 1, ct, 0, 0)
                  end
                elseif tp == 0 and t == epSq and epSq >= 0 then
                  n = n + 1 out[n] = mk(sq, t, 1, 1, 0, 1)
                end
              end
            end
          elseif pt == 2 or pt == 6 then
            local offs = pt == 2 and NOFF or KOFF
            for i = 1, 8 do
              local t = sq + offs[i]
              if on(t) then
                local tp = B[t]
                if tp == 0 then
                  if not capsOnly then
                    n = n + 1 out[n] = mk(sq, t, pt, 0, 0, 0)
                  end
                elseif (tp > 0) ~= (s > 0) then
                  n = n + 1 out[n] = mk(sq, t, pt, tp > 0 and tp or -tp, 0, 0)
                end
              end
            end
          else
            local dirs
            local nd = 4
            if pt == 4 then dirs = RDIR
            elseif pt == 3 then dirs = BDIR
            else dirs = QDIR nd = 8 end
            for i = 1, nd do
              local d = dirs[i]
              local t = sq + d
              while on(t) do
                local tp = B[t]
                if tp == 0 then
                  if not capsOnly then
                    n = n + 1 out[n] = mk(sq, t, pt, 0, 0, 0)
                  end
                else
                  if (tp > 0) ~= (s > 0) then
                    n = n + 1 out[n] = mk(sq, t, pt, tp > 0 and tp or -tp, 0, 0)
                  end
                  break
                end
                t = t + d
              end
            end
          end
        end
        if not capsOnly and sq == 4 and s == 1 and B[4] == 6 then
          if band(castling, 1) == 1 and B[5] == 0 and B[6] == 0 and B[7] == 4
            and not attacked(4, -1) and not attacked(5, -1) and not attacked(6, -1) then
            n = n + 1 out[n] = mk(4, 6, 6, 0, 0, 3)
          end
          if band(castling, 2) == 2 and B[3] == 0 and B[2] == 0 and B[1] == 0 and B[0] == 4
            and not attacked(4, -1) and not attacked(3, -1) and not attacked(2, -1) then
            n = n + 1 out[n] = mk(4, 2, 6, 0, 0, 3)
          end
        elseif not capsOnly and sq == 116 and s == -1 and B[116] == -6 then
          if band(castling, 4) == 4 and B[117] == 0 and B[118] == 0 and B[119] == -4
            and not attacked(116, 1) and not attacked(117, 1) and not attacked(118, 1) then
            n = n + 1 out[n] = mk(116, 118, 6, 0, 0, 3)
          end
          if band(castling, 8) == 8 and B[115] == 0 and B[114] == 0 and B[113] == 0 and B[112] == -4
            and not attacked(116, 1) and not attacked(115, 1) and not attacked(114, 1) then
            n = n + 1 out[n] = mk(116, 114, 6, 0, 0, 3)
          end
        end
      end
    end
    return out
  end

  local function make(m)
    stTop = stTop + 1
    stC[stTop] = castling stE[stTop] = epSq stW[stTop] = kw stB[stTop] = kb stM[stTop] = m
    stZH[stTop] = zh stZL[stTop] = zl
    local f = m % 128
    local t = math.floor(m / 128) % 128
    local pt = math.floor(m / 16384) % 8
    local pr = math.floor(m / 1048576) % 8
    local fl = math.floor(m / 8388608) % 4
    local p = B[f]
    local s = p > 0 and 1 or -1
    local cap = B[t]
    local oC = castling
    local oEI = epSq >= 0 and epSq % 16 + 1 or 0
    if fl == 1 then
      local csz = t - 16 * s
      cap = B[csz]
      B[csz] = 0
    end
    stCap[stTop] = cap
    B[f] = 0
    local fin = pr ~= 0 and pr * s or p
    B[t] = fin
    if fl == 3 then
      if t == 6 then B[7] = 0 B[5] = 4
      elseif t == 2 then B[0] = 0 B[3] = 4
      elseif t == 118 then B[119] = 0 B[117] = -4
      else B[112] = 0 B[115] = -4 end
    end
    if pt == 6 then
      if s > 0 then kw = t else kb = t end
    end
    castling = band(castling, CM[f], CM[t])
    if fl == 2 then epSq = f + 16 * s else epSq = -1 end
    zh = bx(zh, ZPh[p][f]) zl = bx(zl, ZPl[p][f])
    zh = bx(zh, ZPh[fin][t]) zl = bx(zl, ZPl[fin][t])
    if cap ~= 0 then
      local csq = fl == 1 and t - 16 * s or t
      zh = bx(zh, ZPh[cap][csq]) zl = bx(zl, ZPl[cap][csq])
    end
    if fl == 3 then
      if t == 6 then
        zh = bx(zh, ZPh[4][7]) zl = bx(zl, ZPl[4][7])
        zh = bx(zh, ZPh[4][5]) zl = bx(zl, ZPl[4][5])
      elseif t == 2 then
        zh = bx(zh, ZPh[4][0]) zl = bx(zl, ZPl[4][0])
        zh = bx(zh, ZPh[4][3]) zl = bx(zl, ZPl[4][3])
      elseif t == 118 then
        zh = bx(zh, ZPh[-4][119]) zl = bx(zl, ZPl[-4][119])
        zh = bx(zh, ZPh[-4][117]) zl = bx(zl, ZPl[-4][117])
      else
        zh = bx(zh, ZPh[-4][112]) zl = bx(zl, ZPl[-4][112])
        zh = bx(zh, ZPh[-4][115]) zl = bx(zl, ZPl[-4][115])
      end
    end
    zh = bx(zh, ZCh[oC]) zl = bx(zl, ZCl[oC])
    zh = bx(zh, ZCh[castling]) zl = bx(zl, ZCl[castling])
    local nEI = epSq >= 0 and epSq % 16 + 1 or 0
    zh = bx(zh, ZEh[oEI]) zl = bx(zl, ZEl[oEI])
    zh = bx(zh, ZEh[nEI]) zl = bx(zl, ZEl[nEI])
    zh = bx(zh, ZSH) zl = bx(zl, ZSL)
    turn = -turn
    if nnueLive then nnueDirty = true end
    return s
  end

  local function unmake()
    local m = stM[stTop]
    local f = m % 128
    local t = math.floor(m / 128) % 128
    local pt = math.floor(m / 16384) % 8
    local fl = math.floor(m / 8388608) % 4
    turn = -turn
    local s = turn
    B[f] = pt * s
    if fl == 1 then
      B[t] = 0
      B[t - 16 * s] = -s
    else
      B[t] = stCap[stTop]
    end
    if fl == 3 then
      if t == 6 then B[7] = 4 B[5] = 0
      elseif t == 2 then B[0] = 4 B[3] = 0
      elseif t == 118 then B[119] = -4 B[117] = 0
      else B[112] = -4 B[115] = 0 end
    end
    castling = stC[stTop] epSq = stE[stTop] kw = stW[stTop] kb = stB[stTop]
    zh = stZH[stTop] zl = stZL[stTop]
    if nnueLive then nnueDirty = true end
    stTop = stTop - 1
  end

  local function evaluate()
    if nnueOn then
      nnueLazySync()
      local v = NNUE.evaluate(turn > 0 and 0 or 1)
      if v then return NNUE.toCp(v, NNUE.stateMaterial()) end
    end
    local sc = 0
    local wb, bb = 0, 0
    local wf, bf = {}, {}
    for f = 0, 7 do wf[f] = 0 bf[f] = 0 end
    for sq = 0, 119 do
      if sq % 16 < 8 then
        local p = B[sq]
        if p ~= 0 then
          local pt = p > 0 and p or -p
          local idx = math.floor(sq / 16) * 8 + sq % 16 + 1
          local tt = PST[pt]
          if p > 0 then
            sc = sc + V[pt] + tt[idx]
            if pt == 3 then wb = wb + 1 elseif pt == 1 then wf[sq % 16] = wf[sq % 16] + 1 end
          else
            local mir = (7 - math.floor(sq / 16)) * 8 + sq % 16 + 1
            sc = sc - V[pt] - tt[mir]
            if pt == 3 then bb = bb + 1 elseif pt == 1 then bf[sq % 16] = bf[sq % 16] + 1 end
          end
        end
      end
    end
    if wb >= 2 then sc = sc + 28 end
    if bb >= 2 then sc = sc - 28 end
    for sq = 0, 119 do
      if sq % 16 < 8 then
        local p = B[sq]
        local f = sq % 16
        if p == 1 then
          if passedPawn(sq, true) then sc = sc + 15 + math.floor(sq / 16) * 6 end
        elseif p == -1 then
          if passedPawn(sq, false) then sc = sc - 15 - (7 - math.floor(sq / 16)) * 6 end
        elseif p == 4 then
          if wf[f] == 0 then sc = sc + (bf[f] == 0 and 22 or 11) end
        elseif p == -4 then
          if bf[f] == 0 then sc = sc - (wf[f] == 0 and 22 or 11) end
        end
      end
    end
    sc = sc + turn * 10
    if turn > 0 then return sc end
    return -sc
  end

  local function tick()
    nodes = nodes + 1
    if nodes % 256 == 0 then
      local t = os.clock()
      if t > deadline then timeUp = true end
      if nodes % 2048 == 0 and t - lastY > 0.04 then
        lastY = t
        if task and task.wait then task.wait() end
      end
    end
  end

  local killers = {}
  local histT = {}

  local function order(ms, ply, ttm)
    local caps = {}
    local nc = 0
    local qui = {}
    local nq = 0
    for i = 1, #ms do
      local m = ms[i]
      local ct = math.floor(m / 131072) % 8
      if ct ~= 0 or math.floor(m / 1048576) % 8 ~= 0 then
        nc = nc + 1 caps[nc] = m
      else
        nq = nq + 1 qui[nq] = m
      end
    end
    local function mval(x)
      local ct = math.floor(x / 131072) % 8
      local pr = math.floor(x / 1048576) % 8
      local base = ct ~= 0 and V[ct] or (pr > 0 and V[pr] or 0)
      return base - (V[math.floor(x / 16384) % 8] or 100) * 0.01
    end
    if nc > 1 then
      table.sort(caps, function(a, b)
        return mval(a) > mval(b)
      end)
    end
    if ttm then
      local hit = false
      for i = 1, nq do
        if qui[i] == ttm then
          table.remove(qui, i)
          nq = nq - 1
          hit = true
          break
        end
      end
      if not hit then
        for i = 1, nc do
          if caps[i] == ttm then
            table.remove(caps, i)
            nc = nc - 1
            hit = true
            break
          end
        end
      end
      if hit then
        table.insert(caps, 1, ttm)
        nc = nc + 1
      end
    end
    local kk = ply and killers[ply]
    if kk then
      for k = 1, 2 do
        local km = kk[k]
        if km then
          local found = false
          for i = 1, nq do
            if qui[i] == km then
              table.remove(qui, i)
              nq = nq - 1
              found = true
              break
            end
          end
          if found then
            nc = nc + 1 caps[nc] = km
          end
        end
      end
    end
    if nq > 1 then
      table.sort(qui, function(a, b)
        return (histT[a] or 0) > (histT[b] or 0)
      end)
    end
    for i = 1, nq do caps[nc + i] = qui[i] end
    return caps
  end

  local function quiesce(alpha, beta, ply)
    tick()
    if timeUp then return alpha end
    ply = ply or 0
    if nnueOn and ply >= 10 then return evaluate() end
    local stand = evaluate()
    if stand >= beta then return beta end
    if stand > alpha then alpha = stand end
    local ms = order(gen(true))
    for i = 1, #ms do
      local m = ms[i]
      local pr = math.floor(m / 1048576) % 8
      local ct = math.floor(m / 131072) % 8
      if pr ~= 0 or stand + V[ct] + 200 >= alpha then
        local mover = make(m)
        if attacked(mover > 0 and kw or kb, -mover) then
          unmake()
        else
          local sc = -quiesce(-beta, -alpha, ply + 1)
          unmake()
          if timeUp then return alpha end
          if sc >= beta then return beta end
          if sc > alpha then alpha = sc end
        end
      end
    end
    return alpha
  end

  local function search(depth, alpha, beta, ply)
    tick()
    if timeUp then return alpha end
    local inCh = attacked(turn > 0 and kw or kb, -turn)
    if inCh and depth < 24 then depth = depth + 1 end
    if depth <= 0 then return quiesce(alpha, beta, ply) end
    if ply > 0 then
      PKh[ply] = zh PKl[ply] = zl
      local j = ply - 2
      while j >= 0 do
        if PKh[j] == zh and PKl[j] == zl then return 0 end
        j = j - 2
      end
    end
    local origA = alpha
    local i0 = band(zl, TTM) + 1
    local ttm = nil
    if TThh[i0] == zh and TTll[i0] == zl then
      ttm = TTmm[i0]
      if TTdd[i0] >= depth then
        local s = TTss[i0]
        local fl = TTff[i0]
        if fl == 0 then return s
        elseif fl == 1 then if s <= alpha then return s end
        elseif fl == 2 then if s >= beta then return s end end
      end
    end
    if depth >= 3 and not inCh and ply >= 1 and beta < MATE - 500 and nullMat() then
      local zh0, zl0, ep0 = zh, zl, epSq
      local ei = epSq >= 0 and epSq % 16 + 1 or 0
      zh = bx(zh, ZSH) zl = bx(zl, ZSL)
      zh = bx(zh, ZEh[ei]) zl = bx(zl, ZEl[ei])
      zh = bx(zh, ZEh[0]) zl = bx(zl, ZEl[0])
      turn = -turn
      local sc = -search(depth - 3, -beta, -beta + 1, ply + 1)
      turn = -turn
      zh = zh0 zl = zl0 epSq = ep0
      if timeUp then return alpha end
      if sc >= beta then return beta end
    end
    local ms = order(gen(false), ply, ttm)
    local legal = 0
    local best = -INF
    local bestM = nil
    for i = 1, #ms do
      local m = ms[i]
      local mover = make(m)
      if attacked(mover > 0 and kw or kb, -mover) then
        unmake()
      else
        legal = legal + 1
        local sc
        if i == 1 then
          sc = -search(depth - 1, -beta, -alpha, ply + 1)
        else
          -- [LMR] Giam depth cho nuoc di im lang den som o depth >= 3 (khong ap dung khi an quan/phong cap/dang bi chieu).
          local ct0 = math.floor(m / 131072) % 8
          local pr0 = math.floor(m / 1048576) % 8
          local red = 0
          if depth >= 3 and i > 3 and ct0 == 0 and pr0 == 0 and not inCh then red = 1 end
          local nd = depth - 1 - red
          if nd < 0 then nd = 0 end
          sc = -search(nd, -alpha - 1, -alpha, ply + 1)
          if sc > alpha and red > 0 then
            sc = -search(depth - 1, -alpha - 1, -alpha, ply + 1)
          end
          if sc > alpha and sc < beta then
            sc = -search(depth - 1, -beta, -alpha, ply + 1)
          end
        end
        unmake()
        if timeUp then
          if best > -INF then return best end
          return alpha
        end
        if sc > best then best = sc bestM = m end
        if sc >= beta then
          if math.floor(m / 131072) % 8 == 0 and math.floor(m / 1048576) % 8 == 0 then
            local kk = killers[ply]
            if not kk then kk = {} killers[ply] = kk end
            if kk[1] ~= m then kk[2] = kk[1] kk[1] = m end
            histT[m] = (histT[m] or 0) + depth * depth
          end
          if best < MATE - 1000 and best > -MATE + 1000 then
            TThh[i0] = zh TTll[i0] = zl TTdd[i0] = depth TTff[i0] = 2 TTss[i0] = best TTmm[i0] = m
          end
          return sc
        end
        if sc > alpha then alpha = sc end
      end
    end
    if legal == 0 then
      if inCh then return -MATE + ply end
      return 0
    end
    if best > -MATE + 1000 and best < MATE - 1000 then
      local f = 0
      if best <= origA then f = 1 elseif best >= beta then f = 2 end
      TThh[i0] = zh TTll[i0] = zl TTdd[i0] = depth TTff[i0] = f TTss[i0] = best TTmm[i0] = bestM
    end
    return best
  end

  -- [BOOK] Khai cuoc + phong thu pho bien nhung san (key = the co + ben di + nhap thanh; ep luon "-").
  local BOOK = {}
  do
    local bd = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq=e2e4;rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq=e7e5;rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq=g1f3;rnbqkbnr/pppp1ppp/8/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R b KQkq=b8c6;r1bqkbnr/pppp1ppp/2n5/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq=f1c4;r1bqkbnr/pppp1ppp/2n5/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R b KQkq=f8c5;r1bqk1nr/pppp1ppp/2n5/2b1p3/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq=c2c3;r1bqk1nr/pppp1ppp/2n5/2b1p3/2B1P3/2P2N2/PP1P1PPP/RNBQK2R b KQkq=g8f6;r1bqk2r/pppp1ppp/2n2n2/2b1p3/2B1P3/2P2N2/PP1P1PPP/RNBQK2R w KQkq=d2d3;r1bqk2r/pppp1ppp/2n2n2/2b1p3/2B1P3/2PP1N2/PP3PPP/RNBQK2R b KQkq=a7a6;r1bqk2r/1ppp1ppp/p1n2n2/2b1p3/2B1P3/2PP1N2/PP3PPP/RNBQK2R w KQkq=e1g1;r1bqk1nr/pppp1ppp/2n5/2b1p3/2BPP3/5N2/PPP2PPP/RNBQK2R b KQkq=e5d4;r1bqk1nr/pppp1ppp/2n5/2b5/2BpP3/5N2/PPP2PPP/RNBQK2R w KQkq=e1g1;r1bqk1nr/pppp1ppp/2n5/2b5/2BpP3/5N2/PPP2PPP/RNBQ1RK1 b kq=g8f6;r1bqkb1r/pppp1ppp/2n2n2/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq=d2d3;r1bqkb1r/pppp1ppp/2n2n2/4p3/2B1P3/3P1N2/PPP2PPP/RNBQK2R b KQkq=f8c5;r1bqk2r/pppp1ppp/2n2n2/2b1p3/2B1P3/3P1N2/PPP2PPP/RNBQK2R w KQkq=c2c3;r1bqkbnr/pppp1ppp/2n5/1B2p3/4P3/5N2/PPPP1PPP/RNBQK2R b KQkq=a7a6;r1bqkbnr/1ppp1ppp/p1n5/1B2p3/4P3/5N2/PPPP1PPP/RNBQK2R w KQkq=b5a4;r1bqkbnr/1ppp1ppp/p1n5/4p3/B3P3/5N2/PPPP1PPP/RNBQK2R b KQkq=g8f6;r1bqkb1r/1ppp1ppp/p1n2n2/4p3/B3P3/5N2/PPPP1PPP/RNBQK2R w KQkq=e1g1;r1bqkb1r/1ppp1ppp/p1n2n2/4p3/B3P3/5N2/PPPP1PPP/RNBQ1RK1 b kq=f8e7;r1bqk2r/1pppbppp/p1n2n2/4p3/B3P3/5N2/PPPP1PPP/RNBQ1RK1 w kq=f1e1;r1bqk2r/1pppbppp/p1n2n2/4p3/B3P3/5N2/PPPP1PPP/RNBQR1K1 b kq=b7b5;r1bqk2r/2ppbppp/p1n2n2/1p2p3/B3P3/5N2/PPPP1PPP/RNBQR1K1 w kq=a4b3;r1bqk2r/2ppbppp/p1n2n2/1p2p3/4P3/1B3N2/PPPP1PPP/RNBQR1K1 b kq=e8g8;r1bqkbnr/1ppp1ppp/p1B5/4p3/4P3/5N2/PPPP1PPP/RNBQK2R b KQkq=d7c6;r1bqkbnr/1pp2ppp/p1p5/4p3/4P3/5N2/PPPP1PPP/RNBQK2R w KQkq=e1g1;r1bqkbnr/1pp2ppp/p1p5/4p3/4P3/5N2/PPPP1PPP/RNBQ1RK1 b kq=f7f6;r1bqkb1r/pppp1ppp/2n2n2/1B2p3/4P3/5N2/PPPP1PPP/RNBQK2R w KQkq=e1g1;r1bqkb1r/pppp1ppp/2n2n2/1B2p3/4P3/5N2/PPPP1PPP/RNBQ1RK1 b kq=f6e4;r1bqkb1r/pppp1ppp/2n5/1B2p3/4n3/5N2/PPPP1PPP/RNBQ1RK1 w kq=d2d4;r1bqkb1r/pppp1ppp/2n5/1B2p3/3Pn3/5N2/PPP2PPP/RNBQ1RK1 b kq=d7d6;r1bqkb1r/ppp2ppp/2np4/1B2p3/3Pn3/5N2/PPP2PPP/RNBQ1RK1 w kq=b1c3;r1bqkb1r/ppp2ppp/2np4/1B2p3/3Pn3/2N2N2/PPP2PPP/R1BQ1RK1 b kq=f8e7;r1bqkbnr/pppp1ppp/2n5/4p3/3PP3/5N2/PPP2PPP/RNBQKB1R b KQkq=e5d4;r1bqkbnr/pppp1ppp/2n5/8/3pP3/5N2/PPP2PPP/RNBQKB1R w KQkq=f3d4;r1bqkbnr/pppp1ppp/2n5/8/3NP3/8/PPP2PPP/RNBQKB1R b KQkq=g8f6;r1bqkb1r/pppp1ppp/2n2n2/8/3NP3/8/PPP2PPP/RNBQKB1R w KQkq=d4c6;r1bqkb1r/pppp1ppp/2N2n2/8/4P3/8/PPP2PPP/RNBQKB1R b KQkq=b7c6;r1bqkb1r/p1pp1ppp/2p2n2/8/4P3/8/PPP2PPP/RNBQKB1R w KQkq=e4e5;r1bqkb1r/p1pp1ppp/2p2n2/4P3/8/8/PPP2PPP/RNBQKB1R b KQkq=d8e7;rnbqkb1r/pppp1ppp/5n2/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq=f3e5;rnbqkb1r/pppp1ppp/5n2/4N3/4P3/8/PPPP1PPP/RNBQKB1R b KQkq=d7d6;rnbqkb1r/ppp2ppp/3p1n2/4N3/4P3/8/PPPP1PPP/RNBQKB1R w KQkq=e5f3;rnbqkb1r/ppp2ppp/3p1n2/8/4P3/5N2/PPPP1PPP/RNBQKB1R b KQkq=f6e4;rnbqkb1r/ppp2ppp/3p4/8/4n3/5N2/PPPP1PPP/RNBQKB1R w KQkq=d2d4;rnbqkb1r/ppp2ppp/3p4/8/3Pn3/5N2/PPP2PPP/RNBQKB1R b KQkq=d6d5;rnbqkb1r/ppp2ppp/8/3p4/3Pn3/5N2/PPP2PPP/RNBQKB1R w KQkq=f1d3;rnbqkb1r/ppp2ppp/8/3p4/3Pn3/3B1N2/PPP2PPP/RNBQK2R b KQkq=b8c6;r1bqkb1r/ppp2ppp/2n5/3p4/3Pn3/3B1N2/PPP2PPP/RNBQK2R w KQkq=e1g1;r1bqkb1r/ppp2ppp/2n5/3p4/3Pn3/3B1N2/PPP2PPP/RNBQ1RK1 b kq=f8e7;rnbqkbnr/ppp2ppp/3p4/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq=d2d4;rnbqkbnr/ppp2ppp/3p4/4p3/3PP3/5N2/PPP2PPP/RNBQKB1R b KQkq=g8f6;rnbqkb1r/ppp2ppp/3p1n2/4p3/3PP3/5N2/PPP2PPP/RNBQKB1R w KQkq=b1c3;rnbqkb1r/ppp2ppp/3p1n2/4p3/3PP3/2N2N2/PPP2PPP/R1BQKB1R b KQkq=b8d7;rnbqkbnr/pppp1ppp/8/4p3/4P3/2N5/PPPP1PPP/R1BQKBNR b KQkq=g8f6;rnbqkb1r/pppp1ppp/5n2/4p3/4P3/2N5/PPPP1PPP/R1BQKBNR w KQkq=f2f4;rnbqkb1r/pppp1ppp/5n2/4p3/4PP2/2N5/PPPP2PP/R1BQKBNR b KQkq=d7d5;rnbqkb1r/ppp2ppp/5n2/3pp3/4PP2/2N5/PPPP2PP/R1BQKBNR w KQkq=f4e5;rnbqkb1r/ppp2ppp/5n2/3pP3/4P3/2N5/PPPP2PP/R1BQKBNR b KQkq=f6e4;rnbqkb1r/ppp2ppp/8/3pP3/4n3/2N5/PPPP2PP/R1BQKBNR w KQkq=g1f3;rnbqkb1r/ppp2ppp/8/3pP3/4n3/2N2N2/PPPP2PP/R1BQKB1R b KQkq=b8c6;r1bqk1nr/ppp2ppp/2np4/2b5/2BpP3/5N2/PPP2PPP/RNBQ1RK1 w kq=c2c3;r1bqk1nr/ppp2ppp/2np4/2b5/2BpP3/2P2N2/PP3PPP/RNBQ1RK1 b kq=g8f6;rnbqkbnr/pp1ppppp/8/2p5/4P3/8/PPPP1PPP/RNBQKBNR w KQkq=g1f3;rnbqkbnr/pp1ppppp/8/2p5/4P3/5N2/PPPP1PPP/RNBQKB1R b KQkq=d7d6;rnbqkbnr/pp2pppp/3p4/2p5/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq=d2d4;rnbqkbnr/pp2pppp/3p4/2p5/3PP3/5N2/PPP2PPP/RNBQKB1R b KQkq=c5d4;rnbqkbnr/pp2pppp/3p4/8/3pP3/5N2/PPP2PPP/RNBQKB1R w KQkq=f3d4;rnbqkbnr/pp2pppp/3p4/8/3NP3/8/PPP2PPP/RNBQKB1R b KQkq=g8f6;rnbqkb1r/pp2pppp/3p1n2/8/3NP3/8/PPP2PPP/RNBQKB1R w KQkq=b1c3;rnbqkb1r/pp2pppp/3p1n2/8/3NP3/2N5/PPP2PPP/R1BQKB1R b KQkq=a7a6;rnbqkb1r/1p2pppp/p2p1n2/8/3NP3/2N5/PPP2PPP/R1BQKB1R w KQkq=c1e3;rnbqkb1r/1p2pppp/p2p1n2/8/3NP3/2N1B3/PPP2PPP/R2QKB1R b KQkq=e7e5;rnbqkb1r/1p3ppp/p2p1n2/4p3/3NP3/2N1B3/PPP2PPP/R2QKB1R w KQkq=d4b3;rnbqkb1r/1p3ppp/p2p1n2/4p3/4P3/1NN1B3/PPP2PPP/R2QKB1R b KQkq=c8e6;rn1qkb1r/1p3ppp/p2pbn2/4p3/4P3/1NN1B3/PPP2PPP/R2QKB1R w KQkq=f2f3;rn1qkb1r/1p3ppp/p2pbn2/4p3/4P3/1NN1BP2/PPP3PP/R2QKB1R b KQkq=b8d7;rnbqkbnr/pp1p1ppp/4p3/2p5/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq=d2d4;rnbqkbnr/pp1p1ppp/4p3/2p5/3PP3/5N2/PPP2PPP/RNBQKB1R b KQkq=c5d4;rnbqkbnr/pp1p1ppp/4p3/8/3pP3/5N2/PPP2PPP/RNBQKB1R w KQkq=f3d4;rnbqkbnr/pp1p1ppp/4p3/8/3NP3/8/PPP2PPP/RNBQKB1R b KQkq=a7a6;rnbqkbnr/1p1p1ppp/p3p3/8/3NP3/8/PPP2PPP/RNBQKB1R w KQkq=f1d3;rnbqkbnr/1p1p1ppp/p3p3/8/3NP3/3B4/PPP2PPP/RNBQK2R b KQkq=g8f6;rnbqkb1r/1p1p1ppp/p3pn2/8/3NP3/3B4/PPP2PPP/RNBQK2R w KQkq=e1g1;rnbqkb1r/1p1p1ppp/p3pn2/8/3NP3/3B4/PPP2PPP/RNBQ1RK1 b kq=d7d6;rnbqkb1r/1p3ppp/p2ppn2/8/3NP3/3B4/PPP2PPP/RNBQ1RK1 w kq=c2c4;rnbqkb1r/1p3ppp/p2ppn2/8/2PNP3/3B4/PP3PPP/RNBQ1RK1 b kq=g7g6;r1bqkbnr/pp1ppppp/2n5/2p5/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq=d2d4;r1bqkbnr/pp1ppppp/2n5/2p5/3PP3/5N2/PPP2PPP/RNBQKB1R b KQkq=c5d4;r1bqkbnr/pp1ppppp/2n5/8/3pP3/5N2/PPP2PPP/RNBQKB1R w KQkq=f3d4;r1bqkbnr/pp1ppppp/2n5/8/3NP3/8/PPP2PPP/RNBQKB1R b KQkq=g8f6;r1bqkb1r/pp1ppppp/2n2n2/8/3NP3/8/PPP2PPP/RNBQKB1R w KQkq=b1c3;r1bqkb1r/pp1ppppp/2n2n2/8/3NP3/2N5/PPP2PPP/R1BQKB1R b KQkq=e7e5;r1bqkb1r/pp1p1ppp/2n2n2/4p3/3NP3/2N5/PPP2PPP/R1BQKB1R w KQkq=d4b5;r1bqkb1r/pp1p1ppp/2n2n2/1N2p3/4P3/2N5/PPP2PPP/R1BQKB1R b KQkq=d7d6;r1bqkb1r/pp3ppp/2np1n2/1N2p3/4P3/2N5/PPP2PPP/R1BQKB1R w KQkq=c1g5;r1bqkb1r/pp3ppp/2np1n2/1N2p1B1/4P3/2N5/PPP2PPP/R2QKB1R b KQkq=a7a6;r1bqkb1r/1p3ppp/p1np1n2/1N2p1B1/4P3/2N5/PPP2PPP/R2QKB1R w KQkq=g5e3;rnbqkbnr/pp1ppppp/8/2p5/4P3/2P5/PP1P1PPP/RNBQKBNR b KQkq=g8f6;rnbqkb1r/pp1ppppp/5n2/2p5/4P3/2P5/PP1P1PPP/RNBQKBNR w KQkq=e4e5;rnbqkb1r/pp1ppppp/5n2/2p1P3/8/2P5/PP1P1PPP/RNBQKBNR b KQkq=f6d5;rnbqkb1r/pp1ppppp/8/2pnP3/8/2P5/PP1P1PPP/RNBQKBNR w KQkq=d2d4;rnbqkb1r/pp1ppppp/8/2pnP3/3P4/2P5/PP3PPP/RNBQKBNR b KQkq=c5d4;rnbqkb1r/pp1ppppp/8/3nP3/3p4/2P5/PP3PPP/RNBQKBNR w KQkq=g1f3;rnbqkb1r/pp1ppppp/8/3nP3/3p4/2P2N2/PP3PPP/RNBQKB1R b KQkq=b8c6;r1bqkbnr/pp1ppppp/2n5/1Bp5/4P3/5N2/PPPP1PPP/RNBQK2R b KQkq=g7g6;r1bqkbnr/pp1ppp1p/2n3p1/1Bp5/4P3/5N2/PPPP1PPP/RNBQK2R w KQkq=e1g1;r1bqkbnr/pp1ppp1p/2n3p1/1Bp5/4P3/5N2/PPPP1PPP/RNBQ1RK1 b kq=f8g7;r1bqk1nr/pp1pppbp/2n3p1/1Bp5/4P3/5N2/PPPP1PPP/RNBQ1RK1 w kq=c2c3;r1bqk1nr/pp1pppbp/2n3p1/1Bp5/4P3/2P2N2/PP1P1PPP/RNBQ1RK1 b kq=g8f6;rnbqkbnr/pp1ppppp/2p5/8/4P3/8/PPPP1PPP/RNBQKBNR w KQkq=d2d4;rnbqkbnr/pp1ppppp/2p5/8/3PP3/8/PPP2PPP/RNBQKBNR b KQkq=d7d5;rnbqkbnr/pp2pppp/2p5/3p4/3PP3/8/PPP2PPP/RNBQKBNR w KQkq=e4e5;rnbqkbnr/pp2pppp/2p5/3pP3/3P4/8/PPP2PPP/RNBQKBNR b KQkq=c8f5;rn1qkbnr/pp2pppp/2p5/3pPb2/3P4/8/PPP2PPP/RNBQKBNR w KQkq=g1f3;rn1qkbnr/pp2pppp/2p5/3pPb2/3P4/5N2/PPP2PPP/RNBQKB1R b KQkq=e7e6;rn1qkbnr/pp3ppp/2p1p3/3pPb2/3P4/5N2/PPP2PPP/RNBQKB1R w KQkq=f1e2;rn1qkbnr/pp3ppp/2p1p3/3pPb2/3P4/5N2/PPP1BPPP/RNBQK2R b KQkq=b8d7;r2qkbnr/pp1n1ppp/2p1p3/3pPb2/3P4/5N2/PPP1BPPP/RNBQK2R w KQkq=e1g1;r2qkbnr/pp1n1ppp/2p1p3/3pPb2/3P4/5N2/PPP1BPPP/RNBQ1RK1 b kq=g8e7;rnbqkbnr/pp2pppp/2p5/3p4/3PP3/2N5/PPP2PPP/R1BQKBNR b KQkq=d5e4;rnbqkbnr/pp2pppp/2p5/8/3Pp3/2N5/PPP2PPP/R1BQKBNR w KQkq=c3e4;rnbqkbnr/pp2pppp/2p5/8/3PN3/8/PPP2PPP/R1BQKBNR b KQkq=c8f5;rn1qkbnr/pp2pppp/2p5/5b2/3PN3/8/PPP2PPP/R1BQKBNR w KQkq=e4g3;rn1qkbnr/pp2pppp/2p5/5b2/3P4/6N1/PPP2PPP/R1BQKBNR b KQkq=f5g6;rn1qkbnr/pp2pppp/2p3b1/8/3P4/6N1/PPP2PPP/R1BQKBNR w KQkq=h2h4;rn1qkbnr/pp2pppp/2p3b1/8/3P3P/6N1/PPP2PP1/R1BQKBNR b KQkq=h7h6;rn1qkbnr/pp2ppp1/2p3bp/8/3P3P/6N1/PPP2PP1/R1BQKBNR w KQkq=g1f3;rn1qkbnr/pp2ppp1/2p3bp/8/3P3P/5NN1/PPP2PP1/R1BQKB1R b KQkq=b8d7;r2qkbnr/pp1nppp1/2p3bp/8/3P3P/5NN1/PPP2PP1/R1BQKB1R w KQkq=h4h5;r2qkbnr/pp1nppp1/2p3bp/7P/3P4/5NN1/PPP2PP1/R1BQKB1R b KQkq=g6h7;rnbqkbnr/pp2pppp/2p5/3P4/3P4/8/PPP2PPP/RNBQKBNR b KQkq=c6d5;rnbqkbnr/pp2pppp/8/3p4/3P4/8/PPP2PPP/RNBQKBNR w KQkq=g1f3;rnbqkbnr/pp2pppp/8/3p4/3P4/5N2/PPP2PPP/RNBQKB1R b KQkq=b8c6;r1bqkbnr/pp2pppp/2n5/3p4/3P4/5N2/PPP2PPP/RNBQKB1R w KQkq=f1d3;r1bqkbnr/pp2pppp/2n5/3p4/3P4/3B1N2/PPP2PPP/RNBQK2R b KQkq=c8g4;rnbqkbnr/pppp1ppp/4p3/8/4P3/8/PPPP1PPP/RNBQKBNR w KQkq=d2d4;rnbqkbnr/pppp1ppp/4p3/8/3PP3/8/PPP2PPP/RNBQKBNR b KQkq=d7d5;rnbqkbnr/ppp2ppp/4p3/3p4/3PP3/8/PPP2PPP/RNBQKBNR w KQkq=b1c3;rnbqkbnr/ppp2ppp/4p3/3p4/3PP3/2N5/PPP2PPP/R1BQKBNR b KQkq=g8f6;rnbqkb1r/ppp2ppp/4pn2/3p4/3PP3/2N5/PPP2PPP/R1BQKBNR w KQkq=e4e5;rnbqkb1r/ppp2ppp/4pn2/3pP3/3P4/2N5/PPP2PPP/R1BQKBNR b KQkq=f6d7;rnbqkb1r/pppn1ppp/4p3/3pP3/3P4/2N5/PPP2PPP/R1BQKBNR w KQkq=f2f4;rnbqkb1r/pppn1ppp/4p3/3pP3/3P1P2/2N5/PPP3PP/R1BQKBNR b KQkq=c7c5;rnbqkb1r/pp1n1ppp/4p3/2ppP3/3P1P2/2N5/PPP3PP/R1BQKBNR w KQkq=g1f3;rnbqkb1r/pp1n1ppp/4p3/2ppP3/3P1P2/2N2N2/PPP3PP/R1BQKB1R b KQkq=b8c6;rnbqkbnr/ppp2ppp/4p3/3pP3/3P4/8/PPP2PPP/RNBQKBNR b KQkq=c7c5;rnbqkbnr/pp3ppp/4p3/2ppP3/3P4/8/PPP2PPP/RNBQKBNR w KQkq=c2c3;rnbqkbnr/pp3ppp/4p3/2ppP3/3P4/2P5/PP3PPP/RNBQKBNR b KQkq=b8c6;r1bqkbnr/pp3ppp/2n1p3/2ppP3/3P4/2P5/PP3PPP/RNBQKBNR w KQkq=g1f3;r1bqkbnr/pp3ppp/2n1p3/2ppP3/3P4/2P2N2/PP3PPP/RNBQKB1R b KQkq=d8b6;r1b1kbnr/pp3ppp/1qn1p3/2ppP3/3P4/2P2N2/PP3PPP/RNBQKB1R w KQkq=a2a3;r1b1kbnr/pp3ppp/1qn1p3/2ppP3/3P4/P1P2N2/1P3PPP/RNBQKB1R b KQkq=g8h6;rnbqk1nr/ppp2ppp/4p3/3p4/1b1PP3/2N5/PPP2PPP/R1BQKBNR w KQkq=e4e5;rnbqk1nr/ppp2ppp/4p3/3pP3/1b1P4/2N5/PPP2PPP/R1BQKBNR b KQkq=c7c5;rnbqk1nr/pp3ppp/4p3/2ppP3/1b1P4/2N5/PPP2PPP/R1BQKBNR w KQkq=a2a3;rnbqk1nr/pp3ppp/4p3/2ppP3/1b1P4/P1N5/1PP2PPP/R1BQKBNR b KQkq=b4c3;rnbqk1nr/pp3ppp/4p3/2ppP3/3P4/P1b5/1PP2PPP/R1BQKBNR w KQkq=b2c3;rnbqk1nr/pp3ppp/4p3/2ppP3/3P4/P1P5/2P2PPP/R1BQKBNR b KQkq=g8e7;rnbqkbnr/ppp2ppp/4p3/3p4/3PP3/8/PPPN1PPP/R1BQKBNR b KQkq=c7c5;rnbqkbnr/pp3ppp/4p3/2pp4/3PP3/8/PPPN1PPP/R1BQKBNR w KQkq=e4d5;rnbqkbnr/pp3ppp/4p3/2pP4/3P4/8/PPPN1PPP/R1BQKBNR b KQkq=d8d5;rnb1kbnr/pp3ppp/4p3/2pq4/3P4/8/PPPN1PPP/R1BQKBNR w KQkq=f1c4;rnb1kbnr/pp3ppp/4p3/2pq4/2BP4/8/PPPN1PPP/R1BQK1NR b KQkq=d5d6;rnbqkbnr/ppp1pppp/8/3p4/4P3/8/PPPP1PPP/RNBQKBNR w KQkq=e4d5;rnbqkbnr/ppp1pppp/8/3P4/8/8/PPPP1PPP/RNBQKBNR b KQkq=d8d5;rnb1kbnr/ppp1pppp/8/3q4/8/8/PPPP1PPP/RNBQKBNR w KQkq=b1c3;rnb1kbnr/ppp1pppp/8/3q4/8/2N5/PPPP1PPP/R1BQKBNR b KQkq=d5a5;rnb1kbnr/ppp1pppp/8/q7/8/2N5/PPPP1PPP/R1BQKBNR w KQkq=d2d4;rnb1kbnr/ppp1pppp/8/q7/3P4/2N5/PPP2PPP/R1BQKBNR b KQkq=g8f6;rnb1kb1r/ppp1pppp/5n2/q7/3P4/2N5/PPP2PPP/R1BQKBNR w KQkq=g1f3;rnb1kb1r/ppp1pppp/5n2/q7/3P4/2N2N2/PPP2PPP/R1BQKB1R b KQkq=c7c6;rnb1kb1r/pp2pppp/2p2n2/q7/3P4/2N2N2/PPP2PPP/R1BQKB1R w KQkq=f1c4;rnb1kb1r/pp2pppp/2p2n2/q7/2BP4/2N2N2/PPP2PPP/R1BQK2R b KQkq=c8f5;rnbqkb1r/pppppppp/5n2/8/4P3/8/PPPP1PPP/RNBQKBNR w KQkq=e4e5;rnbqkb1r/pppppppp/5n2/4P3/8/8/PPPP1PPP/RNBQKBNR b KQkq=f6d5;rnbqkb1r/pppppppp/8/3nP3/8/8/PPPP1PPP/RNBQKBNR w KQkq=d2d4;rnbqkb1r/pppppppp/8/3nP3/3P4/8/PPP2PPP/RNBQKBNR b KQkq=d7d6;rnbqkb1r/ppp1pppp/3p4/3nP3/3P4/8/PPP2PPP/RNBQKBNR w KQkq=g1f3;rnbqkb1r/ppp1pppp/3p4/3nP3/3P4/5N2/PPP2PPP/RNBQKB1R b KQkq=d6e5;rnbqkb1r/ppp1pppp/8/3np3/3P4/5N2/PPP2PPP/RNBQKB1R w KQkq=f3e5;rnbqkb1r/ppp1pppp/8/3nN3/3P4/8/PPP2PPP/RNBQKB1R b KQkq=c7c6;rnbqkb1r/pp2pppp/2p5/3nN3/3P4/8/PPP2PPP/RNBQKB1R w KQkq=e5f3;rnbqkb1r/pp2pppp/2p5/3n4/3P4/5N2/PPP2PPP/RNBQKB1R b KQkq=c8f5;rnbqkbnr/ppp1pppp/3p4/8/4P3/8/PPPP1PPP/RNBQKBNR w KQkq=d2d4;rnbqkbnr/ppp1pppp/3p4/8/3PP3/8/PPP2PPP/RNBQKBNR b KQkq=g8f6;rnbqkb1r/ppp1pppp/3p1n2/8/3PP3/8/PPP2PPP/RNBQKBNR w KQkq=b1c3;rnbqkb1r/ppp1pppp/3p1n2/8/3PP3/2N5/PPP2PPP/R1BQKBNR b KQkq=g7g6;rnbqkb1r/ppp1pp1p/3p1np1/8/3PP3/2N5/PPP2PPP/R1BQKBNR w KQkq=g1f3;rnbqkb1r/ppp1pp1p/3p1np1/8/3PP3/2N2N2/PPP2PPP/R1BQKB1R b KQkq=f8g7;rnbqk2r/ppp1ppbp/3p1np1/8/3PP3/2N2N2/PPP2PPP/R1BQKB1R w KQkq=f1e2;rnbqk2r/ppp1ppbp/3p1np1/8/3PP3/2N2N2/PPP1BPPP/R1BQK2R b KQkq=e8g8;rnbq1rk1/ppp1ppbp/3p1np1/8/3PP3/2N2N2/PPP1BPPP/R1BQK2R w KQ=e1g1;rnbq1rk1/ppp1ppbp/3p1np1/8/3PP3/2N2N2/PPP1BPPP/R1BQ1RK1 b -=c7c6;rnbqkbnr/pppppp1p/6p1/8/4P3/8/PPPP1PPP/RNBQKBNR w KQkq=d2d4;rnbqkbnr/pppppp1p/6p1/8/3PP3/8/PPP2PPP/RNBQKBNR b KQkq=f8g7;rnbqk1nr/ppppppbp/6p1/8/3PP3/8/PPP2PPP/RNBQKBNR w KQkq=b1c3;rnbqk1nr/ppppppbp/6p1/8/3PP3/2N5/PPP2PPP/R1BQKBNR b KQkq=d7d6;rnbqk1nr/ppp1ppbp/3p2p1/8/3PP3/2N5/PPP2PPP/R1BQKBNR w KQkq=f2f4;rnbqk1nr/ppp1ppbp/3p2p1/8/3PPP2/2N5/PPP3PP/R1BQKBNR b KQkq=g8f6;rnbqk2r/ppp1ppbp/3p1np1/8/3PPP2/2N5/PPP3PP/R1BQKBNR w KQkq=g1f3;rnbqk2r/ppp1ppbp/3p1np1/8/3PPP2/2N2N2/PPP3PP/R1BQKB1R b KQkq=e8g8;rnbqkbnr/pppppppp/8/8/3P4/8/PPP1PPPP/RNBQKBNR b KQkq=g8f6;rnbqkb1r/pppppppp/5n2/8/3P4/8/PPP1PPPP/RNBQKBNR w KQkq=c2c4;rnbqkb1r/pppppppp/5n2/8/2PP4/8/PP2PPPP/RNBQKBNR b KQkq=g7g6;rnbqkb1r/pppppp1p/5np1/8/2PP4/8/PP2PPPP/RNBQKBNR w KQkq=b1c3;rnbqkb1r/pppppp1p/5np1/8/2PP4/2N5/PP2PPPP/R1BQKBNR b KQkq=f8g7;rnbqk2r/ppppppbp/5np1/8/2PP4/2N5/PP2PPPP/R1BQKBNR w KQkq=e2e4;rnbqk2r/ppppppbp/5np1/8/2PPP3/2N5/PP3PPP/R1BQKBNR b KQkq=d7d6;rnbqk2r/ppp1ppbp/3p1np1/8/2PPP3/2N5/PP3PPP/R1BQKBNR w KQkq=g1f3;rnbqk2r/ppp1ppbp/3p1np1/8/2PPP3/2N2N2/PP3PPP/R1BQKB1R b KQkq=e8g8;rnbq1rk1/ppp1ppbp/3p1np1/8/2PPP3/2N2N2/PP3PPP/R1BQKB1R w KQ=f1e2;rnbq1rk1/ppp1ppbp/3p1np1/8/2PPP3/2N2N2/PP2BPPP/R1BQK2R b KQ=e7e5;rnbq1rk1/ppp2pbp/3p1np1/4p3/2PPP3/2N2N2/PP2BPPP/R1BQK2R w KQ=e1g1;rnbq1rk1/ppp2pbp/3p1np1/4p3/2PPP3/2N2N2/PP2BPPP/R1BQ1RK1 b -=b8c6;r1bq1rk1/ppp2pbp/2np1np1/4p3/2PPP3/2N2N2/PP2BPPP/R1BQ1RK1 w -=d4d5;r1bq1rk1/ppp2pbp/2np1np1/3Pp3/2P1P3/2N2N2/PP2BPPP/R1BQ1RK1 b -=c6e7;rnbqkb1r/ppp1pp1p/5np1/3p4/2PP4/2N5/PP2PPPP/R1BQKBNR w KQkq=c4d5;rnbqkb1r/ppp1pp1p/5np1/3P4/3P4/2N5/PP2PPPP/R1BQKBNR b KQkq=f6d5;rnbqkb1r/ppp1pp1p/6p1/3n4/3P4/2N5/PP2PPPP/R1BQKBNR w KQkq=e2e4;rnbqkb1r/ppp1pp1p/6p1/3n4/3PP3/2N5/PP3PPP/R1BQKBNR b KQkq=d5c3;rnbqkb1r/ppp1pp1p/6p1/8/3PP3/2n5/PP3PPP/R1BQKBNR w KQkq=b2c3;rnbqkb1r/ppp1pp1p/6p1/8/3PP3/2P5/P4PPP/R1BQKBNR b KQkq=f8g7;rnbqk2r/ppp1ppbp/6p1/8/3PP3/2P5/P4PPP/R1BQKBNR w KQkq=f1c4;rnbqk2r/ppp1ppbp/6p1/8/2BPP3/2P5/P4PPP/R1BQK1NR b KQkq=c7c5;rnbqkbnr/ppp1pppp/8/3p4/3P4/8/PPP1PPPP/RNBQKBNR w KQkq=c2c4;rnbqkbnr/ppp1pppp/8/3p4/2PP4/8/PP2PPPP/RNBQKBNR b KQkq=c7c6;rnbqkbnr/pp2pppp/2p5/3p4/2PP4/8/PP2PPPP/RNBQKBNR w KQkq=b1c3;rnbqkbnr/pp2pppp/2p5/3p4/2PP4/2N5/PP2PPPP/R1BQKBNR b KQkq=g8f6;rnbqkb1r/pp2pppp/2p2n2/3p4/2PP4/2N5/PP2PPPP/R1BQKBNR w KQkq=g1f3;rnbqkb1r/pp2pppp/2p2n2/3p4/2PP4/2N2N2/PP2PPPP/R1BQKB1R b KQkq=e7e6;rnbqkb1r/pp3ppp/2p1pn2/3p4/2PP4/2N2N2/PP2PPPP/R1BQKB1R w KQkq=e2e3;rnbqkb1r/pp3ppp/2p1pn2/3p4/2PP4/2N1PN2/PP3PPP/R1BQKB1R b KQkq=b8d7;r1bqkb1r/pp1n1ppp/2p1pn2/3p4/2PP4/2N1PN2/PP3PPP/R1BQKB1R w KQkq=f1d3;r1bqkb1r/pp1n1ppp/2p1pn2/3p4/2PP4/2NBPN2/PP3PPP/R1BQK2R b KQkq=d5c4;r1bqkb1r/pp1n1ppp/2p1pn2/8/2pP4/2NBPN2/PP3PPP/R1BQK2R w KQkq=d3c4;r1bqkb1r/pp1n1ppp/2p1pn2/8/2BP4/2N1PN2/PP3PPP/R1BQK2R b KQkq=b7b5;r1bqkb1r/p2n1ppp/2p1pn2/1p6/2BP4/2N1PN2/PP3PPP/R1BQK2R w KQkq=c4d3;r1bqkb1r/p2n1ppp/2p1pn2/1p6/3P4/2NBPN2/PP3PPP/R1BQK2R b KQkq=c8b7;r2qkb1r/pb1n1ppp/2p1pn2/1p6/3P4/2NBPN2/PP3PPP/R1BQK2R w KQkq=e1g1;r2qkb1r/pb1n1ppp/2p1pn2/1p6/3P4/2NBPN2/PP3PPP/R1BQ1RK1 b kq=f8e7;rnbqkbnr/pp2pppp/2p5/3p4/2PP4/5N2/PP2PPPP/RNBQKB1R b KQkq=g8f6;rnbqkb1r/pp2pppp/2p2n2/3p4/2PP4/5N2/PP2PPPP/RNBQKB1R w KQkq=e2e3;rnbqkb1r/pp2pppp/2p2n2/3p4/2PP4/4PN2/PP3PPP/RNBQKB1R b KQkq=e7e6;rnbqkb1r/pp3ppp/2p1pn2/3p4/2PP4/4PN2/PP3PPP/RNBQKB1R w KQkq=b1c3;rnbqkb1r/pp3ppp/2p1pn2/8/2pP4/2N1PN2/PP3PPP/R1BQKB1R w KQkq=f1c4;rnbqkb1r/pp3ppp/2p1pn2/8/2BP4/2N1PN2/PP3PPP/R1BQK2R b KQkq=f8b4;rnbqkb1r/pppp1ppp/4pn2/8/2PP4/8/PP2PPPP/RNBQKBNR w KQkq=b1c3;rnbqkb1r/pppp1ppp/4pn2/8/2PP4/2N5/PP2PPPP/R1BQKBNR b KQkq=f8b4;rnbqk2r/pppp1ppp/4pn2/8/1bPP4/2N5/PP2PPPP/R1BQKBNR w KQkq=e2e3;rnbqk2r/pppp1ppp/4pn2/8/1bPP4/2N1P3/PP3PPP/R1BQKBNR b KQkq=e8g8;rnbq1rk1/pppp1ppp/4pn2/8/1bPP4/2N1P3/PP3PPP/R1BQKBNR w KQ=f1d3;rnbq1rk1/pppp1ppp/4pn2/8/1bPP4/2NBP3/PP3PPP/R1BQK1NR b KQ=d7d5;rnbq1rk1/ppp2ppp/4pn2/3p4/1bPP4/2NBP3/PP3PPP/R1BQK1NR w KQ=g1f3;rnbq1rk1/ppp2ppp/4pn2/3p4/1bPP4/2NBPN2/PP3PPP/R1BQK2R b KQ=c7c5;rnbq1rk1/pp3ppp/4pn2/2pp4/1bPP4/2NBPN2/PP3PPP/R1BQK2R w KQ=e1g1;rnbq1rk1/pp3ppp/4pn2/2pp4/1bPP4/2NBPN2/PP3PPP/R1BQ1RK1 b -=d5c4;rnbq1rk1/pp3ppp/4pn2/2p5/1bpP4/2NBPN2/PP3PPP/R1BQ1RK1 w -=d3c4;rnbq1rk1/pp3ppp/4pn2/2p5/1bBP4/2N1PN2/PP3PPP/R1BQ1RK1 b -=b8d7;rnbqkb1r/pppp1ppp/4pn2/8/2PP4/5N2/PP2PPPP/RNBQKB1R b KQkq=b7b6;rnbqkb1r/p1pp1ppp/1p2pn2/8/2PP4/5N2/PP2PPPP/RNBQKB1R w KQkq=g2g3;rnbqkb1r/p1pp1ppp/1p2pn2/8/2PP4/5NP1/PP2PP1P/RNBQKB1R b KQkq=c8a6;rn1qkb1r/p1pp1ppp/bp2pn2/8/2PP4/5NP1/PP2PP1P/RNBQKB1R w KQkq=b2b3;rn1qkb1r/p1pp1ppp/bp2pn2/8/2PP4/1P3NP1/P3PP1P/RNBQKB1R b KQkq=a6b7;rn1qkb1r/pbpp1ppp/1p2pn2/8/2PP4/1P3NP1/P3PP1P/RNBQKB1R w KQkq=f1g2;rn1qkb1r/pbpp1ppp/1p2pn2/8/2PP4/1P3NP1/P3PPBP/RNBQK2R b KQkq=f8e7;rn1qk2r/pbppbppp/1p2pn2/8/2PP4/1P3NP1/P3PPBP/RNBQK2R w KQkq=e1g1;rn1qk2r/pbppbppp/1p2pn2/8/2PP4/1P3NP1/P3PPBP/RNBQ1RK1 b kq=e8g8;rnbqkbnr/ppppp1pp/8/5p2/3P4/8/PPP1PPPP/RNBQKBNR w KQkq=g2g3;rnbqkbnr/ppppp1pp/8/5p2/3P4/6P1/PPP1PP1P/RNBQKBNR b KQkq=g8f6;rnbqkb1r/ppppp1pp/5n2/5p2/3P4/6P1/PPP1PP1P/RNBQKBNR w KQkq=f1g2;rnbqkb1r/ppppp1pp/5n2/5p2/3P4/6P1/PPP1PPBP/RNBQK1NR b KQkq=e7e6;rnbqkb1r/pppp2pp/4pn2/5p2/3P4/6P1/PPP1PPBP/RNBQK1NR w KQkq=c2c4;rnbqkb1r/pppp2pp/4pn2/5p2/2PP4/6P1/PP2PPBP/RNBQK1NR b KQkq=d7d5;rnbqkb1r/ppp3pp/4pn2/3p1p2/2PP4/6P1/PP2PPBP/RNBQK1NR w KQkq=g1f3;rnbqkb1r/ppp3pp/4pn2/3p1p2/2PP4/5NP1/PP2PPBP/RNBQK2R b KQkq=c7c6;rnbqkb1r/pp4pp/2p1pn2/3p1p2/2PP4/5NP1/PP2PPBP/RNBQK2R w KQkq=e1g1;rnbqkb1r/pp4pp/2p1pn2/3p1p2/2PP4/5NP1/PP2PPBP/RNBQ1RK1 b kq=f8d6;rnbqkb1r/pppp1ppp/4pn2/8/2PP4/6P1/PP2PP1P/RNBQKBNR b KQkq=d7d5;rnbqkb1r/ppp2ppp/4pn2/3p4/2PP4/6P1/PP2PP1P/RNBQKBNR w KQkq=f1g2;rnbqkb1r/ppp2ppp/4pn2/3p4/2PP4/6P1/PP2PPBP/RNBQK1NR b KQkq=f8e7;rnbqk2r/ppp1bppp/4pn2/3p4/2PP4/6P1/PP2PPBP/RNBQK1NR w KQkq=g1f3;rnbqk2r/ppp1bppp/4pn2/3p4/2PP4/5NP1/PP2PPBP/RNBQK2R b KQkq=e8g8;rnbq1rk1/ppp1bppp/4pn2/3p4/2PP4/5NP1/PP2PPBP/RNBQK2R w KQ=e1g1;rnbq1rk1/ppp1bppp/4pn2/3p4/2PP4/5NP1/PP2PPBP/RNBQ1RK1 b -=d5c4;rnbq1rk1/ppp1bppp/4pn2/8/2pP4/5NP1/PP2PPBP/RNBQ1RK1 w -=d1c2;rnbq1rk1/ppp1bppp/4pn2/8/2pP4/5NP1/PPQ1PPBP/RNB2RK1 b -=a7a6;rnbq1rk1/1pp1bppp/p3pn2/8/2pP4/5NP1/PPQ1PPBP/RNB2RK1 w -=c2c4;rnbq1rk1/1pp1bppp/p3pn2/8/2QP4/5NP1/PP2PPBP/RNB2RK1 b -=b7b5;rnbqkbnr/ppp1pppp/8/3p4/3P1B2/8/PPP1PPPP/RN1QKBNR b KQkq=g8f6;rnbqkb1r/ppp1pppp/5n2/3p4/3P1B2/8/PPP1PPPP/RN1QKBNR w KQkq=e2e3;rnbqkb1r/ppp1pppp/5n2/3p4/3P1B2/4P3/PPP2PPP/RN1QKBNR b KQkq=e7e6;rnbqkb1r/ppp2ppp/4pn2/3p4/3P1B2/4P3/PPP2PPP/RN1QKBNR w KQkq=g1f3;rnbqkb1r/ppp2ppp/4pn2/3p4/3P1B2/4PN2/PPP2PPP/RN1QKB1R b KQkq=c7c5;rnbqkb1r/pp3ppp/4pn2/2pp4/3P1B2/4PN2/PPP2PPP/RN1QKB1R w KQkq=c2c3;rnbqkb1r/pp3ppp/4pn2/2pp4/3P1B2/2P1PN2/PP3PPP/RN1QKB1R b KQkq=b8c6;r1bqkb1r/pp3ppp/2n1pn2/2pp4/3P1B2/2P1PN2/PP3PPP/RN1QKB1R w KQkq=b1d2;r1bqkb1r/pp3ppp/2n1pn2/2pp4/3P1B2/2P1PN2/PP1N1PPP/R2QKB1R b KQkq=f8d6;r1bqk2r/pp3ppp/2nbpn2/2pp4/3P1B2/2P1PN2/PP1N1PPP/R2QKB1R w KQkq=f4g3;r1bqk2r/pp3ppp/2nbpn2/2pp4/3P4/2P1PNB1/PP1N1PPP/R2QKB1R b KQkq=e8g8;rnbqkbnr/pppppppp/8/8/2P5/8/PP1PPPPP/RNBQKBNR b KQkq=e7e5;rnbqkbnr/pppp1ppp/8/4p3/2P5/8/PP1PPPPP/RNBQKBNR w KQkq=b1c3;rnbqkbnr/pppp1ppp/8/4p3/2P5/2N5/PP1PPPPP/R1BQKBNR b KQkq=g8f6;rnbqkb1r/pppp1ppp/5n2/4p3/2P5/2N5/PP1PPPPP/R1BQKBNR w KQkq=g2g3;rnbqkb1r/pppp1ppp/5n2/4p3/2P5/2N3P1/PP1PPP1P/R1BQKBNR b KQkq=d7d5;rnbqkb1r/ppp2ppp/5n2/3pp3/2P5/2N3P1/PP1PPP1P/R1BQKBNR w KQkq=c4d5;rnbqkb1r/ppp2ppp/5n2/3Pp3/8/2N3P1/PP1PPP1P/R1BQKBNR b KQkq=f6d5;rnbqkb1r/ppp2ppp/8/3np3/8/2N3P1/PP1PPP1P/R1BQKBNR w KQkq=f1g2;rnbqkb1r/ppp2ppp/8/3np3/8/2N3P1/PP1PPPBP/R1BQK1NR b KQkq=d5b6;rnbqkb1r/ppp2ppp/1n6/4p3/8/2N3P1/PP1PPPBP/R1BQK1NR w KQkq=g1f3;rnbqkb1r/ppp2ppp/1n6/4p3/8/2N2NP1/PP1PPPBP/R1BQK2R b KQkq=b8c6;r1bqkb1r/ppp2ppp/1nn5/4p3/8/2N2NP1/PP1PPPBP/R1BQK2R w KQkq=e1g1;r1bqkb1r/ppp2ppp/1nn5/4p3/8/2N2NP1/PP1PPPBP/R1BQ1RK1 b kq=f8e7;rnbqkbnr/pp1ppppp/8/2p5/2P5/8/PP1PPPPP/RNBQKBNR w KQkq=b1c3;rnbqkbnr/pp1ppppp/8/2p5/2P5/2N5/PP1PPPPP/R1BQKBNR b KQkq=b8c6;r1bqkbnr/pp1ppppp/2n5/2p5/2P5/2N5/PP1PPPPP/R1BQKBNR w KQkq=g2g3;r1bqkbnr/pp1ppppp/2n5/2p5/2P5/2N3P1/PP1PPP1P/R1BQKBNR b KQkq=g7g6;r1bqkbnr/pp1ppp1p/2n3p1/2p5/2P5/2N3P1/PP1PPP1P/R1BQKBNR w KQkq=f1g2;r1bqkbnr/pp1ppp1p/2n3p1/2p5/2P5/2N3P1/PP1PPPBP/R1BQK1NR b KQkq=f8g7;r1bqk1nr/pp1pppbp/2n3p1/2p5/2P5/2N3P1/PP1PPPBP/R1BQK1NR w KQkq=g1f3;r1bqk1nr/pp1pppbp/2n3p1/2p5/2P5/2N2NP1/PP1PPPBP/R1BQK2R b KQkq=g8f6;rnbqkbnr/pppppppp/8/8/8/5N2/PPPPPPPP/RNBQKB1R b KQkq=d7d5;rnbqkbnr/ppp1pppp/8/3p4/8/5N2/PPPPPPPP/RNBQKB1R w KQkq=g2g3;rnbqkbnr/ppp1pppp/8/3p4/8/5NP1/PPPPPP1P/RNBQKB1R b KQkq=g8f6;rnbqkb1r/ppp1pppp/5n2/3p4/8/5NP1/PPPPPP1P/RNBQKB1R w KQkq=f1g2;rnbqkb1r/ppp1pppp/5n2/3p4/8/5NP1/PPPPPPBP/RNBQK2R b KQkq=e7e6;rnbqkb1r/ppp2ppp/4pn2/3p4/8/5NP1/PPPPPPBP/RNBQK2R w KQkq=e1g1;rnbqkb1r/ppp2ppp/4pn2/3p4/8/5NP1/PPPPPPBP/RNBQ1RK1 b kq=f8e7;rnbqk2r/ppp1bppp/4pn2/3p4/8/5NP1/PPPPPPBP/RNBQ1RK1 w kq=c2c4;rnbqk2r/ppp1bppp/4pn2/3p4/2P5/5NP1/PP1PPPBP/RNBQ1RK1 b kq=e8g8"
    for kv in string.gmatch(bd, "[^;]+") do
      local eq = string.find(kv, "=", 1, true)
      if eq then BOOK[string.sub(kv, 1, eq - 1)] = string.sub(kv, eq + 1) end
    end
  end
  local function bookKeyOf()
    local rows = {}
    for r = 7, 0, -1 do
      local row, emp = "", 0
      for f = 0, 7 do
        local p = B[f + r * 16]
        if p == 0 then emp = emp + 1
        else
          if emp > 0 then row = row .. emp emp = 0 end
          local L = string.sub("PNBRQK", math.abs(p), math.abs(p))
          row = row .. (p > 0 and L or string.lower(L))
        end
      end
      if emp > 0 then row = row .. emp end
      rows[#rows + 1] = row
    end
    local cst = ""
    if band(castling, 1) ~= 0 then cst = cst .. "K" end
    if band(castling, 2) ~= 0 then cst = cst .. "Q" end
    if band(castling, 4) ~= 0 then cst = cst .. "k" end
    if band(castling, 8) ~= 0 then cst = cst .. "q" end
    if cst == "" then cst = "-" end
    return table.concat(rows, "/") .. " " .. (turn > 0 and "w" or "b") .. " " .. cst
  end

  local function think(fen, budgetMs)
    fromFen(fen)
    nnueOn = nnueLive
    if nnueOn ~= lastNnueOn then lastNnueOn = nnueOn ttClear() end
    nodes = 0
    timeUp = false
    killers = {}
    histT = {}
    PKh[0] = zh PKl[0] = zl
    lastY = os.clock()
    deadline = os.clock() + (budgetMs or 1000) / 1000
    local ms = order(gen(false))
    local legal = {}
    for i = 1, #ms do
      local mover = make(ms[i])
      if not attacked(mover > 0 and kw or kb, -mover) then
        legal[#legal + 1] = ms[i]
      end
      unmake()
    end
    if #legal == 0 then return nil end
    local bookMv = BOOK[bookKeyOf()]
    if bookMv then
      for i = 1, #legal do
        local m = legal[i]
        local f = m % 128
        local t = math.floor(m / 128) % 128
        local pr = math.floor(m / 1048576) % 8
        local u = sqName(f) .. sqName(t)
        if pr ~= 0 then u = u .. string.sub("nbrq", pr - 1, pr - 1) end
        if u == bookMv then
          return { uci = u, score = evaluate(), depth = 0, nodes = 0, book = true }
        end
      end
    end
    local best = legal[1]
    local bestScore = 0
    local doneDepth = 0
    for d = 1, 32 do
      local alpha = -INF
      local itBest = nil
      local itScore = -INF
      local ordered = {}
      ordered[1] = best
      local k = 2
      for i = 1, #legal do
        if legal[i] ~= best then ordered[k] = legal[i] k = k + 1 end
      end
      for i = 1, #ordered do
        make(ordered[i])
        local sc = -search(d - 1, -INF, -alpha, 1)
        unmake()
        if timeUp then break end
        if sc > itScore then itScore = sc itBest = ordered[i] end
        if sc > alpha then alpha = sc end
      end
      if itBest and (not timeUp or d == 1) then
        best = itBest
        bestScore = itScore
        doneDepth = d
      end
      if timeUp then break end
      if bestScore > MATE - 200 then break end
    end
    local f = best % 128
    local t = math.floor(best / 128) % 128
    local pr = math.floor(best / 1048576) % 8
    local uci = sqName(f) .. sqName(t)
    if pr ~= 0 then uci = uci .. string.sub("nbrq", pr - 1, pr - 1) end
    return { uci = uci, score = bestScore, depth = doneDepth, nodes = nodes }
  end

  local function perft(depth)
    if depth == 0 then return 1 end
    local ms = gen(false)
    local n = 0
    for i = 1, #ms do
      local mover = make(ms[i])
      if not attacked(mover > 0 and kw or kb, -mover) then
        n = n + perft(depth - 1)
      end
      unmake()
    end
    return n
  end

  return { fromFen = fromFen, think = think, perft = perft, sqName = sqName, setNNUE = function(p, o) NNUE.init(p, o) end, nnueReady = function() return NNUE.ready end, dbg = { gen = gen, make = make, unmake = unmake, hashSync = hashSync } }
end)()
_G.RoChessEngine = E
local ENGINE = _G.RoChessEngine
local Players = game:GetService("Players")
local LP = Players.LocalPlayer
local PG = LP:WaitForChild("PlayerGui")

local ASSET = {
    [133288029788689] = { "R", true }, [111025513068016] = { "N", true },
    [85269847273836]  = { "B", true }, [128494764910602] = { "Q", true },
    [108253639129512] = { "K", true }, [130108347060797] = { "P", true },
    [92908975354335]  = { "R", false }, [104573159846789] = { "N", false },
    [72796651173850]  = { "B", false }, [87797543393819] = { "Q", false },
    [99364349373891]  = { "K", false }, [71167246324478]  = { "P", false },
}

local CELL = 28
local FLIP = false
-- [FIX Den] O tren ban overlay tuong ung voi 1 o logic (vuong co) khi nhin tu Den (FLIP=true).
local function dispSqOf(sq)
    if not FLIP then return sq end
    local f = string.find("abcdefgh", string.sub(sq, 1, 1))
    local r = tonumber(string.sub(sq, 2))
    if not f or not r then return sq end
    return string.sub("abcdefgh", 9 - f, 9 - f) .. (9 - r)
end
local applyViewFlip = function() end -- forward-declare, gan that sau khi tao cells
local turn = "w" -- ben sap di (Trang="w" / Den="b"), tu dong theo quan vua di
local prevGrid = nil
local lastMove = nil
local lastSig = ""
local candSig = nil
local candCount = 0
local pendingCompute = nil
local missBoard = 0
local dead = false
local engCache = {}
local engBusy = false
local engPending = nil
-- [FIX] Doc moi anh quan duoi Pieces theo asset trang/den cua chinh no (khong dua vao ten folder).
-- Phe minh luon o duoi ban co (xem myColor), engine CHI tinh o luot minh de khoi lang phi tai nguyen;
-- nut Toggle "My Turn" dao luot ngay khi bi lech.
local manualFlip = false -- nguoi dung tu bam nut [flip] thi dung goc nhin do toi van moi
local orientationLocked = false -- da chot FLIP o dau van
local lastMoverColor = nil -- mau (w/b) cua quan vua di
-- [FIX moi] Phe minh: ban co luon dat quan minh o DUOI, quan dich o tren.
-- myColor duoc chot tu hang quan duoi cung o dau van (asset mau), khoa ca van.
local myColor = nil
local moveNo = 1 -- bo dem nuoc (fullmove): tang sau khi Den di 1 nuoc
local manualTurn = false -- nguot dung vua bam toggle "My Turn": huu dong bo se ton trong den nuoc di tiep theo
local lastGrid = nil
local lastAskedFen = nil
local turnUncertain = false
local statLbl = nil -- forward-declare (UI tao o duoi dung chung bien nay)
local nnueSuffix = function() return "" end -- gan sau o duoi khi khoi dong tai NNUE
local moveBar = nil
local clearArt = function() end -- forward-declare (gan that o duoi, dung o readGrid/nut Lat)

local function clamp(v, a, b) return math.max(a, math.min(b, v)) end
local function assetOf(s) return tonumber(string.match(s or "", "rbxassetid://(%d+)")) end

local function oppColor(c) return c == "w" and "b" or "w" end
local function sideName(c) return c == "w" and "Trắng" or "Đen" end

-- [FIX ca 2 ben] Luot hien tai = nguoc mau quan vua di. Ham nay chay lai moi poll
-- (ke ca khi ban dung yen) nen luot luon tu sua neu tung bi lech.
local function syncTurnFromLastMove()
    if manualTurn then return turn end
    if lastMoverColor ~= nil then turn = oppColor(lastMoverColor) end
    return turn
end

-- Boi quan theo CHINH no: asset trang/den truoc, hut thi doan theo ten Instance.
local function pieceKindFromName(s)
    s = string.lower(s or "")
    if string.find(s, "pawn", 1, true) then return "P" end
    if string.find(s, "knight", 1, true) then return "N" end
    if string.find(s, "bishop", 1, true) then return "B" end
    if string.find(s, "rook", 1, true) then return "R" end
    if string.find(s, "queen", 1, true) then return "Q" end
    if string.find(s, "king", 1, true) then return "K" end
    if #s == 1 and string.find("pnbrqk", s, 1, true) then return string.upper(s) end
    return nil
end

local function pieceWhiteFromName(s)
    s = string.lower(s or "")
    if string.find(s, "white", 1, true) or string.find(s, "light", 1, true) then return true end
    if string.find(s, "black", 1, true) or string.find(s, "dark", 1, true) then return false end
    return nil
end

local function pieceInfoOf(img)
    local e = ASSET[assetOf(img.Image)]
    if e then return e[1], e[2] end -- loai quan, co phai trang (asset trang/den cua game)
    local parentName = img.Parent and img.Parent.Name or ""
    local letter = pieceKindFromName(img.Name) or pieceKindFromName(parentName)
    local isWhite = pieceWhiteFromName(img.Name .. " " .. parentName)
    return letter, isWhite
end

local function findBoardPieces()
    local ok, pieces = pcall(function() return PG.ChessUI.Root.Board.Pieces end)
    if ok and pieces and pieces.Parent and pieces.Parent.AbsoluteSize.X > 50 then
        return pieces.Parent, pieces
    end
    for _, d in ipairs(PG:GetDescendants()) do
        if d.Name == "Pieces" and d.Parent and d.Parent.Name == "Board" and d.Parent.AbsoluteSize.X > 50 then
            return d.Parent, d
        end
    end
    return nil, nil
end

local function readGrid()
    local board, pieces = findBoardPieces()
    if not board then return nil end
    local bAbs, bSize = board.AbsolutePosition, board.AbsoluteSize
    local cw, ch = bSize.X / 8, bSize.Y / 8

    -- [FIX ca 2 ben] Quet MOI anh quan duoi Pieces, KHONG dua vao ten folder/container nao ca
    -- (ban truoc dua vao ten thu muc nen game doi cau truc la hong). Mau cua quan lay
    -- tu chinh anh quan: asset trang/den trong bang ASSET, hut thi ten Instance (WhitePawn...).
    local raw, byPixel = {}, {}
    for _, img in ipairs(pieces:GetDescendants()) do
        if img:IsA("ImageLabel") or img:IsA("ImageButton") then
            local letter, isWhite = pieceInfoOf(img)
            if letter then
                local c = img.AbsolutePosition + img.AbsoluteSize / 2
                local pxCol = clamp(math.floor((c.X - bAbs.X) / cw) + 1, 1, 8)
                local pxRow = clamp(math.floor((c.Y - bAbs.Y) / ch) + 1, 1, 8)
                local pxKey = pxCol .. "," .. pxRow
                local prev = byPixel[pxKey]
                -- Trung o pixel (anh chong/bong do) thi giu quan dau tien; neu quan truoc khong
                -- ro mau ma quan nay ro mau thi thay bang quan ro mau.
                if not prev or (prev.isWhite == nil and isWhite ~= nil) then
                    local entry = { letter = letter, isWhite = isWhite, img = img, pxCol = pxCol, pxRow = pxRow }
                    if prev then
                        for i, e in ipairs(raw) do if e == prev then raw[i] = entry break end end
                    else
                        raw[#raw + 1] = entry
                    end
                    byPixel[pxKey] = entry
                end
            end
        end
    end
    if #raw == 0 then return {} end

    -- Dau van tu chot goc nhin FLIP theo cot pixel cua 2 vua (khong dung nut bam):
    --   2 vua cung cot pixel 5 -> nhin tu phia Trang (FLIP=false)
    --   2 vua cung cot pixel 4 -> ban da xoay 180 cho nguoi cam Den (FLIP=true)
    if not manualFlip and not orientationLocked and #raw >= 12 then
        local kings, homePawns = {}, 0
        local topW, topB, botW, botB = 0, 0, 0, 0
        for _, e in ipairs(raw) do
            if e.letter == "K" then kings[#kings + 1] = e end
            if e.letter == "P" and (e.pxRow == 2 or e.pxRow == 7) then homePawns += 1 end
            if e.pxRow <= 3 then
                if e.isWhite == true then topW += 1 elseif e.isWhite == false then topB += 1 end
            elseif e.pxRow >= 6 then
                if e.isWhite == true then botW += 1 elseif e.isWhite == false then botB += 1 end
            end
        end
        local newFlip = nil
        if #kings == 2 and homePawns >= 12 and kings[1].pxCol == kings[2].pxCol
            and ((kings[1].pxRow == 1 and kings[2].pxRow == 8) or (kings[1].pxRow == 8 and kings[2].pxRow == 1)) then
            newFlip = kings[1].pxCol == 4 -- rule exact o the khai cuoc
        else
            -- Giua van (vua da nhap thanh / quan da hao): phe co nhieu quan o nua tren man
            -- hinh la chu nha cua nua tren. Quan Trang o tren nhieu -> ban xoay cho nguoi
            -- cam Den (Trang o tren, Den o duoi) -> FLIP=true. Truoc day chi khoa o khai
            -- cuoc nen gan giua van bi FLIP sai -> FEN xoay 180 -> tot Den "o hang 2" va
            -- engine biu nuoc phong cap lui kieu f2->f1.
            local score = (topW + botB) - (topW + botB)
            if score >= 4 then newFlip = true
            elseif score <= -4 then newFlip = false end
        end
        if newFlip ~= nil then
            if newFlip ~= FLIP then FLIP = newFlip applyViewFlip() clearArt() end
            myColor = FLIP and "b" or "w" -- khoa luon phe minh theo goc nhin vua phat hien
            orientationLocked = true
        end
    end

    for _, e in ipairs(raw) do
        local col, row = e.pxCol, e.pxRow
        if FLIP then col, row = 9 - col, 9 - row end
        e.sq = string.sub("abcdefgh", col, col) .. (9 - row)
        e.rank = 9 - row
    end

    -- Fallback mau khi anh quan la (theme moi chua co trong bang ASSET va ten khong co white/black):
    -- chi dung o dau van khi 2 vua dung dung e1/e8 (tot hang 2 = Trang, hang 7 = Den).
    local startLike = #raw >= 28
    local kingHome = false
    if startLike then
        local hasKe1, hasKe8 = false, false
        for _, e in ipairs(raw) do
            if e.letter == "K" and e.sq == "e1" then hasKe1 = true end
            if e.letter == "K" and e.sq == "e8" then hasKe8 = true end
        end
        kingHome = hasKe1 and hasKe8
    end

    -- [FIX moi] Phe minh = mau quan o hang DUOI cung cua ban co (pxRow 7-8 = phia nguoi choi).
    -- Dau van (hoac lan dau thay ban): vote theo asset mau cua cac quan o 2 hang duoi + tin hieu
    -- cot vua duoi cung (cot 5 = vua trang o e1, cot 4 = vua den o e8 khi ban xoay 180).
    if myColor == nil and #raw >= 10 then
        local wVotes, bVotes = 0, 0
        for _, e in ipairs(raw) do
            if e.pxRow >= 7 and e.isWhite ~= nil then
                if e.isWhite then wVotes = wVotes + 1 else bVotes = bVotes + 1 end
            end
            if e.letter == "K" and e.pxRow == 8 then
                if e.pxCol == 5 then wVotes = wVotes + 4
                elseif e.pxCol == 4 then bVotes = bVotes + 4 end
            end
        end
        if wVotes ~= bVotes and math.abs(wVotes - bVotes) >= 3 then
            myColor = wVotes > bVotes and "w" or "b"
        end
    end

    -- [FIX Den] FLIP va myColor phai nhat quan voi nhau (ban game xoay 180 khi minh cam Den).
    -- Neu FLIP khoa sai tu dau van thi moi lan quet deu ra the co lat nguoc -> bot danh nhu thi quan.
    if not manualFlip and myColor ~= nil and FLIP ~= (myColor == "b") then
        FLIP = (myColor == "b")
        orientationLocked = true
        applyViewFlip()
        prevGrid = nil
        for _, e in ipairs(raw) do
            local col, row = e.pxCol, e.pxRow
            if FLIP then col, row = 9 - col, 9 - row end
            e.sq = string.sub("abcdefgh", col, col) .. (9 - row)
            e.rank = 9 - row
        end
        local hasKe1b, hasKe8b = false, false
        for _, e in ipairs(raw) do
            if e.letter == "K" and e.sq == "e1" then hasKe1b = true end
            if e.letter == "K" and e.sq == "e8" then hasKe8b = true end
        end
        kingHome = hasKe1b and hasKe8b
    end

    local grid = {}
    for _, e in ipairs(raw) do
        local col = nil
        if e.isWhite ~= nil then
            col = e.isWhite and "w" or "b"
        elseif kingHome then
            if (e.letter == "P" and e.rank == 2) or e.sq == "e1" or e.rank == 1 then col = "w"
            elseif (e.letter == "P" and e.rank == 7) or e.sq == "e8" or e.rank == 8 then col = "b" end
        end
        if not col then col = "w" end
        grid[e.sq] = {
            fen = col == "w" and e.letter or string.lower(e.letter),
            img = e.img,
            color = col,
        }
    end
    return grid
end

local function diffSquares(grid)
    if not prevGrid then return nil end
    local changed = {}
    for sq, g in pairs(prevGrid) do
        local c = grid[sq]
        if c == nil or c.fen ~= g.fen then changed[#changed + 1] = sq end
    end
    for sq, g in pairs(grid) do
        if prevGrid[sq] == nil then changed[#changed + 1] = sq end
    end
    return changed
end

local function detectMove(grid, changed)
    local occupied, vacated = {}, {}
    for _, sq in ipairs(changed) do
        if grid[sq] then occupied[#occupied + 1] = sq else vacated[#vacated + 1] = sq end
    end
    if #occupied == 0 then return false end

    -- Chon o den co chu dich: uu tien o chua Vua (nhap thanh), roi o ma loai quan da thay doi
    -- so voi ban truoc (an quan / phong cap).
    local arrival = nil
    for _, sq in ipairs(occupied) do
        if string.upper(grid[sq].fen) == "K" then arrival = sq break end
    end
    if not arrival then
        for _, sq in ipairs(occupied) do
            local old = prevGrid and prevGrid[sq]
            if not old or old.fen ~= grid[sq].fen then arrival = sq break end
        end
        arrival = arrival or occupied[1]
    end

    local mover = grid[arrival]
    if not mover then return false end
    local moverColor = mover.color or (mover.fen ~= string.lower(mover.fen) and "w" or "b")

    local fromSq = vacated[1]
    for _, sq in ipairs(vacated) do
        local old = prevGrid and prevGrid[sq]
        if old and ((old.color and old.color == moverColor)
            or (string.upper(old.fen) == "K" and string.upper(mover.fen) == "K")) then
            fromSq = sq break
        end
    end

    lastMove = { from = fromSq, to = arrival }
    -- Ghi mau quan vua di (tu anh quan, khong qua folder) roi suy luot = mau nguoc lai.
    lastMoverColor = moverColor
    manualTurn = false
    if moverColor == "b" then moveNo = moveNo + 1 end
    turn = oppColor(moverColor)
    turnUncertain = false
    return true
end

local function toFen(grid, stm)
    local rows = {}
    for rank = 8, 1, -1 do
        local row, empty = "", 0
        for col = 1, 8 do
            local sq = string.sub("abcdefgh", col, col) .. rank
            local cell = grid[sq]
            if cell then
                if empty > 0 then row = row .. empty empty = 0 end
                row = row .. cell.fen
            else
                empty = empty + 1
            end
        end
        if empty > 0 then row = row .. empty end
        table.insert(rows, row)
    end
    local cast = ""
    local function at(sq) return grid[sq] and grid[sq].fen end
    if at("e1") == "K" then
        if at("h1") == "R" then cast = cast .. "K" end
        if at("a1") == "R" then cast = cast .. "Q" end
    end
    if at("e8") == "k" then
        if at("h8") == "r" then cast = cast .. "k" end
        if at("a8") == "r" then cast = cast .. "q" end
    end
    if cast == "" then cast = "-" end
    return table.concat(rows, "/") .. " " .. stm .. " " .. cast .. " - 0 1"
end

local START_BOARD = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR"
local function isStartGrid(grid)
    local fen = toFen(grid, "w")
    return string.sub(fen, 1, #START_BOARD) == START_BOARD
end

local gui = Instance.new("ScreenGui")
gui.Name = "RoChess"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = PG

local BW = CELL * 8
local W = BW + 16
local H = 388
local root = Instance.new("Frame")
root.Size = UDim2.fromOffset(W, H)
root.Position = UDim2.new(0.5, -W / 2, 0.55, -H / 2)
root.BackgroundColor3 = Color3.fromRGB(22, 18, 14)
root.BorderSizePixel = 0
root.Active = true
pcall(function() root.Draggable = true end)
root.Parent = gui

local rootCorner = Instance.new("UICorner")
rootCorner.CornerRadius = UDim.new(0, 14)
rootCorner.Parent = root
local rootStroke = Instance.new("UIStroke")
rootStroke.Color = Color3.fromRGB(112, 90, 50)
rootStroke.Thickness = 1
rootStroke.Parent = root

-- Header: title ben trai, pill hien "Nuoc X · Trang/Den di" + nut dong ben phai
local titleLbl = Instance.new("TextLabel")
titleLbl.Size = UDim2.fromOffset(104, 18)
titleLbl.Position = UDim2.fromOffset(8, 5)
titleLbl.BackgroundTransparency = 1
titleLbl.Text = "♞ RoChess"
titleLbl.TextColor3 = Color3.fromRGB(240, 197, 90)
titleLbl.Font = Enum.Font.GothamBold
titleLbl.TextSize = 14
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.Parent = root

local pillFrame = Instance.new("Frame")
pillFrame.Size = UDim2.fromOffset(100, 17)
pillFrame.Position = UDim2.fromOffset(116, 6)
pillFrame.BackgroundColor3 = Color3.fromRGB(238, 232, 220)
pillFrame.BorderSizePixel = 0
pillFrame.Parent = root
local pillCorner = Instance.new("UICorner")
pillCorner.CornerRadius = UDim.new(0, 8)
pillCorner.Parent = pillFrame
local pillStroke = Instance.new("UIStroke")
pillStroke.Color = Color3.fromRGB(70, 190, 95)
pillStroke.Thickness = 2
pillStroke.Parent = pillFrame
local pillTxt = Instance.new("TextLabel")
pillTxt.Size = UDim2.new(1, 0, 1, 0)
pillTxt.BackgroundTransparency = 1
pillTxt.Text = "Nước 1 · Trắng đi"
pillTxt.TextColor3 = Color3.fromRGB(30, 25, 18)
pillTxt.Font = Enum.Font.GothamBold
pillTxt.TextSize = 10
pillTxt.Parent = pillFrame

moveBar = Instance.new("TextLabel")
moveBar.Size = UDim2.new(1, -16, 0, 16)
moveBar.Position = UDim2.fromOffset(8, 26)
moveBar.BackgroundTransparency = 1
moveBar.Text = "♞ chờ bàn cờ…"
moveBar.TextColor3 = Color3.fromRGB(240, 197, 90)
moveBar.Font = Enum.Font.GothamBold
moveBar.TextSize = 12
moveBar.TextXAlignment = Enum.TextXAlignment.Left
moveBar.Parent = root

local boardFrame = Instance.new("Frame")
boardFrame.Size = UDim2.fromOffset(BW, BW)
boardFrame.Position = UDim2.fromOffset(8, 46)
boardFrame.BackgroundColor3 = Color3.fromRGB(70, 58, 46)
boardFrame.BorderSizePixel = 0
boardFrame.ClipsDescendants = true
boardFrame.Parent = root
local boardCorner = Instance.new("UICorner")
boardCorner.CornerRadius = UDim.new(0, 8)
boardCorner.Parent = boardFrame
local boardStroke = Instance.new("UIStroke")
boardStroke.Color = Color3.fromRGB(140, 108, 62)
boardStroke.Thickness = 1
boardStroke.Parent = boardFrame

local cells = {}
for row = 1, 8 do
    for col = 1, 8 do
        local cell = Instance.new("Frame")
        cell.Size = UDim2.fromOffset(CELL, CELL)
        cell.Position = UDim2.fromOffset((col - 1) * CELL, (row - 1) * CELL)
        cell.BackgroundColor3 = (row + col) % 2 == 0 and Color3.fromRGB(236, 220, 190) or Color3.fromRGB(150, 111, 78)
        cell.BorderSizePixel = 0
        cell.Parent = boardFrame
        cells[string.sub("abcdefgh", col, col) .. (9 - row)] = cell
    end
end

-- [FIX Den] Ban overlay lat theo FLIP: cam Den thi o tren ban overlay phai la hang 1 (quan minh o duoi),
-- mui ten va nhan toa do cung lat. Truoc day cells co dinh goc Trang nen nguoi cam Den thay goi y o phia nguoc han.
applyViewFlip = function()
    for sq, cell in pairs(cells) do
        local dsq = dispSqOf(sq)
        local col = string.find("abcdefgh", string.sub(dsq, 1, 1))
        local rank = tonumber(string.sub(dsq, 2))
        cell.Position = UDim2.fromOffset((col - 1) * CELL, (9 - rank - 1) * CELL)
        for _, c in ipairs(cell:GetChildren()) do
            if c.Name == "ctag" then c:Destroy() end
        end
    end
    for sq, cell in pairs(cells) do
        local dsq = dispSqOf(sq)
        local col = string.find("abcdefgh", string.sub(dsq, 1, 1))
        local rank = tonumber(string.sub(dsq, 2))
        local drow = 9 - rank
        if col == 1 or drow == 8 then
            local tag = Instance.new("TextLabel")
            tag.Name = "ctag"
            tag.Size = UDim2.new(1, 0, 1, 0)
            tag.BackgroundTransparency = 1
            tag.Text = dsq
            tag.TextSize = 8
            tag.TextColor3 = (col + drow) % 2 == 0 and Color3.fromRGB(150, 111, 78) or Color3.fromRGB(236, 220, 190)
            tag.Font = Enum.Font.GothamBold
            tag.TextTransparency = 0.3
            tag.Parent = cell
        end
    end
end
applyViewFlip()

-- Thanh danh gia (Trang trai - Den phai), cap nhat khi engine tinh xong o luot minh
local evalBarBg = Instance.new("Frame")
evalBarBg.Size = UDim2.fromOffset(BW, 9)
evalBarBg.Position = UDim2.fromOffset(8, 274)
evalBarBg.BackgroundColor3 = Color3.fromRGB(32, 27, 21)
evalBarBg.BorderSizePixel = 0
evalBarBg.Parent = root
local evalBgCorner = Instance.new("UICorner")
evalBgCorner.CornerRadius = UDim.new(0, 4)
evalBgCorner.Parent = evalBarBg
local evalFill = Instance.new("Frame")
evalFill.Size = UDim2.new(0.5, 0, 1, 0)
evalFill.BackgroundColor3 = Color3.fromRGB(238, 232, 220)
evalFill.BorderSizePixel = 0
evalFill.Parent = evalBarBg
local evalFillCorner = Instance.new("UICorner")
evalFillCorner.CornerRadius = UDim.new(0, 4)
evalFillCorner.Parent = evalFill
local evalScoreLbl = Instance.new("TextLabel")
evalScoreLbl.Size = UDim2.fromOffset(72, 9)
evalScoreLbl.Position = UDim2.new(1, -76, 0, 0)
evalScoreLbl.BackgroundTransparency = 1
evalScoreLbl.Text = "0.00"
evalScoreLbl.TextColor3 = Color3.fromRGB(240, 197, 90)
evalScoreLbl.Font = Enum.Font.GothamBold
evalScoreLbl.TextSize = 9
evalScoreLbl.TextXAlignment = Enum.TextXAlignment.Right
evalScoreLbl.Parent = evalBarBg
local evalScoreStroke = Instance.new("UIStroke")
evalScoreStroke.Color = Color3.fromRGB(0, 0, 0)
evalScoreStroke.Thickness = 1
evalScoreStroke.Parent = evalScoreLbl

statLbl = Instance.new("TextLabel")
statLbl.Size = UDim2.new(1, -16, 0, 14)
statLbl.Position = UDim2.fromOffset(8, 287)
statLbl.BackgroundTransparency = 1
statLbl.Text = ""
statLbl.TextColor3 = Color3.fromRGB(150, 135, 110)
statLbl.Font = Enum.Font.Gotham
statLbl.TextSize = 9
statLbl.TextXAlignment = Enum.TextXAlignment.Left
statLbl.Parent = root

-- Pure-Luau PNG decoder (inflate + unfilter) -> RGBA8. Supports non-interlaced
-- color types 0/2/3/4/6; bit depths 8 for all, plus 1/2/4 for gray/palette. Errors via error().
local function pnInflate(data)
  local pos = 2 -- skip 2-byte zlib header; pos = index of last byte loaded
  local bitbuf, bitcnt = 0, 0
  local function getbits(n)
    while bitcnt < n do
      pos = pos + 1
      local b = string.byte(data, pos)
      if not b then error("inflate eof") end
      bitbuf = bit32.bor(bitbuf, bit32.lshift(b, bitcnt))
      bitcnt = bitcnt + 8
    end
    local v = bit32.band(bitbuf, bit32.lshift(1, n) - 1)
    bitbuf = bit32.rshift(bitbuf, n)
    bitcnt = bitcnt - n
    return v
  end
  local function getbit()
    return getbits(1)
  end
  local function buildDec(lengths)
    local maxlen = 0
    for i = 1, #lengths do
      if lengths[i] > maxlen then maxlen = lengths[i] end
    end
    local blcount = {}
    for i = 1, #lengths do
      local l = lengths[i]
      if l > 0 then blcount[l] = (blcount[l] or 0) + 1 end
    end
    local nextcode = {}
    local code = 0
    for bits = 1, maxlen do
      code = (code + (blcount[bits - 1] or 0)) * 2
      nextcode[bits] = code
    end
    local dec = {}
    for sym = 1, #lengths do
      local l = lengths[sym]
      if l > 0 then
        if not dec[l] then dec[l] = {} end
        dec[l][nextcode[l]] = sym - 1
        nextcode[l] = nextcode[l] + 1
      end
    end
    return dec, maxlen
  end
  local function decodeSym(dec, maxlen)
    local code, len = 0, 0
    while len < maxlen do
      code = code * 2 + getbit()
      len = len + 1
      local t = dec[len]
      if t then
        local s = t[code]
        if s ~= nil then return s end
      end
    end
    error("bad huffman code")
  end
  local LENBASE = {3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258}
  local LENEXTRA = {0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,0}
  local DISTBASE = {1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577}
  local DISTEXTRA = {0,0,0,0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13}
  local out = {}
  local function outbyte(b)
    out[#out + 1] = b
  end
  while true do
    local bfinal = getbits(1)
    local btype = getbits(2)
    if btype == 0 then
      bitbuf, bitcnt = 0, 0
      local function getbyte()
        pos = pos + 1
        return string.byte(data, pos)
      end
      local len = getbyte() + getbyte() * 256
      getbyte(); getbyte() -- NLEN
      for _ = 1, len do outbyte(getbyte()) end
    elseif btype == 1 or btype == 2 then
      local litlens, distlens
      if btype == 1 then
        litlens = {}
        for i = 1, 288 do
          litlens[i] = (i <= 144 and 8) or (i <= 256 and 9) or (i <= 280 and 7) or 8
        end
        distlens = {}
        for i = 1, 30 do distlens[i] = 5 end
      else
        local HLIT = getbits(5) + 257
        local HDIST = getbits(5) + 1
        local HCLEN = getbits(4) + 4
        local order = {16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15}
        local cl = {}
        for i = 1, 19 do cl[i] = 0 end
        for i = 1, HCLEN do cl[order[i] + 1] = getbits(3) end
        local cdec, cmax = buildDec(cl)
        local all = {}
        while #all < HLIT + HDIST do
          local s = decodeSym(cdec, cmax)
          if s < 16 then
            all[#all + 1] = s
          elseif s == 16 then
            local rep = 3 + getbits(2)
            local prev = all[#all]
            for _ = 1, rep do all[#all + 1] = prev end
          elseif s == 17 then
            local rep = 3 + getbits(3)
            for _ = 1, rep do all[#all + 1] = 0 end
          else
            local rep = 11 + getbits(7)
            for _ = 1, rep do all[#all + 1] = 0 end
          end
        end
        litlens = {}
        for i = 1, HLIT do litlens[i] = all[i] end
        distlens = {}
        for i = 1, HDIST do distlens[i] = all[HLIT + i] end
      end
      local ldec, lmax = buildDec(litlens)
      local ddec, dmax = buildDec(distlens)
      while true do
        local s = decodeSym(ldec, lmax)
        if s < 256 then
          outbyte(s)
        elseif s == 256 then
          break
        else
          local li = s - 256
          local length = LENBASE[li] + getbits(LENEXTRA[li])
          local ds = decodeSym(ddec, dmax)
          local dist = DISTBASE[ds + 1] + getbits(DISTEXTRA[ds + 1])
          local start = #out - dist + 1
          for i = 1, length do outbyte(out[start + i - 1]) end
        end
      end
    else
      error("bad btype")
    end
    if bfinal == 1 then break end
  end
  local parts = {}
  local i = 1
  while i <= #out do
    local j = math.min(i + 999, #out)
    parts[#parts + 1] = string.char(table.unpack(out, i, j))
    i = j + 1
  end
  return table.concat(parts)
end

local function pnPaeth(a, b, c)
  local p = a + b - c
  local pa = math.abs(p - a)
  local pb = math.abs(p - b)
  local pc = math.abs(p - c)
  if pa <= pb and pa <= pc then return a end
  if pb <= pc then return b end
  return c
end

local function pnByte4(s, p)
  local v = string.unpack(">I4", s, p)
  return v
end

local function decodePNGBytes(data)
  if string.sub(data, 1, 8) ~= "\137PNG\r\n\26\n" then return nil end
  local pos = 9
  local w, h, bd, ct, inter
  local idat = {}
  local plte = nil
  local trns = nil
  while pos + 8 <= #data do
    local len = pnByte4(data, pos)
    local typ = string.sub(data, pos + 4, pos + 7)
    local chunk = string.sub(data, pos + 8, pos + 7 + len)
    if typ == "IHDR" then
      w = pnByte4(chunk, 1)
      h = pnByte4(chunk, 5)
      bd = string.byte(chunk, 9)
      ct = string.byte(chunk, 10)
      inter = string.byte(chunk, 13)
    elseif typ == "PLTE" then
      plte = chunk
    elseif typ == "tRNS" then
      trns = chunk
    elseif typ == "IDAT" then
      idat[#idat + 1] = chunk
    elseif typ == "IEND" then
      break
    end
    pos = pos + 12 + len
  end
  if not w or inter ~= 0 then return nil end
  local channels = ({ [0] = 1, [2] = 3, [3] = 1, [4] = 2, [6] = 4 })[ct]
  if not channels then return nil end
  if ct == 0 or ct == 3 then
    if bd ~= 1 and bd ~= 2 and bd ~= 4 and bd ~= 8 then return nil end
  elseif bd ~= 8 then
    return nil
  end
  local bitsPP = channels * bd
  local rowBytes = math.ceil(w * bitsPP / 8)
  local filtBpp = math.max(1, math.floor(bitsPP / 8))
  local ok, raw = pcall(pnInflate, table.concat(idat))
  if not ok or not raw then return nil end
  if #raw < h * (rowBytes + 1) then return nil end
  local rows = {}
  local prev = table.create(rowBytes, 0)
  local p = 1
  for y = 1, h do
    local f = string.byte(raw, p)
    p = p + 1
    local row = { string.byte(raw, p, p + rowBytes - 1) }
    p = p + rowBytes
    if f == 1 then
      for i = filtBpp + 1, rowBytes do row[i] = (row[i] + row[i - filtBpp]) % 256 end
    elseif f == 2 then
      for i = 1, rowBytes do row[i] = (row[i] + prev[i]) % 256 end
    elseif f == 3 then
      for i = 1, rowBytes do
        local a = i > filtBpp and row[i - filtBpp] or 0
        row[i] = (row[i] + math.floor((a + prev[i]) / 2)) % 256
      end
    elseif f == 4 then
      for i = 1, rowBytes do
        local a = i > filtBpp and row[i - filtBpp] or 0
        local b = prev[i]
        local c = i > filtBpp and prev[i - filtBpp] or 0
        row[i] = (row[i] + pnPaeth(a, b, c)) % 256
      end
    elseif f ~= 0 then
      return nil
    end
    rows[y] = row
    prev = row
  end
  local function sampleAt(row, x)
    if bd == 8 then return row[x + 1] end
    local bitpos = x * bd
    local byteIdx = math.floor(bitpos / 8) + 1
    local shift = 8 - bd - (bitpos % 8)
    return bit32.band(bit32.rshift(row[byteIdx], shift), bit32.lshift(1, bd) - 1)
  end
  local rgba = {}
  for y = 1, h do
    local row = rows[y]
    for x = 1, w do
      if ct == 6 then
        local i = (x - 1) * 4
        rgba[#rgba + 1] = string.char(row[i + 1], row[i + 2], row[i + 3], row[i + 4])
      elseif ct == 2 then
        local i = (x - 1) * 3
        rgba[#rgba + 1] = string.char(row[i + 1], row[i + 2], row[i + 3], 255)
      elseif ct == 4 then
        local i = (x - 1) * 2
        local v = row[i + 1]
        rgba[#rgba + 1] = string.char(v, v, v, row[i + 2])
      elseif ct == 0 then
        local v = sampleAt(row, x - 1)
        if bd ~= 8 then v = v * (255 / (bit32.lshift(1, bd) - 1)) end
        local fv = math.floor(v)
        rgba[#rgba + 1] = string.char(fv, fv, fv, 255)
      elseif ct == 3 then
        if not plte then return nil end
        local idx = sampleAt(row, x - 1)
        local r = string.byte(plte, idx * 3 + 1)
        local g = string.byte(plte, idx * 3 + 2)
        local b = string.byte(plte, idx * 3 + 3)
        if not r then return nil end
        local a = 255
        if trns then a = string.byte(trns, idx + 1) or 255 end
        rgba[#rgba + 1] = string.char(r, g, b, a)
      end
    end
  end
  return { w = w, h = h, rgba = table.concat(rgba) }
end

-- [ICON API] Tai icon PNG tu GitHub (material-design-icons) luc chay, giai ma PNG thuan Luau
-- roi dua vao EditableImage. Loi bat ky cho nao (mang/UDM) thi tu dong giu ky tu thay the.
local ICON_BASE = "https://raw.githubusercontent.com/google/material-design-icons/master/png/"
local function fetchIconEditable(url)
  local ok0, ei = pcall(function()
    local data = game:HttpGet(url)
    if not data or #data < 8 then return nil end
    local img = decodePNGBytes(data)
    if not img then return nil end
    local e = Instance.new("EditableImage")
    e.Size = UDim2.fromOffset(img.w, img.h)
    e:WritePixelsAsync(Vector2.new(img.w, img.h), buffer.fromstring(img.rgba))
    if not e.ContentId or e.ContentId == "" then return nil end
    return e
  end)
  if ok0 then return ei end
  return nil
end
local function addBtnIcon(btn, relPath, sz)
  if not btn then return end
  sz = sz or 15
  task.spawn(function()
    local e = fetchIconEditable(ICON_BASE .. relPath)
    if not e then return end
    local ic = Instance.new("ImageLabel")
    ic.Name = "btnIcon"
    ic.Size = UDim2.fromOffset(sz, sz)
    ic.Position = UDim2.new(0, 5, 0.5, -math.floor(sz / 2))
    ic.BackgroundTransparency = 1
    ic.ImageColor3 = Color3.fromRGB(240, 197, 90)
    ic.ZIndex = 3
    local ok1 = pcall(function() ic.Image = e.ContentId end)
    if not ok1 then ic:Destroy() return end
    ic.Parent = btn
    pcall(function()
      btn.TextXAlignment = Enum.TextXAlignment.Right
      local pad = Instance.new("UIPadding")
      pad.PaddingRight = UDim.new(0, 7)
      pad.Parent = btn
    end)
  end)
end

local function mkBtn(text, x, y, w, h, txtSize)
    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(w, h)
    b.Position = UDim2.fromOffset(x, y)
    b.BackgroundColor3 = Color3.fromRGB(44, 38, 30)
    b.TextColor3 = Color3.fromRGB(235, 228, 214)
    b.Text = text
    b.Font = Enum.Font.GothamBold
    b.TextSize = txtSize or 11
    b.BorderSizePixel = 0
    b.Parent = root
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 7)
    c.Parent = b
    local st = Instance.new("UIStroke")
    st.Color = Color3.fromRGB(105, 85, 50)
    st.Thickness = 1
    st.Parent = b
    return b, st
end

local closeBtn = mkBtn("×", 222, 5, 13, 18, 12)
addBtnIcon(closeBtn, "navigation/close/materialicons/48dp/2x/baseline_close_black_48dp.png", 11)
closeBtn.MouseButton1Click:Connect(function()
    dead = true
    gui:Destroy()
end)

-- [FIX moi] Nut Toggle "My Turn": bam 1 lan dao trang thai luot.
-- Dang o luot dich ma bam -> chuyen thang sang luot minh va tinh ngay (cuu lech luot).
-- Dang o luot minh ma bam -> tat sang cho doi thu. Nuoc di that tiep theo se tu dong bo lai.
local myTurnBtn, myTurnStroke = mkBtn("My Turn ⟲", 8, 303, 98, 25, 11)
addBtnIcon(myTurnBtn, "action/check_circle/materialicons/48dp/2x/baseline_check_circle_black_48dp.png")
myTurnBtn.MouseButton1Click:Connect(function()
    turn = oppColor(turn)
    manualTurn = true
    lastAskedFen = nil
    local grid = readGrid()
    if grid then
        -- [FIX Den] Chua chot duoc phe minh thi suy tu goc nhin (minh luon o duoi ban co)
        -- de nut My Turn co tac dung ngay, khong bi chan boi dieu kien myColor ~= nil.
        if myColor == nil then myColor = FLIP and "b" or "w" end
        askEngineNow(grid)
    end
end)

local syncBtn = mkBtn("↻ Đồng bộ", 110, 303, 62, 25, 10)
addBtnIcon(syncBtn, "navigation/refresh/materialicons/48dp/2x/baseline_refresh_black_48dp.png")
syncBtn.MouseButton1Click:Connect(function()
    -- [FIX Den] Dong bo phai mo khoa ca goc nhin + phe minh de quet lai tu dau:
    -- truoc day nut nay khong reset orientationLocked/myColor nen khoa sai thi bam mai van sai.
    manualTurn = false
    manualFlip = false
    orientationLocked = false
    myColor = nil
    prevGrid = nil
    lastGrid = nil
    lastMove = nil
    lastMoverColor = nil
    turnUncertain = false
    moveNo = 1
    engCache = {}
    lastAskedFen = nil
    lastSig = ""
    candSig = nil
    candCount = 0
    local grid = readGrid()
    if grid then askEngineNow(grid) end
end)

local flipBtn = mkBtn("⇄ Lật bàn", 176, 303, 56, 25, 10)
addBtnIcon(flipBtn, "action/swap_horiz/materialicons/48dp/2x/baseline_swap_horiz_black_48dp.png")
flipBtn.MouseButton1Click:Connect(function()
    FLIP = not FLIP
    applyViewFlip()
    clearArt()
    if moveBar then moveBar.Text = "♞ da lat ban - cho tinh lai..." end
    manualFlip = true
    orientationLocked = false
    myColor = nil
    manualTurn = false
    lastMoverColor = nil lastAskedFen = nil turnUncertain = false
    moveNo = 1
    prevGrid = nil
    lastSig = ""
    candSig = nil
    statLbl.Text = FLIP and "đen dưới" or "trắng dưới"
end)

local ddFrame = Instance.new("Frame")
ddFrame.Size = UDim2.fromOffset(224, 24)
ddFrame.Position = UDim2.fromOffset(8, 308)
ddFrame.BackgroundColor3 = Color3.fromRGB(36, 31, 25)
ddFrame.BorderSizePixel = 0
ddFrame.Visible = false
ddFrame.ZIndex = 10
ddFrame.Parent = root

local ddCorner = Instance.new("UICorner")
ddCorner.CornerRadius = UDim.new(0, 6)
ddCorner.Parent = ddFrame

local ddStroke = Instance.new("UIStroke")
ddStroke.Color = Color3.fromRGB(90, 74, 38)
ddStroke.Thickness = 1
ddStroke.Parent = ddFrame

local ddItem = Instance.new("TextButton")
ddItem.Size = UDim2.new(1, -8, 1, -6)
ddItem.Position = UDim2.new(0, 4, 0, 3)
ddItem.BackgroundColor3 = Color3.fromRGB(50, 43, 34)
ddItem.TextColor3 = Color3.fromRGB(240, 197, 90)
ddItem.Font = Enum.Font.GothamBold
ddItem.TextSize = 10
ddItem.Text = "✓ PST Search — chỉ tính lượt mình"
ddItem.BorderSizePixel = 0
ddItem.ZIndex = 11
ddItem.Parent = ddFrame

local ddItemCorner = Instance.new("UICorner")
ddItemCorner.CornerRadius = UDim.new(0, 6)
ddItemCorner.Parent = ddItem
addBtnIcon(ddItem, "action/book/materialicons/48dp/2x/baseline_book_black_48dp.png", 13)

local engBtn, engStroke2 = mkBtn("Engine: PST  ▾", 8, 334, 224, 20, 10)
addBtnIcon(engBtn, "action/settings/materialicons/48dp/2x/baseline_settings_black_48dp.png")
engBtn.MouseButton1Click:Connect(function()
    ddFrame.Visible = not ddFrame.Visible
end)



ddItem.MouseButton1Click:Connect(function()
    ddFrame.Visible = false
    statLbl.Text = "engine: PST Search — chỉ tính lượt mình"
end)


local function drawPieces(grid)
    for _, cell in pairs(cells) do
        for _, c in ipairs(cell:GetChildren()) do
            if c.Name == "pc" then c:Destroy() end
        end
    end
    for sq, g in pairs(grid) do
        local cell = cells[sq]
        if cell then
            local shadow = Instance.new("ImageLabel")
            shadow.Name = "pc"
            shadow.Size = UDim2.fromScale(.88, .88)
            shadow.Position = UDim2.new(.11, 0, .09, 0)
            shadow.BackgroundTransparency = 1
            shadow.Image = g.img.Image
            shadow.ImageColor3 = Color3.fromRGB(0, 0, 0)
            shadow.ImageTransparency = 0.45
            shadow.ZIndex = 1
            shadow.Parent = cell
            local img = Instance.new("ImageLabel")
            img.Name = "pc"
            img.Size = UDim2.fromScale(.92, .92)
            img.Position = UDim2.new(.04, 0, .03, 0)
            img.BackgroundTransparency = 1
            img.Image = g.img.Image
            img.ZIndex = 2
            img.Parent = cell
        end
    end
end

clearArt = function()
    for _, cell in pairs(cells) do
        for _, c in ipairs(cell:GetChildren()) do
            if c.Name == "ov" then c:Destroy() end
        end
    end
    for _, c in ipairs(boardFrame:GetChildren()) do
        if c.Name == "glArrow" or c.Name == "glDot" or c.Name == "glRing" then c:Destroy() end
    end
end

local function overlay(cell, color, z)
    local f = Instance.new("Frame")
    f.Name = "ov"
    f.Size = UDim2.fromScale(1, 1)
    f.BackgroundColor3 = color
    f.BackgroundTransparency = 0.55
    f.BorderSizePixel = 0
    f.ZIndex = z or 3
    f.Parent = cell
    return f
end

local function centerOf(sq)
    local dsq = dispSqOf(sq)
    local col = string.find("abcdefgh", string.sub(dsq, 1, 1))
    local rank = tonumber(string.sub(dsq, 2))
    return (col - 0.5) * CELL, (9 - rank - 0.5) * CELL
end

local function drawArrow(fromSq, toSq)
    local x1, y1 = centerOf(fromSq)
    local x2, y2 = centerOf(toSq)
    local dx, dy = x2 - x1, y2 - y1
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 12 then return end
    local ang = math.deg(math.atan2(dy, dx))
    local green = Color3.fromRGB(60, 170, 90)

    local function lineFrame(width, thick, alpha, name, z)
        local ln = Instance.new("Frame")
        ln.Name = name
        ln.AnchorPoint = Vector2.new(0.5, 0.5)
        ln.Position = UDim2.fromOffset(x1 + dx / 2, y1 + dy / 2)
        ln.Size = UDim2.fromOffset(width, thick)
        ln.BackgroundColor3 = green
        ln.BackgroundTransparency = alpha
        ln.BorderSizePixel = 0
        ln.Rotation = ang
        ln.ZIndex = z
        ln.Parent = boardFrame
        local cn = Instance.new("UICorner")
        cn.CornerRadius = UDim.new(0, thick)
        cn.Parent = ln
        return ln
    end
    lineFrame(len - 4, 9, 0.78, "glArrow", 5) -- quầng sáng ngoài
    lineFrame(len - 10, 3, 0.08, "glArrow", 6) -- lõi đậm ở giữa

    -- Chấm tròn ở ô xuất phát
    local dot = Instance.new("Frame")
    dot.Name = "glDot"
    dot.AnchorPoint = Vector2.new(0.5, 0.5)
    dot.Position = UDim2.fromOffset(x1, y1)
    dot.Size = UDim2.fromOffset(11, 11)
    dot.BackgroundColor3 = green
    dot.BackgroundTransparency = 0.15
    dot.BorderSizePixel = 0
    dot.ZIndex = 6
    dot.Parent = boardFrame
    local dotCorner = Instance.new("UICorner")
    dotCorner.CornerRadius = UDim.new(1, 0)
    dotCorner.Parent = dot

    -- Đầu mũi tên: ô vuông xoay 45 độ + lõi nhỏ
    local head = Instance.new("Frame")
    head.Name = "glDot"
    head.AnchorPoint = Vector2.new(0.5, 0.5)
    head.Position = UDim2.fromOffset(x2, y2)
    head.Size = UDim2.fromOffset(14, 14)
    head.BackgroundColor3 = green
    head.BackgroundTransparency = 0.1
    head.BorderSizePixel = 0
    head.Rotation = ang + 45
    head.ZIndex = 6
    head.Parent = boardFrame
    local headCorner = Instance.new("UICorner")
    headCorner.CornerRadius = UDim.new(0, 3)
    headCorner.Parent = head

    -- Vòng tròn đích
    local ring = Instance.new("Frame")
    ring.Name = "glRing"
    ring.AnchorPoint = Vector2.new(0.5, 0.5)
    ring.Position = UDim2.fromOffset(x2, y2)
    ring.Size = UDim2.fromOffset(CELL * 0.86, CELL * 0.86)
    ring.BackgroundTransparency = 1
    ring.BorderSizePixel = 0
    ring.ZIndex = 6
    ring.Parent = boardFrame
    local ringCorner = Instance.new("UICorner")
    ringCorner.CornerRadius = UDim.new(1, 0)
    ringCorner.Parent = ring
    local ringStroke = Instance.new("UIStroke")
    ringStroke.Color = green
    ringStroke.Thickness = 3
    ringStroke.Transparency = 0.1
    ringStroke.Parent = ring
end

local function drawLastMove()
    if lastMove and lastMove.from and cells[lastMove.from] and cells[lastMove.to] then
        overlay(cells[lastMove.from], Color3.fromRGB(230, 190, 70), 3)
        overlay(cells[lastMove.to], Color3.fromRGB(230, 190, 70), 3)
    end
end

local function fmtNodes(n)
    if n >= 1000000 then return string.format("%.1fM", n / 1000000) end
    return string.format("%.0fk", n / 1000)
end

-- Kiem tra vua ben sap di co dang bi chieu khong (dung tren grid vua doc)
local function sqInfoOf(sq)
    return string.find("abcdefgh", string.sub(sq, 1, 1)), tonumber(string.sub(sq, 2))
end
local function sqNameOf(f, r)
    if f < 1 or f > 8 or r < 1 or r > 8 then return nil end
    return string.sub("abcdefgh", f, f) .. r
end
local function pieceAtSq(gridObj, f, r)
    local sq = sqNameOf(f, r)
    return sq and gridObj[sq] or nil
end
local function isSquareAttacked(gridObj, sq, byColor)
    local f, r = sqInfoOf(sq)
    local pr = byColor == "w" and (r - 1) or (r + 1)
    for _, df in ipairs({ -1, 1 }) do
        local pc = pieceAtSq(gridObj, f + df, pr)
        if pc and pc.color == byColor and string.upper(pc.fen) == "P" then return true end
    end
    local knightOff = { { 1, 2 }, { 2, 1 }, { 2, -1 }, { 1, -2 }, { -1, -2 }, { -2, -1 }, { -2, 1 }, { -1, 2 } }
    for _, o in ipairs(knightOff) do
        local pc = pieceAtSq(gridObj, f + o[1], r + o[2])
        if pc and pc.color == byColor and string.upper(pc.fen) == "N" then return true end
    end
    for df = -1, 1 do
        for dr = -1, 1 do
            if df ~= 0 or dr ~= 0 then
                local pc = pieceAtSq(gridObj, f + df, r + dr)
                if pc and pc.color == byColor and string.upper(pc.fen) == "K" then return true end
            end
        end
    end
    local function slide(dirs, types)
        for _, d in ipairs(dirs) do
            local ff, rr = f + d[1], r + d[2]
            while sqNameOf(ff, rr) ~= nil do
                local pc = pieceAtSq(gridObj, ff, rr)
                if pc then
                    if pc.color == byColor and string.find(types, string.upper(pc.fen), 1, true) then return true end
                    break -- co quan chan duong
                end
                ff, rr = ff + d[1], rr + d[2]
            end
        end
        return false
    end
    if slide({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }, "RQ") then return true end
    if slide({ { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }, "BQ") then return true end
    return false
end
local function kingSquareOf(gridObj, color)
    for sq, g in pairs(gridObj) do
        if g.color == color and string.upper(g.fen) == "K" then return sq end
    end
    return nil
end
local function drawCheck(gridObj)
    if not gridObj then return end
    local ksq = kingSquareOf(gridObj, turn)
    if ksq and cells[ksq] and isSquareAttacked(gridObj, ksq, oppColor(turn)) then
        overlay(cells[ksq], Color3.fromRGB(220, 40, 40), 5)
    end
end

local function updateStatusUI()
    if pillTxt then
        pillTxt.Text = "Nước " .. moveNo .. " · " .. sideName(turn) .. " đi"
        pillTxt.TextColor3 = turn == "w" and Color3.fromRGB(30, 25, 18) or Color3.fromRGB(235, 228, 214)
    end
    if pillFrame then
        pillFrame.BackgroundColor3 = turn == "w" and Color3.fromRGB(238, 232, 220) or Color3.fromRGB(38, 32, 26)
    end
    local mine = myColor ~= nil and turn == myColor
    if pillStroke then
        pillStroke.Color = mine and Color3.fromRGB(70, 190, 95) or Color3.fromRGB(120, 100, 60)
    end
    if myTurnBtn then
        myTurnBtn.Text = mine and "✓ My Turn" or "My Turn ⟲"
        myTurnBtn.BackgroundColor3 = mine and Color3.fromRGB(35, 120, 55) or Color3.fromRGB(44, 38, 30)
    end
    if myTurnStroke then
        myTurnStroke.Color = mine and Color3.fromRGB(90, 220, 120) or Color3.fromRGB(105, 85, 50)
    end
end

local function setEvalBar(whiteCp)
    local score = whiteCp or 0
    if evalFill then
        local pct = 50 + 50 * (score / (math.abs(score) + 600))
        evalFill.Size = UDim2.new(pct / 100, 0, 1, 0)
    end
    if evalScoreLbl then
        if score == 0 then
            evalScoreLbl.Text = "0.00"
        else
            evalScoreLbl.Text = (score > 0 and "+" or "") .. string.format("%.2f", score / 100)
        end
    end
end

local function applyResult(e)
    clearArt()
    drawLastMove()
    if cells[e.from] and cells[e.to] then
        overlay(cells[e.from], Color3.fromRGB(60, 170, 90), 4)
        overlay(cells[e.to], Color3.fromRGB(60, 170, 90), 4)
        drawArrow(e.from, e.to)
    end
    drawCheck(lastGrid)
    setEvalBar(e.scoreWhite)
    updateStatusUI()
    local sideTxt = e.stm and (sideName(e.stm) .. " đi: ") or ""
    moveBar.Text = "♞ " .. sideTxt .. e.from .. " → " .. e.to .. ((e.prom and e.prom ~= "") and ("=" .. string.upper(e.prom)) or "") .. "  ·  " .. e.txt
    statLbl.Text = e.cont .. nnueSuffix()
end

local function askEngine(fen)
    local c = engCache[fen]
    if c then
        applyResult(c)
        return
    end
    if engBusy then
        engPending = fen
        return
    end
    engBusy = true
    statLbl.Text = "engine đang tính…"
    task.spawn(function()
        local r = nil
        pcall(function() r = ENGINE.think(fen, ENGINE.nnueReady() and 1500 or 900) end)
        engBusy = false
        local nxt = engPending
        engPending = nil
        if nxt then
            task.spawn(function() askEngine(nxt) end)
        end
        if dead then return end
        if r then
            local stmW = string.find(fen, " w ", 1, true) ~= nil
            local wc = stmW and r.score or -r.score
            local txt
            if math.abs(wc) > 99800 then
                local nm = math.ceil((100000 - math.abs(wc)) / 2)
                txt = wc > 0 and ("TRẮNG #" .. nm) or ("ĐEN #" .. nm)
            else
                txt = wc > 0 and ("+" .. string.format("%.2f", wc / 100)) or string.format("%.2f", wc / 100)
            end
            local e = {
                from = string.sub(r.uci, 1, 2),
                to = string.sub(r.uci, 3, 4),
                prom = string.sub(r.uci, 5, 5),
                stm = stmW and "w" or "b",
                scoreWhite = wc,
                txt = txt,
                cont = r.book and "khai cuộc · 0ms" or ("d" .. r.depth .. " · " .. fmtNodes(r.nodes) .. " · " .. (ENGINE.nnueReady() and "1.5s" or "0.9s")),
            }
            engCache[fen] = e
            applyResult(e)
        else
            moveBar.Text = "♞ hết nước / sai vị trí — bấm ↻ để đồng bộ lại lượt"
        end
    end)
end

function askEngineNow(grid)
    if not grid or not next(grid) then return end
    syncTurnFromLastMove()
    lastGrid = grid
    if myColor ~= nil and turn == myColor then
        -- Luot minh: tinh nuoc tot nhat (chi luc nay moi ton 900ms engine).
        local fen = toFen(grid, turn)
        pendingCompute = nil
        updateStatusUI()
        if fen ~= lastAskedFen then
            lastAskedFen = fen
            askEngine(fen)
        end
    else
        -- Luot dich (hoac chua chot duoc phe minh): KHONG tinh, chi hien trang thai cho ro.
        pendingCompute = toFen(grid, turn)
        moveBar.Text = "♞ Lượt " .. sideName(turn) .. " — chờ " .. sideName(turn) .. " đi · Nước " .. moveNo
        if myColor ~= nil then
            statLbl.Text = "không tính cho đối thủ (tiết kiệm tài nguyên) · bấm My Turn nếu lệch lượt" .. nnueSuffix()
        else
            statLbl.Text = "chưa chốt được phe mình (quân mình ở dưới bàn cờ)" .. nnueSuffix()
        end
        clearArt()
        drawLastMove()
        drawCheck(grid)
        updateStatusUI()
    end
end

local function render()
    local grid = readGrid()
    if not grid or not next(grid) then
        missBoard = missBoard + 1
        if missBoard >= 2 and lastSig ~= "" then
            lastSig = ""
            candSig = nil
            prevGrid = nil
            lastGrid = nil
            lastMove = nil
            pendingCompute = nil
            lastMoverColor = nil lastAskedFen = nil turnUncertain = false
            manualTurn = false
            myColor = nil moveNo = 1
            orientationLocked = false -- van moi: cho phep tu chot lai goc nhin + phe minh
            setEvalBar(0)
            clearArt()
            drawPieces({})
            moveBar.Text = "♞ chờ ván mới…"
        end
        return false
    end
    missBoard = 0
    lastGrid = grid
    local sig = {}
    for sq, g in pairs(grid) do table.insert(sig, sq .. g.fen) end
    table.sort(sig)
    sig = table.concat(sig, ",")

    if sig == lastSig then
        -- Ban dung yen: dong bo lai luot (ton trong toggle tay neu dang bat) roi chi tinh
        -- khi la luot minh va chua hoi engine cho FEN nay. Luot dich thi khong ton tai nguyen.
        syncTurnFromLastMove()
        if myColor ~= nil and turn == myColor then
            local fen = toFen(grid, turn)
            pendingCompute = nil
            if fen ~= lastAskedFen then
                lastAskedFen = fen
                askEngine(fen)
            end
        end
        return false
    end

    if sig ~= candSig then
        candSig = sig
        candCount = 1
        drawPieces(grid)
        return true
    end
    candCount = candCount + 1
    if candCount < 2 then
        drawPieces(grid)
        return true
    end
    candSig = nil
    candCount = 0

    -- Ban da dung yen >= 2 lan poll: day la trang thai that.
    local changed = diffSquares(grid) or {}
    lastSig = sig
    drawPieces(grid)
    clearArt()

    if isStartGrid(grid) then
        -- The co mo dau: Trang di truoc, bo dem nuoc = 1.
        -- Phe minh nam o hang duoi cung: o goc duoi-trai ban absolute la a1 (nhin tu Trang)
        -- hoac a8 (nhin tu Den khi FLIP), quan o do la quan minh.
        turn = "w"
        moveNo = 1
        lastMove = nil
        lastMoverColor = nil turnUncertain = false
        manualTurn = false
        lastAskedFen = nil
        local cornerCell = grid[FLIP and "a8" or "a1"]
        if orientationLocked or manualFlip then
            -- [FIX Den] Goc nhin da khoa thi phe minh suy thang tu FLIP, dung de mau o anh quan la mac dinh "w" khoa nham phe.
            myColor = FLIP and "b" or "w"
        elseif cornerCell and cornerCell.color then
            myColor = cornerCell.color
        end
        prevGrid = grid
        pendingCompute = toFen(grid, turn)
        setEvalBar(0)
        askEngineNow(grid) -- tu dong bo: luot minh thi tinh, luot dich thi cho
        return true
    end

    local detected = false
    if prevGrid then detected = detectMove(grid, changed) end
    if not detected then
        turnUncertain = prevGrid ~= nil
    end
    prevGrid = grid
    drawLastMove()
    drawCheck(grid)
    syncTurnFromLastMove()
    askEngineNow(grid) -- chi tinh khi turn == myColor; nguoc lai hien cho doi thu, khong ton engine
    if turnUncertain and lastMoverColor == nil and not manualTurn then
        statLbl.Text = "chưa rõ lượt — đi thêm nước sẽ tự đồng bộ"
    end
    return true
end

task.spawn(function()
    while not dead do
        local ok, changed = pcall(render)
        task.wait(ok and changed and 0.25 or 0.6)
    end
end)

-- ===================== NNUE download (chunks from GitHub) =====================
local NNUE_BASE = "https://raw.githubusercontent.com/nguyennhlat2004/ATx-Project/main/nnue-pipeline/chunks/"
local NNUE_DL = { state = "idle", done = 0, total = 0, err = nil }

nnueSuffix = function()
    if NNUE_DL.state == "ready" then
        return " · NNUE ✓"
    elseif NNUE_DL.state == "loading" then
        return " · NNUE tải " .. NNUE_DL.done .. "/" .. NNUE_DL.total
    elseif NNUE_DL.state == "error" then
        return " · ⚠ NNUE lỗi (dùng material)"
    end
    return ""
end

local dlAttempts = 0
local function startNNUEDownload()
    -- chi tai khi dang idle (hoac error da reset ve idle); loading/ready thi thoi
    if NNUE_DL.state == "loading" or NNUE_DL.state == "ready" then return end
    NNUE_DL.state = "loading"
    NNUE_DL.done = 0
    NNUE_DL.err = nil
    pcall(function() engBtn.Text = "Engine: NNUE dang tai... ▾" end)
    task.spawn(function()
        local HS = game:GetService("HttpService")
        local function setStatus(txt)
            pcall(function() engBtn.Text = txt end)
            pcall(function() statLbl.Text = txt end)
        end
        local function fetchChunk(url, expectSize)
            local lastErr = nil
            for attempt = 1, 4 do
                local okc, data = pcall(function() return game:HttpGet(url) end)
                if okc and type(data) == "string" and #data > 0 then
                    if expectSize and #data ~= expectSize then
                        lastErr = string.format("size %d != %d (attempt %d)", #data, expectSize, attempt)
                    else
                        return data
                    end
                else
                    lastErr = tostring(data)
                end
                task.wait(0.4 * (2 ^ (attempt - 1)))
            end
            error("chunk fail: " .. tostring(lastErr))
        end
        local ok, err = pcall(function()
            local man = HS:JSONDecode(fetchChunk(NNUE_BASE .. "manifest.json", nil))
            NNUE_DL.total = #man.chunks
            setStatus(string.format("Engine: NNUE tai 0/%d ▾", NNUE_DL.total))
            local parts = {}
            local got = 0
            local inFlight = 0
            local firstErr = nil
            for ci, ch in ipairs(man.chunks) do
                while inFlight >= 6 and not firstErr do task.wait(0.08) end
                if firstErr then break end
                inFlight += 1
                task.spawn(function()
                    local okc, res = pcall(fetchChunk, NNUE_BASE .. ch.file, ch.size)
                    if okc then
                        parts[ci] = res
                        got += 1
                        NNUE_DL.done = got
                        setStatus(string.format("Engine: NNUE tai %d/%d ▾", got, NNUE_DL.total))
                    elseif not firstErr then
                        firstErr = string.format("%s (#%d): %s", ch.file, ci, tostring(res))
                    end
                    inFlight -= 1
                end)
            end
            while inFlight > 0 do task.wait(0.08) end
            if firstErr then error(firstErr) end
            local payload = table.concat(parts)
            parts = nil
            assert(#payload == man.total_size, string.format("payload size mismatch: got %d expected %d", #payload, man.total_size))
            local offs = {}
            for _, t in ipairs(man.tensors) do offs[t.name] = t.offset end
            ENGINE.setNNUE(payload, offs)
            engCache = {}
            lastAskedFen = nil
            NNUE_DL.state = "ready"
            ddItem.Text = "✓ NNUE (Stockfish 19) — chi tinh luot minh"
            setStatus("Engine: NNUE ✓ ▾")
        end)
        if not ok then
            NNUE_DL.state = "error"
            NNUE_DL.err = tostring(err)
            dlAttempts += 1
            print("[RoChess] NNUE download FAILED (lan " .. dlAttempts .. "): " .. NNUE_DL.err)
            if dlAttempts <= 2 then
                setStatus("Engine: ⚠ NNUE loi, thu lai lan " .. (dlAttempts + 1) .. "/3...")
                task.spawn(function()
                    task.wait(6)
                    NNUE_DL.state = "idle"
                    startNNUEDownload()
                end)
            else
                setStatus("Engine: ⚠ NNUE loi ▾")
            end
        end
    end)
end
startNNUEDownload()

-- [SELF-TEST] Nut Test NNUE: kiem tra weights + inference + doc ban co ngay trong Roblox.
-- Neu diem kiwipete/middlegame lech chuan (SF19/Lune) -> chunks bi hong khi tai qua HttpGet.
-- Neu dung het ma van danh ngu -> loi o buoc doc ban co (grid -> FEN) ben duoi.
local testBtn = mkBtn("Test NNUE", 8, 358, 224, 20, 10)
local ST_FEN_KIWI = "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1"
local ST_FEN_MID = "r2q1rk1/pp1bppbp/2np1np1/8/3NP3/2N1BP2/PPP3PP/R2QKB1R w KQ - 0 9"
local ST_FEN_START = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

local function runSelfTest()
    if NNUE_DL.state == "error" or NNUE_DL.state == "idle" then
        NNUE_DL.state = "idle"
        startNNUEDownload()
    end
    local R = {}
    local function add(x) R[#R + 1] = x print(x) end
    local function clip(text)
        local fns = {}
        local ok, gv = pcall(function() return getgenv() end)
        if ok and typeof(gv) == "table" then
            fns[#fns + 1] = gv.setclipboard
            fns[#fns + 1] = gv.toclipboard
        end
        local ok2, g = pcall(function() return _G end)
        if ok2 and typeof(g) == "table" then
            fns[#fns + 1] = g.setclipboard
            fns[#fns + 1] = g.toclipboard
        end
        for _, fn in ipairs(fns) do
            if typeof(fn) == "function" then
                if pcall(fn, text) then return true end
            end
        end
        return false
    end
    task.spawn(function()
        local t0 = os.clock()
        add("===== RoChess SELF-TEST =====")
        add("nnueReady = " .. tostring(ENGINE.nnueReady()))
        add(string.format("FLIP=%s myColor=%s turn=%s orientationLocked=%s", tostring(FLIP), tostring(myColor), tostring(turn), tostring(orientationLocked)))
        add(string.format("NNUE_DL: state=%s done=%s/%s err=%s", tostring(NNUE_DL.state), tostring(NNUE_DL.done), tostring(NNUE_DL.total), tostring(NNUE_DL.err)))
        if not ENGINE.nnueReady() then
            if NNUE_DL.state == "loading" then
                add(">>> NNUE dang tai - doi nut Engine bao NNUE ✓ roi bam Test lai.")
            end
            add(">>> NNUE CHUA READY: engine dang dung vat chat+PST (diem 292 la diem vat chat, khong phai NNUE -104).")
        end
        local function probe(name, fen, expectMv, expectScore)
            local r = ENGINE.think(fen, 1500)
            local verdict
            if not ENGINE.nnueReady() then
                verdict = "NNUE TAT (dang dung vat chat) <<<"
            elseif r.uci ~= expectMv then
                verdict = "LECH NUOC DI <<<"
            elseif r.depth <= 3 and r.score ~= expectScore then
                verdict = "LECH DIEM <<<"
            else
                verdict = "DUNG"
            end
            add(string.format("%s: got %s score=%s depth=%s nodes=%s | chuan %s/%s [%s]",
                name, tostring(r.uci), tostring(r.score), tostring(r.depth), tostring(r.nodes),
                expectMv, tostring(expectScore), verdict))
            return r
        end
        probe("kiwipete", ST_FEN_KIWI, "e2a6", -104)
        probe("kiwipete#2", ST_FEN_KIWI, "e2a6", -104)
        probe("middlegame", ST_FEN_MID, "d1d2", 0)
        local rs = ENGINE.think(ST_FEN_START, 1500)
        add(string.format("startpos: got %s score=%s depth=%s book=%s (chuan e2e4 book=true)",
            tostring(rs.uci), tostring(rs.score), tostring(rs.depth), tostring(rs.book)))
        local dc = NNUE.debugCounts()
        if dc then
            add(string.format("debugCounts: pieceCount=%s material=%s payloadLen=%s (chuan payload=115114528)",
                tostring(dc.pieceCount), tostring(dc.material), tostring(dc.payloadLen)))
        else
            add("debugCounts: nil (NNUE chua sync lan nao?)")
        end
        local okFen, fenNow = false, nil
        if typeof(grid) == "table" then
            okFen, fenNow = pcall(function() return toFen(grid, turn) end)
        end
        add("FEN dang doc tu ban co: " .. (okFen and tostring(fenNow) or ("(chua vao van / chua co ban) err=" .. tostring(fenNow))))
        if okFen and fenNow then
            local rc = ENGINE.think(fenNow, 1500)
            add(string.format("Goi y cho the co tren ban: %s score=%s depth=%s",
                tostring(rc.uci), tostring(rc.score), tostring(rc.depth)))
        end
        add(string.format("Tong thoi gian test: %.1fs", os.clock() - t0))
        add("===== GUI BAO CAO NAY CHO TOI: co dong LECH = weights hong; DUNG het = loi doc ban co. =====")
        if not ENGINE.nnueReady() then
            add("CHUA XONG NNUE: cho nut Engine bao NNUE ✓ roi bam Test lai (hoac gui bao cao nay de toi xem loi chunk cu the).")
        end
        if clip(table.concat(R, "\n")) then
            add("[SelfTest] Da copy bao cao vao clipboard - dan vao chat gui toi nhe.")
        else
            add("[SelfTest] Executor khong co clipboard API - copy tay tu console nhe.")
        end
        pcall(function() statLbl.Text = "Test xong - bao cao da copy vao clipboard" end)
    end)
end
testBtn.MouseButton1Click:Connect(runSelfTest)
