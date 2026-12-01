import crypto from 'crypto';
import express from 'express';
import fs from 'fs';
import http from 'http';
import path from 'path';
import { fileURLToPath } from 'url';
import { WebSocketServer, WebSocket } from 'ws';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const GODOT_ROOT = path.resolve(__dirname, 'godot_project');
const FIREBASE_CONFIG_PATH = path.resolve(__dirname, 'firebase-applet-config.json');

interface FirebasePublicConfig {
  projectId: string;
  apiKey: string;
  firestoreDatabaseId: string;
  authDomain: string;
  appId: string;
}

function loadFirebasePublicConfig(): FirebasePublicConfig {
  try {
    if (fs.existsSync(FIREBASE_CONFIG_PATH)) {
      const parsed = JSON.parse(fs.readFileSync(FIREBASE_CONFIG_PATH, 'utf8')) as Partial<FirebasePublicConfig>;
      return {
        projectId: String(parsed.projectId || ''),
        apiKey: String(parsed.apiKey || ''),
        firestoreDatabaseId: String(parsed.firestoreDatabaseId || '(default)'),
        authDomain: String(parsed.authDomain || ''),
        appId: String(parsed.appId || ''),
      };
    }
  } catch {
    // fallback below
  }
  return {
    projectId: '',
    apiKey: '',
    firestoreDatabaseId: '(default)',
    authDomain: '',
    appId: '',
  };
}

interface GodotAuthHandoffPayload {
  uid: string;
  email: string;
  displayName: string;
  idToken: string;
  refreshToken: string;
  playerId: string;
  riderTag: string;
  activeBikeId: string;
  mcBalance: number;
  ownedBikes: string[];
  ownedParts: string[];
}

interface PendingAuthSession {
  sessionId: string;
  claimSecret: string;
  createdAtMs: number;
  expiresAtMs: number;
  status: 'pending' | 'ready';
  payload: GodotAuthHandoffPayload | null;
}

const VALID_BIKES = new Set([
  'kalye_125',
  'beat_110',
  'aero_155',
  'adv_160',
  'nmax_155_gt',
  'xmax_300',
  'barako_175',
  'kalye_200_nk',
  'bullets_150',
  'kubo_125',
  'sniper_155',
  'raider_150',
  'mx_250',
  'lahar_450_mx',
  'gp_150',
  'r3_320',
  'ninja_250_4',
  'super_600_gp',
]);

type RoomMode = 'DRAG_1V1' | 'DRAG_ROOM' | 'MOTOCROSS' | 'CIRCUIT_GP';
type RoomStatus = 'OPEN' | 'COUNTDOWN' | 'RACING' | 'FINISHED';
type BoardKey =
  | 'DRAG_201'
  | 'DRAG_402'
  | 'DRAG_805'
  | 'DRAG_1000'
  | 'DRAG_2000'
  | 'MX_PAMPANGA'
  | 'MX_CORDILLERA'
  | 'GP_CLARK'
  | 'GP_BATANGAS';

interface RoomPlayerState {
  uid: string;
  playerId: string;
  riderTag: string;
  bikeId: string;
  clientType: 'web' | 'godot';
  ready: boolean;
  mapLoaded: boolean;
  progressM: number;
  speedKmh: number;
  rpm: number;
  lap: number;
  pos: [number, number, number];
  yaw: number;
  falseStart: boolean;
  reactionTimeS: number;
  finishTimeS: number;
  trapSpeedKmh: number;
  rank: number;
  purseMc: number;
  updatedAtMs: number;
}

type PayoutMode = 'WINNER_ALL' | 'TOP_2' | 'TOP_3' | 'TOP_4';

interface AuthoritativeRoom {
  roomId: string;
  roomCode: string;
  mode: RoomMode;
  boardKey: BoardKey;
  trackLabel: string;
  distanceM: number;
  laps: number;
  betAmountMc: number;
  payoutMode: PayoutMode;
  potMc: number;
  isPrivate: boolean;
  maxPlayers: number;
  status: RoomStatus;
  hostUid: string;
  enetHost: string;
  enetPort: number;
  countdownStep: number;
  countdownBanner: string;
  raceStartAtMs: number;
  createdAtMs: number;
  players: Map<string, RoomPlayerState>;
  countdownTimer?: NodeJS.Timeout;
  countdownWaitTimer?: NodeJS.Timeout;
  messages: { id: string; riderTag: string; text: string; ts: number }[];
}

interface ClientSession {
  ws: WebSocket;
  uid: string;
  playerId: string;
  riderTag: string;
  bikeId: string;
  clientType: 'web' | 'godot';
  identified: boolean;
  roomId: string | null;
  watchUids: Set<string>;
}

interface GodotFileEntry {
  path: string;
  name: string;
  category: string;
  sizeBytes: number;
  lineCount: number;
}

function classifyGodotFile(relPath: string): string {
  if (relPath === 'project.godot' || relPath === 'export_presets.cfg' || relPath.endsWith('.md')) {
    return 'Configuration & Docs';
  }
  if (relPath.startsWith('scenes/')) {
    return 'Godot Scenes (.tscn)';
  }
  if (relPath.startsWith('resources/')) {
    return 'Vehicle Specs (.tres)';
  }
  if (relPath.startsWith('scripts/physics/')) {
    return 'Physics & 3D Mesh';
  }
  if (relPath.startsWith('scripts/')) {
    return 'Core GDScripts';
  }
  return 'Assets';
}

function walkGodotProject(dir: string, baseDir: string, out: GodotFileEntry[]): void {
  if (!fs.existsSync(dir)) return;
  const entries = fs.readdirSync(dir, { withFileTypes: true });
  entries.sort((a, b) => a.name.localeCompare(b.name));
  for (const entry of entries) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      walkGodotProject(full, baseDir, out);
    } else if (entry.isFile()) {
      const rel = path.relative(baseDir, full).replace(/\\/g, '/');
      const raw = fs.readFileSync(full, 'utf8');
      out.push({
        path: rel,
        name: entry.name,
        category: classifyGodotFile(rel),
        sizeBytes: Buffer.byteLength(raw, 'utf8'),
        lineCount: raw.split(/\r?\n/).length,
      });
    }
  }
}

