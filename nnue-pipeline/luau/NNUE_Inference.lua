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
  return out
end

return NNUE
