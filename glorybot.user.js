// ==UserScript==
// @name         Glory Bot chess.com autopilot
// @namespace    glory-bot
// @version      9.3
// @description  Glory Bot v9.3
// @author       Glory Bot
// @match        https://www.chess.com/*
// @match        https://chess.com/*
// @updateURL    https://raw.githubusercontent.com/nguyennhlat2004/ATx-Project/main/glorybot.user.js
// @downloadURL  https://raw.githubusercontent.com/nguyennhlat2004/ATx-Project/main/glorybot.user.js
// @run-at       document-idle
// @grant        GM_xmlhttpRequest
// @grant        GM_registerMenuCommand
// @connect      unpkg.com
// @connect      cdn.jsdelivr.net
// @noframes
// ==/UserScript==

(function(root, factory) {
    if (typeof module === "object" && module.exports) module.exports = factory(); else root.ChessCore = factory();
})(typeof self !== "undefined" ? self : this, function() {
    "use strict";
    const PAWN = 1, KNIGHT = 2, BISHOP = 3, ROOK = 4, QUEEN = 5, KING = 6;
    const FLAG_CAP = 1, FLAG_BIG = 2, FLAG_EP = 4, FLAG_PROMO = 8, FLAG_CASTLE = 16;
    const START_FEN = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1";
    const FILES = "abcdefgh";
    const N_OFF = [ -33, -31, -18, -14, 14, 18, 31, 33 ];
    const K_OFF = [ -17, -16, -15, -1, 1, 15, 16, 17 ];
    const B_DIRS = [ -17, -15, 15, 17 ];
    const R_DIRS = [ -16, -1, 1, 16 ];
    const CASTLE_MASK = function() {
        const m = new Int8Array(128).fill(15);
        m[0] = 13;
        m[4] = 12;
        m[7] = 14;
        m[112] = 7;
        m[116] = 3;
        m[119] = 11;
        return m;
    }();
    const PIECE_CHARS = "pnbrqk";
    const VAL = [ 0, 100, 320, 330, 500, 900, 2e4 ];
    function mulberry32(a) {
        return function() {
            a |= 0;
            a = a + 1831565813 | 0;
            let t = Math.imul(a ^ a >>> 15, 1 | a);
            t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t;
            return (t ^ t >>> 14) >>> 0;
        };
    }
    const ZOB = function() {
        function mkTable(seed) {
            const rnd = mulberry32(seed);
            const p = new Uint32Array(12 * 128);
            for (let i = 0; i < p.length; i++) p[i] = rnd();
            return {
                piece: p,
                turn: rnd(),
                castle: function() {
                    const a = new Uint32Array(16);
                    for (let i = 0; i < 16; i++) a[i] = rnd();
                    return a;
                }(),
                ep: function() {
                    const a = new Uint32Array(8);
                    for (let i = 0; i < 8; i++) a[i] = rnd();
                    return a;
                }()
            };
        }
        return {
            a: mkTable(539363625),
            b: mkTable(1575931501)
        };
    }();
    function pieceIdx(p) {
        return p > 0 ? (p - 1) * 2 : (-p - 1) * 2 + 1;
    }
    const fileOf = s => s & 7;
    const rankOf = s => s >> 4;
    const sqName = s => FILES[s & 7] + ((s >> 4) + 1);
    const nameSq = n => n.charCodeAt(1) - 49 << 4 | n.charCodeAt(0) - 97;
    function Chess(fen) {
        this.board = new Int8Array(128);
        this.turn = 1;
        this.castling = 15;
        this.ep = -1;
        this.halfmove = 0;
        this.fullmove = 1;
        this.kings = [ 4, 116 ];
        this.undoStack = [];
        this.keys = [];
        this.trackKeys = true;
        this.hash = 0;
        this.hash2 = 0;
        this._legal = null;
        this.load(fen || START_FEN);
    }
    Chess.prototype.load = function(fen) {
        const parts = String(fen).trim().split(/\s+/);
        if (parts.length < 2) throw new Error("FEN không hợp lệ: " + fen);
        this.board.fill(0);
        let r = 7, f = 0;
        for (const ch of parts[0]) {
            if (ch === "/") {
                r--;
                f = 0;
            } else if (ch >= "1" && ch <= "8") f += +ch; else {
                const low = ch.toLowerCase();
                const t = {
                    p: PAWN,
                    n: KNIGHT,
                    b: BISHOP,
                    r: ROOK,
                    q: QUEEN,
                    k: KING
                }[low];
                if (!t || f > 7 || r < 0) throw new Error("FEN không hợp lệ");
                const p = ch === low ? -t : t;
                this.board[r << 4 | f] = p;
                if (t === KING) this.kings[p > 0 ? 0 : 1] = r << 4 | f;
                f++;
            }
        }
        this.turn = parts[1] === "b" ? -1 : 1;
        this.castling = 0;
        if (parts[2] && parts[2] !== "-") {
            for (const ch of parts[2]) this.castling |= {
                K: 1,
                Q: 2,
                k: 4,
                q: 8
            }[ch] || 0;
        }
        if (this.board[4] !== KING) this.castling &= ~3;
        if (this.board[7] !== ROOK) this.castling &= ~1;
        if (this.board[0] !== ROOK) this.castling &= ~2;
        if (this.board[116] !== -KING) this.castling &= ~12;
        if (this.board[119] !== -ROOK) this.castling &= ~4;
        if (this.board[112] !== -ROOK) this.castling &= ~8;
        this.ep = parts[3] && parts[3] !== "-" ? nameSq(parts[3]) : -1;
        this.halfmove = parts[4] ? +parts[4] : 0;
        this.fullmove = parts[5] ? +parts[5] : 1;
        this.undoStack.length = 0;
        this.keys = [ this.key() ];
        this._legal = null;
        this.computeHash();
        this.bookOk = this.fen() === START_FEN;
    };
    Chess.prototype.computeHash = function() {
        let h1 = 0, h2 = 0;
        for (let s = 0; s < 128; s++) {
            if (s & 136) continue;
            const p = this.board[s];
            if (p) {
                const i = pieceIdx(p) * 128 + s;
                h1 = (h1 ^ ZOB.a.piece[i]) >>> 0;
                h2 = (h2 ^ ZOB.b.piece[i]) >>> 0;
            }
        }
        if (this.turn < 0) {
            h1 = (h1 ^ ZOB.a.turn) >>> 0;
            h2 = (h2 ^ ZOB.b.turn) >>> 0;
        }
        h1 = (h1 ^ ZOB.a.castle[this.castling & 15]) >>> 0;
        h2 = (h2 ^ ZOB.b.castle[this.castling & 15]) >>> 0;
        if (this.ep >= 0) {
            h1 = (h1 ^ ZOB.a.ep[this.ep & 7]) >>> 0;
            h2 = (h2 ^ ZOB.b.ep[this.ep & 7]) >>> 0;
        }
        this.hash = h1;
        this.hash2 = h2;
    };
    Chess.prototype.fen = function() {
        let out = "";
        for (let r = 7; r >= 0; r--) {
            let empty = 0;
            for (let f = 0; f < 8; f++) {
                const p = this.board[r << 4 | f];
                if (!p) {
                    empty++;
                    continue;
                }
                if (empty) {
                    out += empty;
                    empty = 0;
                }
                const t = PIECE_CHARS[Math.abs(p) - 1];
                out += p > 0 ? t.toUpperCase() : t;
            }
            if (empty) out += empty;
            if (r) out += "/";
        }
        const cs = (this.castling & 1 ? "K" : "") + (this.castling & 2 ? "Q" : "") + (this.castling & 4 ? "k" : "") + (this.castling & 8 ? "q" : "");
        return out + " " + (this.turn > 0 ? "w" : "b") + " " + (cs || "-") + " " + (this.ep >= 0 ? sqName(this.ep) : "-") + " " + this.halfmove + " " + this.fullmove;
    };
    Chess.prototype.key = function() {
        let s = "";
        for (let i = 0; i < 128; i++) {
            if (i & 136) continue;
            s += String.fromCharCode(this.board[i] + 78);
        }
        return s + this.turn + "," + this.castling + "," + this.ep;
    };
    Chess.prototype.clone = function() {
        const c = new Chess(this.fen());
        c.trackKeys = this.trackKeys;
        return c;
    };
    Chess.prototype.attacked = function(s, by) {
        const B = this.board;
        if (by === 1) {
            let t = s - 15;
            if (!(t & 136) && B[t] === PAWN) return true;
            t = s - 17;
            if (!(t & 136) && B[t] === PAWN) return true;
        } else {
            let t = s + 15;
            if (!(t & 136) && B[t] === -PAWN) return true;
            t = s + 17;
            if (!(t & 136) && B[t] === -PAWN) return true;
        }
        for (let i = 0; i < 8; i++) {
            const t = s + N_OFF[i];
            if (!(t & 136) && B[t] === by * KNIGHT) return true;
        }
        for (let i = 0; i < 8; i++) {
            const t = s + K_OFF[i];
            if (!(t & 136) && B[t] === by * KING) return true;
        }
        for (let i = 0; i < 4; i++) {
            const d = R_DIRS[i];
            let t = s + d;
            while (!(t & 136)) {
                const q = B[t];
                if (q !== 0) {
                    if (q === by * ROOK || q === by * QUEEN) return true;
                    break;
                }
                t += d;
            }
        }
        for (let i = 0; i < 4; i++) {
            const d = B_DIRS[i];
            let t = s + d;
            while (!(t & 136)) {
                const q = B[t];
                if (q !== 0) {
                    if (q === by * BISHOP || q === by * QUEEN) return true;
                    break;
                }
                t += d;
            }
        }
        return false;
    };
    Chess.prototype.inCheck = function(color) {
        if (color === undefined) color = this.turn;
        return this.attacked(this.kings[color > 0 ? 0 : 1], -color);
    };
    Chess.prototype.genPseudo = function(capOnly) {
        const ms = [];
        const B = this.board;
        const us = this.turn;
        const push = (from, to, p, cap, promo, f) => ms.push({
            from: from,
            to: to,
            p: p,
            cap: cap,
            promo: promo,
            f: f
        });
        for (let s = 0; s < 128; s++) {
            if (s & 136) continue;
            const p = B[s];
            if (p === 0 || p > 0 !== us > 0) continue;
            const t = p > 0 ? p : -p;
            if (t === PAWN) {
                const dir = us > 0 ? 16 : -16;
                const promoR = us > 0 ? 6 : 1;
                const startR = us > 0 ? 1 : 6;
                const one = s + dir;
                if (!(one & 136) && !B[one]) {
                    if (rankOf(s) === promoR) {
                        push(s, one, p, 0, QUEEN, FLAG_PROMO);
                        if (!capOnly) {
                            push(s, one, p, 0, ROOK, FLAG_PROMO);
                            push(s, one, p, 0, BISHOP, FLAG_PROMO);
                            push(s, one, p, 0, KNIGHT, FLAG_PROMO);
                        }
                    } else if (!capOnly) {
                        push(s, one, p, 0, 0, 0);
                        const two = s + dir + dir;
                        if (rankOf(s) === startR && !B[two]) push(s, two, p, 0, 0, FLAG_BIG);
                    }
                }
                const dd = [ dir - 1, dir + 1 ];
                for (let i = 0; i < 2; i++) {
                    const to = s + dd[i];
                    if (to & 136) continue;
                    const q = B[to];
                    if (q !== 0 && q > 0 !== us > 0) {
                        if (rankOf(s) === promoR) {
                            push(s, to, p, q, QUEEN, FLAG_PROMO | FLAG_CAP);
                            if (!capOnly) {
                                push(s, to, p, q, ROOK, FLAG_PROMO | FLAG_CAP);
                                push(s, to, p, q, BISHOP, FLAG_PROMO | FLAG_CAP);
                                push(s, to, p, q, KNIGHT, FLAG_PROMO | FLAG_CAP);
                            }
                        } else push(s, to, p, q, 0, FLAG_CAP);
                    } else if (q === 0 && to === this.ep) {
                        push(s, to, p, -us * PAWN, 0, FLAG_CAP | FLAG_EP);
                    }
                }
            } else if (t === KNIGHT || t === KING) {
                const offs = t === KNIGHT ? N_OFF : K_OFF;
                for (let i = 0; i < 8; i++) {
                    const to = s + offs[i];
                    if (to & 136) continue;
                    const q = B[to];
                    if (q === 0) {
                        if (!capOnly) push(s, to, p, 0, 0, 0);
                    } else if (q > 0 !== us > 0) push(s, to, p, q, 0, FLAG_CAP);
                }
            } else {
                const dirs = t === BISHOP ? B_DIRS : t === ROOK ? R_DIRS : K_OFF;
                for (let i = 0; i < dirs.length; i++) {
                    const d = dirs[i];
                    let to = s + d;
                    while (!(to & 136)) {
                        const q = B[to];
                        if (q === 0) {
                            if (!capOnly) push(s, to, p, 0, 0, 0);
                        } else {
                            if (q > 0 !== us > 0) push(s, to, p, q, 0, FLAG_CAP);
                            break;
                        }
                        to += d;
                    }
                }
            }
        }
        if (!capOnly) {
            const B2 = this.board;
            if (us > 0) {
                if (this.castling & 1 && !B2[5] && !B2[6] && !this.attacked(4, -1) && !this.attacked(5, -1) && !this.attacked(6, -1)) push(4, 6, KING, 0, 0, FLAG_CASTLE);
                if (this.castling & 2 && !B2[3] && !B2[2] && !B2[1] && !this.attacked(4, -1) && !this.attacked(3, -1) && !this.attacked(2, -1)) push(4, 2, KING, 0, 0, FLAG_CASTLE);
            } else {
                if (this.castling & 4 && !B2[117] && !B2[118] && !this.attacked(116, 1) && !this.attacked(117, 1) && !this.attacked(118, 1)) push(116, 118, -KING, 0, 0, FLAG_CASTLE);
                if (this.castling & 8 && !B2[115] && !B2[114] && !B2[113] && !this.attacked(116, 1) && !this.attacked(115, 1) && !this.attacked(114, 1)) push(116, 114, -KING, 0, 0, FLAG_CASTLE);
            }
        }
        return ms;
    };
    Chess.prototype.makeMove = function(m) {
        const und = {
            c: this.castling,
            e: this.ep,
            h: this.halfmove,
            kw: this.kings[0],
            kb: this.kings[1],
            m: m,
            ha: this.hash,
            hb: this.hash2
        };
        const us = this.turn;
        const B = this.board;
        const ZA = ZOB.a, ZB = ZOB.b;
        let h1 = this.hash, h2 = this.hash2;
        let i = pieceIdx(m.p) * 128 + m.from;
        h1 = (h1 ^ ZA.piece[i]) >>> 0;
        h2 = (h2 ^ ZB.piece[i]) >>> 0;
        if (this.ep >= 0) {
            h1 = (h1 ^ ZA.ep[this.ep & 7]) >>> 0;
            h2 = (h2 ^ ZB.ep[this.ep & 7]) >>> 0;
        }
        h1 = (h1 ^ ZA.castle[this.castling & 15]) >>> 0;
        h2 = (h2 ^ ZB.castle[this.castling & 15]) >>> 0;
        if (m.cap) {
            const capSq = m.f & FLAG_EP ? m.to + (us > 0 ? -16 : 16) : m.to;
            const ci = pieceIdx(m.cap) * 128 + capSq;
            h1 = (h1 ^ ZA.piece[ci]) >>> 0;
            h2 = (h2 ^ ZB.piece[ci]) >>> 0;
        }
        const placed = m.promo ? us * m.promo : m.p;
        const ti = pieceIdx(placed) * 128 + m.to;
        h1 = (h1 ^ ZA.piece[ti]) >>> 0;
        h2 = (h2 ^ ZB.piece[ti]) >>> 0;
        if (m.f & FLAG_CASTLE) {
            let rf, rt;
            if (m.to === 6) {
                rf = 7;
                rt = 5;
            } else if (m.to === 2) {
                rf = 0;
                rt = 3;
            } else if (m.to === 118) {
                rf = 119;
                rt = 117;
            } else {
                rf = 112;
                rt = 115;
            }
            const ri = pieceIdx(us * ROOK) * 128;
            h1 = (h1 ^ ZA.piece[ri + rf] ^ ZA.piece[ri + rt]) >>> 0;
            h2 = (h2 ^ ZB.piece[ri + rf] ^ ZB.piece[ri + rt]) >>> 0;
        }
        B[m.from] = 0;
        B[m.to] = placed;
        if (m.f & FLAG_EP) B[m.to + (us > 0 ? -16 : 16)] = 0;
        if (m.f & FLAG_CASTLE) {
            switch (m.to) {
              case 6:
                B[5] = B[7];
                B[7] = 0;
                break;

              case 2:
                B[3] = B[0];
                B[0] = 0;
                break;

              case 118:
                B[117] = B[119];
                B[119] = 0;
                break;

              case 114:
                B[115] = B[112];
                B[112] = 0;
                break;
            }
        }
        if (m.p === KING) this.kings[0] = m.to; else if (m.p === -KING) this.kings[1] = m.to;
        this.castling &= CASTLE_MASK[m.from] & CASTLE_MASK[m.to];
        this.ep = m.f & FLAG_BIG ? m.from + (us > 0 ? 16 : -16) : -1;
        this.halfmove = Math.abs(m.p) === PAWN || m.cap ? 0 : this.halfmove + 1;
        if (us < 0) this.fullmove++;
        this.turn = -us;
        h1 = (h1 ^ ZA.turn) >>> 0;
        h2 = (h2 ^ ZB.turn) >>> 0;
        h1 = (h1 ^ ZA.castle[this.castling & 15]) >>> 0;
        h2 = (h2 ^ ZB.castle[this.castling & 15]) >>> 0;
        if (this.ep >= 0) {
            h1 = (h1 ^ ZA.ep[this.ep & 7]) >>> 0;
            h2 = (h2 ^ ZB.ep[this.ep & 7]) >>> 0;
        }
        this.hash = h1;
        this.hash2 = h2;
        this.undoStack.push(und);
        if (this.trackKeys) this.keys.push(this.key());
        this._legal = null;
        return und;
    };
    Chess.prototype.unmake = function() {
        const und = this.undoStack.pop();
        if (!und) return;
        if (und.nullMove) {
            this.turn = -this.turn;
            this.ep = und.e;
            this.hash = und.h1;
            this.hash2 = und.h2;
            this._legal = null;
            return;
        }
        const m = und.m;
        this.turn = -this.turn;
        const us = this.turn;
        const B = this.board;
        B[m.from] = m.p;
        B[m.to] = 0;
        if (m.f & FLAG_EP) B[m.to + (us > 0 ? -16 : 16)] = m.cap; else if (m.cap) B[m.to] = m.cap;
        if (m.f & FLAG_CASTLE) {
            switch (m.to) {
              case 6:
                B[7] = B[5];
                B[5] = 0;
                break;

              case 2:
                B[0] = B[3];
                B[3] = 0;
                break;

              case 118:
                B[119] = B[117];
                B[117] = 0;
                break;

              case 114:
                B[112] = B[115];
                B[115] = 0;
                break;
            }
        }
        this.castling = und.c;
        this.ep = und.e;
        this.halfmove = und.h;
        this.kings[0] = und.kw;
        this.kings[1] = und.kb;
        this.hash = und.ha;
        this.hash2 = und.hb;
        if (us < 0) this.fullmove--;
        if (this.trackKeys) this.keys.pop();
        this._legal = null;
    };
    Chess.prototype.makeNull = function() {
        const und = {
            nullMove: true,
            e: this.ep,
            h1: this.hash,
            h2: this.hash2
        };
        const ZA = ZOB.a, ZB = ZOB.b;
        let h1 = this.hash, h2 = this.hash2;
        if (this.ep >= 0) {
            h1 = (h1 ^ ZA.ep[this.ep & 7]) >>> 0;
            h2 = (h2 ^ ZB.ep[this.ep & 7]) >>> 0;
        }
        h1 = (h1 ^ ZA.turn) >>> 0;
        h2 = (h2 ^ ZB.turn) >>> 0;
        this.ep = -1;
        this.turn = -this.turn;
        this.hash = h1;
        this.hash2 = h2;
        this.undoStack.push(und);
        this._legal = null;
    };
    Chess.prototype.moves = function() {
        if (this._legal) return this._legal;
        const out = [];
        const pseudo = this.genPseudo(false);
        for (let i = 0; i < pseudo.length; i++) {
            const m = pseudo[i];
            this.makeMove(m);
            if (!this.inCheck(-this.turn)) out.push(m);
            this.unmake();
        }
        this._legal = out;
        return out;
    };
    Chess.prototype.movesFrom = function(s) {
        return this.moves().filter(m => m.from === s);
    };
    Chess.prototype.san = function(m) {
        return this.sanOf(m, this.moves());
    };
    Chess.prototype.sanOf = function(m, legal) {
        legal = legal || this.moves();
        let s;
        if (m.f & FLAG_CASTLE) {
            s = (m.to & 7) === 6 ? "O-O" : "O-O-O";
        } else {
            const t = Math.abs(m.p);
            if (t === PAWN) {
                s = (m.cap ? FILES[m.from & 7] + "x" : "") + sqName(m.to);
                if (m.f & FLAG_PROMO) s += "=" + "NBRQ"[m.promo - 2];
            } else {
                const others = legal.filter(x => x.p === m.p && x.to === m.to && x.from !== m.from);
                let d = "";
                if (others.length) {
                    const sameFile = others.some(x => (x.from & 7) === (m.from & 7));
                    const sameRank = others.some(x => x.from >> 4 === m.from >> 4);
                    if (!sameFile) d = FILES[m.from & 7]; else if (!sameRank) d = "" + ((m.from >> 4) + 1); else d = FILES[m.from & 7] + ((m.from >> 4) + 1);
                }
                s = "NBRQK"[t - 2] + d + (m.cap ? "x" : "") + sqName(m.to);
            }
        }
        this.makeMove(m);
        if (this.inCheck(this.turn)) s += this.moves().length ? "+" : "#";
        this.unmake();
        return s;
    };
    Chess.prototype.isRepetition = function() {
        const k = this.keys[this.keys.length - 1];
        let n = 0;
        for (let i = 0; i < this.keys.length; i++) if (this.keys[i] === k) n++;
        return n >= 3;
    };
    Chess.prototype.insufficient = function() {
        let wb = 0, wn = 0, bb = 0, bn = 0, bcolW = 0, bcolB = 0;
        for (let s = 0; s < 128; s++) {
            if (s & 136) continue;
            const p = this.board[s];
            if (!p) continue;
            const t = Math.abs(p);
            if (t === PAWN || t === ROOK || t === QUEEN) return false;
            const sqColor = (s & 7) + (s >> 4) & 1 ? 1 : 2;
            if (t === BISHOP) {
                if (p > 0) {
                    wb++;
                    bcolW |= sqColor;
                } else {
                    bb++;
                    bcolB |= sqColor;
                }
            }
            if (t === KNIGHT) {
                if (p > 0) wn++; else bn++;
            }
        }
        if (wb + wn === 0 && bb + bn === 0) return true;
        if (bb + bn === 0 && wb + wn <= 1) return true;
        if (wb + wn === 0 && bb + bn <= 1) return true;
        if (wb === 1 && wn === 0 && bb === 1 && bn === 0 && bcolW === bcolB) return true;
        return false;
    };
    Chess.prototype.hasMatingMaterial = function(color) {
        let minors = 0;
        for (let s = 0; s < 128; s++) {
            if (s & 136) continue;
            const p = this.board[s];
            if (!p || p > 0 !== color > 0) continue;
            const t = Math.abs(p);
            if (t === PAWN || t === ROOK || t === QUEEN) return true;
            if (t === BISHOP || t === KNIGHT) minors++;
        }
        return minors >= 2;
    };
    Chess.prototype.status = function() {
        const legal = this.moves();
        if (!legal.length) {
            if (this.inCheck()) {
                return {
                    over: true,
                    result: this.turn > 0 ? "0-1" : "1-0",
                    reason: "checkmate",
                    winner: -this.turn
                };
            }
            return {
                over: true,
                result: "1/2-1/2",
                reason: "stalemate",
                winner: 0
            };
        }
        if (this.halfmove >= 100) return {
            over: true,
            result: "1/2-1/2",
            reason: "fifty",
            winner: 0
        };
        if (this.insufficient()) return {
            over: true,
            result: "1/2-1/2",
            reason: "material",
            winner: 0
        };
        if (this.isRepetition()) return {
            over: true,
            result: "1/2-1/2",
            reason: "repetition",
            winner: 0
        };
        return {
            over: false
        };
    };
    Chess.prototype.perft = function(d) {
        if (d === 0) return 1;
        let n = 0;
        const ms = this.moves();
        for (let i = 0; i < ms.length; i++) {
            this.makeMove(ms[i]);
            n += this.perft(d - 1);
            this.unmake();
        }
        return n;
    };
    const MATE = 1e6;
    const PST_P = [ 0, 0, 0, 0, 0, 0, 0, 0, 50, 50, 50, 50, 50, 50, 50, 50, 10, 10, 20, 30, 30, 20, 10, 10, 5, 5, 10, 25, 25, 10, 5, 5, 0, 0, 0, 20, 20, 0, 0, 0, 5, -5, -10, 0, 0, -10, -5, 5, 5, 10, 10, -20, -20, 10, 10, 5, 0, 0, 0, 0, 0, 0, 0, 0 ];
    const PST_N = [ -50, -40, -30, -30, -30, -30, -40, -50, -40, -20, 0, 0, 0, 0, -20, -40, -30, 0, 10, 15, 15, 10, 0, -30, -30, 5, 15, 20, 20, 15, 5, -30, -30, 0, 15, 20, 20, 15, 0, -30, -30, 5, 10, 15, 15, 10, 5, -30, -40, -20, 0, 5, 5, 0, -20, -40, -50, -40, -30, -30, -30, -30, -40, -50 ];
    const PST_B = [ -20, -10, -10, -10, -10, -10, -10, -20, -10, 0, 0, 0, 0, 0, 0, -10, -10, 0, 5, 10, 10, 5, 0, -10, -10, 5, 5, 10, 10, 5, 5, -10, -10, 0, 10, 10, 10, 10, 0, -10, -10, 10, 10, 10, 10, 10, 10, -10, -10, 5, 0, 0, 0, 0, 5, -10, -20, -10, -10, -10, -10, -10, -10, -20 ];
    const PST_R = [ 0, 0, 0, 0, 0, 0, 0, 0, 5, 10, 10, 10, 10, 10, 10, 5, -5, 0, 0, 0, 0, 0, 0, -5, -5, 0, 0, 0, 0, 0, 0, -5, -5, 0, 0, 0, 0, 0, 0, -5, -5, 0, 0, 0, 0, 0, 0, -5, -5, 0, 0, 0, 0, 0, 0, -5, 0, 0, 0, 5, 5, 0, 0, 0 ];
    const PST_Q = [ -20, -10, -10, -5, -5, -10, -10, -20, -10, 0, 0, 0, 0, 0, 0, -10, -10, 0, 5, 5, 5, 5, 0, -10, -5, 0, 5, 5, 5, 5, 0, -5, 0, 0, 5, 5, 5, 5, 0, -5, -10, 5, 5, 5, 5, 5, 0, -10, -10, 0, 5, 0, 0, 0, 0, -10, -20, -10, -10, -5, -5, -10, -10, -20 ];
    const PST_KM = [ -30, -40, -40, -50, -50, -40, -40, -30, -30, -40, -40, -50, -50, -40, -40, -30, -30, -40, -40, -50, -50, -40, -40, -30, -30, -40, -40, -50, -50, -40, -40, -30, -20, -30, -30, -40, -40, -30, -30, -20, -10, -20, -20, -20, -20, -20, -20, -10, 20, 20, 0, 0, 0, 0, 20, 20, 20, 30, 10, 0, 0, 10, 30, 20 ];
    const PST_KE = [ -50, -40, -30, -20, -20, -30, -40, -50, -30, -20, -10, 0, 0, -10, -20, -30, -30, -10, 20, 30, 30, 20, -10, -30, -30, -10, 30, 40, 40, 30, -10, -30, -30, -10, 30, 40, 40, 30, -10, -30, -30, -10, 20, 30, 30, 20, -10, -30, -30, -30, 0, 0, 0, 0, -30, -30, -50, -30, -30, -30, -30, -30, -30, -50 ];
    const PSTS = [ null, PST_P, PST_N, PST_B, PST_R, PST_Q ];
    const PASSED_BONUS = [ 0, 10, 18, 32, 58, 95, 150, 0 ];
    const _wFC = new Int8Array(8), _bFC = new Int8Array(8);
    const _wMin = new Int8Array(8), _bMax = new Int8Array(8);
    let AGGR = 1;
    const KA_W = [0, 0, 2, 2, 3, 5, 0];
    function evaluate(ch) {
        const B = ch.board;
        let npm = 0, score = 0, wb = 0, bb = 0, wHeavy = 0, bHeavy = 0, wMinors = 0, bMinors = 0;
        let wkSq = -1, bkSq = -1, wP = 0, bP = 0;
        _wFC.fill(0);
        _bFC.fill(0);
        _wMin.fill(8);
        _bMax.fill(-1);
        for (let s = 0; s < 128; s++) {
            if (s & 136) continue;
            const p = B[s];
            if (!p) continue;
            const t = p < 0 ? -p : p;
            const f = s & 7, r = s >> 4;
            if (t === KING) {
                if (p > 0) wkSq = s; else bkSq = s;
            }
            if (p > 0) {
                const idx = 7 - r << 3 | f;
                if (t !== KING) {
                    score += VAL[t] + PSTS[t][idx];
                    npm += VAL[t];
                }
                if (t === BISHOP) {
                    wb++;
                    wMinors++;
                } else if (t === KNIGHT) wMinors++; else if (t === PAWN) {
                    _wFC[f]++;
                    if (r < _wMin[f]) _wMin[f] = r;
                    wHeavy++;
                    wP++;
                } else if (t === ROOK || t === QUEEN) wHeavy++;
            } else {
                const idx = r << 3 | f;
                if (t !== KING) {
                    score -= VAL[t] + PSTS[t][idx];
                    npm += VAL[t];
                }
                if (t === BISHOP) {
                    bb++;
                    bMinors++;
                } else if (t === KNIGHT) bMinors++; else if (t === PAWN) {
                    _bFC[f]++;
                    if (r > _bMax[f]) _bMax[f] = r;
                    bHeavy++;
                    bP++;
                } else if (t === ROOK || t === QUEEN) bHeavy++;
            }
        }
        const endgame = npm <= 1600;
        const KT = endgame ? PST_KE : PST_KM;
        let wKA = 0, bKA = 0;
        for (let s = 0; s < 128; s++) {
            if (s & 136) continue;
            const p = B[s];
            if (!p) continue;
            const t = p < 0 ? -p : p;
            const f = s & 7, r = s >> 4;
            const white = p > 0;
            const idx = white ? 7 - r << 3 | f : r << 3 | f;
            let v = 0;
            if (t !== KING && t !== PAWN) {
                const kSq = white ? bkSq : wkSq;
                if (kSq >= 0) {
                    const kd = Math.max(Math.abs((kSq & 7) - f), Math.abs((kSq >> 4) - r));
                    if (kd <= 2) {
                        if (white) wKA += KA_W[t]; else bKA += KA_W[t];
                        if (kd === 1) { if (white) wKA += 1; else bKA += 1; }
                    }
                }
            }
            if (t === KING) {
                v = KT[idx];
                if (!endgame && (white ? r <= 2 : r >= 5)) {
                    const dir = white ? 1 : -1;
                    for (let ff = Math.max(0, f - 1); ff <= Math.min(7, f + 1); ff++) {
                        let shield = false;
                        for (let rr = 1; rr <= 2; rr++) {
                            const sq = r + dir * rr << 4 | ff;
                            if (sq >= 0 && sq < 128 && B[sq] === (white ? PAWN : -PAWN)) {
                                shield = true;
                                break;
                            }
                        }
                        if (!shield) v -= 14;
                    }
                }
            } else if (t === PAWN) {
                let passed = true;
                const lo = f > 0 ? f - 1 : 0, hi = f < 7 ? f + 1 : 7;
                if (white) {
                    for (let ff = lo; ff <= hi; ff++) if (_bMax[ff] > r) {
                        passed = false;
                        break;
                    }
                    if (passed) {
                        v += PASSED_BONUS[r];
                        const kS = bkSq >= 0 ? bkSq : -1;
                        if (kS >= 0 && r >= 3) {
                            const kd = Math.max(Math.abs((kS & 7) - f), Math.abs((kS >> 4) - 7));
                            v += Math.max(0, 7 - kd) * (r >= 5 ? 3 : 1);
                        }
                    }
                } else {
                    for (let ff = lo; ff <= hi; ff++) if (_wMin[ff] < r) {
                        passed = false;
                        break;
                    }
                    if (passed) {
                        v += PASSED_BONUS[7 - r];
                        const kS = wkSq >= 0 ? wkSq : -1;
                        if (kS >= 0 && r <= 4) {
                            const kd = Math.max(Math.abs((kS & 7) - f), Math.abs((kS >> 4)));
                            v += Math.max(0, 7 - kd) * (r <= 2 ? 3 : 1);
                        }
                    }
                }
            } else if (t === KNIGHT) {
                let mob = 0;
                for (let k = 0; k < 8; k++) {
                    const to = s + N_OFF[k];
                    if (!(to & 136)) {
                        const q = B[to];
                        if (q === 0 || q > 0 !== white) mob++;
                    }
                }
                v += mob * 4;
                if (white ? r >= 4 && r <= 6 : r <= 3 && r >= 1) {
                    let out = true;
                    for (let ff = Math.max(0, f - 1); ff <= Math.min(7, f + 1); ff++) {
                        if (white ? _bMax[ff] > r : _wMin[ff] < r) { out = false; break; }
                    }
                    if (out) v += 14 + (f >= 2 && f <= 5 ? 6 : 0);
                }
            } else if (t === BISHOP) {
                let mob = 0;
                for (let k = 0; k < 4; k++) {
                    const d = B_DIRS[k];
                    let to = s + d;
                    while (!(to & 136)) {
                        const q = B[to];
                        if (q === 0) mob++; else {
                            if (q > 0 !== white) mob++;
                            break;
                        }
                        to += d;
                    }
                }
                v += mob * 3;
            } else if (t === ROOK) {
                let mob = 0;
                for (let k = 0; k < 4; k++) {
                    const d = R_DIRS[k];
                    let to = s + d;
                    while (!(to & 136)) {
                        const q = B[to];
                        if (q === 0) mob++; else {
                            if (q > 0 !== white) mob++;
                            break;
                        }
                        to += d;
                    }
                }
                v += mob * 2;
                const own = white ? _wFC[f] : _bFC[f];
                const opp = white ? _bFC[f] : _wFC[f];
                if (own === 0) v += opp === 0 ? 22 : 10;
                if (r === (white ? 6 : 1)) v += 16;
            } else {
                let mob = 0;
                for (let k = 0; k < 8; k++) {
                    const d = K_OFF[k];
                    let to = s + d;
                    while (!(to & 136)) {
                        const q = B[to];
                        if (q === 0) mob++; else {
                            if (q > 0 !== white) mob++;
                            break;
                        }
                        to += d;
                    }
                }
                v += mob;
            }
            score += white ? v : -v;
        }
        if (wb >= 2) score += 34;
        if (bb >= 2) score -= 34;
        const wCanWin = wHeavy > 0 || wMinors >= 2;
        const bCanWin = bHeavy > 0 || bMinors >= 2;
        if (!wCanWin && bCanWin) {
            if (score > 40) score = 40;
        } else if (!bCanWin && wCanWin) {
            if (score < -40) score = -40;
        } else if (!wCanWin && !bCanWin) {
            if (score > 40) score = 40; else if (score < -40) score = -40;
        }
        for (let f = 0; f < 8; f++) {
            if (_wFC[f] > 1) score -= (_wFC[f] - 1) * 12;
            if (_bFC[f] > 1) score += (_bFC[f] - 1) * 12;
            const wAdj = (f > 0 ? _wFC[f - 1] : 0) + (f < 7 ? _wFC[f + 1] : 0);
            const bAdj = (f > 0 ? _bFC[f - 1] : 0) + (f < 7 ? _bFC[f + 1] : 0);
            if (_wFC[f] > 0 && wAdj === 0) score -= 14;
            if (_bFC[f] > 0 && bAdj === 0) score += 14;
        }
        score += (wKA - bKA) * (npm > 1300 ? 7 : 3) * AGGR;
        if (wkSq >= 0 && bkSq >= 0) {
            const bBare = bHeavy === 0 && bMinors === 0;
            const wBare = wHeavy === 0 && wMinors === 0;
            if (bBare && !wBare && (wHeavy > 0 || wMinors >= 2)) {
                const kf = bkSq & 7, kr = bkSq >> 4;
                const cd = Math.max(Math.abs(kf - 3.5), Math.abs(kr - 3.5));
                const kd = Math.max(Math.abs((wkSq & 7) - kf), Math.abs((wkSq >> 4) - kr));
                const mop = (cd - .5) * 20 + (7 - kd) * 12;
                score += wP === 0 ? mop : mop * .5;
            } else if (wBare && !bBare && (bHeavy > 0 || bMinors >= 2)) {
                const kf = wkSq & 7, kr = wkSq >> 4;
                const cd = Math.max(Math.abs(kf - 3.5), Math.abs(kr - 3.5));
                const kd = Math.max(Math.abs((bkSq & 7) - kf), Math.abs((bkSq >> 4) - kr));
                const mop = (cd - .5) * 20 + (7 - kd) * 12;
                score -= bP === 0 ? mop : mop * .5;
            }
        }
        return score * ch.turn + 8;
    }
    function pstGain(m) {
        const t = Math.abs(m.p);
        if (t === KING || t === PAWN) return 0;
        const T = PSTS[t];
        const wi = m.p > 0;
        const fi = wi ? 7 - (m.from >> 4) << 3 | m.from & 7 : m.from >> 4 << 3 | m.from & 7;
        const ti = wi ? 7 - (m.to >> 4) << 3 | m.to & 7 : m.to >> 4 << 3 | m.to & 7;
        return (T[ti] - T[fi]) * (wi ? 1 : -1);
    }
    function hasNonPawn(ch) {
        const B = ch.board, us = ch.turn;
        for (let s = 0; s < 128; s++) {
            if (s & 136) continue;
            const p = B[s];
            if (!p || p > 0 !== us > 0) continue;
            const t = p < 0 ? -p : p;
            if (t !== PAWN && t !== KING) return true;
        }
        return false;
    }
    const TT_BITS = 19, TT_SIZE = 1 << TT_BITS, TT_MASK = TT_SIZE - 1;
    const TTk1 = new Uint32Array(TT_SIZE), TTk2 = new Uint32Array(TT_SIZE);
    const TTsc = new Int32Array(TT_SIZE), TTdep = new Int8Array(TT_SIZE);
    const TTfl = new Int8Array(TT_SIZE), TTmf = new Uint8Array(TT_SIZE), TTmt = new Uint8Array(TT_SIZE);
    const TTg = new Int8Array(TT_SIZE);
    let TT_GEN = 0;
    const MPB = new Int32Array(128 * 256);
    const MSB = new Int32Array(128 * 256);
    const UDM = new Int32Array(1024);
    const UDC = new Int32Array(1024), UDE = new Int32Array(1024), UDH = new Int32Array(1024);
    const UDKW = new Int32Array(1024), UDKB = new Int32Array(1024);
    const UDA = new Uint32Array(1024), UDB = new Uint32Array(1024);
    Chess.prototype.sgen = function(capOnly, ply) {
        const base = (ply & 127) << 8;
        const B = this.board, us = this.turn, ep = this.ep;
        let n = 0;
        const put = (from, to, p, cap, promo, f) => {
            MPB[base + n++] = from | to << 7 | cap + 8 << 14 | p + 8 << 19 | promo << 24 | f << 27;
        };
        for (let s = 0; s < 128; s++) {
            if (s & 136) continue;
            const p = B[s];
            if (p === 0 || p > 0 !== us > 0) continue;
            const t = p > 0 ? p : -p;
            if (t === PAWN) {
                const dir = us > 0 ? 16 : -16;
                const promoR = us > 0 ? 6 : 1;
                const startR = us > 0 ? 1 : 6;
                const one = s + dir;
                if (!(one & 136) && !B[one]) {
                    if (rankOf(s) === promoR) {
                        put(s, one, p, 0, QUEEN, FLAG_PROMO);
                        if (!capOnly) {
                            put(s, one, p, 0, ROOK, FLAG_PROMO);
                            put(s, one, p, 0, BISHOP, FLAG_PROMO);
                            put(s, one, p, 0, KNIGHT, FLAG_PROMO);
                        }
                    } else if (!capOnly) {
                        put(s, one, p, 0, 0, 0);
                        const two = s + dir + dir;
                        if (rankOf(s) === startR && !B[two]) put(s, two, p, 0, 0, FLAG_BIG);
                    }
                }
                const d1 = dir - 1, d2 = dir + 1;
                const t1 = s + d1;
                if (!(t1 & 136)) {
                    const q = B[t1];
                    if (q !== 0 && q > 0 !== us > 0) {
                        if (rankOf(s) === promoR) {
                            put(s, t1, p, q, QUEEN, FLAG_PROMO | FLAG_CAP);
                            if (!capOnly) {
                                put(s, t1, p, q, ROOK, FLAG_PROMO | FLAG_CAP);
                                put(s, t1, p, q, BISHOP, FLAG_PROMO | FLAG_CAP);
                                put(s, t1, p, q, KNIGHT, FLAG_PROMO | FLAG_CAP);
                            }
                        } else put(s, t1, p, q, 0, FLAG_CAP);
                    } else if (q === 0 && t1 === ep) put(s, t1, p, -us * PAWN, 0, FLAG_CAP | FLAG_EP);
                }
                const t2 = s + d2;
                if (!(t2 & 136)) {
                    const q = B[t2];
                    if (q !== 0 && q > 0 !== us > 0) {
                        if (rankOf(s) === promoR) {
                            put(s, t2, p, q, QUEEN, FLAG_PROMO | FLAG_CAP);
                            if (!capOnly) {
                                put(s, t2, p, q, ROOK, FLAG_PROMO | FLAG_CAP);
                                put(s, t2, p, q, BISHOP, FLAG_PROMO | FLAG_CAP);
                                put(s, t2, p, q, KNIGHT, FLAG_PROMO | FLAG_CAP);
                            }
                        } else put(s, t2, p, q, 0, FLAG_CAP);
                    } else if (q === 0 && t2 === ep) put(s, t2, p, -us * PAWN, 0, FLAG_CAP | FLAG_EP);
                }
            } else if (t === KNIGHT || t === KING) {
                const offs = t === KNIGHT ? N_OFF : K_OFF;
                for (let i = 0; i < 8; i++) {
                    const to = s + offs[i];
                    if (to & 136) continue;
                    const q = B[to];
                    if (q === 0) {
                        if (!capOnly) put(s, to, p, 0, 0, 0);
                    } else if (q > 0 !== us > 0) put(s, to, p, q, 0, FLAG_CAP);
                }
            } else {
                const dirs = t === BISHOP ? B_DIRS : t === ROOK ? R_DIRS : K_OFF;
                for (let i = 0; i < dirs.length; i++) {
                    const d = dirs[i];
                    let to = s + d;
                    while (!(to & 136)) {
                        const q = B[to];
                        if (q === 0) {
                            if (!capOnly) put(s, to, p, 0, 0, 0);
                        } else {
                            if (q > 0 !== us > 0) put(s, to, p, q, 0, FLAG_CAP);
                            break;
                        }
                        to += d;
                    }
                }
            }
        }
        if (!capOnly) {
            if (us > 0) {
                if (this.castling & 1 && !B[5] && !B[6] && !this.attacked(4, -1) && !this.attacked(5, -1) && !this.attacked(6, -1)) put(4, 6, KING, 0, 0, FLAG_CASTLE);
                if (this.castling & 2 && !B[3] && !B[2] && !B[1] && !this.attacked(4, -1) && !this.attacked(3, -1) && !this.attacked(2, -1)) put(4, 2, KING, 0, 0, FLAG_CASTLE);
            } else {
                if (this.castling & 4 && !B[117] && !B[118] && !this.attacked(116, 1) && !this.attacked(117, 1) && !this.attacked(118, 1)) put(116, 118, -KING, 0, 0, FLAG_CASTLE);
                if (this.castling & 8 && !B[115] && !B[114] && !B[113] && !this.attacked(116, 1) && !this.attacked(115, 1) && !this.attacked(114, 1)) put(116, 114, -KING, 0, 0, FLAG_CASTLE);
            }
        }
        return n;
    };
    Chess.prototype.smake = function(mv) {
        const from = mv & 127, to = mv >>> 7 & 127;
        const cap = (mv >>> 14 & 31) - 8, p = (mv >>> 19 & 31) - 8;
        const promo = mv >>> 24 & 7, f = mv >>> 27 & 31;
        const u = this._sun | 0;
        UDM[u] = mv;
        UDC[u] = this.castling;
        UDE[u] = this.ep;
        UDH[u] = this.halfmove;
        UDKW[u] = this.kings[0];
        UDKB[u] = this.kings[1];
        UDA[u] = this.hash;
        UDB[u] = this.hash2;
        this._sun = u + 1;
        const us = this.turn;
        const B = this.board;
        const ZA = ZOB.a, ZB = ZOB.b;
        let h1 = this.hash, h2 = this.hash2;
        let i = pieceIdx(p) * 128 + from;
        h1 = (h1 ^ ZA.piece[i]) >>> 0;
        h2 = (h2 ^ ZB.piece[i]) >>> 0;
        if (this.ep >= 0) {
            h1 = (h1 ^ ZA.ep[this.ep & 7]) >>> 0;
            h2 = (h2 ^ ZB.ep[this.ep & 7]) >>> 0;
        }
        h1 = (h1 ^ ZA.castle[this.castling & 15]) >>> 0;
        h2 = (h2 ^ ZB.castle[this.castling & 15]) >>> 0;
        if (cap) {
            const capSq = f & FLAG_EP ? to + (us > 0 ? -16 : 16) : to;
            const ci = pieceIdx(cap) * 128 + capSq;
            h1 = (h1 ^ ZA.piece[ci]) >>> 0;
            h2 = (h2 ^ ZB.piece[ci]) >>> 0;
        }
        const placed = promo ? us * promo : p;
        const ti = pieceIdx(placed) * 128 + to;
        h1 = (h1 ^ ZA.piece[ti]) >>> 0;
        h2 = (h2 ^ ZB.piece[ti]) >>> 0;
        if (f & FLAG_CASTLE) {
            let rf, rt;
            if (to === 6) {
                rf = 7;
                rt = 5;
            } else if (to === 2) {
                rf = 0;
                rt = 3;
            } else if (to === 118) {
                rf = 119;
                rt = 117;
            } else {
                rf = 112;
                rt = 115;
            }
            const ri = pieceIdx(us * ROOK) * 128;
            h1 = (h1 ^ ZA.piece[ri + rf] ^ ZA.piece[ri + rt]) >>> 0;
            h2 = (h2 ^ ZB.piece[ri + rf] ^ ZB.piece[ri + rt]) >>> 0;
        }
        B[from] = 0;
        B[to] = placed;
        if (f & FLAG_EP) B[to + (us > 0 ? -16 : 16)] = 0;
        if (f & FLAG_CASTLE) {
            switch (to) {
              case 6:
                B[5] = B[7];
                B[7] = 0;
                break;

              case 2:
                B[3] = B[0];
                B[0] = 0;
                break;

              case 118:
                B[117] = B[119];
                B[119] = 0;
                break;

              case 114:
                B[115] = B[112];
                B[112] = 0;
                break;
            }
        }
        if (p === KING) this.kings[0] = to; else if (p === -KING) this.kings[1] = to;
        this.castling &= CASTLE_MASK[from] & CASTLE_MASK[to];
        this.ep = f & FLAG_BIG ? from + (us > 0 ? 16 : -16) : -1;
        this.halfmove = p === PAWN || p === -PAWN || cap ? 0 : this.halfmove + 1;
        this.turn = -us;
        h1 = (h1 ^ ZA.turn) >>> 0;
        h2 = (h2 ^ ZB.turn) >>> 0;
        h1 = (h1 ^ ZA.castle[this.castling & 15]) >>> 0;
        h2 = (h2 ^ ZB.castle[this.castling & 15]) >>> 0;
        if (this.ep >= 0) {
            h1 = (h1 ^ ZA.ep[this.ep & 7]) >>> 0;
            h2 = (h2 ^ ZB.ep[this.ep & 7]) >>> 0;
        }
        this.hash = h1;
        this.hash2 = h2;
    };
    Chess.prototype.sunmake = function() {
        const u = (this._sun | 0) - 1;
        if (u < 0) return;
        this._sun = u;
        const mv = UDM[u];
        this.turn = -this.turn;
        if (mv === -1) {
            this.ep = UDE[u];
            this.hash = UDA[u];
            this.hash2 = UDB[u];
            return;
        }
        const from = mv & 127, to = mv >>> 7 & 127;
        const cap = (mv >>> 14 & 31) - 8, p = (mv >>> 19 & 31) - 8;
        const f = mv >>> 27 & 31;
        const us = this.turn;
        const B = this.board;
        B[from] = p;
        B[to] = 0;
        if (f & FLAG_EP) B[to + (us > 0 ? -16 : 16)] = cap; else if (cap) B[to] = cap;
        if (f & FLAG_CASTLE) {
            switch (to) {
              case 6:
                B[7] = B[5];
                B[5] = 0;
                break;

              case 2:
                B[0] = B[3];
                B[3] = 0;
                break;

              case 118:
                B[119] = B[117];
                B[117] = 0;
                break;

              case 114:
                B[112] = B[115];
                B[115] = 0;
                break;
            }
        }
        this.castling = UDC[u];
        this.ep = UDE[u];
        this.halfmove = UDH[u];
        this.kings[0] = UDKW[u];
        this.kings[1] = UDKB[u];
        this.hash = UDA[u];
        this.hash2 = UDB[u];
    };
    Chess.prototype.snull = function() {
        const u = this._sun | 0;
        UDM[u] = -1;
        UDE[u] = this.ep;
        UDA[u] = this.hash;
        UDB[u] = this.hash2;
        this._sun = u + 1;
        const ZA = ZOB.a, ZB = ZOB.b;
        let h1 = this.hash, h2 = this.hash2;
        if (this.ep >= 0) {
            h1 = (h1 ^ ZA.ep[this.ep & 7]) >>> 0;
            h2 = (h2 ^ ZB.ep[this.ep & 7]) >>> 0;
        }
        h1 = (h1 ^ ZA.turn) >>> 0;
        h2 = (h2 ^ ZB.turn) >>> 0;
        this.ep = -1;
        this.turn = -this.turn;
        this.hash = h1;
        this.hash2 = h2;
    };
    const SEE_SQ = new Int32Array(96), SEE_PC = new Int32Array(96);
    let SEE_D = 0;
    function lva(B, to, side) {
        let best = -1, bv = 1e9;
        const p1 = to - 15, p2 = to - 17;
        if (!(p1 & 136) && B[p1] === PAWN * side) {
            best = p1 << 4 | PAWN;
            bv = VAL[PAWN];
        }
        if (!(p2 & 136) && B[p2] === PAWN * side && VAL[PAWN] < bv) {
            best = p2 << 4 | PAWN;
            bv = VAL[PAWN];
        }
        for (let i = 0; i < 8; i++) {
            const s = to + N_OFF[i];
            if (s & 136) continue;
            if (B[s] === KNIGHT * side && VAL[KNIGHT] < bv) {
                best = s << 4 | KNIGHT;
                bv = VAL[KNIGHT];
            }
        }
        for (let i = 0; i < 8; i++) {
            const s = to + K_OFF[i];
            if (s & 136) continue;
            if (B[s] === KING * side && VAL[KING] < bv) {
                best = s << 4 | KING;
                bv = VAL[KING];
            }
        }
        for (let i = 0; i < 4; i++) {
            const d = B_DIRS[i];
            let s = to + d;
            while (!(s & 136)) {
                const p = B[s];
                if (p) {
                    if ((p === BISHOP * side || p === QUEEN * side) && VAL[p < 0 ? -p : p] < bv) {
                        best = s << 4 | BISHOP;
                        bv = VAL[BISHOP];
                    }
                    break;
                }
                s += d;
            }
        }
        for (let i = 0; i < 4; i++) {
            const d = R_DIRS[i];
            let s = to + d;
            while (!(s & 136)) {
                const p = B[s];
                if (p) {
                    if ((p === ROOK * side || p === QUEEN * side) && VAL[ROOK] < bv) {
                        best = s << 4 | ROOK;
                        bv = VAL[ROOK];
                    }
                    break;
                }
                s += d;
            }
        }
        return best;
    }
    function seeCap(B, to, side) {
        const a = lva(B, to, side);
        if (a < 0) return 0;
        const sq = a >> 4;
        const attP = B[sq], oldTo = B[to];
        B[sq] = 0;
        B[to] = attP;
        SEE_SQ[SEE_D] = sq;
        SEE_PC[SEE_D] = attP;
        SEE_D++;
        SEE_SQ[SEE_D] = to;
        SEE_PC[SEE_D] = oldTo;
        SEE_D++;
        const r = VAL[oldTo < 0 ? -oldTo : oldTo] - seeCap(B, to, -side);
        SEE_D--;
        B[to] = SEE_PC[SEE_D];
        SEE_D--;
        B[SEE_SQ[SEE_D]] = SEE_PC[SEE_D];
        return r;
    }
    function seeMove(ch, mv) {
        const B = ch.board;
        const from = mv & 127, to = mv >>> 7 & 127;
        const f = mv >>> 27 & 31;
        if (f & (FLAG_EP | FLAG_PROMO | FLAG_CASTLE)) return 50;
        const fromP = B[from], victim = B[to];
        if (!victim) return 0;
        B[from] = 0;
        const r = VAL[victim < 0 ? -victim : victim] - seeCap(B, to, -ch.turn);
        B[from] = fromP;
        return r;
    }
    function searchRoot(chess, opts) {
        AGGR = opts.aggr || 1;
        const deadline = Date.now() + (opts.timeCap || 1e3);
        const MAXD = Math.max(1, opts.maxDepth || 3);
        const prevKeys = opts.prevKeys || [];
        const useAlpha = !opts.randMargin;
        const ABORT = {
            abort: true
        };
        const killers = new Int32Array(128);
        const k2 = new Int32Array(128);
        const hist = new Int32Array(128 * 128);
        TT_GEN++;
        if (TT_GEN > 120) {
            TT_GEN = 1;
            TTg.fill(0);
        }
        let nodes = 0;
        chess._sun = 0;
        function ttStore(key, d, sc, fl, from, to, ply) {
            let s = sc;
            if (s > MATE - 1e3) s += ply; else if (s < -(MATE - 1e3)) s -= ply;
            const idx = key & TT_MASK;
            if (TTg[idx] !== TT_GEN || TTdep[idx] <= d) {
                TTk1[idx] = key;
                TTk2[idx] = chess.hash2;
                TTsc[idx] = s;
                TTdep[idx] = d;
                TTfl[idx] = fl;
                TTmf[idx] = from;
                TTmt[idx] = to;
                TTg[idx] = TT_GEN;
            }
        }
        function q(alpha, beta, ply) {
            nodes++;
            if ((nodes & 2047) === 0 && Date.now() > deadline) throw ABORT;
            const key = chess.hash, idx = key & TT_MASK;
            if (TTk1[idx] === key && TTk2[idx] === chess.hash2 && TTdep[idx] >= 0) {
                let qs = TTsc[idx];
                if (qs > MATE - 1e3) qs -= ply; else if (qs < -(MATE - 1e3)) qs += ply;
                const qfl = TTfl[idx];
                if (qfl === 0) return qs;
                if (qfl === 1 && qs >= beta) return qs;
                if (qfl === 2 && qs <= alpha) return qs;
            }
            const a0 = alpha;
            const stand = evaluate(chess);
            if (stand >= beta) { ttStore(key, 0, stand, 1, 0, 0, ply); return beta; }
            if (stand > alpha) alpha = stand;
            const base = (ply & 127) << 8;
            const n = chess.sgen(true, ply);
            for (let i = 0; i < n; i++) {
                const mv = MPB[base + i];
                const cap = (mv >>> 14 & 31) - 8;
                const p = (mv >>> 19 & 31) - 8;
                MSB[base + i] = 1e6 + (cap ? VAL[cap < 0 ? -cap : cap] * 16 - VAL[p < 0 ? -p : p] : 0) + (mv >>> 24 & 7 ? 800 : 0);
            }
            for (let i = 0; i < n; i++) {
                let bi = i, bs = MSB[base + i];
                for (let j = i + 1; j < n; j++) {
                    const s = MSB[base + j];
                    if (s > bs) {
                        bs = s;
                        bi = j;
                    }
                }
                if (bi !== i) {
                    const tm = MPB[base + i];
                    MPB[base + i] = MPB[base + bi];
                    MPB[base + bi] = tm;
                    const ts = MSB[base + i];
                    MSB[base + i] = MSB[base + bi];
                    MSB[base + bi] = ts;
                }
                const mv = MPB[base + i];
                const cap = (mv >>> 14 & 31) - 8;
                if (cap && stand + VAL[cap < 0 ? -cap : cap] + 200 <= alpha) continue;
                if (cap && !(mv >>> 24 & 7) && seeMove(chess, mv) < 0) continue;
                chess.smake(mv);
                if (chess.inCheck(-chess.turn)) {
                    chess.sunmake();
                    continue;
                }
                const sc = -q(-beta, -alpha, ply + 1);
                chess.sunmake();
                if (sc >= beta) { ttStore(key, 0, sc, 1, mv & 127, mv >>> 7 & 127, ply); return beta; }
                if (sc > alpha) alpha = sc;
            }
            ttStore(key, 0, alpha, alpha > a0 ? 0 : 2, 0, 0, ply);
            return alpha;
        }
        function neg(d, alpha, beta, ply, allowNull) {
            nodes++;
            if ((nodes & 2047) === 0 && Date.now() > deadline) throw ABORT;
            if (chess.halfmove >= 100) return 0;
            const inChk = chess.inCheck(chess.turn);
            if (inChk && ply < 48) d++;
            if (d <= 0) return q(alpha, beta, ply);
            const key = chess.hash;
            const idx = key & TT_MASK;
            let ttF = -1, ttT = -1;
            if (TTk1[idx] === key && TTk2[idx] === chess.hash2) {
                ttF = TTmf[idx];
                ttT = TTmt[idx];
                if (TTdep[idx] >= d) {
                    let s = TTsc[idx];
                    if (s > MATE - 1e3) s -= ply; else if (s < -(MATE - 1e3)) s += ply;
                    const fl = TTfl[idx];
                    if (fl === 0) return s;
                    if (fl === 1 && s >= beta) return s;
                    if (fl === 2 && s <= alpha) return s;
                }
            }
            if (allowNull && !inChk && d >= 3 && Math.abs(beta) < MATE - 1e3 && chess.halfmove < 90 && hasNonPawn(chess)) {
                const R = d >= 7 ? 4 : 3;
                chess.snull();
                const nsc = -neg(d - R, -beta, -beta + 1, ply + 1, false);
                chess.sunmake();
                if (nsc >= beta) return beta;
            }
            const base = (ply & 127) << 8;
            const n = chess.sgen(false, ply);
            for (let i = 0; i < n; i++) {
                const mv = MPB[base + i];
                const from = mv & 127, to = mv >>> 7 & 127;
                const cap = (mv >>> 14 & 31) - 8, p = (mv >>> 19 & 31) - 8;
                let s;
                if (from === ttF && to === ttT) s = 3e6; else if (cap) s = 1e6 + VAL[cap < 0 ? -cap : cap] * 16 - VAL[p < 0 ? -p : p]; else if (killers[ply] === mv) s = 8e5; else if (k2[ply] === mv) s = 7e5; else s = 1e3 + hist[from * 128 + to];
                if (mv >>> 24 & 7) s += 900;
                MSB[base + i] = s;
            }
            const isPV = beta - alpha > 1;
            const lmpLim = !isPV && !inChk && d <= 6 ? 3 + d * d : 1e9;
            const standF = d === 1 && !inChk ? evaluate(chess) : 0;
            let legal = 0, quiet = 0, bestSc = -Infinity, bestMv = 0;
            const a0 = alpha;
            for (let i = 0; i < n; i++) {
                let bi = i, bs = MSB[base + i];
                for (let j = i + 1; j < n; j++) {
                    const s = MSB[base + j];
                    if (s > bs) {
                        bs = s;
                        bi = j;
                    }
                }
                if (bi !== i) {
                    const tm = MPB[base + i];
                    MPB[base + i] = MPB[base + bi];
                    MPB[base + bi] = tm;
                    const ts = MSB[base + i];
                    MSB[base + i] = MSB[base + bi];
                    MSB[base + bi] = ts;
                }
                const mv = MPB[base + i];
                const cap = (mv >>> 14 & 31) - 8, p = (mv >>> 19 & 31) - 8;
                const promo = mv >>> 24 & 7;
                const isQuiet = !cap && !promo;
                chess.smake(mv);
                if (chess.inCheck(-chess.turn)) {
                    chess.sunmake();
                    continue;
                }
                legal++;
                if (d === 1 && legal > 1 && !inChk && isQuiet && standF + 140 <= alpha && hasNonPawn(chess)) {
                    chess.sunmake();
                    continue;
                }
                if (isQuiet) quiet++;
                if (quiet > lmpLim) {
                    chess.sunmake();
                    continue;
                }
                let sc;
                if (legal === 1 || alpha === -Infinity) {
                    sc = -neg(d - 1, -beta, -alpha, ply + 1, true);
                } else {
                    let red = 0;
                    if (d >= 3 && legal > 3 && !inChk && isQuiet && !chess.inCheck(chess.turn)) {
                        red = 1;
                        if (legal > 12 && d >= 5) red = 2;
                    }
                    sc = -neg(d - 1 - red, -alpha - 1, -alpha, ply + 1, true);
                    if (sc > alpha && (red > 0 || sc < beta)) {
                        sc = -neg(d - 1, -beta, -alpha, ply + 1, true);
                    }
                }
                chess.sunmake();
                if (sc > bestSc) {
                    bestSc = sc;
                    bestMv = mv;
                    if (sc > alpha) {
                        alpha = sc;
                        if (alpha >= beta) {
                            if (isQuiet) {
                                if (killers[ply] !== mv) {
                                    k2[ply] = killers[ply];
                                    killers[ply] = mv;
                                }
                                hist[(mv & 127) * 128 + (mv >>> 7 & 127)] += d * d;
                            }
                            ttStore(key, d, bestSc, 1, mv & 127, mv >>> 7 & 127, ply);
                            return bestSc;
                        }
                    }
                }
            }
            if (!legal) return chess.inCheck(chess.turn) ? -MATE + ply : 0;
            if (bestMv === 0) return evaluate(chess);
            ttStore(key, d, bestSc, bestSc > a0 ? 0 : 2, bestMv & 127, bestMv >>> 7 & 127, ply);
            return bestSc;
        }
        let rootMoves = chess.moves();
        let scored = null, best = null, bestScore = 0, depthDone = 0;
        try {
            for (let d = 1; d <= MAXD; d++) {
                for (let attempt = 0; attempt < 2; attempt++) {
                    const asp = attempt === 0 && useAlpha && d >= 4 && bestScore !== 0 && Math.abs(bestScore) < MATE - 1e3 ? 60 : 0;
                    const lo = asp ? bestScore - asp : -Infinity;
                    const hi = asp ? bestScore + asp : Infinity;
                    let a = lo;
                    const cur = [];
                    for (let i = 0; i < rootMoves.length; i++) {
                        const m = rootMoves[i];
                        chess.makeMove(m);
                        let sc;
                        if (prevKeys.length && prevKeys.indexOf(chess.key()) >= 0) {
                            sc = 0;
                        } else if (useAlpha) {
                            sc = -neg(d - 1, -hi, -a, 1, true);
                        } else {
                            sc = -neg(d - 1, -Infinity, Infinity, 1, true);
                        }
                        chess.unmake();
                        cur.push({
                            m: m,
                            sc: sc
                        });
                        if (sc > a) a = sc;
                    }
                    if (asp && (cur[0].sc <= lo || cur[0].sc >= hi)) continue;
                    cur.sort((x, y) => y.sc - x.sc);
                    scored = cur;
                    best = cur[0].m;
                    bestScore = cur[0].sc;
                    depthDone = d;
                    rootMoves = cur.map(x => x.m);
                    break;
                }
                if (bestScore > MATE - 1e3) break;
            }
        } catch (e) {
            if (e !== ABORT) throw e;
        }
        chess._sun = 0;
        return {
            move: best || rootMoves[0],
            score: bestScore,
            depth: depthDone,
            nodes: nodes,
            scored: scored
        };
    }
    const BOOK_LINES = [ [ "Khai cuộc Italy", "e2e4 e7e5 g1f3 b8c6 f1c4 g8f6 d2d3 f8c5 c2c3 d7d6 e1g1 e8g8" ], [ "Italy — Cổ điển", "e2e4 e7e5 g1f3 b8c6 f1c4 f8c5 c2c3 g8f6 d2d4 e5d4 c3d4 c5b4" ], [ "Gambit Evans", "e2e4 e7e5 g1f3 b8c6 f1c4 f8c5 b2b4 c5b4 c2c3 b4a5 d2d4 e5d4 e1g1" ], [ "Hai Mã Phòng Thủ", "e2e4 e7e5 g1f3 b8c6 f1c4 g8f6 f3g5 d7d5 e4d5 c6a5 c4b5 c7c6 d5c6 b7c6 b5e2" ], [ "Ruy López — Morphy", "e2e4 e7e5 g1f3 b8c6 f1b5 a7a6 b5a4 g8f6 e1g1 f8e7 f1e1 b7b5 a4b3 d7d6 c2c3 e8g8 h2h3" ], [ "Ruy López — Berlin", "e2e4 e7e5 g1f3 b8c6 f1b5 g8f6 e1g1 f6e4 d2d4 e4d6 b5c6 d7c6 d4e5 d6f5 d1d8 e8d8" ], [ "Scotch", "e2e4 e7e5 g1f3 b8c6 d2d4 e5d4 f3d4 g8f6 d4c6 b7c6 e4e5 d8e7 d1e2 f6d5 c2c4 c8a6" ], [ "Vienna", "e2e4 e7e5 b1c3 g8f6 f2f4 d7d5 f4e5 f6e4 g1f3" ], [ "Vienna — Cổ điển", "e2e4 e7e5 b1c3 b8c6 g1f3 g8f6 f1c4 f8c5 d2d3 d7d6 e1g1 e8g8" ], [ "Gambit Vua", "e2e4 e7e5 f2f4 e5f4 g1f3 g7g5 f1c4 g5g4 e1g1 g4f3 d1f3" ], [ "Petrov", "e2e4 e7e5 g1f3 g8f6 f3e5 d7d6 e5f3 f6e4 d1e2 d8e7 d2d4 e4f6" ], [ "Philidor", "e2e4 e7e5 g1f3 d7d6 d2d4 b8d7 b1c3 g8f6 f1b5 f8e7 e1g1 e8g8" ], [ "Bishop’s Opening", "e2e4 e7e5 f1c4 f8c5 d2d3 g8f6 g1f3 d7d6 c2c3 e8g8" ], [ "Sicilian — Najdorf", "e2e4 c7c5 g1f3 d7d6 d2d4 c5d4 f3d4 g8f6 b1c3 a7a6 f1e2 e7e5 d4b3 f8e7 e1g1 e8g8" ], [ "Sicilian — Rồng", "e2e4 c7c5 g1f3 d7d6 d2d4 c5d4 f3d4 g8f6 b1c3 g7g6 c1e3 f8g7 f2f3 e8g8 d1d2 b8c6 e1c1" ], [ "Sicilian — Rauzer", "e2e4 c7c5 g1f3 d7d6 d2d4 c5d4 f3d4 g8f6 b1c3 b8c6 c1g5 e7e6 d1d2 a7a6 e1c1" ], [ "Sicilian — Sveshnikov", "e2e4 c7c5 g1f3 b8c6 d2d4 c5d4 f3d4 g8f6 b1c3 e7e5 d4b5 d7d6" ], [ "Sicilian — Alapin", "e2e4 c7c5 c2c3 g8f6 e4e5 f6d5 d2d4 c5d4 g1f3 b8c6 c3d4 d7d6 f1c4 d5b6 c4b3" ], [ "Sicilian — Rossolimo", "e2e4 c7c5 g1f3 b8c6 f1b5 g7g6 e1g1 f8g7 f1e1 g8f6 c2c3" ], [ "Sicilian — Đóng", "e2e4 c7c5 b1c3 b8c6 g2g3 g7g6 f1g2 f8g7 d2d3 d7d6 g1e2 g8f6 e1g1 e8g8" ], [ "Pháp — Winawer", "e2e4 e7e6 d2d4 d7d5 b1c3 f8b4 e4e5 c7c5 a2a3 b4c3 b2c3 g8e7 d1g4" ], [ "Pháp — Cổ điển", "e2e4 e7e6 d2d4 d7d5 b1c3 g8f6 c1g5 f8e7 e4e5 f6d7 g5e7 d8e7 g1f3 e8g8 f1d3" ], [ "Pháp — Tarrasch", "e2e4 e7e6 d2d4 d7d5 b1d2 c7c5 e4d5 e6d5 g1f3 b8c6 f1b5 f8d6 d4c5 d6c5" ], [ "Pháp — Tiến lên", "e2e4 e7e6 d2d4 d7d5 e4e5 c7c5 c2c3 b8c6 g1f3 d8b6 a2a3 c5c4" ], [ "Pháp — Rubinstein", "e2e4 e7e6 d2d4 d7d5 b1c3 d5e4 c3e4 g8f6 e4f6 d8f6" ], [ "Caro-Kann — Cổ điển", "e2e4 c7c6 d2d4 d7d5 b1c3 d5e4 c3e4 c8f5 e4g3 f5g6 h2h4 h7h6 g1f3 b8d7" ], [ "Caro-Kann — Tiến lên", "e2e4 c7c6 d2d4 d7d5 e4e5 c8f5 g1f3 e7e6 f1e2 c6c5 c1e3 c5d4 f3d4" ], [ "Caro-Kann — Panov", "e2e4 c7c6 d2d4 d7d5 e4d5 c6d5 c2c4 g8f6 b1c3 e7e6 g1f3 f8e7 c1g5 e8g8" ], [ "Scandinavia", "e2e4 d7d5 e4d5 d8d5 b1c3 d5a5 d2d4 g8f6 g1f3 c7c6 f1c4 c8f5" ], [ "Pirc", "e2e4 d7d6 d2d4 g8f6 b1c3 g7g6 g1f3 f8g7 f1e2 e8g8 e1g1 b8d7" ], [ "Hiện Đại", "e2e4 g7g6 d2d4 f8g7 b1c3 d7d6 f2f4 g8f6 g1f3 e8g8" ], [ "Alekhine", "e2e4 g8f6 e4e5 f6d5 d2d4 d7d6 g1f3 b8c6 f1c4 d5b6 c4b3" ], [ "Hà Lan", "d2d4 f7f5 g1f3 g8f6 g2g3 e7e6 f1g2 f8e7 e1g1 e8g8 c2c4 d7d5 b1c3 c7c6" ], [ "QGD — Chính thống", "d2d4 d7d5 c2c4 e7e6 b1c3 g8f6 c1g5 f8e7 e2e3 e8g8 g1f3 b8d7 f1d3 d5c4 d3c4" ], [ "QGD — Tartakower", "d2d4 d7d5 c2c4 e7e6 g1f3 g8f6 b1c3 f8e7 c1g5 e8g8 e2e3 b7b6 d1c2 c8b7" ], [ "Gambit Hậu — Chấp nhận", "d2d4 d7d5 c2c4 d5c4 g1f3 g8f6 e2e3 e7e6 f1c4 c7c5 e1g1 a7a6" ], [ "Slav", "d2d4 d7d5 c2c4 c7c6 g1f3 g8f6 b1c3 d5c4 a2a4 c8f5 e2e3 e7e6 f1c4 f8b4 e1g1 e8g8" ], [ "Semi-Slav — Meran", "d2d4 d7d5 c2c4 c7c6 g1f3 g8f6 b1c3 e7e6 e2e3 b8d7 f1d3 d5c4 d3c4 e6e5" ], [ "Ấn Độ Vua", "d2d4 g8f6 c2c4 g7g6 b1c3 f8g7 e2e4 d7d6 g1f3 e8g8 f1e2 e7e5 e1g1 b8c6 d4d5 c6e7" ], [ "Nimzo-Ấn — Rubinstein", "d2d4 g8f6 c2c4 e7e6 b1c3 f8b4 e2e3 e8g8 f1d3 d7d5 g1f3 c7c5 e1g1 b8c6" ], [ "Grünfeld — Trao đổi", "d2d4 g8f6 c2c4 g7g6 b1c3 d7d5 c4d5 f6d5 e2e4 d5c3 b2c3 f8g7 f1c4 c7c5 g1e2 b8c6" ], [ "Nữ Hoàng Ấn Độ", "d2d4 g8f6 c2c4 e7e6 g1f3 b7b6 g2g3 c8b7 f1g2 f8e7 e1g1 e8g8 b1c3" ], [ "Catalan", "d2d4 g8f6 c2c4 e7e6 g2g3 d7d5 f1g2 f8e7 g1f3 e8g8 e1g1 d5c4 d1c2 a7a6 c2c4" ], [ "Anh — Đối xứng", "c2c4 c7c5 g1f3 g8f6 b1c3 d7d5 c4d5 f6d5 g2g3 b8c6 f1g2 g7g6 e1g1 f8g7" ], [ "Anh — Sicilian ngược", "c2c4 e7e5 b1c3 g8f6 g1f3 b8c6 g2g3 d7d5 c4d5 f6d5 f1g2 d5b6 e1g1 f8e7" ], [ "Réti", "g1f3 d7d5 c2c4 e7e6 g2g3 g8f6 f1g2 f8e7 e1g1 e8g8 b2b3 c7c5 c1b2 b8c6" ], [ "Réti — Nf6", "g1f3 g8f6 c2c4 g7g6 b1c3 f8g7 d2d4 d7d6" ], [ "London", "d2d4 d7d5 g1f3 g8f6 c1f4 e7e6 e2e3 f8d6 f4d6 d8d6 c2c4 c7c6 b1c3 e8g8" ], [ "Jobava-Rapport", "d2d4 g8f6 b1c3 d7d5 c1f4 c7c5" ], [ "Budapest", "d2d4 g8f6 c2c4 e7e5 d4e5 f6g4 g1f3 b8c6 c1f4 f8b4" ], [ "Benko Gambit", "d2d4 g8f6 c2c4 c7c5 d4d5 b7b5 c4b5 a7a6 b5a6 c8a6 g1f3 d7d6 e2e4" ], [ "Benoni Hiện Đại", "d2d4 g8f6 c2c4 c7c5 d4d5 e7e6 b1c3 e6d5 c4d5 d7d6 e2e4 g7g6 g1f3 f8g7 f1e2 e8g8 e1g1" ], [ "Bốn Mã", "e2e4 e7e5 g1f3 b8c6 b1c3 g8f6 f1b5 f8b4 e1g1 e8g8 d2d3 d7d6" ], [ "KIA", "g1f3 d7d5 g2g3 g8f6 f1g2 c7c6 e1g1 e7e6 d2d3 f8e7 b2b3 e8g8" ], [ "Colle", "d2d4 d7d5 g1f3 g8f6 e2e3 c7c5 f1d3 b8c6 c2c3 e7e6 b1d2 f8d6 e1g1 e8g8" ], [ "Bird", "f2f4 d7d5 g1f3 g8f6 e2e3 e7e6 f1d3 f8e7 e1g1 e8g8 b2b3 c7c5" ], [ "Nimzo qua c4", "c2c4 g8f6 b1c3 e7e6 d2d4 f8b4 e2e3 e8g8 f1d3 d7d5 g1f3 c7c5" ] ];
    const BOOK = function() {
        const root = {
            ch: Object.create(null),
            n: 0,
            name: null
        };
        for (const line of BOOK_LINES) {
            let node = root;
            node.n++;
            let ply = 0;
            for (const u of line[1].split(" ")) {
                if (!node.ch[u]) node.ch[u] = {
                    ch: Object.create(null),
                    n: 0,
                    name: null,
                    family: null
                };
                node = node.ch[u];
                node.n++;
                ply++;
                if (ply >= 2) node.family = line[0].split(" — ")[0];
                if (ply >= 6) node.name = line[0];
            }
            node.name = line[0];
        }
        return root;
    }();
    function uciOfM(m) {
        return sqName(m.from) + sqName(m.to) + (m.promo ? "nbrq"[m.promo - 2] : "");
    }
    function historyUci(chess) {
        const out = [];
        for (let i = 0; i < chess.undoStack.length; i++) out.push(uciOfM(chess.undoStack[i].m));
        return out;
    }
    function bookLookup(chess) {
        let node = BOOK, deepName = null;
        const hist = historyUci(chess);
        for (let i = 0; i < hist.length; i++) {
            const nx = node.ch[hist[i]];
            if (!nx) return null;
            node = nx;
            if (node.name) deepName = node.name;
        }
        const keys = Object.keys(node.ch);
        if (!keys.length) return null;
        let total = 0;
        for (let i = 0; i < keys.length; i++) total += node.ch[keys[i]].n;
        let r = Math.random() * total, pick = keys[0];
        for (let i = 0; i < keys.length; i++) {
            r -= node.ch[keys[i]].n;
            if (r <= 0) {
                pick = keys[i];
                break;
            }
        }
        return {
            from: nameSq(pick.slice(0, 2)),
            to: nameSq(pick.slice(2, 4)),
            promo: pick.length > 4 ? {
                n: 2,
                b: 3,
                r: 4,
                q: 5
            }[pick[4]] : 0,
            name: node.ch[pick].name || node.ch[pick].family || deepName || "Sách khai cuộc"
        };
    }
    function bookProbe(chess) {
        let node = BOOK, matched = 0, deepName = null;
        const hist = historyUci(chess);
        for (let i = 0; i < hist.length; i++) {
            const nx = node.ch[hist[i]];
            if (!nx) break;
            node = nx;
            matched++;
            if (matched >= 4) deepName = node.name || node.family || deepName; else if (matched >= 2) deepName = node.family || deepName;
        }
        return deepName;
    }
    function bestMove(chess, opts) {
        opts = opts || {};
        const legal = chess.moves();
        if (!legal.length) return null;
        if (opts.book !== false && chess.bookOk) {
            const bu = bookLookup(chess);
            if (bu) {
                const m = legal.find(x => x.from === bu.from && x.to === bu.to && (x.promo || 0) === (bu.promo || 0));
                if (m) return {
                    move: m,
                    score: 0,
                    depth: 0,
                    nodes: 0,
                    book: true,
                    opening: bu.name
                };
            }
        }
        AGGR = 1;
        const c = chess.clone();
        c.trackKeys = false;
        const res = searchRoot(c, opts);
        let move = res.move;
        if (opts.blunder && legal.length > 1 && Math.random() < opts.blunder) {
            move = legal[Math.random() * legal.length | 0];
        } else if (opts.randMargin && res.scored && res.scored.length > 1) {
            const top = res.scored[0].sc;
            const cands = res.scored.filter(x => top - x.sc <= opts.randMargin);
            if (cands.length > 1) move = cands[Math.random() * cands.length | 0].m;
        }
        let mate = null;
        if (res.score > MATE - 1e3) mate = Math.ceil((MATE - res.score) / 2); else if (res.score < -(MATE - 1e3)) mate = -Math.ceil((MATE + res.score) / 2);
        return {
            move: move,
            score: res.score,
            depth: res.depth,
            nodes: res.nodes,
            mate: mate,
            scored: res.scored
        };
    }
    return {
        Chess: Chess,
        START_FEN: START_FEN,
        bestMove: bestMove,
        evaluate: evaluate,
        bookLookup: bookLookup,
        bookProbe: bookProbe,
        uciOf: uciOfM,
        historyUci: historyUci,
        BOOK_LINES: BOOK_LINES,
        FLAG: {
            CAP: FLAG_CAP,
            BIG: FLAG_BIG,
            EP: FLAG_EP,
            PROMO: FLAG_PROMO,
            CASTLE: FLAG_CASTLE
        },
        FILES: FILES,
        sqName: sqName,
        nameSq: nameSq,
        valOf: t => VAL[t],
        MATE: MATE,
        PAWN: PAWN,
        KNIGHT: KNIGHT,
        BISHOP: BISHOP,
        ROOK: ROOK,
        QUEEN: QUEEN,
        KING: KING
    };
});
(function() {
    "use strict";
    function bootWarn(msg, col) {
        try {
            var bx = document.createElement("div");
            bx.id = "covnBootWarn";
            bx.setAttribute("style", "position:fixed;top:8px;left:8px;z-index:2147483600;max-width:min(330px,calc(100vw - 16px));background:rgba(24,22,19,.97);border:1px solid " + (col || "#d9a521") + ";border-left:4px solid " + (col || "#d9a521") + ";border-radius:10px;padding:10px 12px;color:#f2efe9;font:12.5px/1.5 system-ui,Segoe UI,Arial,sans-serif;box-shadow:0 8px 26px rgba(0,0,0,.6)");
            bx.textContent = msg;
            var x = document.createElement("button");
            x.textContent = "Đã hiểu";
            x.setAttribute("style", "margin-top:8px;background:#3d444e;color:#f2efe9;border:0;border-radius:7px;padding:6px 14px;font:inherit;cursor:pointer");
            x.addEventListener("click", function() { bx.remove(); });
            bx.appendChild(x);
            (document.body || document.documentElement).appendChild(bx);
        } catch (e) {}
    }
    window.__gloryVer = "9.3";
    window.__bootWarn = bootWarn;
    if (window.__covnAuto) {
        if (document.getElementById("covnAp")) {
            bootWarn("GLORY BOT: đã có một bản khác đang chạy trên trang này (có thể là bản cũ). Vào Tampermonkey — Dashboard — TẮT hoặc XÓA bản cũ, rồi tải lại trang. Nếu panel chỉ bị ẩn: bấm 3 lần vào trang trong 1 giây.", "#d9a521");
            return;
        }
        try {
            if (typeof window.__covnCleanup === "function") window.__covnCleanup();
        } catch (e) {}
    }
    window.__covnAuto = true;
    var C = window.ChessCore;
    if (!C) {
        bootWarn("GLORY BOT: engine chưa nạp (file bị cắt?). Cài lại từ trang cài đặt — không dán tay.", "#e05656");
        return;
    }
    window.addEventListener("error", function(ev) {
        try {
            if (window.__covnErrShown) return;
            window.__covnErrShown = true;
            bootWarn("GLORY BOT lỗi runtime: " + String(ev && ev.message || ev).slice(0, 120) + " — bấm Báo lỗi trong panel để copy chi tiết.", "#e05656");
        } catch (e) {}
    });
    var IC = {
        crown: '<path d="m3 8 4 4 5-7 5 7 4-4-2 10H5z"/><path d="M5.5 21h13"/>',
        bot: '<rect x="5" y="8" width="14" height="11" rx="3"/><path d="M12 8V5"/><circle cx="12" cy="3.6" r="1.4"/><path d="M9.5 16h5"/>',
        play: '<path d="m7 4 12 8-12 8z"/>',
        clock: '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3.2 1.9"/>',
        hourglass: '<path d="M6 3h12"/><path d="M6 21h12"/><path d="M7 3c0 5 5 5.5 5 9s-5 4-5 9"/><path d="M17 3c0 5-5 5.5-5 9s5 4 5 9"/>',
        pause: '<path d="M9 5v14"/><path d="M15 5v14"/>',
        shield: '<path d="M12 3 5 6v5c0 4.5 3 7.8 7 10 4-2.2 7-5.5 7-10V6z"/>',
        alert: '<path d="M12 3 2.5 20h19z"/><path d="M12 9.5v4.5"/>',
        check: '<path d="m5 13 4 4L19 7"/>',
        clipboard: '<rect x="8" y="2.5" width="8" height="4" rx="1.2"/><path d="M16 4h2a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2h2"/><path d="M9 12h6"/><path d="M9 16h4"/>',
        book: '<path d="M2 4h6a4 4 0 0 1 4 4v13a3 3 0 0 0-3-3H2z"/><path d="M22 4h-6a4 4 0 0 0-4 4v13a3 3 0 0 1 3-3h7z"/>',
        bulb: '<path d="M9.5 18h5"/><path d="M10 21.5h4"/><path d="M12 2a7 7 0 0 0-4.1 12.7c.9.7 1.1 1.5 1.1 2.3h6c0-.8.2-1.6 1.1-2.3A7 7 0 0 0 12 2z"/>',
        flame: '<path d="M12 2s5.5 4.6 5.5 9.6a5.5 5.5 0 0 1-11 0c0-2 .9-3.6 2-5.1.4 1.5 1.4 2.3 2.3 2.3-.6-2.2-.2-4.7 1.2-6.8z"/>',
        info: '<circle cx="12" cy="12" r="9"/><path d="M12 11v5"/><path d="M12 8h.01"/>',
        palette: '<path d="M12 3a9 9 0 1 0 0 18c1.5 0 2-.9 2-2s-.7-2-2-2a2 2 0 0 1 0-4h5.5A3.5 3.5 0 0 0 21 9.3C20.4 5.7 16.6 3 12 3z"/><path d="M7.5 10.5h.01"/>',
        swords: '<path d="M4 4h3l13 13-3 3L4 7z"/><path d="M20 4h-3l-4.5 4.5"/><path d="m14 17 3 3"/><path d="m17 14 3 3"/>',
        eye: '<path d="M2 12s3.5-7 10-7 10 7 10 7-3.5 7-10 7-10-7-10-7z"/><circle cx="12" cy="12" r="3"/>',
        minus: '<path d="M5 12h14"/>',
        square: '<rect x="5" y="5" width="14" height="14" rx="2"/>',
        x: '<path d="m6 6 12 12"/><path d="m18 6-12 12"/>'
    };
    function ic(n, s) {
        return '<svg viewBox="0 0 24 24" style="width:' + (s || 14) + "px;height:" + (s || 14) + 'px;fill:none;stroke:currentColor;stroke-width:2;stroke-linecap:round;stroke-linejoin:round;vertical-align:-2.5px" aria-hidden="true">' + IC[n] + "</svg>";
    }
    var CFG_KEY = "covnApCfg";
    var cfg = {
        level: 9,
        delayIdx: 2,
        auto: true,
        myColor: null,
        x: null,
        y: null,
        human: false,
        evalOn: false,
        tal: false,
        engine: "sf",
        nnueSize: "big",
        pz: false,
        pzB: false,
        hact: false,
        hactMode: "default"
    };
    cfg.level = 9;
    try {
        var sv = localStorage.getItem(CFG_KEY);
        if (sv) {
            var o = JSON.parse(sv);
            for (var k in cfg) if (o[k] !== undefined) cfg[k] = o[k];
        }
    } catch (e) {}
    function saveCfg() {
        try {
            localStorage.setItem(CFG_KEY, JSON.stringify(cfg));
        } catch (e) {}
    }
    window.__autoOn = cfg.auto;
    window.__botLevel = cfg.level;
    window.__myColor = cfg.myColor;
    window.__moveNow = function() {
        return moveNow();
    };
    window.__dbg = function() {
        copyText(getDebug());
    };
    window.__dbgFull = function() {
        return getDebug();
    };
    var LV = [ {
        depth: 2,
        cap: 300,
        margin: 120,
        blunder: 0
    }, {
        depth: 2,
        cap: 450,
        margin: 60,
        blunder: 0
    }, {
        depth: 3,
        cap: 700,
        margin: 30,
        blunder: 0
    }, {
        depth: 4,
        cap: 1e3,
        margin: 10,
        blunder: 0
    }, {
        depth: 5,
        cap: 1400,
        margin: 0,
        blunder: 0
    }, {
        depth: 6,
        cap: 1800,
        margin: 0,
        blunder: 0
    }, {
        depth: 7,
        cap: 2300,
        margin: 0,
        blunder: 0
    }, {
        depth: 10,
        cap: 3300,
        margin: 0,
        blunder: 0
    }, {
        depth: 14,
        cap: 4500,
        margin: 0,
        blunder: 0
    } ];
    var DELAYS = [ {
        label: "0s (tức thì)",
        min: 0,
        max: 0
    }, {
        label: "2-4s",
        min: 2e3,
        max: 4e3
    }, {
        label: "3-5s",
        min: 3e3,
        max: 5e3
    }, {
        label: "5-7s",
        min: 5e3,
        max: 7e3
    } ];
    var delayIdx = cfg.delayIdx;
    window.__delayIdx = delayIdx;
    window.__humanOn = !!cfg.human;
    window.__evalOn = !!cfg.evalOn;
    window.__pzSolve = !!cfg.pz;
    window.__pzB = !!cfg.pzB;
    window.__hact = !!cfg.hact;
    window.__hactMode = cfg.hactMode || "default";
    window.__talOn = !!cfg.tal;
    var NNUE_CDNS = ["https://unpkg.com/stockfish@19.0.1/bin/", "https://cdn.jsdelivr.net/npm/stockfish@19.0.1/bin/"];
    var NNUE_FILES = {
        lite: { js: "stockfish-19-lite-single.js", wasm: "stockfish-19-lite-single.wasm" },
        big: { js: "stockfish-19-single.js", wasm: "stockfish-19-single.wasm" }
    };
    var NNUE_ST = { state: "off", size: null, w: null, lines: [], qTail: Promise.resolve(), bootP: null, id: "", err: "" };
    window.__engineMode = cfg.engine || "js";
    window.__nnueSize = cfg.nnueSize || "lite";
    var NNUE_IDB = null;
    function nnStatus(msg, color) {
        try {
            var el = document.getElementById("apNnStat");
            if (el) {
                el.textContent = msg;
                el.style.color = color || "#8a8177";
            }
        } catch (e) {}
    }
    function nnIdb() {
        if (NNUE_IDB !== null) return Promise.resolve(NNUE_IDB);
        if (typeof indexedDB === "undefined") { NNUE_IDB = false; return Promise.resolve(false); }
        return new Promise(function(res) {
            var rq = indexedDB.open("gloryNNUE", 1);
            rq.onupgradeneeded = function() { if (!rq.result.objectStoreNames.contains("kv")) rq.result.createObjectStore("kv"); };
            rq.onsuccess = function() { NNUE_IDB = rq.result; res(rq.result); };
            rq.onerror = function() { NNUE_IDB = false; res(false); };
        });
    }
    function nnIdbGet(name) {
        return nnIdb().then(function(db) {
            if (!db) return null;
            return new Promise(function(res) {
                try {
                    var rq = db.transaction(["kv"], "readonly").objectStore("kv").get(name);
                    rq.onsuccess = function() { res(rq.result || null); };
                    rq.onerror = function() { res(null); };
                } catch (e) { res(null); }
            });
        });
    }
    function nnCachePut(name, body) {
        try {
            if (typeof caches !== "undefined") caches.open("glory-nnue").then(function(c) { c.put(NNUE_CDNS[0] + name, new Response(body)); }).catch(function() {});
        } catch (e) {}
        nnIdb().then(function(db) {
            if (!db) return;
            try { db.transaction(["kv"], "readwrite").objectStore("kv").put(body, name); } catch (e) {}
        });
    }
    function nnCacheGet(name) {
        var fromCaches = typeof caches !== "undefined" ? caches.open("glory-nnue").then(function(c) {
            return c.match(NNUE_CDNS[0] + name).then(function(h) { return h || null; });
        }).catch(function() { return null; }) : Promise.resolve(null);
        return fromCaches.then(function(h) {
            if (h) return h;
            return nnIdbGet(name).then(function(raw) {
                if (raw == null) return null;
                if (typeof raw === "string") return new Response(raw);
                if (raw instanceof ArrayBuffer) return new Response(raw);
                if (raw && raw.buffer) return new Response(raw.buffer.slice(raw.byteOffset, raw.byteOffset + raw.byteLength));
                return null;
            });
        });
    }
    function nnGm(url, asText, timeout) {
        return new Promise(function(res, rej) {
            if (typeof GM_xmlhttpRequest === "undefined") { rej(new Error("không có GM_xmlhttpRequest")); return; }
            GM_xmlhttpRequest({
                method: "GET",
                url: url,
                timeout: timeout,
                responseType: asText ? "text" : "arraybuffer",
                onload: function(r) { if (r.status !== 200) { rej(new Error("HTTP " + r.status)); return; } res(r.response); },
                onerror: function() { rej(new Error("lỗi mạng")); },
                ontimeout: function() { rej(new Error("hết giờ")); }
            });
        });
    }
    function nnPlainFetch(url, asText) {
        return fetch(url).then(function(r) {
            if (!r.ok) throw new Error("HTTP " + r.status);
            return asText ? r.text() : r.arrayBuffer();
        });
    }
    function nnLoadAsset(name, asText, timeout, onGot) {
        return nnCacheGet(name).then(function(hit) {
            if (hit) {
                nnStatus("lấy từ cache — không tốn mạng", "#7fa650");
                return asText ? hit.text() : hit.arrayBuffer();
            }
            var i = 0;
            function attempt() {
                if (i >= NNUE_CDNS.length) return nnPlainFetch(NNUE_CDNS[0] + name, asText);
                var url = NNUE_CDNS[i++] + name;
                return nnGm(url, asText, timeout).then(function(body) {
                    if (onGot) onGot(body);
                    nnCachePut(name, body);
                    return body;
                }).catch(function() { return attempt(); });
            }
            return attempt();
        });
    }
    function nnCmd(cmd, wantPat, timeoutMs) {
        var p = NNUE_ST.qTail.then(function() {
            return new Promise(function(res, rej) {
                if (!NNUE_ST.w) { rej(new Error("NNUE chưa chạy")); return; }
                try { NNUE_ST.w.postMessage(cmd); } catch (e) { rej(e); return; }
                if (!wantPat) { res(null); return; }
                var from = NNUE_ST.lines.length;
                var dl = Date.now() + (timeoutMs || 30000);
                (function chk() {
                    for (var i = from; i < NNUE_ST.lines.length; i++) {
                        if (NNUE_ST.lines[i].indexOf(wantPat) >= 0) return res(NNUE_ST.lines[i]);
                    }
                    if (Date.now() > dl) return rej(new Error("hết chờ lệnh " + cmd.slice(0, 18)));
                    setTimeout(chk, 50);
                })();
            });
        });
        NNUE_ST.qTail = p.catch(function() {});
        return p;
    }
    function nnQuit() {
        try { if (NNUE_ST.w) NNUE_ST.w.terminate(); } catch (e) {}
        NNUE_ST.w = null;
        NNUE_ST.state = "off";
        NNUE_ST.bootP = null;
        nnLastOpt.skill = null;
        nnLastOpt.multi = null;
    }
    function nnEnsure(force) {
        var size = window.__nnueSize || "lite";
        if (!force && NNUE_ST.state === "error" && Date.now() - (NNUE_ST.errAt || 0) < 60000) return Promise.reject(new Error(NNUE_ST.err || "NNUE lỗi gần đây"));
        if (!force && NNUE_ST.state === "ready" && NNUE_ST.size === size) return Promise.resolve();
        if (!force && NNUE_ST.bootP && NNUE_ST.size === size) return NNUE_ST.bootP;
        nnQuit();
        NNUE_ST.size = size;
        NNUE_ST.state = "loading";
        NNUE_ST.lines = [];
        var f = NNUE_FILES[size] || NNUE_FILES.lite;
        var bigT = size === "big";
        nnStatus("đang tải động cơ NNUE (" + (bigT ? "95MB — nên dùng wifi" : "1.8MB") + ")… chỉ lần đầu, sau đó cache", "#d9a521");
        NNUE_ST.bootP = nnLoadAsset(f.js, true, bigT ? 120000 : 30000, null).then(function(jsText) {
            return nnLoadAsset(f.wasm, false, bigT ? 420000 : 90000, function(b) {
                nnStatus("đã tải " + (b.byteLength / 1048576).toFixed(1) + "MB — đang khởi động…", "#d9a521");
            }).then(function(wasmBuf) {
                return { jsText: jsText, wasmBuf: wasmBuf };
            });
        }).then(function(ass) {
            return new Promise(function(res, rej) {
                var wasmUrl = URL.createObjectURL(new Blob([ass.wasmBuf], { type: "application/wasm" }));
                var jsUrl = URL.createObjectURL(new Blob([ass.jsText], { type: "application/javascript" }));
                var w;
                try { w = new Worker(jsUrl + "#" + encodeURIComponent(wasmUrl)); }
                catch (e) { rej(new Error("không tạo được worker: " + (e && e.message || e))); return; }
                NNUE_ST.w = w;
                w.onerror = function(e) { rej(new Error("worker lỗi: " + (e && e.message || "lỗi"))); };
                w.onmessage = function(e) { NNUE_ST.lines.push(String(e.data)); };
                setTimeout(function() {
                    nnCmd("uci", "uciok", 25000).then(function() {
                        for (var i = 0; i < NNUE_ST.lines.length; i++) {
                            if (NNUE_ST.lines[i].indexOf("id name") === 0) NNUE_ST.id = NNUE_ST.lines[i].slice(8);
                        }
                        return nnCmd("isready", "readyok", 40000);
                    }).then(function() {
                        NNUE_ST.state = "ready";
                        nnStatus(NNUE_ST.id + " · sẵn sàng · đã cache cho lần sau", "#7fa650");
                        res();
                    }).catch(rej);
                }, 1300);
            });
        }).catch(function(e) {
            NNUE_ST.state = "error";
            NNUE_ST.err = String(e && e.message || e);
            NNUE_ST.errAt = Date.now();
            NNUE_ST.bootP = null;
            nnStatus("NNUE lỗi: " + NNUE_ST.err.slice(0, 60) + " — tạm dùng JS", "#e05656");
            throw e;
        });
        return NNUE_ST.bootP;
    }
    var nnLastOpt = { skill: null, multi: null };
    function nnSetOpts(o) {
        var chain = Promise.resolve();
        if (o.multi != null && nnLastOpt.multi !== o.multi) {
            nnLastOpt.multi = o.multi;
            chain = chain.then(function() { return nnCmd("setoption name MultiPV value " + o.multi, null); });
        }
        if (o.skill != null && nnLastOpt.skill !== o.skill) {
            nnLastOpt.skill = o.skill;
            chain = chain.then(function() { return nnCmd("setoption name Skill Level value " + o.skill, null); });
        }
        return chain;
    }
    function nnGo(fen, o) {
        o = o || {};
        var stmB = String(fen).split(/\s+/)[1] === "b";
        var gcmd = "go";
        if (o.depth) gcmd += " depth " + o.depth;
        if (o.movetime) gcmd += " movetime " + o.movetime;
        var pre = nnSetOpts({ multi: o.multi, skill: o.skill });
        return pre.then(function() {
            return nnCmd("position fen " + fen, null);
        }).then(function() {
            var from = NNUE_ST.lines.length;
            return nnCmd(gcmd, "bestmove", (o.movetime || 60000) + 20000).then(function(bestLine) {
                var per = {};
                for (var i = from; i < NNUE_ST.lines.length; i++) {
                    var L = NNUE_ST.lines[i];
                    if (L.indexOf("info depth") !== 0 || L.indexOf(" pv ") < 0) continue;
                    var mp = L.match(/multipv (\d+)/);
                    per[mp ? +mp[1] : 1] = L;
                }
                var list = [];
                for (var k = 1; k <= 40; k++) {
                    if (!per[k]) break;
                    var L2 = per[k];
                    var cpm = L2.match(/score cp (-?\d+)/);
                    var mm = L2.match(/score mate (-?\d+)/);
                    list.push({
                        uci: (L2.match(/ pv (\S+)/) || ["", ""])[1],
                        cp: cpm ? +cpm[1] : null,
                        mate: mm ? +mm[1] : null
                    });
                }
                var nodes = 0, lastD = 0;
                for (var j = NNUE_ST.lines.length - 1; j >= from; j--) {
                    var L3 = NNUE_ST.lines[j];
                    if (L3.indexOf("info depth") === 0 && L3.indexOf(" pv ") >= 0) {
                        nodes = +((L3.match(/nodes (\d+)/) || [0, 0])[1]);
                        lastD = +((L3.match(/info depth (\d+)/) || [0, 0])[1]);
                        break;
                    }
                }
                return {
                    best: bestLine ? (bestLine.match(/^bestmove (\S+)/) || ["", ""])[1] : "",
                    list: list,
                    nodes: nodes,
                    depth: lastD,
                    stmB: stmB
                };
            });
        });
    }
    function nnMapMove(g, uci) {
        if (!uci || uci.length < 4) return null;
        var legal = g.moves();
        for (var i = 0; i < legal.length; i++) {
            if (C.uciOf(legal[i]) === uci) return legal[i];
        }
        for (var j = 0; j < legal.length; j++) {
            if (C.uciOf(legal[j]).slice(0, 4) === uci.slice(0, 4)) return legal[j];
        }
        return null;
    }
    window.__nnueI = { ensure: nnEnsure, quit: nnQuit, go: nnGo, setOpts: nnSetOpts, mapMove: nnMapMove, st: NNUE_ST };

    var HM_M = [ 90, 80, 70, 60, 50, 45, 40, 35, 30 ];
    var HM_ELO = [ "~1150", "~1300", "~1650", "~1900", "~2100", "~2210", "~2310", "~2420", "~2550" ];
    var humanForm = .85 + Math.random() * .3;
    var histKeys = [];
    var fenHist = [];
    var moveLog = [];
    var statusLog = [];
    window.__histKeys = histKeys;
    function keyOf(fen) {
        try {
            var g = new C.Chess(fen);
            return g.key();
        } catch (e) {
            return null;
        }
    }
    function pushKey(fen) {
        try {
            var k = keyOf(fen);
            if (!k) return;
            if (histKeys.length && histKeys[histKeys.length - 1] === k) return;
            histKeys.push(k);
            if (histKeys.length > 150) histKeys.shift();
        } catch (e) {}
    }
    function keyCount(k) {
        var n = 0;
        for (var i = 0; i < histKeys.length; i++) if (histKeys[i] === k) n++;
        return n;
    }
    var DBG = {
        step: "khởi động",
        err: null,
        board: "",
        api: false
    };
    function saveErr(step, e) {
        DBG.step = step;
        DBG.err = (e && e.message ? e.message : String(e)) + "\n" + (e && e.stack ? e.stack : "");
        try {
            console.error('[GLORY BOT] lỗi ở "' + step + '":', e);
        } catch (_) {}
    }
    function copyText(txt) {
        var done = function(ok) {
            try {
                console.log(ok ? "Đã copy!" : "Không copy được");
            } catch (_) {}
        };
        try {
            if (navigator.clipboard && navigator.clipboard.writeText) {
                navigator.clipboard.writeText(txt).then(function() {
                    done(true);
                }, function() {
                    done(copyOld(txt));
                });
                return;
            }
        } catch (_) {}
        done(copyOld(txt));
    }
    function copyOld(txt) {
        try {
            var ta = document.createElement("textarea");
            ta.value = txt;
            ta.setAttribute("style", "position:fixed;top:-999px;left:-999px;opacity:0");
            document.body.appendChild(ta);
            ta.focus();
            ta.select();
            var ok = document.execCommand("copy");
            ta.remove();
            return ok;
        } catch (e) {
            return false;
        }
    }
    function hasApi(el) {
        return !!(el && el.game && typeof el.game.getFEN === "function");
    }
    function boardArea(el) {
        try {
            var r = el.getBoundingClientRect();
            return (r.width || 0) * (r.height || 0);
        } catch (e) {
            return 0;
        }
    }
    function findBoard() {
        try {
            var SEL = "chess-board, wc-chess-board, wc-simple-board, #board-layout-chessboard, #board-single, #board, .board";
            var els = document.querySelectorAll(SEL);
            var cands = [];
            for (var i = 0; i < els.length; i++) {
                var el = els[i];
                if (hasApi(el) || el.querySelectorAll(".piece").length) cands.push(el);
            }
            if (!cands.length) {
                var all = document.getElementsByTagName("*");
                for (var k = 0; k < all.length; k++) {
                    if (all[k].game && typeof all[k].game.getFEN === "function") cands.push(all[k]);
                }
            }
            var best = null, bestS = -1;
            for (var j = 0; j < cands.length; j++) {
                var sc = boardArea(cands[j]) + (hasApi(cands[j]) ? 1e12 : 0);
                if (sc > bestS) {
                    bestS = sc;
                    best = cands[j];
                }
            }
            return best;
        } catch (e) {
            saveErr("tìm bàn cờ", e);
            return null;
        }
    }
    function side(v) {
        if (v == null) return null;
        var s = String(v);
        return s[0] === "w" || s[0] === "W" || s === "white" ? "w" : "b";
    }
    var FEN_OK = /^[pnbrqkPNBRQK1-8]+(\/[pnbrqkPNBRQK1-8]+){7}(\s+\S+){3,}/;
    function detectYou(g, b) {
        if (window.__myColor) return window.__myColor;
        try {
            var pa = g && g.getPlayingAs && g.getPlayingAs();
            var sp = side(pa);
            if (sp) return sp;
        } catch (e) {}
        try {
            if (g && typeof g.getOptions === "function") {
                var op = g.getOptions();
                if (op && op.flipped !== undefined) return op.flipped ? "b" : "w";
            }
        } catch (e) {}
        return domGuessYou(b);
    }
    function domGuessYou(b) {
        try {
            if (!b) return null;
            var els = b.querySelectorAll(".piece");
            var wBot = 0, bBot = 0, wky = -1, bky = -1;
            for (var i = 0; i < els.length; i++) {
                var el = els[i];
                var code = null;
                var dp = el.getAttribute && el.getAttribute("data-piece");
                if (dp && /^[wb][pnbrqk]$/i.test(dp)) code = dp.toLowerCase();
                if (!code) {
                    var m2 = /\b([wb])([pnbrqk])\b/.exec(" " + String(el.className).toLowerCase() + " ");
                    if (m2) code = m2[1] + m2[2];
                }
                if (!code) continue;
                var r = el.getBoundingClientRect();
                if ((r.width || 0) < 2 && (r.height || 0) < 2) continue;
                var cy = (r.top + r.bottom) / 2;
                if (code[1] === "k") {
                    if (code[0] === "w") wky = cy; else bky = cy;
                }
                if (cy > window.innerHeight / 2) {
                    if (code[0] === "w") wBot += r.width * r.height; else bBot += r.width * r.height;
                }
            }
            if (wky >= 0 && bky >= 0 && Math.abs(wky - bky) > 2) return wky > bky ? "w" : "b";
            if (wBot === 0 && bBot === 0) return null;
            return wBot >= bBot ? "w" : "b";
        } catch (e) {
            return null;
        }
    }
    function readState() {
        try {
            var b = findBoard();
            if (!b) return null;
            var g = b.game;
            DBG.board = b.tagName + (b.id ? "#" + b.id : "");
            if (g && typeof g.getFEN === "function") {
                DBG.api = true;
                var fen = null;
                try {
                    fen = g.getFEN();
                } catch (e) {
                    fen = null;
                }
                if (typeof fen === "string" && FEN_OK.test(fen.trim())) {
                    fen = fen.trim();
                    var toks = fen.split(/\s+/);
                    var turn = toks[1] === "b" ? "b" : "w";
                    var you = detectYou(g, b);
                    return {
                        fen: fen,
                        turn: turn,
                        you: you,
                        src: "API"
                    };
                }
            }
            DBG.api = false;
            return domState(b);
        } catch (e) {
            saveErr("đọc bàn cờ", e);
            return null;
        }
    }
    var prevMap = null, domTurn = "w";
    function domState(b) {
        var firstDom = prevMap == null;
        try {
            var map = {}, els = b.querySelectorAll(".piece");
            for (var i = 0; i < els.length; i++) {
                var el = els[i], code = null;
                var dp = el.getAttribute && el.getAttribute("data-piece");
                if (dp && /^[wb][pnbrqk]$/i.test(dp)) code = dp.toLowerCase();
                if (!code) {
                    var m2 = /\b([wb])([pnbrqk])\b/.exec(" " + String(el.className).toLowerCase() + " ");
                    if (m2) code = m2[1] + m2[2];
                }
                if (!code) continue;
                var sq = el.getAttribute && el.getAttribute("data-square");
                var file = 0, rank = 0;
                if (sq && /^[a-h][1-8]$/.test(sq)) {
                    file = sq.charCodeAt(0) - 96;
                    rank = +sq[1];
                } else {
                    var num = /square-(\d+)/.exec(String(el.className)) || (sq && /^\d{2}$/.test(sq) ? [ null, sq ] : null);
                    if (num) {
                        var n = parseInt(num[1], 10);
                        file = n / 10 | 0;
                        rank = n % 10;
                    }
                }
                if (file < 1 || file > 8 || rank < 1 || rank > 8) continue;
                map["abcdefgh"[file - 1] + rank] = code[0] === "w" ? code[1].toUpperCase() : code[1];
            }
            if (prevMap) {
                var mover = null;
                for (var s in map) {
                    if (prevMap[s] !== map[s] && map[s]) {
                        mover = map[s] === map[s].toUpperCase() ? "w" : "b";
                        if (prevMap[s] && prevMap[s] !== map[s]) break;
                    }
                }
                if (!mover) {
                    for (var s2 in prevMap) {
                        if (prevMap[s2] && map[s2] !== prevMap[s2]) {
                            mover = prevMap[s2] === prevMap[s2].toUpperCase() ? "w" : "b";
                            break;
                        }
                    }
                }
                if (mover) domTurn = mover === "w" ? "b" : "w";
            }
            prevMap = map;
            var cnt = 0;
            for (var s3 in map) cnt++;
            if (firstDom && cnt === 32 && map.e1 === "K" && map.e8 === "k" && map.a2 === "P" && map.a7 === "p") domTurn = "w";
            var rows = [];
            for (var r = 8; r >= 1; r--) {
                var row = "", empty = 0;
                for (var f = 1; f <= 8; f++) {
                    var pc = map["abcdefgh"[f - 1] + r];
                    if (pc) {
                        if (empty) {
                            row += empty;
                            empty = 0;
                        }
                        row += pc;
                    } else empty++;
                }
                if (empty) row += empty;
                rows.push(row);
            }
            var cast = "";
            if (map.e1 === "K") {
                if (map.h1 === "R") cast += "K";
                if (map.a1 === "R") cast += "Q";
            }
            if (map.e8 === "k") {
                if (map.h8 === "r") cast += "k";
                if (map.a8 === "r") cast += "q";
            }
            var you = detectYou(b.game, b);
            return {
                fen: rows.join("/") + " " + domTurn + " " + (cast || "-") + " - 0 1",
                turn: domTurn,
                you: you,
                src: "DOM ~"
            };
        } catch (e) {
            saveErr("quét DOM", e);
            return null;
        }
    }
    function playOnChesscom(move) {
        var b = findBoard();
        if (!b) return false;
        var uci = C.uciOf(move);
        var from = uci.slice(0, 2), to = uci.slice(2, 4);
        var promo = move.promo ? "nbrq"[move.promo - 2] : undefined;
        if (b.game) {
            try {
                b.game.move({
                    from: from,
                    to: to,
                    promotion: promo,
                    userGenerated: true
                });
                return true;
            } catch (e) {}
            try {
                var legal = b.game.getLegalMoves ? b.game.getLegalMoves() : [];
                var lm = null;
                for (var i = 0; i < legal.length; i++) {
                    var L = legal[i];
                    if (!L || L.from !== from || L.to !== to) continue;
                    if (L.promotion) {
                        if (!promo || L.promotion === promo) {
                            lm = L;
                            break;
                        }
                    } else if (!lm) lm = L;
                }
                if (lm) {
                    b.game.move(Object.assign({}, lm, {
                        userGenerated: true,
                        animate: false
                    }));
                    return true;
                }
            } catch (e) {}
        }
        try {
            var sel = b.querySelector('[data-square="' + from + '"]') || b.querySelector(".square-" + (from.charCodeAt(0) - 96) + (from.charCodeAt(1) - 48));
            var dst = b.querySelector('[data-square="' + to + '"]') || b.querySelector(".square-" + (to.charCodeAt(0) - 96) + (to.charCodeAt(1) - 48));
            if (sel && dst) {
                var E = window.MouseEvent || window.Event;
                sel.dispatchEvent(new E("pointerdown", {
                    bubbles: true,
                    cancelable: true
                }));
                sel.dispatchEvent(new E("mousedown", {
                    bubbles: true,
                    cancelable: true
                }));
                dst.dispatchEvent(new E("pointerup", {
                    bubbles: true,
                    cancelable: true
                }));
                dst.dispatchEvent(new E("mouseup", {
                    bubbles: true,
                    cancelable: true
                }));
                dst.dispatchEvent(new E("click", {
                    bubbles: true,
                    cancelable: true
                }));
                return true;
            }
        } catch (e) {}
        return false;
    }
    var TAL_BOOK = {};
    (function() {
        var LINES = [ [ "e2e4", "e7e5", "g1f3", "b8c6", "f1c4", "f8c5", "c2c3", "g8f6", "d2d3" ], [ "e2e4", "e7e5", "g1f3", "b8c6", "f1c4", "g8f6", "d2d3", "f8c5", "c2c3" ], [ "e2e4", "e7e6", "d2d4", "d7d5", "b1c3", "g8f6", "e4e5", "f6d5" ], [ "d2d4", "g8f6", "c2c4", "g7g6", "b1c3", "f8g7", "e2e4", "d7d6", "f1e2", "e8g8" ], [ "c2c4", "g7g6", "b1c3", "f8g7", "e2e4", "g8f6", "g1f3", "e8g8" ], [ "d2d4", "g8f6", "c2c4", "c7c5", "d4d5", "e7e6", "g1f3", "e6d5", "c4d5", "f8g7" ], [ "e2e4", "c7c5", "g1f3", "d7d6", "d2d4", "c5d4", "f3d4", "g8f6", "b1c3", "f8g7", "f1e2", "e8g8" ], [ "e2e4", "c7c5", "g1f3", "b8c6", "d2d4", "c5d4", "f3d4", "g8f6", "b1c3", "e7e5", "f3b5", "e8g8" ] ];
        for (var li = 0; li < LINES.length; li++) {
            try {
                var g = new C.Chess(C.START_FEN);
                for (var mi = 0; mi < LINES[li].length; mi++) {
                    var u = LINES[li][mi];
                    var key = String(g.fen()).split(/\s+/).slice(0, 3).join(" ");
                    TAL_BOOK[key] = u;
                    var mv = g.moves().find(function(x) { return C.uciOf(x) === u; });
                    if (!mv) break;
                    g.makeMove(mv);
                }
            } catch (e) {}
        }
    })();
    function bookPick(fen, g) {
        if (window.__talOn) {
            try {
                var tkey = String(fen).split(/\s+/).slice(0, 3).join(" ");
                var tu = TAL_BOOK[tkey];
                if (tu) {
                    var tlegal = g.moves();
                    var tmm = tlegal.find(function(x) { return C.uciOf(x) === tu; });
                    if (tmm) return tmm;
                }
            } catch (e) {}
        }
        var place = String(fen).split(/\s+/)[0];
        var startPlace = String(C.START_FEN).split(/\s+/)[0];
        if (place === startPlace) {
            try {
                var bu = C.bookLookup(g);
                if (bu) {
                    var legal = g.moves();
                    var mm = legal.find(function(x) {
                        return x.from === bu.from && x.to === bu.to && (x.promo || 0) === (bu.promo || 0);
                    });
                    if (mm) return mm;
                }
            } catch (e) {}
        }
        return null;
    }
    function computeBest(fen, level, rem) {
        var g = new C.Chess(fen);
        g.trackKeys = false;
        var place = String(fen).split(/\s+/)[0];
        if (!/K/.test(place) || !/k/.test(place)) return {
            notStarted: true
        };
        if (!g.moves().length) return {
            gameOver: true
        };
        var bp = bookPick(fen, g);
        if (bp) return { move: bp, book: true, fen: fen };
        var lv = LV[level - 1] || LV[8];
        var dep = lv.depth, capms = Math.min(lv.cap, 4600), mg = lv.margin;
        if (rem != null && rem > 0) capms = Math.max(250, Math.min(capms, rem));
        if (window.__humanOn) {
            mg = Math.round(Math.max(mg, HM_M[level - 1] || 30) * humanForm);
        }
        var r = C.bestMove(g, {
            maxDepth: dep,
            timeCap: capms,
            randMargin: mg,
            blunder: lv.blunder,
            book: false,
            prevKeys: histKeys,
            aggr: window.__talOn ? 2.5 : 1
        });
        if (!r || !r.move) return null;
        if (window.__sloppyOnce) {
            window.__sloppyOnce = false;
            try {
                if (r.scored && r.scored.length > 1) {
                    var slC = [];
                    for (var si = 1; si < r.scored.length; si++) {
                        var gapSl = r.scored[0].sc - r.scored[si].sc;
                        if (gapSl >= 5 && gapSl <= 90) slC.push(r.scored[si]);
                    }
                    if (slC.length) {
                        var pick = slC[Math.floor(Math.random() * slC.length)];
                        r.move = pick.m;
                        r.score = pick.sc;
                        r.mate = null;
                        r.sloppy = true;
                    }
                }
            } catch (e) {}
        }
        if (window.__humanOn && r.scored && r.scored.length > 1) {
            var sc0 = r.scored[0].sc, sc1 = r.scored[1].sc;
            var gap0 = sc0 - sc1;
            var forced = false;
            try {
                forced = g.inCheck();
            } catch (e) {}
            if (!forced && r.mate == null && gap0 > 120 && gap0 <= 180 && sc1 > -30 && Math.random() < .22) {
                r.move = r.scored[1].m;
                r.score = sc1;
            }
            if (r.score < sc0 - (window.__humanOn ? 200 : 350)) {
                r.move = r.scored[0].m;
                r.score = sc0;
            }
            if (r.move !== r.scored[0].m) r.mate = null;
        }
        if (!r || !r.move) return null;
        if (!r || !r.move) return null;
        if (r.score > 100 && r.scored && r.scored.length > 1) {
            try {
                var after = function(mv) {
                    var mm = g.moves().find(function(x) {
                        return x.from === mv.from && x.to === mv.to && (x.promo || 0) === (mv.promo || 0);
                    });
                    if (!mm) return null;
                    g.makeMove(mm);
                    var k = g.key();
                    g.unmake();
                    return k;
                };
                var bk = after(r.move);
                if (bk && keyCount(bk) >= 2) {
                    for (var ci = 1; ci < r.scored.length; ci++) {
                        var cm = r.scored[ci];
                        if (cm.sc <= 100) break;
                        var ck = after(cm.m);
                        if (ck && keyCount(ck) < 2) {
                            return {
                                move: cm.m,
                                book: false,
                                fen: fen,
                                score: cm.sc,
                                depth: r.depth,
                                mate: null,
                                san: g.san(cm.m),
                                antiRep: true
                            };
                        }
                    }
                }
            } catch (e) {}
        }
        return {
            move: r.move,
            book: false,
            fen: fen,
            score: r.score,
            depth: r.depth,
            mate: r.mate,
            san: g.san(r.move)
        };
    }
    var SFT_MS = [400, 550, 750, 950, 1200, 1500, 1900, 2400, 3000];
    var SFT_SKILL = [2, 4, 6, 8, 10, 12, 13, 15, 17];
    var SFT_DEPTH = [6, 7, 8, 9, 10, 10, 11, 12, 13];
    var HYB_MS = [500, 700, 900, 1100, 1300, 1700, 2100, 2600, 3200];
    var HYB_DEPTH = [8, 9, 10, 10, 11, 11, 12, 12, 13];
    var HYB_MARGIN = [150, 140, 120, 105, 95, 85, 75, 65, 55];
    function nnVal(e) {
        if (!e) return null;
        if (e.mate != null) return e.mate > 0 ? 100000 - e.mate : -100000 - e.mate;
        return e.cp;
    }
    function sfPick(fen, level, done, rem) {
        var g = new C.Chess(fen);
        g.trackKeys = false;
        var place = String(fen).split(/\s+/)[0];
        if (!/K/.test(place) || !/k/.test(place)) { done({ notStarted: true }); return; }
        var bp = bookPick(fen, g);
        if (bp) { done({ move: bp, book: true, fen: fen, san: g.san(bp) }); return; }
        var lv = Math.max(1, Math.min(9, level));
        var t0 = Date.now();
        nnSetOpts({ skill: SFT_SKILL[lv - 1], multi: 1 }).then(function() {
            var mt = SFT_MS[lv - 1];
            if (rem != null && rem > 0) mt = Math.max(250, Math.min(mt, rem - 100));
            return nnGo(fen, { depth: SFT_DEPTH[lv - 1], movetime: mt });
        }).then(function(r) {
            var mv = nnMapMove(g, r.best);
            if (!mv) { done({ err: "không map được nước " + r.best }); return; }
            var top = r.list[0] || {};
            var sloppy = false;
            if (window.__sloppyOnce) {
                window.__sloppyOnce = false;
                try {
                    var alts = (r.list || []).slice(1);
                    for (var ai = 0; ai < alts.length; ai++) {
                        var dcp = (top.cp != null && alts[ai].cp != null) ? (top.cp - alts[ai].cp) : 999;
                        if (dcp >= 5 && dcp <= 100) {
                            var mv2 = nnMapMove(g, alts[ai].uci);
                            if (mv2) { mv = mv2; sloppy = true; break; }
                        }
                    }
                } catch (e) {}
            }
            var cp = top.cp == null ? null : (r.stmB ? -top.cp : top.cp);
            var mate = null;
            if (top.mate != null) {
                mate = r.stmB ? -top.mate : top.mate;
                if (mate < 0) mate = null;
            }
            done({
                move: mv,
                book: false,
                fen: fen,
                score: cp == null ? (mate != null ? 9900 : 0) : cp,
                depth: r.depth,
                nodes: r.nodes,
                mate: mate,
                san: g.san(mv),
                sloppy: sloppy,
                sf: true,
                ms: Date.now() - t0
            });
        }).catch(function(e) { done({ err: String(e && e.message || e) }); });
    }
    function hybridPick(fen, level, done, rem) {
        var out = computeBest(fen, level, rem != null && rem > 0 ? Math.max(250, Math.round(rem * .55)) : undefined);
        if (!out || out.notStarted || !out.move || out.book) { done(out); return; }
        var lv = Math.max(1, Math.min(9, level));
        var g = new C.Chess(fen);
        g.trackKeys = false;
        var myUci = C.uciOf(out.move);
        nnSetOpts({ multi: 6, skill: 20 }).then(function() {
            var hm = HYB_MS[lv - 1];
            if (rem != null && rem > 0) hm = Math.max(250, Math.min(hm, rem - 100));
            return nnGo(fen, { depth: HYB_DEPTH[lv - 1], movetime: hm });
        }).then(function(r) {
            var top = r.list && r.list[0];
            if (!top) { out.sfCheck = null; done(out); return; }
            var mine = null;
            for (var i = 0; i < r.list.length; i++) {
                if (r.list[i].uci === myUci) { mine = r.list[i]; break; }
            }
            var finish = function(myVal) {
                var topVal = nnVal(top);
                var gap = topVal != null && myVal != null ? topVal - myVal : null;
                if (gap == null || gap <= HYB_MARGIN[lv - 1]) {
                    out.sfCheck = gap;
                    done(out);
                    return;
                }
                var mv = nnMapMove(g, top.uci);
                if (!mv) { out.sfCheck = gap; done(out); return; }
                var cp = top.cp == null ? null : (r.stmB ? -top.cp : top.cp);
                var mate = null;
                if (top.mate != null) {
                    mate = r.stmB ? -top.mate : top.mate;
                    if (mate < 0) mate = null;
                }
                done({
                    move: mv,
                    book: false,
                    fen: fen,
                    score: cp == null ? (mate != null ? 9900 : 0) : cp,
                    depth: r.depth,
                    nodes: r.nodes,
                    mate: mate,
                    san: g.san(mv),
                    sfFix: true,
                    sfGap: gap
                });
            };
            if (mine) { finish(nnVal(mine)); return; }
            var g2 = new C.Chess(fen);
            g2.trackKeys = false;
            var mv2 = nnMapMove(g2, myUci);
            if (!mv2) { finish(null); return; }
            g2.makeMove(mv2);
            nnSetOpts({ multi: 1, skill: 20 }).then(function() {
                return nnGo(g2.fen(), { depth: Math.max(6, HYB_DEPTH[lv - 1] - 2), movetime: Math.round(HYB_MS[lv - 1] / 2) });
            }).then(function(r2) {
                var t2 = r2.list && r2.list[0];
                finish(t2 ? nnVal({ cp: t2.cp, mate: t2.mate == null ? null : -t2.mate }) : null);
            }).catch(function() { finish(null); });
        }).catch(function(e) {
            out.nnErr = String(e && e.message || e);
            done(out);
        });
    }
    function pickMove(st, level, withOut, rem) {
        var mode = window.__engineMode || "js";
        if (mode === "js") { withOut(computeBest(st.fen, level, rem)); return; }
        var settled = false;
        var once = function(out) {
            if (settled) return;
            settled = true;
            withOut(out);
        };
        var to = setTimeout(function() { once(null); }, 60000);
        nnEnsure().then(function() {
            var fn = mode === "sf" ? sfPick : hybridPick;
            fn(st.fen, level, function(out) {
                clearTimeout(to);
                if (out && out.err) {
                    var fb = computeBest(st.fen, level, rem);
                    if (fb) fb.nnFallback = out.err;
                    once(fb);
                    return;
                }
                if (!out) {
                    var fb2 = computeBest(st.fen, level, rem);
                    if (fb2) fb2.nnFallback = "NNUE quá giờ";
                    once(fb2);
                    return;
                }
                once(out);
            }, rem);
        }).catch(function(e) {
            clearTimeout(to);
            var fb3 = computeBest(st.fen, level, rem);
            if (fb3) fb3.nnFallback = String(e && e.message || e);
            once(fb3);
        });
    }
    function geniusCheck(fen, moveObj) {
        try {
            var g = new C.Chess(fen);
            g.trackKeys = false;
            var legal = g.moves();
            var m = legal.find(function(x) {
                return x.from === moveObj.from && x.to === moveObj.to && (x.promo || 0) === (moveObj.promo || 0);
            });
            if (!m) return null;
            var pc = Math.abs(m.p);
            if (pc === C.KING || pc === C.PAWN) return null;
            g.makeMove(m);
            var to = m.to, mine = g.board[to];
            var opp = g.moves(), hanging = false;
            for (var i = 0; i < opp.length; i++) {
                var a = opp[i];
                if (a.to === to && a.cap === mine) {
                    var at = Math.abs(g.board[a.from]);
                    if (at !== C.QUEEN && C.valOf(at) < C.valOf(Math.abs(mine))) {
                        hanging = true;
                        break;
                    }
                }
            }
            if (!hanging) return null;
            var r = C.bestMove(g, {
                maxDepth: 4,
                timeCap: 700,
                book: false
            });
            var my = -r.score;
            if (my >= 120) return {
                piece: pc,
                gain: my
            };
            return null;
        } catch (e) {
            return null;
        }
    }
    function pieceVi(t) {
        return [ "", "tốt", "mã", "tượng", "xe", "hậu", "vua" ][t];
    }
    function drawArrow(from, to) {
        try {
            var b = findBoard();
            if (b && b.game && b.game.markings) {
                b.game.markings.eraseAll();
                b.game.markings.addArrow({
                    color: "b",
                    from: from,
                    to: to,
                    opacity: .8
                });
            }
        } catch (e) {}
    }
    function clickEl(el) {
        try {
            var E = window.MouseEvent || window.Event;
            el.dispatchEvent(new E("pointerdown", {
                bubbles: true,
                cancelable: true
            }));
            el.dispatchEvent(new E("pointerup", {
                bubbles: true,
                cancelable: true
            }));
            el.dispatchEvent(new E("click", {
                bubbles: true,
                cancelable: true
            }));
            if (typeof el.click === "function") el.click();
        } catch (e) {}
    }
    function promoButtons() {
        var out = [];
        try {
            var wraps = document.querySelectorAll('.promotion-dialog, [class*="promotion-dialog"], [class*="promotion"], [id*="promotion"]');
            for (var d = 0; d < wraps.length; d++) {
                var wEl = wraps[d];
                var r1 = null;
                try {
                    r1 = wEl.getBoundingClientRect();
                } catch (e) {}
                if (r1 && (r1.width < 5 || r1.height < 5)) continue;
                var kids = wEl.querySelectorAll("div, span, button, img, svg");
                for (var i = 0; i < kids.length; i++) {
                    var k = kids[i];
                    if (k.querySelectorAll("div, span, button, img, svg").length) continue;
                    var r2 = null;
                    try {
                        r2 = k.getBoundingClientRect();
                    } catch (e) {}
                    if (!r2 || r2.width >= 5 && r2.height >= 5) out.push(k);
                }
            }
        } catch (e) {}
        return out;
    }
    function ensurePromotion(fenBefore, promoLetter) {
        var tries = 0, idx = 0;
        var iv = setInterval(function() {
            tries++;
            var st = null;
            try {
                st = readState();
            } catch (e) {}
            if (!st || st.fen !== fenBefore || tries > 12) {
                clearInterval(iv);
                return;
            }
            var btns = promoButtons();
            if (!btns.length) return;
            var pick = null;
            if (promoLetter) {
                for (var i = 0; i < btns.length; i++) {
                    var cls = (String(btns[i].className) + " " + String(btns[i].getAttribute && (btns[i].getAttribute("data-piece") || ""))).toLowerCase();
                    if (cls.indexOf(promoLetter) >= 0) {
                        pick = btns[i];
                        break;
                    }
                }
            }
            if (!pick) {
                pick = btns[idx % btns.length];
                idx++;
            }
            clickEl(pick);
        }, 300);
    }
    var lastFen = "", busy = false, awaiting = false, awaitFen = "", awaitSince = 0, statEl = null, pendTimer = null, lastMoveMsg = "";
    var answeredFen = "", answeredAt = 0;
    function status(msg, color) {
        if (!statEl) return;
        statEl.innerHTML = msg;
        statEl.style.color = color || "#b7afa2";
        try {
            var stTxt = String(msg).replace(/<[^>]*>/g, "").replace(/\s+/g, " ").trim().slice(0, 140);
            if (!statusLog.length || statusLog[statusLog.length - 1].slice(9) !== stTxt) {
                statusLog.push(new Date().toTimeString().slice(0, 8) + " " + stTxt);
                if (statusLog.length > 30) statusLog.shift();
            }
        } catch (e) {}
    }
    function pickDelay() {
        var d = DELAYS[window.__delayIdx != null ? window.__delayIdx : delayIdx] || DELAYS[2];
        return Math.round(d.min + Math.random() * (d.max - d.min));
    }
    var lastCur = null;
    function curInit() {
        var w = window.innerWidth || 1200, h = window.innerHeight || 800;
        if (!lastCur) lastCur = {
            x: w * (.2 + Math.random() * .6),
            y: h * (.25 + Math.random() * .5)
        };
        return lastCur;
    }
    function fireMove(x, y) {
        try {
            var E = window.MouseEvent || window.Event;
            var ev = new E("mousemove", {
                bubbles: true,
                cancelable: true,
                clientX: Math.round(x),
                clientY: Math.round(y)
            });
            (document.body || document).dispatchEvent(ev);
        } catch (e) {}
    }
    function sqEl(b, sq) {
        try {
            if (!b || !sq) return null;
            return b.querySelector('[data-square="' + sq + '"]') || b.querySelector(".square-" + (sq.charCodeAt(0) - 96) + "" + (sq.charCodeAt(1) - 48)) || null;
        } catch (e) {
            return null;
        }
    }
    function elCenter(el) {
        try {
            if (!el) return null;
            var r = el.getBoundingClientRect();
            if (!r || r.width < 5 || r.height < 5) return null;
            return {
                x: r.left + r.width / 2,
                y: r.top + r.height / 2
            };
        } catch (e) {
            return null;
        }
    }
    function humanMousePath(from, to, done) {
        var called = false;
        var fin = function() {
            if (!called) {
                called = true;
                try {
                    done();
                } catch (e) {
                    busy = false;
                }
            }
        };
        try {
            var b = findBoard();
            var elF = sqEl(b, from), elT = sqEl(b, to);
            var vp = {
                w: window.innerWidth || 1200,
                h: window.innerHeight || 800
            };
            var cF = elCenter(elF) || {
                x: vp.w * (.25 + Math.random() * .5),
                y: vp.h * (.35 + Math.random() * .3)
            };
            var cT = elCenter(elT) || {
                x: cF.x + 120 + Math.random() * 160,
                y: cF.y + (Math.random() * 160 - 80)
            };
            var legs = [ {
                a: curInit(),
                b: cF,
                pause: 180 + Math.random() * 320
            }, {
                a: cF,
                b: cT,
                pause: 60 + Math.random() * 120
            } ];
            var li = 0;
            var runLeg = function() {
                if (li >= legs.length) {
                    lastCur = {
                        x: cT.x,
                        y: cT.y
                    };
                    fin();
                    return;
                }
                var leg = legs[li++];
                var dx = leg.b.x - leg.a.x, dy = leg.b.y - leg.a.y;
                var dist = Math.sqrt(dx * dx + dy * dy);
                var n = Math.max(6, Math.min(34, Math.round(dist / 22)));
                var i = 0;
                var step = function() {
                    try {
                        i++;
                        var t = i / n;
                        var te = t < .5 ? 2 * t * t : 1 - Math.pow(-2 * t + 2, 2) / 2;
                        var x = leg.a.x + dx * te + (Math.random() - .5) * 3;
                        var y = leg.a.y + dy * te + (Math.random() - .5) * 3;
                        fireMove(x, y);
                        lastCur = {
                            x: x,
                            y: y
                        };
                        if (i < n) setTimeout(step, 9 + Math.random() * 12); else setTimeout(runLeg, leg.pause);
                    } catch (e) {
                        fin();
                    }
                };
                step();
            };
            runLeg();
        } catch (e) {
            fin();
        }
    }
    function idleWiggle() {
        try {
            var c = curInit();
            var x = c.x, y = c.y;
            var n = 2 + Math.floor(Math.random() * 5);
            for (var i = 0; i < n; i++) {
                x += (Math.random() - .5) * 90;
                y += (Math.random() - .5) * 60;
                var w = window.innerWidth || 1200, h = window.innerHeight || 800;
                x = Math.max(10, Math.min(w - 10, x));
                y = Math.max(10, Math.min(h - 10, y));
                fireMove(x, y);
            }
            lastCur = {
                x: x,
                y: y
            };
        } catch (e) {}
    }
    function humanDelay(fen) {
        var legal = 0, chk = false, fm = 1;
        try {
            var g = new C.Chess(fen);
            legal = g.moves().length;
            chk = g.inCheck();
            fm = +String(fen).split(/\s+/)[5] || 1;
        } catch (e) {}
        if (legal <= 1) return Math.round(400 + Math.random() * 500);
        var t;
        if (fm <= 10) t = 1200 + Math.random() * 1000; else if (chk) t = 1800 + Math.random() * 1400; else t = 2200 + Math.random() * 1600;
        if (Math.random() < .08) t = 3800 + Math.random() * 400;
        return Math.round(Math.min(t, 4200));
    }
    function moveNow(budget, tStart) {
        var st = null;
        try {
            st = readState();
        } catch (e) {
            saveErr("đọc bàn (moveNow)", e);
        }
        if (!st) {
            status(ic("alert") + " Không thấy bàn cờ — vào trang có ván (play/computer, play/online).", "#d9a521");
            return false;
        }
        if (awaiting && st.fen === awaitFen && Date.now() - awaitSince < 2e4) {
            status((lastMoveMsg ? lastMoveMsg + "<br>" : "") + ic("hourglass") + " Đang chờ đối thủ đi…");
            return false;
        }
        var you = st.you || detectYou(null, findBoard());
        if (you && st.turn !== you) {
            status("Chưa tới lượt bạn — chờ đối thủ (" + (st.turn === "w" ? "trắng" : "đen") + ')… <span style="opacity:.65">sai màu? bấm chọn màu</span>');
            return false;
        }
        if (busy) return false;
        busy = true;
        setTimeout(function() {
            try {
                var st2 = readState();
                if (!st2) {
                    status(ic("alert") + " Mất bàn cờ!", "#d9a521");
                    busy = false;
                    return;
                }
                if (st2.you && st2.turn !== st2.you) {
                    status("Đổi lượt rồi — chờ đối thủ!");
                    busy = false;
                    return;
                }
                var tc0 = tStart || Date.now();
                var rem0 = budget != null && budget > 0 ? Math.max(300, budget - (Date.now() - tc0) - 400) : null;
                var withOut = function(out) {
                    try {
                    var rem = budget != null && budget > 0 ? Math.max(0, budget - (Date.now() - tc0) - 250) : 0;
                    if (!out || out.notStarted) {
                        status(out && out.notStarted ? ic("hourglass") + " Ván chưa bắt đầu — bấm New Game/Play!" : ic("alert") + " Không tính được nước — bấm Báo lỗi!", "#d9a521");
                        busy = false;
                        return;
                    }
                    if (out.gameOver) {
                        status(ic("check") + " Ván đã kết thúc — bot dừng.");
                        busy = false;
                        return;
                    }
                    if (!out.move) {
                        status(ic("alert") + " Không có nước hợp lệ!", "#d9a521");
                        busy = false;
                        return;
                    }
                    if (st2.you && st2.you === "w" !== out.move.p > 0) {
                        status(ic("alert") + " Nhận màu quân có vẻ SAI — bấm chọn đúng màu (bạn cầm gì?)", "#d9a521");
                        busy = false;
                        return;
                    }
                    var uci = C.uciOf(out.move);
                    var san = out.san || uci;
                    var play = function() {
                        drawArrow(uci.slice(0, 2), uci.slice(2, 4));
                        var played = playOnChesscom(out.move);
                        if (played) {
                            try {
                                moveLog.push({ i: moveLog.length + 1, uci: uci, san: san, sc: out.score, d: out.depth, eng: (window.__engineMode || "js") === "js" && window.__humanOn ? "js+hm" : window.__engineMode || "js", fix: !!out.sfFix, fb: out.nnFallback || null, sloppy: !!out.sloppy, t: new Date().toTimeString().slice(0, 8) });
                                if (moveLog.length > 150) moveLog.shift();
                            } catch (e) {}
                            awaiting = true;
                            awaitFen = "";
                            awaitSince = Date.now();
                            try {
                                var st3 = readState();
                                if (st3) awaitFen = st3.fen;
                            } catch (e) {
                                awaitFen = st2.fen;
                            }
                            answeredFen = awaitFen || st2.fen;
                            answeredAt = Date.now();
                            if (out.move.promo) {
                                ensurePromotion(st2.fen, "nbrq"[out.move.promo - 2]);
                                try {
                                    var stP = readState();
                                    if (stP) awaitFen = stP.fen;
                                } catch (e) {}
                            }
                            var msg = ic("check") + ' Bot đã đi: <b style="color:#f0c55a">' + san + "</b>" + (out.book ? " (" + ic("book") + " sách khai cuộc)" : " · " + (out.mate != null && out.mate > 0 ? ic("bulb") + "CHIẾU HẾT trong " + out.mate + " nước!" : out.mate != null && out.mate < 0 ? "đối thủ đe dọa chiếu hết trong " + -out.mate + " nước" : (Math.max(-99.99, Math.min(99.99, (out.score || 0) / 100)) > 0 ? "+" : "") + Math.max(-99.99, Math.min(99.99, (out.score || 0) / 100)).toFixed(2) + " · d" + out.depth)) + (out.antiRep ? ' · <span style="color:#8fbf6f">' + ic("shield") + "tránh lặp thế (chống hòa)</span>" : "") + (out.sfFix ? " · " + ic("bulb") + '<span style="color:#7fa650">NNUE đính chính (hụt ' + ((out.sfGap || 0) / 100).toFixed(1) + ')</span>' : "") + (out.nnFallback ? ' · <span style="color:#d9a521">NNUE lỗi — tạm dùng JS</span>' : "") + (out.sf && out.nodes ? " · " + out.nodes + " nodes" : "");
                            lastMoveMsg = msg;
                            status(msg);
                        } else {
                            status(ic("alert") + " Không đi được (" + san + ") — bấm tay " + uci.slice(0, 2) + "→" + uci.slice(2, 4), "#d9a521");
                        }
                        if (!played) {
                            answeredFen = st2.fen;
                            answeredAt = Date.now();
                        }
                        busy = false;
                    };
                    var goPlay = function() { if (window.__humanOn) humanMousePath(uci.slice(0, 2), uci.slice(2, 4), play); else play(); };
                    if (rem > 100) { setTimeout(goPlay, rem); } else goPlay();
                    } catch (e) {
                        saveErr("tính & đi nước (đi)", e);
                        status(ic("alert") + " Lỗi: " + (e && e.message || e) + " — bấm Báo lỗi!", "#d9a521");
                        busy = false;
                    }
                };
                pickMove(st2, window.__botLevel || 9, withOut, rem0);
            } catch (e) {
                saveErr("tính & đi nước", e);
                status(ic("alert") + " Lỗi: " + (e && e.message || e) + " — bấm Báo lỗi!", "#d9a521");
                busy = false;
            }
        }, 60);
        return true;
    }
    function scheduleHumanMove(st) {
        if (pendTimer) {
            clearTimeout(pendTimer);
            pendTimer = null;
        }
        var fen0 = st.fen;
        answeredFen = fen0;
        answeredAt = Date.now();
        var ms = window.__humanOn ? humanDelay(fen0) : pickDelay();
        if (ms > 0) status("Đang nghĩ (" + (ms / 1e3).toFixed(1) + "s)…");
        pendTimer = setTimeout(function() {
            pendTimer = null;
            var st2 = null;
            try {
                st2 = readState();
            } catch (e) {}
            if (!st2 || st2.fen !== fen0) {
                return;
            }
            moveNow(ms, answeredAt);
        }, 60);
    }
    var evalBusy = false;
    function quickEval(fen) {
        var g = new C.Chess(fen);
        g.trackKeys = false;
        var r = C.bestMove(g, {
            maxDepth: 6,
            timeCap: 300,
            book: false
        });
        return r ? r.score || 0 : 0;
    }
    var nnEvalCache = {};
    function nnEvalFen(fen) {
        var k = String(fen).split(/\s+/).slice(0, 4).join(" ");
        if (nnEvalCache[k]) return Promise.resolve(nnEvalCache[k]);
        var use = function() {
            return nnSetOpts({ multi: 2, skill: 20 }).then(function() {
                return nnGo(fen, { depth: 12, movetime: 1200 });
            }).then(function(r) {
                var top = r.list && r.list[0];
                var v = { cp: null, mate: null, best: r.best || null, list: (r.list || []).slice(0, 2) };
                if (top) { v.cp = top.cp; v.mate = top.mate == null ? null : top.mate; }
                var ks = Object.keys(nnEvalCache);
                if (ks.length > 80) delete nnEvalCache[ks[0]];
                nnEvalCache[k] = v;
                return v;
            });
        };
        if (NNUE_ST.state === "ready") return use();
        if (NNUE_ST.state === "error") return Promise.reject(new Error(NNUE_ST.err || "NNUE lỗi"));
        return nnEnsure().then(use);
    }
    function lastMoveSq(prevFen, newFen) {
        var g = new C.Chess(prevFen);
        g.trackKeys = false;
        var target = String(newFen).split(/\s+/).slice(0, 4).join(" ");
        var ms = g.moves();
        for (var i = 0; i < ms.length; i++) {
            g.makeMove(ms[i]);
            var f = g.fen().split(/\s+/).slice(0, 4).join(" ");
            g.unmake();
            if (f === target) return { sq: C.uciOf(ms[i]).slice(2, 4), uci: C.uciOf(ms[i]) };
        }
        return null;
    }
    var sqIconEl = null, sqIconSq = null, sqRaf = 0;
    function sqIcon() {
        if (!sqIconEl) {
            sqIconEl = document.createElement("div");
            sqIconEl.id = "covnSqIcon";
            sqIconEl.setAttribute("style", "position:fixed;z-index:2147483002;display:none;align-items:center;justify-content:center;width:20px;height:20px;border-radius:4px;background:#26c2a3;color:#141311;font:900 11px/1 system-ui,Segoe UI,Arial,sans-serif;border:2px solid rgba(255,255,255,.95);box-shadow:0 2px 6px rgba(0,0,0,.55);pointer-events:none;transform-origin:center");
            (document.body || document.documentElement).appendChild(sqIconEl);
            try {
                var st = document.createElement("style");
                st.textContent = "@keyframes covnEvIn{from{opacity:0;transform:scale(.4)}to{opacity:1;transform:scale(1)}}@keyframes covnEvOut{from{opacity:1;transform:scale(1)}to{opacity:0;transform:scale(.5)}}";
                (document.head || document.documentElement).appendChild(st);
            } catch (e) {}
        }
        return sqIconEl;
    }
    function placeSqIcon() {
        if (!sqIconSq) return;
        try {
            var el = sqEl(findBoard(), sqIconSq);
            if (!el) return;
            var r = el.getBoundingClientRect();
            var ic = sqIcon();
            ic.style.left = Math.round(r.right - 19) + "px";
            ic.style.top = Math.round(r.top + 1) + "px";
            ic.style.display = "flex";
        } catch (e) {}
    }
    function sqIconLoop() {
        placeSqIcon();
        if (sqIconSq) sqRaf = requestAnimationFrame(sqIconLoop);
        else sqRaf = 0;
    }
    var EVAL_IC = {
        brilliant: { bg: "#26c2a3", txt: "!!" },
        great: { bg: "#5c8bb6", txt: "!" },
        best: { bg: "#81b64c", svg: '<svg width="14" height="14" viewBox="0 0 16 16"><path fill="#fff" d="M8 1.4l1.9 4 4.3.6-3.1 3 .7 4.3L8 11.3 4.2 13.3l.7-4.3-3.1-3 4.3-.6z"/></svg>' },
        excellent: { bg: "#93b74a", svg: '<svg width="14" height="14" viewBox="0 0 16 16"><path fill="#fff" d="M2.5 6.8h2.3v6.7H2.5z"/><path fill="#fff" d="M6.3 13.5h5.4c.9 0 1.6-.6 1.8-1.4l.8-3.4c.2-.9-.5-1.7-1.4-1.7H9.6l.6-2.6c.2-.8-.4-1.6-1.2-1.6-.5 0-.9.2-1.1.6L6.3 6.6z"/></svg>' },
        good: { bg: "#a3c65c", svg: '<svg width="14" height="14" viewBox="0 0 16 16"><path fill="none" stroke="#fff" stroke-width="2.3" stroke-linecap="round" stroke-linejoin="round" d="M2.6 8.6l3.4 3.4 7-7.6"/></svg>' },
        book: { bg: "#a8905f", svg: '<svg width="14" height="14" viewBox="0 0 16 16"><path fill="#fff" d="M2 3.4c1.9-.9 3.8-.9 5.5.1v9.2c-1.7-1-3.6-1-5.5-.1z"/><path fill="#fff" d="M14 3.4c-1.9-.9-3.8-.9-5.5.1v9.2c1.7-1 3.6-1 5.5-.1z"/></svg>' },
        inaccuracy: { bg: "#d9a521", txt: "?!" },
        mistake: { bg: "#d97742", txt: "?" },
        miss: { bg: "#c65d6e", svg: '<svg width="14" height="14" viewBox="0 0 16 16"><path fill="none" stroke="#fff" stroke-width="2.4" stroke-linecap="round" d="M3.4 3.4l9.2 9.2M12.6 3.4l-9.2 9.2"/></svg>' },
        blunder: { bg: "#d34c4c", txt: "??" },
        forced: { bg: "#8a8177", svg: '<svg width="14" height="14" viewBox="0 0 16 16"><path fill="none" stroke="#fff" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" d="M2.6 8h9.6M8.8 4.6L12.2 8 8.8 11.4"/></svg>' }
    };
    function showSqIcon(sq, cls) {
        var ic = sqIcon();
        var d = EVAL_IC[cls] || EVAL_IC.good;
        try { ic.setAttribute("data-cls", cls); } catch (e) {}
        if (d.txt) {
            ic.textContent = d.txt;
            ic.style.fontSize = d.txt.length > 1 ? "9px" : "11px";
        } else {
            ic.textContent = "";
            ic.insertAdjacentHTML("afterbegin", d.svg);
            ic.style.fontSize = "11px";
        }
        ic.style.background = d.bg;
        sqIconSq = sq;
        placeSqIcon();
        try { ic.style.animation = "none"; void ic.offsetWidth; ic.style.animation = "covnEvIn .17s ease-out"; } catch (e) {}
        if (!sqRaf) sqRaf = requestAnimationFrame(sqIconLoop);
    }
    function hideSqIcon() {
        sqIconSq = null;
        if (sqRaf) { cancelAnimationFrame(sqRaf); sqRaf = 0; }
        if (!sqIconEl) return;
        try {
            if (sqIconEl.style.display === "none") return;
            sqIconEl.style.animation = "covnEvOut .13s ease-in forwards";
            var el = sqIconEl;
            setTimeout(function() { if (!sqIconSq && el) { el.style.display = "none"; el.style.animation = ""; } }, 140);
        } catch (e) { sqIconEl.style.display = "none"; }
    }
    function expPts(cp) {
        var c = Math.max(-4000, Math.min(4000, cp == null ? 0 : cp));
        return 1 / (1 + Math.exp(-c / 290));
    }
    function evalVal(e) {
        if (e.cp != null) return e.cp;
        if (e.mate != null) return e.mate > 0 ? 30000 - Math.abs(e.mate) * 10 : -30000 + Math.abs(e.mate) * 10;
        return 0;
    }
    function isSacOffer(prevFen, uci) {
        try {
            var g = new C.Chess(prevFen);
            g.trackKeys = false;
            var ms = g.moves();
            var m = null;
            for (var i = 0; i < ms.length; i++) if (C.uciOf(ms[i]) === uci) { m = ms[i]; break; }
            if (!m) return false;
            if (m.cap && C.valOf(Math.abs(m.cap)) >= C.valOf(Math.abs(m.p)) - 10) return false;
            g.makeMove(m);
            var opp = g.moves();
            for (var j = 0; j < opp.length; j++) {
                var a = opp[j];
                if (!a.cap) continue;
                var vic = Math.abs(a.cap);
                if (vic === C.KING) continue;
                var at = Math.abs(g.board[a.from] || 0);
                if (C.valOf(vic) - C.valOf(at) >= 100) return true;
            }
            return false;
        } catch (e) { return false; }
    }
    var evalPending = null;
    function maybeEvalMove(prevFen, newFen, you) {
        if (!window.__evalOn) return;
        if (!prevFen || !newFen || prevFen === newFen) return;
        try {
            var pl0 = String(prevFen).split(/\s+/)[0], pl1 = String(newFen).split(/\s+/)[0];
            if (!/K/.test(pl0) || !/k/.test(pl0) || !/K/.test(pl1) || !/k/.test(pl1)) return;
        } catch (e) { return; }
        evalPending = { prevFen: prevFen, newFen: newFen, you: you };
        if (!evalBusy) evalRunNext();
    }
    function evalRunNext() {
        var job = evalPending;
        evalPending = null;
        if (!job) return;
        var prevFen = job.prevFen, newFen = job.newFen, you = job.you;
        evalBusy = true;
        var lm = null;
        try { lm = lastMoveSq(prevFen, newFen); } catch (e) {}
        var getEval = function(fen) {
            return nnEvalFen(fen).catch(function() {
                return { cp: quickEval(fen), mate: null, best: null, js: true, list: null };
            });
        };
        var played = lm ? lm.uci : null;
        getEval(prevFen).then(function(be) {
            var b = evalVal(be);
            var isBest = !!(played && be.best && played === be.best);
            var second = be.list && be.list[1] ? be.list[1] : null;
            var finish = function(aRaw) {
                try {
                    var a = evalVal(aRaw);
                    var after = -a;
                    var epB = expPts(b), epA = expPts(after);
                    var epLost = Math.max(0, epB - epA);
                    var forced = false, book = false;
                    try {
                        var gp = new C.Chess(prevFen);
                        gp.trackKeys = false;
                        var pm = gp.moves();
                        forced = pm.length === 1;
                        if (!forced && played) {
                            var bk = bookPick(prevFen, gp);
                            book = !!(bk && C.uciOf(bk) === played);
                        }
                    } catch (e) {}
                    var cls;
                    if (forced) cls = "forced";
                    else if (book) cls = "book";
                    else if ((isBest || (second && played === second.uci && epLost <= 0.02)) && played && isSacOffer(prevFen, played) && epA >= 0.40 && epB <= 0.85) cls = "brilliant";
                    else if (isBest && second && (epB - expPts(evalVal(second))) >= 0.10) cls = "great";
                    else if (isBest && epLost <= 0.01 && epB <= 0.42 && epA >= 0.55) cls = "great";
                    else if (epLost > 0.20 && !(epB >= 0.75 && epA >= 0.40 && !isBest)) cls = "blunder";
                    else if (epB >= 0.75 && epA <= 0.55 && !isBest) cls = "miss";
                    else if (epLost > 0.10) cls = "mistake";
                    else if (epLost > 0.05) cls = "inaccuracy";
                    else if (isBest || epLost <= 0.005) cls = "best";
                    else if (epLost <= 0.02) cls = "excellent";
                    else cls = "good";
                    if (lm) showSqIcon(lm.sq, cls);
                } catch (e) {}
                evalBusy = false;
                if (evalPending) evalRunNext();
            };
            if (isBest && be.mate == null) { finish({ cp: -b, mate: null }); return; }
            getEval(newFen).then(finish).catch(function() { evalBusy = false; if (evalPending) evalRunNext(); });
        }).catch(function() { evalBusy = false; if (evalPending) evalRunNext(); });
    }
    function getDebug() {
        var st = null;
        try {
            st = readState();
        } catch (e) {}
        return JSON.stringify({
            url: location.href,
            board: DBG.board || null,
            api: DBG.api,
            fen: st && st.fen,
            turn: st && st.turn,
            you: st && st.you,
            src: st && st.src,
            level: window.__botLevel,
            engine: window.__engineMode || "js",
            nnueSize: window.__nnueSize || "lite",
            nnueState: NNUE_ST.state,
            nnueId: NNUE_ST.id,
            nnueErr: NNUE_ST.err,
            delayIdx: window.__delayIdx,
            autoOn: window.__autoOn,
            human: window.__humanOn,
            evalOn: window.__evalOn,
            pz: window.__pzSolve,
            pzB: window.__pzB,
            hact: window.__hact,
            hactMode: window.__hactMode,
            awaiting: awaiting,
            step: DBG.step,
            error: DBG.err,
            ver: window.__gloryVer,
            moves: (function() {
                var mv = [];
                try {
                    for (var fi = 0; fi + 1 < fenHist.length; fi++) {
                        var fa = fenHist[fi], fb = fenHist[fi + 1];
                        var gg = new C.Chess(fa);
                        gg.trackKeys = false;
                        var found = null;
                        var ms = gg.moves();
                        for (var mi = 0; mi < ms.length; mi++) {
                            gg.makeMove(ms[mi]);
                            var okF = gg.fen().split(" ").slice(0, 4).join(" ") === fb.split(" ").slice(0, 4).join(" ");
                            gg.unmake();
                            if (okF) { found = ms[mi]; break; }
                        }
                        if (found) mv.push(gg.san(found) + " (" + C.uciOf(found) + ")");
                        else mv.push("…?");
                    }
                } catch (e) {}
                return mv.join(" ");
            })(),
            fens: fenHist.slice(-200),
            botMoves: moveLog.slice(-80),
            statusLog: statusLog.slice(-25),
            ua: navigator.userAgent
        }, null, 1);
    }
    var panel = document.createElement("div");
    panel.id = "covnAp";
    panel.setAttribute("style", "position:fixed;right:14px;bottom:14px;z-index:2147483000;width:min(292px,calc(100vw - 20px));" + "background:linear-gradient(180deg,#211e1a,#1b1916);border:1px solid rgba(226,177,60,.45);border-radius:14px;color:#f2efe9;" + "font:13px/1.5 system-ui,Segoe UI,Arial,sans-serif;box-shadow:0 12px 36px rgba(0,0,0,.55);" + "padding:8px 10px 10px;user-select:none;");
    panel.innerHTML =
    '<div id="apHead" style="display:flex;align-items:center;gap:7px;cursor:grab;touch-action:none;padding:2px 0 7px">' +
    '<span style="display:flex;align-items:center;justify-content:center;width:26px;height:26px;border-radius:8px;background:linear-gradient(145deg,#f3ca63,#c8901f);color:#221a06;flex:none">' + ic('crown', 15) + '</span>' +
    '<b style="font-size:13.5px;letter-spacing:.4px;display:flex;align-items:center;gap:6px;color:#f0c55a">' + ic('bot', 14) + '<span id="apTitle">GLORY BOT</span></b>' +
    '<span id="apSide" style="font-size:11px;color:#a49c8f;flex:1;white-space:nowrap;overflow:hidden;text-overflow:ellipsis"></span>' +
    '<button id="apHide" title="Ẩn UI — bấm 3 lần vào bất kỳ đâu trong 1 giây để mở lại" style="background:none;border:0;color:#a49c8f;cursor:pointer;padding:3px 5px;display:flex;align-items:center">' + ic('eye', 13) + '</button>' +
    '<button id="apMin" title="Thu nhỏ / mở rộng" style="background:none;border:0;color:#a49c8f;cursor:pointer;padding:3px 5px;display:flex;align-items:center">' + ic('minus', 13) + '</button>' +
    '<button id="apX" title="Đóng" style="background:none;border:0;color:#a49c8f;cursor:pointer;padding:3px 5px;display:flex;align-items:center">' + ic('x', 13) + '</button></div>' +
    '<div id="apBody">' +
    '<div style="display:flex;gap:5px;margin:2px 0 6px">' +
    '<button id="apTabBtnMain" class="apTab on">Main</button>' +
    '<button id="apTabBtnPz" class="apTab">Puzzle</button>' +
    '<button id="apTabBtnSet" class="apTab">Setting</button></div>' +
    '<div id="apTabMain">' +
    '<div id="apStat" style="margin:2px 0 6px;font-size:12px;color:#b7afa2;min-height:17px">Đang tìm bàn cờ…</div>' +
    '<div style="display:flex;gap:6px;margin-bottom:6px;align-items:stretch">' +
    '<label id="apAutoRow" style="flex:1;display:flex;align-items:center;gap:7px;padding:6px 8px;border:1px solid #332f29;border-radius:8px;cursor:pointer;pointer-events:auto;font-size:12px;color:#b7afa2;min-width:0">' +
    '<input type="checkbox" id="apAuto" style="display:none">' + ic('play', 13) + '<b style="color:#f2efe9;font-size:11.5px">Tự đi</b><span style="flex:1"></span><span class="covnSw"></span></label>' +
    '<button id="apGo" style="padding:6px 10px;border:0;border-radius:8px;cursor:pointer;background:linear-gradient(180deg,#f0c55a,#d9a32e);color:#221a06;font-weight:700;font-size:12px;pointer-events:auto;display:flex;align-items:center;gap:5px;flex:none">' + ic('play', 12) + 'Đi ngay</button></div>' +
    '<div style="display:flex;gap:6px;margin-bottom:6px">' +
    '<select id="apEngine" title="Động cơ tính nước: JS = Glory v7.1 như cũ · Lai = JS tìm nước, NNUE đính chính nước lệch lớn · NNUE = SF19 tính trực tiếp" style="flex:1.35;background:#141210;border:1px solid #332f29;color:#f2efe9;border-radius:8px;padding:6px 8px;font-size:12px;outline:none;pointer-events:auto">' +
    '<option value="js">Động cơ: JS (Glory)</option><option value="hybrid">Động cơ: Lai (JS+NNUE)</option><option value="sf">Động cơ: NNUE (SF19)</option></select>' +
    '<select id="apDelay" title="Độ trễ trước khi đi (như người)" style="flex:1;background:#141210;border:1px solid #332f29;color:#f2efe9;border-radius:8px;padding:6px 8px;font-size:12px;outline:none;pointer-events:auto">' +
    '<option value="0">Giây: 0s</option><option value="1">Giây: 2-4s</option>' +
    '<option value="2" selected>Giây: 3-5s</option><option value="3">Giây: 5-7s</option></select></div>' +
    '<div style="display:flex;gap:6px;margin-bottom:6px">' +
    '<button id="apHuman" title="Suy nghĩ + chọn nước + rê chuột như người thật (mức MAX d14)" style="flex:1;padding:6px 8px;border:1px solid #332f29;border-radius:8px;background:transparent;color:#b7afa2;cursor:pointer;font-size:12px;pointer-events:auto;display:flex;align-items:center;gap:6px;min-width:0">' + ic('user', 13) + '<b style="color:#f2efe9;font-size:11.5px">Human Move</b><span style="flex:1"></span><span class="covnSw" style="transform:scale(.9)"></span></button>' +
    '<button id="apTal" title="Lối đánh Mikhail Tal: khai cuộc Sicilian / King Indian / Benoni, thí quân trừng phạt sự tham lam (engine kiểm chứng vẫn thắng mới thí)" style="flex:1;padding:6px 8px;border:1px solid #332f29;border-radius:8px;background:transparent;color:#b7afa2;cursor:pointer;font-size:12px;pointer-events:auto;display:flex;align-items:center;gap:6px;min-width:0">' + ic('swords', 13) + '<b style="color:#f2efe9;font-size:11.5px">Tal Mode</b><span style="flex:1"></span><span class="covnSw" style="transform:scale(.9)"></span></button></div>' +
    '<div style="display:flex;gap:6px;margin-bottom:6px">' +
    '<button id="apEval" title="Tự đánh giá nước đi của BẠN và ĐỐI THỦ sau mỗi nước bằng SF19 NNUE: icon đúng bộ Game Review chess.com (!! ⭐ 👍 ✓ sách ?! ? X ??) gắn góc phải trên quân vừa đi — chuẩn Expected Points" style="flex:1;padding:6px 8px;border:1px solid #332f29;border-radius:8px;background:transparent;color:#b7afa2;cursor:pointer;font-size:12px;pointer-events:auto;display:flex;align-items:center;gap:6px;min-width:0">' + ic('bulb', 13) + '<b style="color:#f2efe9;font-size:11.5px">Đánh giá nước đi</b><span style="flex:1"></span><span class="covnSw" style="transform:scale(.9)"></span></button>' +
    '<button id="apDbg" title="Copy TOÀN BỘ dữ liệu ván cờ: danh sách nước (SAN + tọa độ), FEN từng nước, mọi nước bot đi kèm điểm/sâu/động cơ, lịch sử trạng thái, cấu hình, chẩn đoán engine" style="padding:6px 9px;border:1px solid #332f29;border-radius:8px;background:transparent;color:#b7afa2;cursor:pointer;font-size:12px;pointer-events:auto;display:flex;align-items:center;gap:5px;flex:none">' + ic('clipboard', 12) + 'Báo lỗi</button></div>' +
    '<div id="apNnStat" style="margin:-2px 0 4px;font-size:10.5px;color:#8a8177;min-height:13px"></div>' +
    '<select id="apLevel" style="display:none">' +
    '<option value="1">1</option><option value="2">2</option><option value="3">3</option><option value="4">4</option>' +
    '<option value="5">5</option><option value="6">6</option><option value="7">7</option><option value="8">8</option>' +
    '<option value="9">9 · MAX (d14)</option></select>' +
    '<select id="apColor" style="display:none">' +
    '<option value="auto">Màu quân: Tự nhận</option><option value="w">Màu quân: Trắng</option><option value="b">Màu quân: Đen</option></select>' +
    '<select id="apNSize" style="display:none">' +
    '<option value="lite">NNUE: Nhỏ 1.8MB</option><option value="big">NNUE: Lớn 95MB</option></select>' +
    '</div>' +
    '<div id="apTabPuzzle" style="display:none">' +
    '<div id="apPzStat" style="margin:2px 0 6px;font-size:12px;color:#b7afa2;min-height:17px">Puzzle: chờ</div>' +
    '<button id="apPzSolve" title="Vào chess.com/puzzles bật lên — bot tự tìm nước giải tối ưu mỗi thế cờ (đánh giá nhanh, thế cờ đổi liên tục không cần nghĩ lâu)" style="width:100%;padding:6px 8px;margin-bottom:6px;border:1px solid #332f29;border-radius:8px;background:transparent;color:#b7afa2;cursor:pointer;font-size:12px;pointer-events:auto;display:flex;align-items:center;gap:6px">' + ic('bulb', 13) + '<b style="color:#f2efe9;font-size:11.5px">Auto Giải Puzzle</b><span style="flex:1"></span><span class="covnSw" style="transform:scale(.9)"></span></button>' +
    '<button id="apPzBattle" title="Như Auto Giải nhưng MẠNH HƠN: nghĩ sâu hơn (d16) và đi tức thì 0s — dùng khi đấu Puzzle Fight/Rush" style="width:100%;padding:6px 8px;margin-bottom:6px;border:1px solid #332f29;border-radius:8px;background:transparent;color:#b7afa2;cursor:pointer;font-size:12px;pointer-events:auto;display:flex;align-items:center;gap:6px">' + ic('swords', 13) + '<b style="color:#f2efe9;font-size:11.5px">Đấu Puzzle (mạnh hơn)</b><span style="flex:1"></span><span class="covnSw" style="transform:scale(.9)"></span></button>' +
    '<div style="font-size:10.5px;color:#8a8177">Vào chess.com/puzzles — tới lượt bạn (bên vừa bị đi xong) bot tự đi nước giải.</div>' +
    '</div>' +
    '<div id="apTabSet" style="display:none">' +
    '<button id="apHact" title="Bật = ẨN UI toàn bộ (chỉ hiện lại khi tải lại trang). Khi ẩn: bấm 3 lần trong 1 giây = đi nước ngay; 4 lần trong 1 giây = đi ngay nhưng nước hơi thiếu chính xác (không đồng nghĩa thua)" style="width:100%;padding:6px 8px;margin-bottom:6px;border:1px solid #332f29;border-radius:8px;background:transparent;color:#b7afa2;cursor:pointer;font-size:12px;pointer-events:auto;display:flex;align-items:center;gap:6px">' + ic('eye', 13) + '<b style="color:#f2efe9;font-size:11.5px">Human Action</b><span style="flex:1"></span><span class="covnSw" style="transform:scale(.9)"></span></button>' +
    '<select id="apHactMode" title="Default: bấm 3 lần = bot đi luôn · Sound: bấm 3 lần = bot ĐỌC nước TỐT NHẤT CỦA BẠN (Hậu E6… Nhập thành… Phong hậu). Ván chưa có nước: 3 lần = bạn trắng, 4 lần = bạn đen" style="width:100%;background:#141210;border:1px solid #332f29;color:#f2efe9;border-radius:8px;padding:6px 8px;font-size:12px;outline:none;pointer-events:auto">' +
    '<option value="default">Chế độ: Default (đi luôn)</option><option value="sound">Chế độ: Sound (đọc nước)</option></select>' +
    '<div style="font-size:10.5px;color:#8a8177;margin-top:6px;line-height:1.45">Bật = ẩn UI (tải lại trang để hiện). Ẩn rồi:<br>· bấm 3 lần / 1s → đi nước ngay<br>· bấm 4 lần / 1s → đi nước hơi sai (không hẳn thua)<br>Sound: đọc to nước TỐT NHẤT CỦA BẠN thay vì đi.<br>· Ván chưa có nước nào: bấm 3 lần = bạn cầm TRẮNG (ngay nước trắng), 4 lần = bạn cầm ĐEN (chờ trắng đi).<br>· Đã có nước rồi (trắng đi trước 1 nước…) — máy tự hiểu bên tới lượt là bạn.</div>' +
    '</div></div>';
    (document.body || document.documentElement).appendChild(panel);
    clampPanel();
    statEl = panel.querySelector("#apStat");
    var elSide = panel.querySelector("#apSide");
    var elBody = panel.querySelector("#apBody");
    var elTitle = panel.querySelector("#apTitle");
    var elLevel = panel.querySelector("#apLevel");
    var elDelay = panel.querySelector("#apDelay");
    var elColor = panel.querySelector("#apColor");
    var elAuto = panel.querySelector("#apAuto");
    var elEngine = panel.querySelector("#apEngine");
    var elNSize = panel.querySelector("#apNSize");
    var elHactMode = panel.querySelector("#apHactMode");
    elEngine.value = window.__engineMode || "js";
    elNSize.value = window.__nnueSize || "lite";
    elLevel.value = String(cfg.level);
    var DD_CLOSERS = [];
    function closeAllDD() {
        for (var dci = 0; dci < DD_CLOSERS.length; dci++) { try { DD_CLOSERS[dci](); } catch (e) {} }
    }
    document.addEventListener("click", function() { closeAllDD(); });
    function mkDD(sel, flex) {
        try {
            var wrap = document.createElement("div");
            wrap.setAttribute("data-dd", "1");
            wrap.setAttribute("style", "position:relative;min-width:0;" + (flex ? "flex:" + flex + ";" : "width:100%;"));
            var btn = document.createElement("div");
            btn.setAttribute("data-dd", "1");
            btn.setAttribute("style", "display:flex;align-items:center;gap:6px;background:#141210;border:1px solid #332f29;border-radius:8px;padding:7px 9px;font-size:12.5px;color:#f2efe9;cursor:pointer;pointer-events:auto;min-width:0");
            var txt = document.createElement("span");
            txt.setAttribute("style", "flex:1;white-space:nowrap;overflow:hidden;text-overflow:ellipsis");
            var chev = document.createElement("span");
            chev.textContent = "▾";
            chev.setAttribute("style", "color:#8a8177;font-size:10px;flex:none");
            btn.appendChild(txt);
            btn.appendChild(chev);
            var list = document.createElement("div");
            list.setAttribute("data-dd", "1");
            list.setAttribute("style", "position:absolute;top:calc(100% + 4px);left:0;right:0;z-index:80;background:#1a1710;border:1px solid #4a443c;border-radius:8px;max-height:172px;overflow-y:auto;display:none;box-shadow:0 12px 28px rgba(0,0,0,.55);pointer-events:auto");
            var opts = [];
            var os = sel.querySelectorAll("option");
            for (var i = 0; i < os.length; i++) {
                (function(op) {
                    var it = document.createElement("div");
                    it.setAttribute("data-dd", "1");
                    it.setAttribute("style", "padding:8px 10px;font-size:12.5px;color:#d8d2c6;cursor:pointer;white-space:normal");
                    it.textContent = op.textContent;
                    it.addEventListener("click", function(ev) {
                        try { ev.stopPropagation(); } catch (e) {}
                        sel.value = op.value;
                        try { sel.dispatchEvent(new Event("change")); } catch (e) {}
                        refresh();
                        closeAllDD();
                    });
                    list.appendChild(it);
                    opts.push({ v: op.value, el: it });
                })(os[i]);
            }
            function refresh() {
                txt.textContent = (sel.selectedOptions && sel.selectedOptions[0] ? sel.selectedOptions[0].textContent : sel.value) || sel.value;
                var cur = sel.value;
                for (var j = 0; j < opts.length; j++) {
                    opts[j].el.style.background = opts[j].v === cur ? "rgba(226,177,60,.18)" : "transparent";
                    opts[j].el.style.color = opts[j].v === cur ? "#f0c55a" : "#d8d2c6";
                }
            }
            function setOpen(v) {
                list.style.display = v ? "block" : "none";
                chev.textContent = v ? "▴" : "▾";
                btn.style.borderColor = v ? "rgba(226,177,60,.6)" : "#332f29";
            }
            DD_CLOSERS.push(function() { setOpen(false); });
            btn.addEventListener("click", function(ev) {
                try { ev.stopPropagation(); } catch (e) {}
                var willOpen = list.style.display === "none";
                closeAllDD();
                setOpen(willOpen);
            });
            sel.parentNode.insertBefore(wrap, sel);
            wrap.appendChild(btn);
            wrap.appendChild(list);
            wrap.appendChild(sel);
            sel.style.display = "none";
            sel.addEventListener("change", refresh);
            refresh();
            return wrap;
        } catch (e) { return null; }
    }
    mkDD(elDelay, "1");
    mkDD(elEngine, "1.35");
    mkDD(elHactMode, "");
    try {
        var swCss = document.createElement("style");
        swCss.textContent = "#covnAp .covnSw{width:36px;height:22px;border-radius:11px;background:#3a352d;position:relative;flex:none;display:inline-block;transition:background .18s}#covnAp .covnSw:after{content:'';position:absolute;top:2px;left:2px;width:18px;height:18px;border-radius:50%;background:#fff;box-shadow:0 1px 3px rgba(0,0,0,.4);transition:left .18s}#covnAp .covnOn .covnSw{background:#34c759}#covnAp .covnOn .covnSw:after{left:16px}#covnAp .apTab{flex:1;padding:6px;border:1px solid #332f29;border-radius:8px;background:transparent;color:#8a8177;cursor:pointer;font-size:12px;font-weight:700;pointer-events:auto}#covnAp .apTab.on{color:#f0c55a;border-color:rgba(226,177,60,.55);background:rgba(226,177,60,.10)}";
        (document.head || document.documentElement).appendChild(swCss);
    } catch (e) {}
    function syncSwitches() {
        try {
            panel.querySelector("#apAutoRow").classList.toggle("covnOn", !!panel.querySelector("#apAuto").checked);
            panel.querySelector("#apHuman").classList.toggle("covnOn", !!window.__humanOn);
            panel.querySelector("#apTal").classList.toggle("covnOn", !!window.__talOn);
            panel.querySelector("#apEval").classList.toggle("covnOn", !!window.__evalOn);
            panel.querySelector("#apPzSolve").classList.toggle("covnOn", !!window.__pzSolve);
            panel.querySelector("#apPzBattle").classList.toggle("covnOn", !!window.__pzB);
            panel.querySelector("#apHact").classList.toggle("covnOn", !!window.__hact);
        } catch (e) {}
    }
    setInterval(syncSwitches, 400);
    syncSwitches();
    var tabMainB = panel.querySelector("#apTabBtnMain"), tabPzBtn = panel.querySelector("#apTabBtnPz"), tabSetBtn = panel.querySelector("#apTabBtnSet");
    function showTab(name) {
        try {
            panel.querySelector("#apTabMain").style.display = name === "main" ? "block" : "none";
            panel.querySelector("#apTabPuzzle").style.display = name === "pz" ? "block" : "none";
            panel.querySelector("#apTabSet").style.display = name === "set" ? "block" : "none";
            tabMainB.classList.toggle("on", name === "main");
            tabPzBtn.classList.toggle("on", name === "pz");
            tabSetBtn.classList.toggle("on", name === "set");
        } catch (e) {}
    }
    tabMainB.addEventListener("click", function() { showTab("main"); });
    tabPzBtn.addEventListener("click", function() { showTab("pz"); });
    tabSetBtn.addEventListener("click", function() { showTab("set"); });
    panel.querySelector("#apPzSolve").addEventListener("click", function() {
        window.__pzSolve = !window.__pzSolve;
        cfg.pz = window.__pzSolve;
        saveCfg();
        renderPz();
    });
    panel.querySelector("#apPzBattle").addEventListener("click", function() {
        window.__pzB = !window.__pzB;
        cfg.pzB = window.__pzB;
        saveCfg();
        renderPz();
    });
    function renderPz() { syncSwitches(); }
    renderPz();
    var elHact = panel.querySelector("#apHact");
    elHact.addEventListener("click", function() {
        window.__hact = !window.__hact;
        cfg.hact = window.__hact;
        saveCfg();
        syncSwitches();
        if (window.__hact) panel.style.display = "none";
    });
    elHactMode.value = window.__hactMode || "default";
    elHactMode.addEventListener("change", function(e) {
        window.__hactMode = e.target.value || "default";
        cfg.hactMode = window.__hactMode;
        saveCfg();
    });
    function speakVi(text) {
        try {
            if (typeof speechSynthesis === "undefined") { console.log("GLORY: " + text); return; }
            var u = new SpeechSynthesisUtterance(text);
            u.lang = "vi-VN";
            u.rate = 1;
            try { speechSynthesis.cancel(); } catch (e) {}
            speechSynthesis.speak(u);
        } catch (e) { console.log("GLORY: " + text); }
    }
    function sanViText(mv, san) {
        try {
            if (/^O-O-O/.test(san)) return "Nhập thành xa";
            if (/^O-O/.test(san)) return "Nhập thành";
            var names = ["Tốt", "Mã", "Tượng", "Xe", "Hậu", "Vua"];
            var to = C.uciOf(mv).slice(2, 4);
            if (mv.promo) return "Phong " + (names[mv.promo - 1] || "hậu") + " " + to;
            var ap = Math.abs(mv.p);
            if (ap === 1) return to;
            return (names[ap - 1] || "") + " " + to;
        } catch (e) { return san; }
    }
    function hactAct(n) {
        try {
            var st = null;
            try { st = readState(); } catch (e) {}
            if (!st || !st.fen) return;
            var parts = String(st.fen).split(/\s+/);
            var turn = parts[1] || "w";
            var startPlace = String(C.START_FEN).split(/\s+/)[0];
            var atStart = parts[0] === startPlace && turn === "w";
            var sound = window.__hactMode === "sound";
            if (atStart && window.__hactColor) window.__hactColor = null;
            if (!window.__hactColor) {
                if (atStart) {
                    window.__hactColor = n >= 4 ? "b" : "w";
                    if (n >= 4 && sound) { speakVi("Bạn cầm đen — chờ trắng đi nước đầu, rồi bấm 3 lần để nghe nước của bạn"); return; }
                } else {
                    window.__hactColor = turn;
                }
            }
            if (sound) {
                if (turn !== window.__hactColor) {
                    speakVi("Chưa tới lượt bạn — bên " + (turn === "w" ? "trắng" : "đen") + " đang đi");
                    return;
                }
                window.__sloppyOnce = n >= 4;
                pickMove(st, window.__botLevel || 9, function(out) {
                    window.__sloppyOnce = false;
                    if (!out || !out.move) return;
                    var san = out.san || C.uciOf(out.move);
                    speakVi(sanViText(out.move, san));
                });
            } else {
                window.__sloppyOnce = n >= 4;
                moveNow();
            }
        } catch (e) {}
    }
    function pzStat(msg) {
        try { panel.querySelector("#apPzStat").textContent = "Puzzle: " + msg; } catch (e) {}
    }
    function pzPick(fen, done) {
        var g = new C.Chess(fen);
        g.trackKeys = false;
        var battle = !!window.__pzB;
        var use = function() {
            return nnSetOpts({ skill: 20, multi: 1 }).then(function() {
                return nnGo(fen, { depth: battle ? 16 : 12, movetime: battle ? 1200 : 600 });
            }).then(function(r) {
                var mv = nnMapMove(g, r.best);
                done(mv ? { move: mv, san: g.san(mv), src: "SF19" } : null);
            }).catch(function() { done(null); });
        };
        if (NNUE_ST.state === "ready") use();
        else nnEnsure().then(use, function() {
            var r = C.bestMove(g, { maxDepth: 9, timeCap: 500, book: false });
            done(r && r.move ? { move: r.move, san: g.san(r.move), src: "JS" } : null);
        });
    }
    var pzMy = null, pzBusy = false, pzLastFen = null, pzStuck = 0, pzMovedAt = 0;
    setInterval(function() {
        try {
            if (!window.__pzSolve && !window.__pzB) return;
            if (String(location.pathname).indexOf("/puzzle") < 0) { pzStat("vào chess.com/puzzles"); return; }
            if (pzBusy) return;
            var st = null;
            try { st = readState(); } catch (e) {}
            if (!st || !st.fen) { pzStat("không thấy bàn cờ"); return; }
            var fen = st.fen, turn = String(fen).split(/\s+/)[1];
            if (fen === pzLastFen) {
                if (turn !== pzMy && pzStuck && Date.now() - pzStuck > 2500) { pzMy = turn; pzStuck = 0; }
                else return;
            }
            pzLastFen = fen;
            if (pzMy == null) pzMy = turn;
            else if (turn !== pzMy) {
                if (Date.now() - pzMovedAt < 6000) { if (!pzStuck) pzStuck = Date.now(); return; }
                pzMy = turn;
                pzStuck = 0;
            }
            pzBusy = true;
            pzStat("đang tìm nước…");
            var t0 = Date.now();
            pzPick(fen, function(r) {
                if (!r || !r.move) { pzBusy = false; pzStat("không tính được nước"); return; }
                var wait = window.__pzB ? 0 : Math.max(0, 250 - (Date.now() - t0));
                setTimeout(function() {
                    var played = false;
                    try { played = playOnChesscom(r.move); } catch (e) {}
                    pzMovedAt = Date.now();
                    pzStuck = 0;
                    pzBusy = false;
                    pzStat(played ? "đã đi " + r.san + " (" + r.src + ")" : "không đi được — bấm tay");
                }, wait);
            });
        } catch (e) {}
    }, 300);
    elDelay.value = String(cfg.delayIdx);
    elAuto.checked = !!cfg.auto;
    elColor.value = window.__myColor == null ? "auto" : window.__myColor;
    var drag = null;
    var head = panel.querySelector("#apHead");
    head.addEventListener("pointerdown", function(e) {
        if (e.target.closest("button, select, input, label, [data-dd]")) return;
        drag = {
            x: e.clientX,
            y: e.clientY,
            l: panel.offsetLeft,
            t: panel.offsetTop
        };
        panel.style.right = "auto";
        panel.style.bottom = "auto";
        panel.style.left = drag.l + "px";
        panel.style.top = drag.t + "px";
        try {
            head.setPointerCapture(e.pointerId);
        } catch (err) {}
        e.preventDefault();
    });
    head.addEventListener("pointermove", function(e) {
        if (!drag) return;
        var nl = Math.max(0, Math.min(window.innerWidth - 80, drag.l + e.clientX - drag.x));
        var nt = Math.max(0, Math.min(window.innerHeight - 40, drag.t + e.clientY - drag.y));
        panel.style.left = nl + "px";
        panel.style.top = nt + "px";
        cfg.x = nl;
        cfg.y = nt;
    });
    head.addEventListener("pointerup", function() {
        drag = null;
        saveCfg();
    });
    head.addEventListener("pointercancel", function() {
        drag = null;
    });
    function clampPanel() {
        try {
            if (panel.style.left === "" || panel.style.left === "auto") return;
            var vw = window.innerWidth || 1200, vh = window.innerHeight || 800;
            var l = parseFloat(panel.style.left) || 0, t = parseFloat(panel.style.top) || 0;
            var nl = Math.min(Math.max(0, l), Math.max(0, vw - 90));
            var nt = Math.min(Math.max(0, t), Math.max(0, vh - 48));
            if (nl !== l || nt !== t) {
                panel.style.left = nl + "px";
                panel.style.top = nt + "px";
                cfg.x = nl;
                cfg.y = nt;
                saveCfg();
            }
        } catch (e) {}
    }
    if (cfg.x != null && cfg.y != null) {
        panel.style.right = "auto";
        panel.style.bottom = "auto";
        panel.style.left = Math.max(0, cfg.x) + "px";
        panel.style.top = Math.max(0, cfg.y) + "px";
        clampPanel();
    }
    window.addEventListener("resize", clampPanel);
    window.__showPanel = function() {
        try {
            if (!document.getElementById("covnAp")) (document.body || document.documentElement).appendChild(panel);
            panel.style.display = "";
            panel.style.right = "14px";
            panel.style.bottom = "14px";
            panel.style.left = "auto";
            panel.style.top = "auto";
            clampPanel();
            return "OK — panel đã hiện lại góc phải dưới.";
        } catch (e) {
            return "Lỗi: " + (e && e.message || e);
        }
    };
    var mini = false;
    panel.querySelector("#apMin").addEventListener("click", function() {
        mini = !mini;
        elBody.style.display = mini ? "none" : "";
        panel.style.width = mini ? "auto" : "min(292px,calc(100vw - 20px))";
        panel.querySelector("#apMin").innerHTML = ic(mini ? "square" : "minus", 13);
    });
    panel.querySelector("#apX").addEventListener("click", function() {
        window.__covnAuto = false;
        clearInterval(timer);
        if (pendTimer) clearTimeout(pendTimer);
        panel.remove();
    });
    panel.querySelector("#apGo").addEventListener("click", function() {
        moveNow();
    });
    panel.querySelector("#apDbg").addEventListener("click", function() {
        copyText(getDebug());
    });
    var elHuman = panel.querySelector("#apHuman");
    function renderHuman() { syncSwitches(); }
    renderHuman();
    elHuman.addEventListener("click", function() {
        window.__humanOn = !window.__humanOn;
        cfg.human = window.__humanOn;
        saveCfg();
        renderHuman();
        status(window.__humanOn ? "Human Move BẬT — mức " + (window.__botLevel || 9) + " (" + (HM_ELO[(window.__botLevel || 9) - 1] || "~2550") + ")" : "Human Move TẮT", "#d9a521");
    });
    var elTal = panel.querySelector("#apTal");
    function renderTal() { syncSwitches(); }
    renderTal();
    elTal.addEventListener("click", function() {
        window.__talOn = !window.__talOn;
        cfg.tal = window.__talOn;
        saveCfg();
        renderTal();
    });
    panel.querySelector("#apHide").addEventListener("click", function(e) {
        try { e.stopPropagation(); } catch (err) {}
        panel.style.display = "none";
        clickTs = [];
    });
    var clickTs = [];
    var clickTimer = null;
    document.addEventListener("click", function() {
        var now = Date.now();
        clickTs.push(now);
        clickTs = clickTs.filter(function(t) { return t > now - 1000; });
        if (clickTimer) clearTimeout(clickTimer);
        clickTimer = setTimeout(function() {
            clickTimer = null;
            var n = clickTs.length;
            clickTs = [];
            if (n < 3) return;
            if (window.__hact) {
                hactAct(n);
            } else if (panel.style.display === "none") {
                panel.style.display = "";
                clampPanel();
            }
        }, 550);
    });
    var elEval = panel.querySelector("#apEval");
    function renderEval() { syncSwitches(); }
    renderEval();
    elEval.addEventListener("click", function() {
        window.__evalOn = !window.__evalOn;
        cfg.evalOn = window.__evalOn;
        saveCfg();
        renderEval();
        if (!window.__evalOn) { hideSqIcon(); }
        else if (NNUE_ST.state === "off") { nnEnsure().catch(function() {}); }
        status(window.__evalOn ? "Đánh giá nước đi BẬT" : "Đánh giá nước đi TẮT");
    });
    try {
        if (typeof GM_registerMenuCommand !== "undefined") {
            GM_registerMenuCommand("Glory Bot: HIỆN PANEL (mất UI thì bấm đây)", function() {
                try {
                    if (typeof window.__showPanel === "function") window.__showPanel();
                    var p = document.getElementById("covnAp");
                    if (p) {
                        p.style.display = "";
                        p.style.right = "14px";
                        p.style.bottom = "14px";
                        p.style.left = "auto";
                        p.style.top = "auto";
                    } else if (typeof window.__bootWarn === "function") {
                        window.__bootWarn("Panel chưa được tạo — script có thể lỗi lúc khởi động. Bấm menu 'copy chẩn đoán' rồi gửi log.", "#e05656");
                    }
                } catch (e) {}
            });
            GM_registerMenuCommand("Glory Bot: copy chẩn đoán (gửi hỗ trợ)", function() {
                try { copyText(getDebug()); } catch (e) {}
            });
        }
    } catch (e) {}
    elLevel.addEventListener("change", function(e) {
        window.__botLevel = +e.target.value;
        cfg.level = +e.target.value;
        saveCfg();
        renderHuman();
        status('Mức: <b style="color:#f0c55a">' + (e.target.selectedOptions ? e.target.selectedOptions[0].textContent : e.target.value) + "</b>");
    });
    elDelay.addEventListener("change", function(e) {
        window.__delayIdx = +e.target.value;
        cfg.delayIdx = +e.target.value;
        saveCfg();
        status('Độ trễ: <b style="color:#e8d9b0">' + DELAYS[+e.target.value].label + "</b>");
    });
    elAuto.addEventListener("change", function(e) {
        window.__autoOn = e.target.checked;
        cfg.auto = e.target.checked;
        saveCfg();
    });
    elColor.addEventListener("change", function(e) {
        var v = e.target.value;
        window.__myColor = v === "auto" ? null : v;
        cfg.myColor = window.__myColor;
        saveCfg();
        prevMap = null;
        status(window.__myColor == null ? "Tự nhận màu quân" : "Bạn cầm: " + (window.__myColor === "w" ? "TRẮNG" : "ĐEN"));
    });
    elEngine.addEventListener("change", function(e) {
        var v = e.target.value;
        window.__engineMode = v;
        cfg.engine = v;
        saveCfg();
        if (v === "js") {
            nnStatus("động cơ JS — NNUE ngắt", "#8a8177");
            nnQuit();
            status('Động cơ: <b style="color:#f0c55a">JS (Glory)</b>');
            return;
        }
        status('Động cơ: <b style="color:#f0c55a">' + (v === "sf" ? "NNUE (SF19)" : "Lai") + "</b>");
        nnEnsure(true).catch(function() {});
    });
    elNSize.addEventListener("change", function(e) {
        var v = e.target.value;
        window.__nnueSize = v;
        cfg.nnueSize = v;
        saveCfg();
        if ((window.__engineMode || "js") !== "js") {
            nnStatus("đổi bộ NNUE — đang nạp lại…", "#d9a521");
            nnQuit();
            nnEnsure(true).catch(function() {});
        } else {
            nnStatus("đã lưu — sẽ nạp khi chọn Lai/NNUE");
        }
    });
    var timer = setInterval(function() {
        if (!window.__autoOn) return;
        if (window.__humanOn && !busy && Math.random() < .05) {
            try {
                idleWiggle();
            } catch (e) {}
        }
        try {
            var path = location.pathname || "";
            var gamePage = /\/(play|game|analysis)/.test(path);
            var st = readState();
            if (!st) {
                elSide.textContent = "";
                status("Không thấy bàn cờ — vào play/computer hoặc play/online.", "#d9a521");
                return;
            }
            elSide.textContent = st.you ? "bạn: " + (st.you === "w" ? "trắng" : "đen") : "?";
            if (!gamePage) {
                status(ic("pause") + " Trang này không phải ván đấu (" + path + ") — bot tạm dừng, vào lại play/game nhé.", "#d9a521");
                return;
            }
            if (st.fen !== lastFen) {
                var prevFen = lastFen;
                lastFen = st.fen;
                try {
                    if (prevFen && (!fenHist.length || fenHist[fenHist.length - 1] !== prevFen)) fenHist.push(prevFen);
                    if (!fenHist.length || fenHist[fenHist.length - 1] !== st.fen) fenHist.push(st.fen);
                    if (fenHist.length > 400) fenHist.shift();
                } catch (e) {}
                pushKey(st.fen);
                maybeEvalMove(prevFen, st.fen, st.you);
            }
            if (awaiting) {
                if (st.fen === awaitFen && Date.now() - awaitSince < 2e4) {
                    status((lastMoveMsg ? lastMoveMsg + "<br>" : "") + ic("hourglass") + " Đang chờ đối thủ… (bạn cầm " + (st.you === "w" ? "trắng" : "đen") + ') <span style="opacity:.65">— sai màu? bấm chọn màu</span>');
                    return;
                }
                awaiting = false;
            }
            if (st.you && st.turn === st.you) {
                if (!busy && !pendTimer && (st.fen !== answeredFen || Date.now() - answeredAt > 8e3)) {
                    scheduleHumanMove(st);
                }
            } else if (st.you && !awaiting) {
                status("Đang chờ đối thủ… (bạn cầm " + (st.you === "w" ? "trắng" : "đen") + ")");
            } else if (!st.you && !awaiting) {
                status("Đã đọc bàn cờ — chọn màu quân của bạn rồi bot tự đi.");
            }
        } catch (e) {
            saveErr("vòng lặp chính", e);
            status(ic("alert") + " Lỗi: " + (e && e.message || e) + " — bấm Báo lỗi!", "#d9a521");
        }
    }, 600);
    window.__covnCleanup = function() {
        try {
            clearInterval(timer);
        } catch (e) {}
        try {
            if (pendTimer) clearTimeout(pendTimer);
        } catch (e) {}
        try {
            var op = document.getElementById("covnAp");
            if (op && op !== panel) op.remove();
        } catch (e) {}
        window.__covnAuto = false;
    };
    console.log("%cGLORY BOT v7.0 · TAL MODE · MAX d14 · Human Move 7 lớp · Đánh giá nước đi · Hide UI (3-click mở lại) · tính nước TRONG thời gian suy nghĩ · nhận màu quân theo vị trí vua", "color:#e2b13c;font-weight:bold");
})();