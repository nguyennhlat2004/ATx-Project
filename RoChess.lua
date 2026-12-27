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
  local stC, stE, stW, stB, stM, stCap, stTop
  local nodes, deadline, timeUp

  local function on(s)
    return s >= 0 and s < 120 and s % 16 < 8
  end

  local function reset()
    for i = 0, 127 do B[i] = 0 end
    turn = 1 castling = 15 epSq = -1 kw = 4 kb = 116
    stC = {} stE = {} stW = {} stB = {} stM = {} stCap = {} stTop = 0
    nodes = 0 timeUp = false
  end
  reset()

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
    local f = m % 128
    local t = math.floor(m / 128) % 128
    local pt = math.floor(m / 16384) % 8
    local pr = math.floor(m / 1048576) % 8
    local fl = math.floor(m / 8388608) % 4
    local p = B[f]
    local s = p > 0 and 1 or -1
    local cap = B[t]
    if fl == 1 then
      local csq = t - 16 * s
      cap = B[csq]
      B[csq] = 0
    end
    stCap[stTop] = cap
    B[f] = 0
    if pr ~= 0 then B[t] = pr * s else B[t] = p end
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
    turn = -turn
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
    stTop = stTop - 1
  end

  local function evaluate()
    local sc = 0
    for sq = 0, 119 do
      if sq % 16 < 8 then
        local p = B[sq]
        if p ~= 0 then
          local pt = p > 0 and p or -p
          local idx = math.floor(sq / 16) * 8 + sq % 16 + 1
          local t = PST[pt]
          if p > 0 then
            sc = sc + V[pt] + t[idx]
          else
            local mir = (7 - math.floor(sq / 16)) * 8 + sq % 16 + 1
            sc = sc - V[pt] - t[mir]
          end
        end
      end
    end
    if turn > 0 then return sc end
    return -sc
  end

  local lastY = 0
  local function tick()
    nodes = nodes + 1
    if nodes % 2048 == 0 then
      local t = os.clock()
      if t > deadline then timeUp = true end
      if t - lastY > 0.04 then
        lastY = t
        if task and task.wait then task.wait() end
      end
    end
  end

  local killers = {}
  local histT = {}

  local function order(ms, ply)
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
    table.sort(caps, function(a, b)
      local ca = V[math.floor(a / 131072) % 8] - V[math.floor(a / 16384) % 8] * 0.01
      local cb = V[math.floor(b / 131072) % 8] - V[math.floor(b / 16384) % 8] * 0.01
      return ca > cb
    end)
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

  local function quiesce(alpha, beta)
    tick()
    if timeUp then return alpha end
    local stand = evaluate()
    if stand >= beta then return beta end
    if stand > alpha then alpha = stand end
    local ms = order(gen(true))
    for i = 1, #ms do
      local mover = make(ms[i])
      if attacked(mover > 0 and kw or kb, -mover) then
        unmake()
      else
        local sc = -quiesce(-beta, -alpha)
        unmake()
        if timeUp then return alpha end
        if sc >= beta then return beta end
        if sc > alpha then alpha = sc end
      end
    end
    return alpha
  end

  local function search(depth, alpha, beta, ply)
    tick()
    if timeUp then return alpha end
    if depth <= 0 then return quiesce(alpha, beta) end
    local ms = order(gen(false), ply)
    local legal = 0
    local best = -INF
    for i = 1, #ms do
      local m = ms[i]
      local mover = make(m)
      if attacked(mover > 0 and kw or kb, -mover) then
        unmake()
      else
        legal = legal + 1
        local sc = -search(depth - 1, -beta, -alpha, ply + 1)
        unmake()
        if timeUp then
          if best > -INF then return best end
          return alpha
        end
        if sc > best then best = sc end
        if sc >= beta then
          if math.floor(m / 131072) % 8 == 0 and math.floor(m / 1048576) % 8 == 0 then
            local kk = killers[ply]
            if not kk then kk = {} killers[ply] = kk end
            if kk[1] ~= m then kk[2] = kk[1] kk[1] = m end
            histT[m] = (histT[m] or 0) + depth * depth
          end
          return sc
        end
        if sc > alpha then alpha = sc end
      end
    end
    if legal == 0 then
      if attacked(turn > 0 and kw or kb, -turn) then return -MATE + ply end
      return 0
    end
    return best
  end

  local function think(fen, budgetMs)
    fromFen(fen)
    nodes = 0
    timeUp = false
    killers = {}
    histT = {}
    lastY = os.clock()
    deadline = os.clock() + (budgetMs or 1000) / 1000
    local ms = gen(false)
    local legal = {}
    for i = 1, #ms do
      local mover = make(ms[i])
      if not attacked(mover > 0 and kw or kb, -mover) then
        legal[#legal + 1] = ms[i]
      end
      unmake()
    end
    if #legal == 0 then return nil end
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

  return { fromFen = fromFen, think = think, perft = perft, sqName = sqName }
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
local turn = "w"
local prevGrid = nil
local lastMove = nil
local lastSig = ""
local pendingCompute = nil
local missBoard = 0
local dead = false
local engCache = {}
local engBusy = false
local engPending = nil

local function clamp(v, a, b) return math.max(a, math.min(b, v)) end
local function assetOf(s) return tonumber(string.match(s or "", "rbxassetid://(%d+)")) end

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
    local grid = {}
    local names = { "P", "Shades" }
    for i = 1, 2 do
        local side = pieces:FindFirstChild(names[i])
        if not side and names[i] == "P" then
            for _, d in ipairs(pieces:GetChildren()) do
                if d.Name ~= "Shades" then side = d break end
            end
        end
        if side then
            for _, img in ipairs(side:GetDescendants()) do
                if img:IsA("ImageLabel") or img:IsA("ImageButton") then
                    local e = ASSET[assetOf(img.Image)]
                    if e then
                        local c = img.AbsolutePosition + img.AbsoluteSize / 2
                        local col = clamp(math.floor((c.X - bAbs.X) / cw) + 1, 1, 8)
                        local rT = clamp(math.floor((c.Y - bAbs.Y) / ch) + 1, 1, 8)
                        if FLIP then col, rT = 9 - col, 9 - rT end
                        local sq = string.sub("abcdefgh", col, col) .. (9 - rT)
                        if names[i] == "P" or not grid[sq] then
                            grid[sq] = { fen = e[2] and e[1] or string.lower(e[1]), img = img }
                        end
                    end
                end
            end
        end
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

local function countP(g)
    local n = 0
    for _ in pairs(g) do n = n + 1 end
    return n
end

local function detectMove(grid, changed)
    local occupied, vacated = {}, {}
    for _, sq in ipairs(changed) do
        if grid[sq] then occupied[#occupied + 1] = sq else vacated[#vacated + 1] = sq end
    end
    if #occupied == 0 then return end
    local arrival = occupied[1]
    for _, sq in ipairs(occupied) do
        if string.upper(grid[sq].fen) == "K" then arrival = sq break end
    end
    local moverColor = grid[arrival].fen ~= string.lower(grid[arrival].fen) and "w" or "b"
    local fromSq = vacated[1]
    for _, sq in ipairs(vacated) do
        if string.upper(prevGrid[sq].fen) == "K" then fromSq = sq break end
    end
    lastMove = { from = fromSq, to = arrival }
    turn = moverColor == "w" and "b" or "w"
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

local gui = Instance.new("ScreenGui")
gui.Name = "RoChess"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = PG

local BW = CELL * 8
local W = BW + 16
local H = BW + 16 + 22
local root = Instance.new("Frame")
root.Size = UDim2.fromOffset(W, H)
root.Position = UDim2.new(0.5, -W / 2, 0.55, -H / 2)
root.BackgroundColor3 = Color3.fromRGB(24, 21, 17)
root.BorderSizePixel = 0
root.Active = true
pcall(function() root.Draggable = true end)
root.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = root

local boardFrame = Instance.new("Frame")
boardFrame.Size = UDim2.fromOffset(BW, BW)
boardFrame.Position = UDim2.fromOffset(8, 8)
boardFrame.BackgroundColor3 = Color3.fromRGB(70, 58, 46)
boardFrame.BorderSizePixel = 0
boardFrame.Parent = root

local cells = {}
for row = 1, 8 do
    for col = 1, 8 do
        local cell = Instance.new("Frame")
        cell.Size = UDim2.fromOffset(CELL, CELL)
        cell.Position = UDim2.fromOffset((col - 1) * CELL, (row - 1) * CELL)
        cell.BackgroundColor3 = (row + col) % 2 == 0 and Color3.fromRGB(236, 220, 190) or Color3.fromRGB(150, 111, 78)
        cell.BorderSizePixel = 0
        cell.Parent = boardFrame
        local tag = Instance.new("TextLabel")
        tag.Size = UDim2.new(1, 0, 1, 0)
        tag.BackgroundTransparency = 1
        tag.Text = string.sub("abcdefgh", col, col) .. (9 - row)
        tag.TextSize = 7
        tag.TextColor3 = (row + col) % 2 == 0 and Color3.fromRGB(150, 111, 78) or Color3.fromRGB(236, 220, 190)
        tag.Font = Enum.Font.Gotham
        tag.TextTransparency = 0.35
        tag.Parent = cell
        cells[string.sub("abcdefgh", col, col) .. (9 - row)] = cell
    end
end

local statLbl = Instance.new("TextLabel")
statLbl.Size = UDim2.new(1, -60, 0, 18)
statLbl.Position = UDim2.new(0, 10, 1, -20)
statLbl.BackgroundTransparency = 1
statLbl.Text = "chờ bàn cờ…"
statLbl.TextColor3 = Color3.fromRGB(235, 228, 214)
statLbl.Font = Enum.Font.Gotham
statLbl.TextSize = 10
statLbl.TextXAlignment = Enum.TextXAlignment.Left
statLbl.Parent = root

statLbl.Active = true
statLbl.MouseButton1Click:Connect(function()
    turn = turn == "w" and "b" or "w"
    statLbl.Text = "lượt thủ công: " .. (turn == "w" and "trắng" or "đen")
    local grid = readGrid()
    if grid then askEngine(toFen(grid, turn)) end
end)

local function mkMini(text, x)
    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(16, 16)
    b.Position = UDim2.new(1, x, 1, -19)
    b.BackgroundColor3 = Color3.fromRGB(44, 38, 30)
    b.TextColor3 = Color3.fromRGB(235, 228, 214)
    b.Font = Enum.Font.GothamBold
    b.TextSize = 11
    b.Text = text
    b.BorderSizePixel = 0
    b.Parent = root
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 5)
    c.Parent = b
    return b
end

mkMini("⇄", -56).MouseButton1Click:Connect(function()
    FLIP = not FLIP
    lastSig = ""
    statLbl.Text = FLIP and "đen dưới" or "trắng dưới"
end)

mkMini("×", -34).MouseButton1Click:Connect(function()
    dead = true
    gui:Destroy()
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
            local img = Instance.new("ImageLabel")
            img.Name = "pc"
            img.Size = UDim2.fromScale(.9, .9)
            img.Position = UDim2.new(.05, 0, .05, 0)
            img.BackgroundTransparency = 1
            img.Image = g.img.Image
            img.ZIndex = 2
            img.Parent = cell
        end
    end
end

local function clearArt()
    for _, cell in pairs(cells) do
        for _, c in ipairs(cell:GetChildren()) do
            if c.Name == "ov" then c:Destroy() end
        end
    end
    for _, c in ipairs(boardFrame:GetChildren()) do
        if c.Name == "glArrow" or c.Name == "glDot" then c:Destroy() end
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
    local col = string.find("abcdefgh", string.sub(sq, 1, 1))
    local rank = tonumber(string.sub(sq, 2))
    return (col - 0.5) * CELL, (9 - rank - 0.5) * CELL
end

local function drawArrow(fromSq, toSq)
    local x1, y1 = centerOf(fromSq)
    local x2, y2 = centerOf(toSq)
    local dx, dy = x2 - x1, y2 - y1
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 12 then return end
    local ang = math.deg(math.atan2(dy, dx))
    local line = Instance.new("Frame")
    line.Name = "glArrow"
    line.AnchorPoint = Vector2.new(0.5, 0.5)
    line.Position = UDim2.fromOffset(x1 + dx / 2, y1 + dy / 2)
    line.Size = UDim2.fromOffset(len - 10, 3)
    line.BackgroundColor3 = Color3.fromRGB(60, 170, 90)
    line.BackgroundTransparency = 0.12
    line.BorderSizePixel = 0
    line.Rotation = ang
    line.ZIndex = 6
    line.Parent = boardFrame
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 2)
    c.Parent = line
    local head = Instance.new("Frame")
    head.Name = "glDot"
    head.AnchorPoint = Vector2.new(0.5, 0.5)
    head.Position = UDim2.fromOffset(x2, y2)
    head.Size = UDim2.fromOffset(9, 9)
    head.BackgroundColor3 = Color3.fromRGB(60, 170, 90)
    head.BackgroundTransparency = 0.08
    head.BorderSizePixel = 0
    head.ZIndex = 6
    head.Rotation = 45
    head.Parent = boardFrame
    local hc = Instance.new("UICorner")
    hc.CornerRadius = UDim.new(0, 2)
    hc.Parent = head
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

local function applyResult(e)
    clearArt()
    drawLastMove()
    if cells[e.from] and cells[e.to] then
        overlay(cells[e.from], Color3.fromRGB(60, 170, 90), 4)
        overlay(cells[e.to], Color3.fromRGB(60, 170, 90), 4)
        drawArrow(e.from, e.to)
    end
    statLbl.Text = e.from .. "→" .. e.to .. " · " .. e.txt .. " · d" .. e.depth .. " · " .. fmtNodes(e.nodes)
end

local function flipStm(fen)
    local a, b = string.gsub(fen, "^(%S+ %S-) w ", "%1 b ", 1)
    if b == 0 then
        a, b = string.gsub(fen, "^(%S+ %S-) b ", "%1 w ", 1)
    end
    return a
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
    statLbl.Text = "đang tính…"
    task.spawn(function()
        local r = nil
        pcall(function() r = ENGINE.think(fen, 600) end)
        if not r then
            local ff = flipStm(fen)
            pcall(function() r = ENGINE.think(ff, 600) end)
            if r then
                turn = string.find(ff, " w ", 1, true) and "w" or "b"
                fen = ff
            end
        end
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
                txt = txt,
                depth = r.depth,
                nodes = r.nodes,
            }
            engCache[fen] = e
            applyResult(e)
        else
            statLbl.Text = "hết ván"
        end
    end)