function crc32(buf: Buffer): number {
  let crc = 0xffffffff;
  for (let i = 0; i < buf.length; i++) {
    crc ^= buf[i];
    for (let j = 0; j < 8; j++) {
      const mask = -(crc & 1);
      crc = (crc >>> 1) ^ (0xedb88320 & mask);
    }
  }
  return (crc ^ 0xffffffff) >>> 0;
}

function buildZipBuffer(rootDir: string, entries: GodotFileEntry[]): Buffer {
  const localParts: Buffer[] = [];
  const centralParts: Buffer[] = [];
  let offset = 0;

  for (const entry of entries) {
    const fullPath = path.resolve(rootDir, entry.path);
    const data = fs.readFileSync(fullPath);
    const nameBuf = Buffer.from(`moto_life_v1_0_0_release/${entry.path}`, 'utf8');
    const crc = crc32(data);

    const localHeader = Buffer.alloc(30);
    localHeader.writeUInt32LE(0x04034b50, 0);
    localHeader.writeUInt16LE(20, 4);
    localHeader.writeUInt16LE(0x0800, 6);
    localHeader.writeUInt16LE(0, 8);
    localHeader.writeUInt16LE(0, 10);
    localHeader.writeUInt16LE(0x5421, 12);
    localHeader.writeUInt32LE(crc, 14);
    localHeader.writeUInt32LE(data.length, 18);
    localHeader.writeUInt32LE(data.length, 22);
    localHeader.writeUInt16LE(nameBuf.length, 26);
    localHeader.writeUInt16LE(0, 28);

    localParts.push(localHeader, nameBuf, data);

    const centralHeader = Buffer.alloc(46);
    centralHeader.writeUInt32LE(0x02014b50, 0);
    centralHeader.writeUInt16LE(20, 4);
    centralHeader.writeUInt16LE(20, 6);
    centralHeader.writeUInt16LE(0x0800, 8);
    centralHeader.writeUInt16LE(0, 10);
    centralHeader.writeUInt16LE(0, 12);
    centralHeader.writeUInt16LE(0x5421, 14);
    centralHeader.writeUInt32LE(crc, 16);
    centralHeader.writeUInt32LE(data.length, 20);
    centralHeader.writeUInt32LE(data.length, 24);
    centralHeader.writeUInt16LE(nameBuf.length, 28);
    centralHeader.writeUInt16LE(0, 30);
    centralHeader.writeUInt16LE(0, 32);
    centralHeader.writeUInt16LE(0, 34);
    centralHeader.writeUInt16LE(0, 36);
    centralHeader.writeUInt32LE(0, 38);
    centralHeader.writeUInt32LE(offset, 42);

    centralParts.push(centralHeader, nameBuf);
    offset += localHeader.length + nameBuf.length + data.length;
  }

  const centralDir = Buffer.concat(centralParts);
  const eocd = Buffer.alloc(22);
  eocd.writeUInt32LE(0x06054b50, 0);
  eocd.writeUInt16LE(0, 4);
  eocd.writeUInt16LE(0, 6);
  eocd.writeUInt16LE(entries.length, 8);
  eocd.writeUInt16LE(entries.length, 10);
  eocd.writeUInt32LE(centralDir.length, 12);
  eocd.writeUInt32LE(offset, 16);
  eocd.writeUInt16LE(0, 20);

  return Buffer.concat([...localParts, centralDir, eocd]);
}

function generateRoomCode(): string {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  let out = '';
  for (let i = 0; i < 6; i++) {
    out += chars[Math.floor(Math.random() * chars.length)];
  }
  return out;
}

function resolveBoardMeta(
  mode: RoomMode,
  boardKeyRaw?: unknown,
  distanceRaw?: unknown,
  lapsRaw?: unknown
): { boardKey: BoardKey; trackLabel: string; distanceM: number; laps: number } {
  if (mode === 'DRAG_1V1' || mode === 'DRAG_ROOM') {
    const distMap: Record<number, { boardKey: BoardKey; trackLabel: string }> = {
      201: { boardKey: 'DRAG_201', trackLabel: '201m Kalye Sprint' },
      402: { boardKey: 'DRAG_402', trackLabel: '402m Quarter Mile' },
      805: { boardKey: 'DRAG_805', trackLabel: '805m Half Mile' },
      1000: { boardKey: 'DRAG_1000', trackLabel: '1000m Express Strip' },
      2000: { boardKey: 'DRAG_2000', trackLabel: '2000m Top Speed' },
    };
    const d = Number(distanceRaw);
    const chosen = distMap[d] ?? distMap[402];
    const dist = d in distMap ? d : 402;
    return { boardKey: chosen.boardKey, trackLabel: chosen.trackLabel, distanceM: dist, laps: 1 };
  }

  const laps = Math.min(8, Math.max(1, Math.trunc(Number(lapsRaw) || 3)));
  if (mode === 'MOTOCROSS') {
    const isCordillera = boardKeyRaw === 'MX_CORDILLERA';
    return {
      boardKey: isCordillera ? 'MX_CORDILLERA' : 'MX_PAMPANGA',
      trackLabel: isCordillera ? 'Cordillera Ridge Scramble' : 'Pampanga Lahar MX Park',
      distanceM: 1200 * laps,
      laps,
    };
  }

  const isBatangas = boardKeyRaw === 'GP_BATANGAS';
  return {
    boardKey: isBatangas ? 'GP_BATANGAS' : 'GP_CLARK',
    trackLabel: isBatangas ? 'Batangas Speed Circuit' : 'Clark International GP',
    distanceM: 1800 * laps,
    laps,
  };
}

function sanitizePayoutMode(raw: unknown): PayoutMode {
  const s = String(raw || 'TOP_3');
  if (s === 'WINNER_ALL' || s === 'TOP_2' || s === 'TOP_3' || s === 'TOP_4') return s;
  return 'TOP_3';
}

function computeBetPayoutForRank(
  totalPot: number,
  eligibleCount: number,
  payoutMode: PayoutMode,
  rank: number
): number {
  if (totalPot <= 0 || rank <= 0) return 0;
  const n = Math.max(1, eligibleCount);
  let weights = [100];
  if (payoutMode === 'TOP_2') weights = [70, 30];
  else if (payoutMode === 'TOP_3') weights = [60, 30, 10];
  else if (payoutMode === 'TOP_4') weights = [50, 25, 15, 10];
  const paidPlaces = Math.min(n, weights.length);
  if (rank > paidPlaces) return 0;
  const active = weights.slice(0, paidPlaces);
  const sum = active.reduce((acc, w) => acc + w, 0);
  const amounts = active.map((w) => Math.floor((totalPot * w) / sum));
  const dist = amounts.reduce((acc, a) => acc + a, 0);
  amounts[0] += totalPot - dist;
  return amounts[rank - 1] ?? 0;
}

function computeBasePurseMc(room: AuthoritativeRoom, rank: number): number {
  if (room.betAmountMc > 0 && room.potMc > 0) {
    const dqCount = Array.from(room.players.values()).filter((p) => p.falseStart).length;
    const eligible = Math.max(1, room.players.size - dqCount);
    return computeBetPayoutForRank(room.potMc, eligible, room.payoutMode, rank);
  }
  let firstPrize = 2800;
  if (room.mode === 'DRAG_1V1' || room.mode === 'DRAG_ROOM') {
    if (room.distanceM >= 2000) firstPrize = 6200;
    else if (room.distanceM >= 1000) firstPrize = 4600;
    else if (room.distanceM >= 805) firstPrize = 3800;
    else if (room.distanceM >= 402) firstPrize = 2800;
    else firstPrize = 2000;
  } else {
    firstPrize = 3400 + room.laps * 600;
  }
  if (rank === 1) return firstPrize;
  if (rank === 2) return Math.round(firstPrize * 0.45);
  if (rank === 3) return Math.round(firstPrize * 0.25);
  return Math.round(firstPrize * 0.12);
}

async function startServer(): Promise<void> {
  const app = express();
  app.use(express.json());

  const httpServer = http.createServer(app);
  const wss = new WebSocketServer({ server: httpServer, path: '/ws/multiplayer' });

  const rooms = new Map<string, AuthoritativeRoom>();
  const sessions = new Map<WebSocket, ClientSession>();
  const authSessions = new Map<string, PendingAuthSession>();
  const firebasePublicConfig = loadFirebasePublicConfig();

  const pruneAuthSessions = () => {
    const now = Date.now();
    for (const [id, entry] of authSessions.entries()) {
      if (entry.expiresAtMs <= now) {
        authSessions.delete(id);
      }
    }
  };

  const serializeRoomSummary = (r: AuthoritativeRoom) => ({
    roomId: r.roomId,
    roomCode: r.roomCode,
    mode: r.mode,
    boardKey: r.boardKey,
    trackLabel: r.trackLabel,
    distanceM: r.distanceM,
    laps: r.laps,
    betAmountMc: r.betAmountMc,
    payoutMode: r.payoutMode,
    potMc: r.status === 'OPEN' ? r.betAmountMc * Math.max(1, r.players.size) : r.potMc,
    isPrivate: r.isPrivate,
    maxPlayers: r.maxPlayers,
    playerCount: r.players.size,
    status: r.status,
    hostUid: r.hostUid,
    hostRiderTag: r.players.get(r.hostUid)?.riderTag ?? 'Host',
    enetHost: r.enetHost,
    enetPort: r.enetPort,
    createdAtMs: r.createdAtMs,
  });

  const serializeRoomDetail = (r: AuthoritativeRoom) => ({
    ...serializeRoomSummary(r),
    countdownStep: r.countdownStep,
    countdownBanner: r.countdownBanner,
    raceStartAtMs: r.raceStartAtMs,
    players: Array.from(r.players.values()).sort((a, b) => {
      if (a.rank > 0 && b.rank > 0) return a.rank - b.rank;
      if (a.rank > 0) return -1;
      if (b.rank > 0) return 1;
      return b.progressM - a.progressM;
    }),
    messages: r.messages.slice(-24),
  });

  const sendWs = (ws: WebSocket, type: string, payload: unknown) => {
    if (ws.readyState === WebSocket.OPEN) {
      ws.send(JSON.stringify({ type, payload }));
    }
  };

  const broadcastLobbyList = () => {
    const publicRooms = Array.from(rooms.values())
      .filter((r) => !r.isPrivate)
      .sort((a, b) => b.createdAtMs - a.createdAtMs)
      .map(serializeRoomSummary);

    for (const [ws] of sessions) {
      sendWs(ws, 'lobby:list', {
        rooms: publicRooms,
        connectedRiders: sessions.size,
      });
    }
  };

  const broadcastRoomState = (room: AuthoritativeRoom) => {
    const detail = serializeRoomDetail(room);
    for (const [ws, sess] of sessions) {
      if (sess.roomId === room.roomId) {
        sendWs(ws, 'room:state', detail);
      }
    }
  };

  const buildFriendPresenceEntry = (targetUid: string) => {
    let activeSession: ClientSession | null = null;
    for (const s of sessions.values()) {
      if (s.identified && s.uid === targetUid && s.ws.readyState === WebSocket.OPEN) {
        activeSession = s;
        break;
      }
    }
    if (!activeSession) {
      return { uid: targetUid, status: 'OFFLINE', roomId: '', roomCode: '', mode: '', trackLabel: '' };
    }
    const r = activeSession.roomId ? rooms.get(activeSession.roomId) : null;
    if (r) {
      return {
        uid: targetUid,
        status: 'IN_ROOM',
        roomId: r.roomId,
        roomCode: r.roomCode,
        mode: r.mode,
        trackLabel: r.trackLabel,
      };
    }
    return { uid: targetUid, status: 'ONLINE', roomId: '', roomCode: '', mode: '', trackLabel: '' };
  };

  const pushPresenceForUid = (targetUid: string) => {
    if (!targetUid || targetUid.startsWith('guest_')) return;
    const entry = buildFriendPresenceEntry(targetUid);
    for (const [ws, sess] of sessions) {
      if (sess.watchUids.has(targetUid)) {
        sendWs(ws, 'friends:presence', { friends: { [targetUid]: entry } });
      }
    }
  };

  const leaveRoom = (sess: ClientSession) => {
    if (!sess.roomId) return;
    const room = rooms.get(sess.roomId);
    sess.roomId = null;
    if (!room) {
      pushPresenceForUid(sess.uid);
      return;
    }

    room.players.delete(sess.uid);
    if (room.players.size === 0) {
      if (room.countdownTimer) clearTimeout(room.countdownTimer);
      if (room.countdownWaitTimer) clearTimeout(room.countdownWaitTimer);
      rooms.delete(room.roomId);
    } else {
      if (room.hostUid === sess.uid) {
        const nextHost = room.players.keys().next().value;
        if (nextHost) room.hostUid = nextHost;
      }
      broadcastRoomState(room);
      if (room.status === 'COUNTDOWN' && room.countdownStep === 0) {
        const allLoaded = Array.from(room.players.values()).every((x) => x.mapLoaded);
        if (allLoaded) {
          startCountdownLights(room);
        }
      }
    }
    pushPresenceForUid(sess.uid);
    broadcastLobbyList();
  };

  const finalizeIfComplete = (room: AuthoritativeRoom): boolean => {
    const activePlayers = Array.from(room.players.values());
    const finishedOrDQ = activePlayers.every((p) => p.finishTimeS > 0 || p.falseStart);
    if (activePlayers.length > 0 && finishedOrDQ) {
      room.status = 'FINISHED';
      room.countdownBanner = 'RACE OFFICIAL · RESULTS VALIDATED';
      return true;
    }
    return false;
  };

  const startCountdownLights = (room: AuthoritativeRoom) => {
    if (!rooms.has(room.roomId) || room.status !== 'COUNTDOWN' || room.countdownStep > 0) return;
    if (room.countdownWaitTimer) {
      clearTimeout(room.countdownWaitTimer);
      room.countdownWaitTimer = undefined;
    }
    if (room.countdownTimer) {
      clearTimeout(room.countdownTimer);
      room.countdownTimer = undefined;
    }

    const stepTick = () => {
      if (!rooms.has(room.roomId) || room.status !== 'COUNTDOWN') return;
      room.countdownStep += 1;
      if (room.countdownStep === 1) {
        room.countdownBanner = 'AMBER 1 · READY';
        broadcastRoomState(room);
        room.countdownTimer = setTimeout(stepTick, 650);
      } else if (room.countdownStep === 2) {
        room.countdownBanner = 'AMBER 2 · SET';
        broadcastRoomState(room);
        room.countdownTimer = setTimeout(stepTick, 650);
      } else if (room.countdownStep === 3) {
        room.countdownBanner = 'AMBER 3 · HOLD BRAKE';
        broadcastRoomState(room);
        room.countdownTimer = setTimeout(stepTick, 650);
      } else {
        room.status = 'RACING';
        room.raceStartAtMs = Date.now();
        room.countdownBanner = 'GREEN LIGHT · GO!';
        broadcastRoomState(room);
        broadcastLobbyList();
      }
    };

    room.countdownTimer = setTimeout(stepTick, 500);
  };

  const runCountdown = (room: AuthoritativeRoom) => {
    if (room.countdownTimer) {
      clearTimeout(room.countdownTimer);
      room.countdownTimer = undefined;
    }
    if (room.countdownWaitTimer) {
      clearTimeout(room.countdownWaitTimer);
      room.countdownWaitTimer = undefined;
    }
    room.status = 'COUNTDOWN';
    room.potMc = room.betAmountMc * Math.max(1, room.players.size);
    room.countdownStep = 0;
    room.raceStartAtMs = 0;
    room.countdownBanner = `WAITING FOR ALL RIDERS ON MAP (0/${room.players.size})...`;

    for (const p of room.players.values()) {
      p.mapLoaded = false;
      p.progressM = 0;
      p.speedKmh = 0;
      p.rpm = 1650;
      p.lap = 1;
      p.pos = [0, 0, 0];
      p.yaw = 0;
      p.falseStart = false;
      p.reactionTimeS = 0;
      p.finishTimeS = 0;
      p.trapSpeedKmh = 0;
      p.rank = 0;
      p.purseMc = 0;
    }

    broadcastRoomState(room);
    broadcastLobbyList();

    room.countdownWaitTimer = setTimeout(() => {
      startCountdownLights(room);
    }, 12000);
  };

  const joinRoomInternal = (sess: ClientSession, room: AuthoritativeRoom): boolean => {
    if (room.status === 'RACING' || room.status === 'COUNTDOWN') {
      sendWs(sess.ws, 'error', { message: 'Race is already underway in that room.' });
      return false;
    }
    if (!room.players.has(sess.uid) && room.players.size >= room.maxPlayers) {
      sendWs(sess.ws, 'error', { message: 'Selected room is full.' });
      return false;
    }
    if (sess.roomId && sess.roomId !== room.roomId) {
      leaveRoom(sess);
    }

    sess.roomId = room.roomId;
    room.players.set(sess.uid, {
      uid: sess.uid,
      playerId: sess.playerId,
      riderTag: sess.riderTag,
      bikeId: sess.bikeId,
      clientType: sess.clientType,
      ready: room.hostUid === sess.uid,
      mapLoaded: false,
      progressM: 0,
      speedKmh: 0,
      rpm: 1650,
      lap: 1,
      pos: [0, 0, 0],
      yaw: 0,
      falseStart: false,
      reactionTimeS: 0,
      finishTimeS: 0,
      trapSpeedKmh: 0,
      rank: 0,
      purseMc: 0,
      updatedAtMs: Date.now(),
    });

    broadcastRoomState(room);
    pushPresenceForUid(sess.uid);
    broadcastLobbyList();
    return true;
  };

  wss.on('connection', (ws) => {
    const session: ClientSession = {
      ws,
      uid: `guest_${Math.random().toString(36).slice(2, 10)}`,
      playerId: 'ML-GUEST-0000',
      riderTag: 'Rider',
      bikeId: 'kalye_125',
      clientType: 'web',
      identified: false,
      roomId: null,
      watchUids: new Set<string>(),
    };
    sessions.set(ws, session);

    sendWs(ws, 'lobby:list', {
      rooms: Array.from(rooms.values())
        .filter((r) => !r.isPrivate)
        .sort((a, b) => b.createdAtMs - a.createdAtMs)
        .map(serializeRoomSummary),
      connectedRiders: sessions.size,
    });

    ws.on('message', (rawData) => {
      let msg: { type?: string; payload?: Record<string, unknown> };
      try {
        msg = JSON.parse(rawData.toString()) as { type?: string; payload?: Record<string, unknown> };
      } catch {
        return;
      }

      const type = String(msg.type || '');
      const payload = (msg.payload && typeof msg.payload === 'object' ? msg.payload : {}) as Record<string, unknown>;

      if (type === 'auth:identify') {
        const cleanUid = String(payload.uid || session.uid).trim().slice(0, 128);
        const cleanPid = String(payload.playerId || session.playerId).trim().slice(0, 16);
        const cleanTag = String(payload.riderTag || session.riderTag).trim().slice(0, 24) || 'Rider';
        const bikeCandidate = String(payload.bikeId || session.bikeId).trim();
        session.uid = cleanUid || session.uid;
        session.playerId = cleanPid || session.playerId;
        session.riderTag = cleanTag;
        session.bikeId = VALID_BIKES.has(bikeCandidate) ? bikeCandidate : 'kalye_125';
        session.clientType = payload.clientType === 'godot' ? 'godot' : 'web';
        session.identified = !session.uid.startsWith('guest_');

        if (session.roomId) {
          const r = rooms.get(session.roomId);
          const p = r?.players.get(session.uid);
          if (r && p) {
            p.riderTag = session.riderTag;
            p.bikeId = session.bikeId;
            p.clientType = session.clientType;
            broadcastRoomState(r);
          }
        }
        pushPresenceForUid(session.uid);
        broadcastLobbyList();
        return;
      }

      if (type === 'friends:watch') {
        const listRaw = Array.isArray(payload.friendUids) ? payload.friendUids : [];
        const nextWatch = new Set<string>();
        const snapshot: Record<string, ReturnType<typeof buildFriendPresenceEntry>> = {};
        for (const item of listRaw.slice(0, 100)) {
          const fUid = String(item || '').trim().slice(0, 128);
          if (fUid && fUid !== session.uid) {
            nextWatch.add(fUid);
            snapshot[fUid] = buildFriendPresenceEntry(fUid);
          }
        }
        session.watchUids = nextWatch;
        sendWs(ws, 'friends:presence', { friends: snapshot });
        return;
      }

      if (type === 'room:invite') {
        const targetUid = String(payload.targetUid || '').trim().slice(0, 128);
        const room = session.roomId ? rooms.get(session.roomId) : null;
        if (!room || room.status !== 'OPEN') {
          sendWs(ws, 'error', { message: 'Create or open a waiting room before inviting a friend.' });
          return;
        }
        if (!targetUid) {
          sendWs(ws, 'error', { message: 'Missing friend UID to invite.' });
          return;
        }
        let delivered = 0;
        for (const [targetWs, targetSess] of sessions) {
          if (targetSess.identified && targetSess.uid === targetUid && targetWs.readyState === WebSocket.OPEN) {
            sendWs(targetWs, 'room:invite_received', {
              roomId: room.roomId,
              roomCode: room.roomCode,
              mode: room.mode,
              trackLabel: room.trackLabel,
              distanceM: room.distanceM,
              laps: room.laps,
              fromUid: session.uid,
              fromRiderTag: session.riderTag,
              fromPlayerId: session.playerId,
              bikeId: session.bikeId,
              enetHost: room.enetHost,
              enetPort: room.enetPort,
            });
            delivered++;
          }
        }
        sendWs(ws, 'room:invite_status', {
          targetUid,
          delivered: delivered > 0,
          roomCode: room.roomCode,
        });
        return;
      }

      if (type === 'room:create') {
        const modeRaw = String(payload.mode || 'DRAG_1V1');
        const mode: RoomMode =
          modeRaw === 'DRAG_ROOM' || modeRaw === 'MOTOCROSS' || modeRaw === 'CIRCUIT_GP'
            ? modeRaw
            : 'DRAG_1V1';
        const meta = resolveBoardMeta(mode, payload.boardKey, payload.distanceM, payload.laps);
        const betAmountMc = Math.max(0, Math.min(100000, Math.trunc(Number(payload.betAmountMc) || 0)));
        const payoutMode = sanitizePayoutMode(payload.payoutMode);
        const isPrivate = Boolean(payload.isPrivate);
        const reqMax = Math.trunc(Number(payload.maxPlayers) || (mode === 'DRAG_1V1' ? 2 : 4));
        const maxPlayers = mode === 'DRAG_1V1' ? 2 : Math.min(4, Math.max(2, reqMax));
        const enetHost = String(payload.enetHost || '').trim().slice(0, 64);
        const enetPort = Math.min(65535, Math.max(0, Math.trunc(Number(payload.enetPort) || 7777)));

        const roomId = `room_${Date.now().toString(36)}_${Math.random().toString(36).slice(2, 6)}`;
        let roomCode = generateRoomCode();
        while (Array.from(rooms.values()).some((existing) => existing.roomCode === roomCode)) {
          roomCode = generateRoomCode();
        }

        const room: AuthoritativeRoom = {
          roomId,
          roomCode,
          mode,
          boardKey: meta.boardKey,
          trackLabel: meta.trackLabel,
          distanceM: meta.distanceM,
          laps: meta.laps,
          betAmountMc,
          payoutMode,
          potMc: betAmountMc,
          isPrivate,
          maxPlayers,
          status: 'OPEN',
          hostUid: session.uid,
          enetHost,
          enetPort,
          countdownStep: 0,
          countdownBanner: 'WAITING FOR RIDERS TO READY UP',
          raceStartAtMs: 0,
          createdAtMs: Date.now(),
          players: new Map(),
          messages: [],
        };
        rooms.set(roomId, room);
        joinRoomInternal(session, room);
        return;
      }

      if (type === 'room:join') {
        const roomId = String(payload.roomId || '').trim();
        const roomCode = String(payload.roomCode || '').trim().toUpperCase();
        const target = roomId
          ? rooms.get(roomId)
          : Array.from(rooms.values()).find((r) => r.roomCode === roomCode);
        if (!target) {
          sendWs(ws, 'error', { message: 'Room not found or invite code expired.' });
          return;
        }
        joinRoomInternal(session, target);
        return;
      }

      if (type === 'room:quick_match') {
        const modeRaw = String(payload.mode || 'DRAG_1V1');
        const mode: RoomMode =
          modeRaw === 'DRAG_ROOM' || modeRaw === 'MOTOCROSS' || modeRaw === 'CIRCUIT_GP'
            ? modeRaw
            : 'DRAG_1V1';
        const meta = resolveBoardMeta(mode, payload.boardKey, payload.distanceM, payload.laps);
        const betAmountMc = Math.max(0, Math.min(100000, Math.trunc(Number(payload.betAmountMc) || 0)));
        const payoutMode = sanitizePayoutMode(payload.payoutMode);

        const candidate = Array.from(rooms.values()).find(
          (r) =>
            !r.isPrivate &&
            r.status === 'OPEN' &&
            r.mode === mode &&
            r.boardKey === meta.boardKey &&
            r.betAmountMc === betAmountMc &&
            r.players.size < r.maxPlayers
        );
        if (candidate) {
          joinRoomInternal(session, candidate);
          return;
        }

        const roomId = `room_${Date.now().toString(36)}_${Math.random().toString(36).slice(2, 6)}`;
        const room: AuthoritativeRoom = {
          roomId,
          roomCode: generateRoomCode(),
          mode,
          boardKey: meta.boardKey,
          trackLabel: meta.trackLabel,
          distanceM: meta.distanceM,
          laps: meta.laps,
          betAmountMc,
          payoutMode,
          potMc: betAmountMc,
          isPrivate: false,
          maxPlayers: mode === 'DRAG_1V1' ? 2 : 4,
          status: 'OPEN',
          hostUid: session.uid,
          enetHost: '',
          enetPort: 7777,
          countdownStep: 0,
          countdownBanner: 'MATCHMAKING OPEN · WAITING FOR OPPONENTS',
          raceStartAtMs: 0,
          createdAtMs: Date.now(),
          players: new Map(),
          messages: [],
        };
        rooms.set(roomId, room);
        joinRoomInternal(session, room);
        return;
      }

      if (type === 'room:update_settings') {
        const room = session.roomId ? rooms.get(session.roomId) : null;
        if (!room || room.hostUid !== session.uid || room.status !== 'OPEN') return;
        const modeRaw = String(payload.mode || room.mode);
        const mode: RoomMode =
          modeRaw === 'DRAG_ROOM' || modeRaw === 'MOTOCROSS' || modeRaw === 'CIRCUIT_GP'
            ? modeRaw
            : 'DRAG_1V1';
        const meta = resolveBoardMeta(mode, payload.boardKey, payload.distanceM, payload.laps);
        const nextBet = Math.max(0, Math.min(100000, Math.trunc(Number(payload.betAmountMc) ?? room.betAmountMc)));
        const nextPayout = sanitizePayoutMode(payload.payoutMode ?? room.payoutMode);
        const changedStakes = nextBet !== room.betAmountMc || mode !== room.mode || nextPayout !== room.payoutMode;
        room.mode = mode;
        room.boardKey = meta.boardKey;
        room.trackLabel = meta.trackLabel;
        room.distanceM = meta.distanceM;
        room.laps = meta.laps;
        room.betAmountMc = nextBet;
        room.payoutMode = nextPayout;
        room.potMc = nextBet * Math.max(1, room.players.size);
        if (changedStakes) {
          for (const p of room.players.values()) {
            p.ready = p.uid === room.hostUid;
          }
        }
        broadcastRoomState(room);
        broadcastLobbyList();
        return;
      }

      if (type === 'room:leave') {
        leaveRoom(session);
        return;
      }

      if (type === 'room:ready') {
        const room = session.roomId ? rooms.get(session.roomId) : null;
        if (!room || room.status !== 'OPEN') return;
        const p = room.players.get(session.uid);
        if (!p) return;
        const mcBal = Math.max(0, Math.trunc(Number(payload.mcBalance) || 0));
        const wantReady = typeof payload.ready === 'boolean' ? payload.ready : !p.ready;
        if (wantReady && room.betAmountMc > 0 && payload.mcBalance !== undefined && mcBal < room.betAmountMc) {
          sendWs(ws, 'error', { message: `Need ${room.betAmountMc} MC to bet in this room.` });
          p.ready = false;
          broadcastRoomState(room);
          return;
        }
        p.ready = wantReady;
        const bikeCandidate = String(payload.bikeId || '').trim();
        if (VALID_BIKES.has(bikeCandidate)) {
          p.bikeId = bikeCandidate;
          session.bikeId = bikeCandidate;
        }
        broadcastRoomState(room);
        return;
      }

      if (type === 'room:start') {
        const room = session.roomId ? rooms.get(session.roomId) : null;
        if (!room || room.hostUid !== session.uid) return;
        if (room.status !== 'OPEN') return;
        runCountdown(room);
        return;
      }

      if (type === 'room:reset') {
        const room = session.roomId ? rooms.get(session.roomId) : null;
        if (!room || room.hostUid !== session.uid) return;
        if (room.countdownTimer) clearTimeout(room.countdownTimer);
        if (room.countdownWaitTimer) clearTimeout(room.countdownWaitTimer);
        room.status = 'OPEN';
        room.countdownStep = 0;
        room.raceStartAtMs = 0;
        room.countdownBanner = 'WAITING FOR RIDERS TO READY UP';
        for (const p of room.players.values()) {
          p.ready = p.uid === room.hostUid;
          p.mapLoaded = false;
          p.progressM = 0;
          p.speedKmh = 0;
          p.rpm = 1650;
          p.lap = 1;
          p.pos = [0, 0, 0];
          p.yaw = 0;
          p.falseStart = false;
          p.reactionTimeS = 0;
          p.finishTimeS = 0;
          p.trapSpeedKmh = 0;
          p.rank = 0;
          p.purseMc = 0;
        }
        broadcastRoomState(room);
        broadcastLobbyList();
        return;
      }

      if (type === 'race:map_loaded') {
        const room = session.roomId ? rooms.get(session.roomId) : null;
        if (!room) return;
        const p = room.players.get(session.uid);
        if (!p) return;
        p.mapLoaded = true;
        if (room.status === 'COUNTDOWN' && room.countdownStep === 0) {
          const allPlayers = Array.from(room.players.values());
          const loadedCount = allPlayers.filter((x) => x.mapLoaded).length;
          room.countdownBanner = `WAITING FOR ALL RIDERS ON MAP (${loadedCount}/${allPlayers.length})...`;
          broadcastRoomState(room);
          if (allPlayers.length > 0 && loadedCount >= allPlayers.length) {
            startCountdownLights(room);
          }
        }
        return;
      }

      if (type === 'chat:send') {
        const room = session.roomId ? rooms.get(session.roomId) : null;
        if (!room) return;
        const text = String(payload.text || '').replace(/[\r\n\t]+/g, ' ').trim().slice(0, 120);
        if (!text) return;
        room.messages.push({
          id: `${Date.now()}_${Math.random().toString(36).slice(2, 6)}`,
          riderTag: session.riderTag,
          text,
          ts: Date.now(),
        });
        if (room.messages.length > 40) {
          room.messages = room.messages.slice(-40);
        }
        broadcastRoomState(room);
        return;
      }

      if (type === 'race:telemetry') {
        const room = session.roomId ? rooms.get(session.roomId) : null;
        if (!room) return;
        const p = room.players.get(session.uid);
        if (!p || p.falseStart || p.finishTimeS > 0) return;

        const now = Date.now();
        const progM = Math.max(0, Math.min(room.distanceM + 50, Number(payload.progressM) || 0));
        const spdKmh = Math.max(0, Math.min(280, Number(payload.speedKmh) || 0));
        const rpm = Math.max(1200, Math.min(15000, Number(payload.rpm) || 1650));
        const lap = Math.max(1, Math.min(room.laps, Math.trunc(Number(payload.lap) || 1)));

        if (room.status === 'COUNTDOWN') {
          if (room.countdownStep >= 1 && (progM > 0.35 || spdKmh > 3.0)) {
            p.falseStart = true;
            p.speedKmh = 0;
            p.rank = room.players.size;
            finalizeIfComplete(room);
            broadcastRoomState(room);
            broadcastLobbyList();
          }
          return;
        }

        if (room.status !== 'RACING') return;

        p.progressM = progM;
        p.speedKmh = spdKmh;
        p.rpm = rpm;
        p.lap = lap;
        if (Array.isArray(payload.pos) && payload.pos.length === 3) {
          const px = Math.max(-10000, Math.min(10000, Number(payload.pos[0]) || 0));
          const py = Math.max(-500, Math.min(2000, Number(payload.pos[1]) || 0));
          const pz = Math.max(-10000, Math.min(10000, Number(payload.pos[2]) || 0));
          p.pos = [px, py, pz];
        }
        if (payload.yaw !== undefined) {
          const yawVal = Number(payload.yaw);
          if (Number.isFinite(yawVal)) {
            p.yaw = yawVal;
          }
        }
        p.trapSpeedKmh = Math.max(p.trapSpeedKmh, spdKmh);
        p.updatedAtMs = now;

        if (p.reactionTimeS <= 0 && (progM > 0.2 || spdKmh > 2.5)) {
          const rawRx = (now - room.raceStartAtMs) / 1000;
          p.reactionTimeS = Number(Math.max(0.05, Math.min(9.99, rawRx)).toFixed(3));
        }

        if (progM >= room.distanceM && p.finishTimeS <= 0) {
          const minPlausibleS = Math.max(4.0, room.distanceM / 78.0); // ~280 km/h physics ceiling
          const measuredS = (now - room.raceStartAtMs) / 1000;
          const clientReportedS = Number(payload.clientFinishTimeS || 0);
          const chosenS =
            clientReportedS >= minPlausibleS && Math.abs(clientReportedS - measuredS) < 3.5
              ? clientReportedS
              : Math.max(minPlausibleS, measuredS);

          p.finishTimeS = Number(chosenS.toFixed(3));
          p.progressM = room.distanceM;
          const finishers = Array.from(room.players.values()).filter((x) => x.finishTimeS > 0 && !x.falseStart);
          p.rank = finishers.length;
          p.purseMc = computeBasePurseMc(room, p.rank);
          const completed = finalizeIfComplete(room);
          broadcastRoomState(room);
          if (completed) {
            broadcastLobbyList();
          }
          return;
        }

        broadcastRoomState(room);
      }
    });

    ws.on('close', () => {
      const closedUid = session.uid;
      session.identified = false;
      leaveRoom(session);
      sessions.delete(ws);
      pushPresenceForUid(closedUid);
      broadcastLobbyList();
    });
  });

  app.get('/api/health', (_req, res) => {
    res.json({
      ok: true,
      phase: 10,
      godotProjectPresent: fs.existsSync(GODOT_ROOT),
      activeMultiplayerRooms: rooms.size,
      connectedRiders: sessions.size,
    });
  });

  app.get('/api/config/public', (req, res) => {
    const host = req.get('x-forwarded-host') || req.get('host') || '127.0.0.1:3000';
    const proto = (req.get('x-forwarded-proto') || req.protocol || 'https').split(',')[0].trim();
    const wsProto = proto === 'http' ? 'ws' : 'wss';
    res.json({
      projectId: firebasePublicConfig.projectId,
      apiKey: firebasePublicConfig.apiKey,
      firestoreDatabaseId: firebasePublicConfig.firestoreDatabaseId,
      wsPreset: `${wsProto}://${host}/ws/multiplayer`,
      wsPresetDev: 'wss://ais-dev-lef5yvdvogwhifpikjmkz2-31543915213.asia-east1.run.app/ws/multiplayer',
      wsPresetPre: 'wss://ais-pre-lef5yvdvogwhifpikjmkz2-31543915213.asia-east1.run.app/ws/multiplayer',
    });
  });

  app.post('/api/godot-auth/session', (_req, res) => {
    pruneAuthSessions();
    if (authSessions.size > 500) {
      res.status(429).json({ error: 'Too many active Godot sign-in sessions. Retry in a moment.' });
      return;
    }
    const sessionId = `gauth_${crypto.randomBytes(12).toString('hex')}`;
    const claimSecret = crypto.randomBytes(20).toString('hex');
    const now = Date.now();
    const expiresAtMs = now + 5 * 60 * 1000;
    authSessions.set(sessionId, {
      sessionId,
      claimSecret,
      createdAtMs: now,
      expiresAtMs,
      status: 'pending',
      payload: null,
    });
    res.json({ sessionId, claimSecret, expiresAtMs });
  });

  app.post('/api/godot-auth/complete', (req, res) => {
    pruneAuthSessions();
    const body = (req.body && typeof req.body === 'object' ? req.body : {}) as Record<string, unknown>;
    const sessionId = String(body.sessionId || '').trim();
    const entry = authSessions.get(sessionId);
    if (!entry || entry.expiresAtMs <= Date.now()) {
      res.status(404).json({ error: 'Godot sign-in session expired or not found.' });
      return;
    }
    if (entry.status === 'ready') {
      res.status(409).json({ error: 'Godot sign-in session has already been completed.' });
      return;
    }

    const uid = String(body.uid || '').trim().slice(0, 128);
    const email = String(body.email || '').trim().slice(0, 254);
    const displayName = String(body.displayName || '').trim().slice(0, 80) || 'MOTO LIFE Rider';
    const idToken = String(body.idToken || '').trim();
    const refreshToken = String(body.refreshToken || '').trim();
    const playerId = String(body.playerId || '').trim().slice(0, 16);
    const riderTag = String(body.riderTag || '').trim().slice(0, 24) || 'Manila Rider';
    const activeBikeId = String(body.activeBikeId || 'kalye_125').trim();
    const mcBalance = Math.max(0, Math.min(100000000, Math.trunc(Number(body.mcBalance) || 0)));
    const ownedBikes = Array.isArray(body.ownedBikes)
      ? body.ownedBikes.filter((x): x is string => typeof x === 'string' && x.length <= 32).slice(0, 32)
      : ['kalye_125', 'aero_155', 'bullets_150', 'mx_250', 'gp_150'];
    const ownedParts = Array.isArray(body.ownedParts)
      ? body.ownedParts.filter((x): x is string => typeof x === 'string' && x.length <= 64).slice(0, 300)
      : [];

    if (!uid || !idToken || !refreshToken || !playerId.startsWith('ML-')) {
      res.status(400).json({ error: 'Incomplete verified Google Firebase credentials.' });
      return;
    }

    entry.status = 'ready';
    entry.payload = {
      uid,
      email,
      displayName,
      idToken,
      refreshToken,
      playerId,
      riderTag,
      activeBikeId: VALID_BIKES.has(activeBikeId) ? activeBikeId : 'kalye_125',
      mcBalance,
      ownedBikes,
      ownedParts,
    };
    res.json({ ok: true });
  });

  app.get('/api/godot-auth/session/:id', (req, res) => {
    pruneAuthSessions();
    const sessionId = String(req.params.id || '').trim();
    const secret = String(req.query.secret || '').trim();
    const entry = authSessions.get(sessionId);
    if (!entry || entry.expiresAtMs <= Date.now()) {
      res.status(404).json({ error: 'Session expired or not found.' });
      return;
    }
    if (!secret || secret.length !== entry.claimSecret.length || !crypto.timingSafeEqual(Buffer.from(secret), Buffer.from(entry.claimSecret))) {
      res.status(403).json({ error: 'Invalid claim secret.' });
      return;
    }
    if (entry.status !== 'ready' || !entry.payload) {
      res.json({ status: 'pending' });
      return;
    }
    const payload = entry.payload;
    authSessions.delete(sessionId);
    res.json({ status: 'ready', account: payload });
  });

  app.get('/api/multiplayer/rooms', (_req, res) => {
    const publicRooms = Array.from(rooms.values())
      .filter((r) => !r.isPrivate)
      .sort((a, b) => b.createdAtMs - a.createdAtMs)
      .map(serializeRoomSummary);
    res.json({ rooms: publicRooms, connectedRiders: sessions.size });
  });

  app.get('/api/multiplayer/rooms/:code', (req, res) => {
    const code = String(req.params.code || '').trim().toUpperCase();
    const room = Array.from(rooms.values()).find((r) => r.roomCode === code);
    if (!room) {
      res.status(404).json({ error: 'Room code not found' });
      return;
    }
    res.json({ room: serializeRoomSummary(room) });
  });

  app.get('/api/godot/files', (_req, res) => {
    try {
      const files: GodotFileEntry[] = [];
      walkGodotProject(GODOT_ROOT, GODOT_ROOT, files);
      res.json({ root: 'godot_project', files });
    } catch (err) {
      res.status(500).json({ error: err instanceof Error ? err.message : 'Failed to list Godot files' });
    }
  });

  app.get('/api/godot/file', (req, res) => {
    const requested = typeof req.query.path === 'string' ? req.query.path : '';
    if (!requested) {
      res.status(400).json({ error: 'Missing path query parameter' });
      return;
    }
    const resolved = path.resolve(GODOT_ROOT, requested);
    if (!resolved.startsWith(GODOT_ROOT + path.sep) && resolved !== GODOT_ROOT) {
      res.status(403).json({ error: 'Invalid file path' });
      return;
    }
    if (!fs.existsSync(resolved) || !fs.statSync(resolved).isFile()) {
      res.status(404).json({ error: 'File not found' });
      return;
    }
    const content = fs.readFileSync(resolved, 'utf8');
    res.json({ path: requested, content });
  });

  app.get('/api/godot/download-zip', (_req, res) => {
    try {
      const files: GodotFileEntry[] = [];
      walkGodotProject(GODOT_ROOT, GODOT_ROOT, files);
      const zipBuffer = buildZipBuffer(GODOT_ROOT, files);
      res.setHeader('Content-Type', 'application/zip');
      res.setHeader('Content-Disposition', 'attachment; filename="moto-life-phase10-release-godot4.zip"');
      res.setHeader('Content-Length', String(zipBuffer.length));
      res.send(zipBuffer);
    } catch (err) {
      res.status(500).json({ error: err instanceof Error ? err.message : 'Failed to package Godot project' });
    }
  });

  if (process.env.NODE_ENV !== 'production') {
    const { createServer: createViteServer } = await import('vite');
    const vite = await createViteServer({
      server: { middlewareMode: true },
      appType: 'spa',
    });
    app.use(vite.middlewares);
  } else {
    const distPath = path.resolve(__dirname, 'dist');
    app.use(express.static(distPath));
    app.get('*', (_req, res) => {
      res.sendFile(path.join(distPath, 'index.html'));
    });
  }

  const port = Number(process.env.PORT) || 3000;
  httpServer.listen(port, '0.0.0.0', () => {
    console.log(`MOTO LIFE Workbench & Multiplayer Server listening on http://0.0.0.0:${port}`);
  });
}

startServer();