end

local function render()
    local grid = readGrid()
    if not grid or not next(grid) then
        missBoard = missBoard + 1
        if missBoard >= 2 and lastSig ~= "" then
            lastSig = ""
            prevGrid = nil
            lastMove = nil
            pendingCompute = nil
            clearArt()
            drawPieces({})
            statLbl.Text = "chờ ván mới…"
        end
        return false
    end
    missBoard = 0
    local sig = {}
    for sq, g in pairs(grid) do table.insert(sig, sq .. g.fen) end
    table.sort(sig)
    sig = table.concat(sig, ",")
    if sig == lastSig then
        if pendingCompute then
            local fen = pendingCompute
            pendingCompute = nil
            askEngine(fen)
        end
        return false
    end
    local changed = diffSquares(grid) or {}
    lastSig = sig
    drawPieces(grid)
    clearArt()
    local grew = prevGrid == nil or countP(grid) > countP(prevGrid)
    if #changed >= 5 or grew then
        if countP(grid) >= 28 and (prevGrid == nil or countP(grid) - countP(prevGrid or grid) >= 3) then
            turn = "w"
            lastMove = nil
        elseif prevGrid == nil then
            lastMove = nil
        end
        prevGrid = grid
        pendingCompute = toFen(grid, turn)
        return true
    end
    detectMove(grid, changed)
    prevGrid = grid
    drawLastMove()
    askEngine(toFen(grid, turn))
    return true
end

task.spawn(function()
    while not dead do
        local ok, changed = pcall(render)
        task.wait(ok and changed and 0.15 or 0.5)
    end
end)
