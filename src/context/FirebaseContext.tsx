import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useState,
  type ReactNode,
} from 'react';
import {
  onAuthStateChanged,
  signInWithPopup,
  signOut,
  type User,
} from 'firebase/auth';
import {
  collection,
  doc,
  getDoc,
  limit,
  onSnapshot,
  query,
  runTransaction,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
  type Timestamp,
} from 'firebase/firestore';
import {
  auth,
  db,
  googleProvider,
  handleFirestoreError,
  OperationType,
  testConnection,
} from '../firebase';
import { AFTERMARKET_PARTS, DEALERSHIP_BIKES } from '../data/dealershipCatalog';

export const VALID_BIKE_IDS = [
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
] as const;

export type ValidBikeId = (typeof VALID_BIKE_IDS)[number];

export type McTxType =
  | 'RACE_REWARD'
  | 'BIKE_PURCHASE'
  | 'PART_PURCHASE'
  | 'PART_SALE'
  | 'DAILY_BONUS'
  | 'OFFLINE_SYNC'
  | 'LOAD_VERIFIED'
  | 'ADMIN_CORRECTION';

export type AdminRole = 'super_admin' | 'admin' | null;
export type PaymentMethod = 'GCASH' | 'MAYA' | 'BANK_TRANSFER';
export type LoadRequestStatus = 'PENDING' | 'APPROVED' | 'REJECTED';
export type AuditAction =
  | 'APPROVE_LOAD'
  | 'REJECT_LOAD'
  | 'PUBLISH_RATE'
  | 'WALLET_CORRECTION'
  | 'GRANT_ADMIN'
  | 'REVOKE_ADMIN';

export const VALID_BOARD_KEYS = [
  'DRAG_201',
  'DRAG_402',
  'DRAG_805',
  'DRAG_1000',
  'DRAG_2000',
  'MX_PAMPANGA',
  'MX_CORDILLERA',
  'GP_CLARK',
  'GP_BATANGAS',
] as const;

export type BoardKey = (typeof VALID_BOARD_KEYS)[number];
export type LeaderboardSourceMode = 'ONLINE_ROOM' | 'SOLO_TRIAL' | 'GODOT_SYNC';
export type CloudRoomMode = 'DRAG_1V1' | 'DRAG_ROOM' | 'MOTOCROSS' | 'CIRCUIT_GP';
export type CloudRoomStatus = 'OPEN' | 'COUNTDOWN' | 'RACING' | 'FINISHED' | 'CLOSED';
export type CloudPayoutMode = 'WINNER_ALL' | 'TOP_2' | 'TOP_3' | 'TOP_4';

export interface McLedgerEntry {
  txId: string;
  uid: string;
  playerId: string;
  txType: McTxType;
  amount: number;
  balanceBefore: number;
  balanceAfter: number;
  description: string;
  sourceDevice: string;
  createdAt?: Timestamp;
}

export interface PlayerPublicProfile {
  uid: string;
  playerId: string;
  riderTag: string;
  activeBikeId: ValidBikeId;
  bestDrag402s: number;
  createdAt?: Timestamp;
  updatedAt?: Timestamp;
}

export interface PlayerPrivateAccount {
  uid: string;
  email: string;
  displayName: string;
  photoUrl: string;
  playerId: string;
  role: 'player';
  mcBalance: number;
  ownedBikes: string[];
  syncedFromDevice: string;
  createdAt?: Timestamp;
  updatedAt?: Timestamp;
}

export interface AdminUserRecord {
  uid: string;
  email: string;
  role: 'admin' | 'super_admin';
  grantedByUid: string;
  createdAt?: Timestamp;
  updatedAt?: Timestamp;
}

export interface EconomyRateVersion {
  versionId: string;
  versionNumber: number;
  phpToMcRate: number;
  minLoadPhp: number;
  maxLoadPhp: number;
  notes: string;
  createdByUid: string;
  createdByEmail: string;
  createdAt?: Timestamp;
}

export interface EconomyActiveConfig {
  activeVersionId: string;
  versionNumber: number;
  phpToMcRate: number;
  minLoadPhp: number;
  maxLoadPhp: number;
  updatedByUid: string;
  updatedAt?: Timestamp;
}

export interface LoadRequestRecord {
  requestId: string;
  uid: string;
  playerId: string;
  riderTag: string;
  paymentMethod: PaymentMethod;
  referenceNumber: string;
  phpAmount: number;
  rateVersionId: string;
  phpToMcRate: number;
  expectedMcAmount: number;
  status: LoadRequestStatus;
  reviewedByUid: string;
  reviewNote: string;
  createdAt?: Timestamp;
  updatedAt?: Timestamp;
}

export interface AdminAuditLogRecord {
  logId: string;
  action: AuditAction;
  adminUid: string;
  adminEmail: string;
  targetUid: string;
  targetPlayerId: string;
  deltaMc: number;
  summary: string;
  createdAt?: Timestamp;
}

export interface InventoryItemRecord {
  itemId: string;
  uid: string;
  itemKind: 'BIKE' | 'PART';
  category: string;
  displayName: string;
  priceMc: number;
  acquiredVia: 'STARTER' | 'DEALERSHIP' | 'WORKSHOP';
  txId: string;
  createdAt?: Timestamp;
}

export interface LeaderboardEntryRecord {
  entryId: string;
  uid: string;
  playerId: string;
  riderTag: string;
  boardKey: BoardKey;
  bikeId: ValidBikeId;
  bestTimeS: number;
  trapSpeedKmh: number;
  reactionTimeS: number;
  sourceMode: LeaderboardSourceMode;
  verifiedRoomCode: string;
  createdAt?: Timestamp;
  updatedAt?: Timestamp;
}

export interface MultiplayerRoomCloudRecord {
  roomId: string;
  roomCode: string;
  hostUid: string;
  hostPlayerId: string;
  hostRiderTag: string;
  mode: CloudRoomMode;
  boardKey: BoardKey;
  trackLabel: string;
  distanceM: number;
  laps: number;
  isPrivate: boolean;
  maxPlayers: number;
  playerCount: number;
  betAmountMc: number;
  payoutMode: CloudPayoutMode;
  status: CloudRoomStatus;
  enetHost: string;
  enetPort: number;
  createdAt?: Timestamp;
  updatedAt?: Timestamp;
}

export interface AndroidReleaseConfig {
  docId: 'android';
  versionLabel: string;
  apkUrl: string;
  testerNotes: string;
  updatedByUid: string;
  updatedAt?: Timestamp;
}

export interface McTxInput {
  txId?: string;
  txType: McTxType;
  amount: number;
  description: string;
  sourceDevice?: string;
}

interface FirebaseContextValue {
  user: User | null;
  authReady: boolean;
  isConnected: boolean;
  publicProfile: PlayerPublicProfile | null;
  privateAccount: PlayerPrivateAccount | null;
  ledgerEntries: McLedgerEntry[];
  inventoryItems: InventoryItemRecord[];
  leaderboardEntries: LeaderboardEntryRecord[];
  cloudRooms: MultiplayerRoomCloudRecord[];
  adminRole: AdminRole;
  activeRateConfig: EconomyActiveConfig | null;
  androidReleaseConfig: AndroidReleaseConfig | null;
  rateVersions: EconomyRateVersion[];
  myLoadRequests: LoadRequestRecord[];
  allLoadRequests: LoadRequestRecord[];
  adminUsers: AdminUserRecord[];
  auditLogs: AdminAuditLogRecord[];
  allPlayersPublic: PlayerPublicProfile[];
  busy: boolean;
  statusMessage: string | null;
  errorMessage: string | null;
  signInWithGoogle: () => Promise<void>;
  signOutAccount: () => Promise<void>;
  updateRiderProfile: (updates: {
    riderTag?: string;
    activeBikeId?: ValidBikeId;
    mcBalance?: number;
    bestDrag402s?: number;
    ownedBikes?: string[];
    syncedFromDevice?: string;
  }) => Promise<boolean>;
  executeMcTransaction: (input: McTxInput) => Promise<'applied' | 'duplicate' | 'rejected'>;
  claimDailyBonus: () => Promise<boolean>;
  submitLoadRequest: (input: {
    paymentMethod: PaymentMethod;
    referenceNumber: string;
    phpAmount: number;
  }) => Promise<boolean>;
  publishRateVersion: (input: {
    phpToMcRate: number;
    minLoadPhp: number;
    maxLoadPhp: number;
    notes: string;
  }) => Promise<boolean>;
  publishAndroidRelease: (input: {
    versionLabel: string;
    apkUrl: string;
    testerNotes: string;
  }) => Promise<boolean>;
  reviewLoadRequest: (input: {
    requestId: string;
    approve: boolean;
    reviewNote: string;
  }) => Promise<boolean>;
  applyWalletCorrection: (input: {
    targetUid: string;
    deltaMc: number;
    reason: string;
  }) => Promise<boolean>;
  grantAdminRole: (input: {
    targetUid: string;
    targetEmail: string;
    role: 'admin' | 'super_admin';
  }) => Promise<boolean>;
  revokeAdminRole: (input: { targetUid: string; targetEmail: string }) => Promise<boolean>;
  purchaseBike: (bikeId: ValidBikeId) => Promise<boolean>;
  purchasePart: (partId: string) => Promise<boolean>;
  sellPart: (partId: string) => Promise<boolean>;
  setActiveBike: (bikeId: ValidBikeId) => Promise<boolean>;
  submitLeaderboardEntry: (input: {
    boardKey: BoardKey;
    bikeId: ValidBikeId;
    bestTimeS: number;
    trapSpeedKmh: number;
    reactionTimeS: number;
    sourceMode: LeaderboardSourceMode;
    verifiedRoomCode?: string;
  }) => Promise<'saved' | 'not_faster' | 'rejected'>;
  registerCloudRoom: (input: {
    roomId: string;
    roomCode: string;
    mode: CloudRoomMode;
    boardKey?: BoardKey;
    trackLabel: string;
    distanceM: number;
    laps?: number;
    isPrivate: boolean;
    maxPlayers: number;
    betAmountMc?: number;
    payoutMode?: CloudPayoutMode;
    enetHost?: string;
    enetPort?: number;
  }) => Promise<boolean>;
  closeCloudRoom: (roomId: string) => Promise<void>;
  buildGodotAccountJson: () => string;
  importGodotSyncJson: (rawJson: string) => Promise<boolean>;
}

const FirebaseContext = createContext<FirebaseContextValue | null>(null);

const BOOTSTRAP_SUPER_ADMIN_EMAIL = 'juvelvillamero@gmail.com';
const RIDER_TAG_REGEX = /^[a-zA-Z0-9 _-]+$/;
const VALID_ID_REGEX = /^[a-zA-Z0-9_-]{4,64}$/;
const VALID_UID_REGEX = /^[a-zA-Z0-9_-]{1,128}$/;
const REF_NUM_REGEX = /^[a-zA-Z0-9_-]{4,48}$/;
const PLAYER_ID_CHARS = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const VALID_TX_TYPES: readonly McTxType[] = [
  'RACE_REWARD',
  'BIKE_PURCHASE',
  'PART_PURCHASE',
  'PART_SALE',
  'DAILY_BONUS',
  'OFFLINE_SYNC',
  'LOAD_VERIFIED',
  'ADMIN_CORRECTION',
];

function generatePlayerId(): string {
  const seg = () =>
    Array.from({ length: 4 }, () =>
      PLAYER_ID_CHARS[Math.floor(Math.random() * PLAYER_ID_CHARS.length)]
    ).join('');
  return `ML-${seg()}-${seg()}`;
}

function generateId(prefix = 'id'): string {
  const rand = Math.floor(1000 + Math.random() * 9000);
  return `${prefix}_${Date.now()}_${rand}`;
}

function sanitizeRiderTag(raw: string | null | undefined): string {
  const cleaned = (raw || 'Manila Rider')
    .replace(/[^a-zA-Z0-9 _-]/g, '')
    .trim()
    .slice(0, 24);
  return cleaned.length >= 3 ? cleaned : 'Manila Rider';
}

function sanitizeBikeId(raw: unknown): ValidBikeId {
  if (typeof raw === 'string' && (VALID_BIKE_IDS as readonly string[]).includes(raw)) {
    return raw as ValidBikeId;
  }
  return 'kalye_125';
}

function sanitizeTxType(raw: unknown): McTxType {
  if (typeof raw === 'string' && (VALID_TX_TYPES as readonly string[]).includes(raw)) {
    return raw as McTxType;
  }
  return 'OFFLINE_SYNC';
}

export function FirebaseProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<User | null>(null);
  const [authReady, setAuthReady] = useState(false);
  const [isConnected, setIsConnected] = useState(true);
  const [publicProfile, setPublicProfile] = useState<PlayerPublicProfile | null>(null);
  const [privateAccount, setPrivateAccount] = useState<PlayerPrivateAccount | null>(null);
  const [ledgerEntries, setLedgerEntries] = useState<McLedgerEntry[]>([]);
  const [inventoryItems, setInventoryItems] = useState<InventoryItemRecord[]>([]);
  const [leaderboardEntries, setLeaderboardEntries] = useState<LeaderboardEntryRecord[]>([]);
  const [cloudRooms, setCloudRooms] = useState<MultiplayerRoomCloudRecord[]>([]);
  const [adminDoc, setAdminDoc] = useState<AdminUserRecord | null>(null);
  const [activeRateConfig, setActiveRateConfig] = useState<EconomyActiveConfig | null>(null);
  const [androidReleaseConfig, setAndroidReleaseConfig] = useState<AndroidReleaseConfig | null>(null);
  const [rateVersions, setRateVersions] = useState<EconomyRateVersion[]>([]);
  const [myLoadRequests, setMyLoadRequests] = useState<LoadRequestRecord[]>([]);
  const [allLoadRequests, setAllLoadRequests] = useState<LoadRequestRecord[]>([]);
  const [adminUsers, setAdminUsers] = useState<AdminUserRecord[]>([]);
  const [auditLogs, setAuditLogs] = useState<AdminAuditLogRecord[]>([]);
  const [allPlayersPublic, setAllPlayersPublic] = useState<PlayerPublicProfile[]>([]);
  const [busy, setBusy] = useState(false);
  const [statusMessage, setStatusMessage] = useState<string | null>(null);
  const [errorMessage, setErrorMessage] = useState<string | null>(null);
  const [fatalError, setFatalError] = useState<Error | null>(null);

  if (fatalError) {
    throw fatalError;
  }

  const isBootstrapSuperAdmin = Boolean(
    user?.emailVerified && user?.email === BOOTSTRAP_SUPER_ADMIN_EMAIL
  );
  const adminRole: AdminRole = isBootstrapSuperAdmin
    ? 'super_admin'
    : adminDoc?.role ?? null;

  useEffect(() => {
    testConnection().then((ok) => setIsConnected(ok));
  }, []);

  useEffect(() => {
    const unsub = onAuthStateChanged(auth, (nextUser) => {
      setUser(nextUser);
      setAuthReady(true);
      if (!nextUser) {
        setPublicProfile(null);
        setPrivateAccount(null);
        setLedgerEntries([]);
        setInventoryItems([]);
        setLeaderboardEntries([]);
        setCloudRooms([]);
        setAdminDoc(null);
        setActiveRateConfig(null);
        setAndroidReleaseConfig(null);
        setRateVersions([]);
        setMyLoadRequests([]);
        setAllLoadRequests([]);
        setAdminUsers([]);
        setAuditLogs([]);
        setAllPlayersPublic([]);
      }
    });
    return () => unsub();
  }, []);

  const ensurePlayerDocs = useCallback(async (authUser: User) => {
    if (!authUser.emailVerified || !authUser.email) {
      setErrorMessage('Google account email must be verified to register a rider profile.');
      return;
    }

    const pubPath = `players_public/${authUser.uid}`;
    const privPath = `players_private/${authUser.uid}`;
    const pubRef = doc(db, 'players_public', authUser.uid);
    const privRef = doc(db, 'players_private', authUser.uid);

    let pubSnap;
    try {
      pubSnap = await getDoc(pubRef);
    } catch (err) {
      handleFirestoreError(err, OperationType.GET, pubPath);
    }

    let privSnap;
    try {
      privSnap = await getDoc(privRef);
    } catch (err) {
      handleFirestoreError(err, OperationType.GET, privPath);
    }

    const existingPlayerId =
      (pubSnap.exists() && typeof pubSnap.data().playerId === 'string'
        ? pubSnap.data().playerId
        : null) ||
      (privSnap.exists() && typeof privSnap.data().playerId === 'string'
        ? privSnap.data().playerId
        : null) ||
      generatePlayerId();

    let pubTag = sanitizeRiderTag(authUser.displayName);
    let pubBike: ValidBikeId = 'kalye_125';

    if (!pubSnap.exists()) {
      try {
        await setDoc(pubRef, {
          uid: authUser.uid,
          playerId: existingPlayerId,
          riderTag: pubTag,
          activeBikeId: pubBike,
          bestDrag402s: 0,
          createdAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        });
      } catch (err) {
        handleFirestoreError(err, OperationType.CREATE, pubPath);
      }
    } else {
      const pData = pubSnap.data();
      pubTag = sanitizeRiderTag(typeof pData.riderTag === 'string' ? pData.riderTag : authUser.displayName);
      pubBike = sanitizeBikeId(pData.activeBikeId);
    }

    const dirRef = doc(db, 'player_directory', existingPlayerId);
    try {
      const dirSnap = await getDoc(dirRef);
      if (!dirSnap.exists()) {
        await setDoc(dirRef, {
          playerId: existingPlayerId,
          uid: authUser.uid,
          riderTag: pubTag,
          activeBikeId: pubBike,
          updatedAt: serverTimestamp(),
        });
      }
    } catch {
      // Directory entry sync is best-effort if existingPlayerId index collides
    }

    if (!privSnap.exists()) {
      const displayName =
        (authUser.displayName || 'MOTO LIFE Rider').trim().slice(0, 80) || 'MOTO LIFE Rider';
      const photoUrl = (authUser.photoURL || '').slice(0, 512);
      try {
        await setDoc(privRef, {
          uid: authUser.uid,
          email: authUser.email.slice(0, 254),
          displayName,
          photoUrl,
          playerId: existingPlayerId,
          role: 'player',
          mcBalance: 150000,
          ownedBikes: ['kalye_125', 'aero_155', 'bullets_150', 'mx_250', 'gp_150'],
          syncedFromDevice: 'web-workbench',
          createdAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        });
      } catch (err) {
        handleFirestoreError(err, OperationType.CREATE, privPath);
      }
    }

    // Bootstrap Super Admin registry & default PHP-to-MC v1 rate if missing
    if (authUser.email === BOOTSTRAP_SUPER_ADMIN_EMAIL) {
      const adminRef = doc(db, 'admins', authUser.uid);
      const adminPath = `admins/${authUser.uid}`;
      try {
        const adminSnap = await getDoc(adminRef);
        if (!adminSnap.exists()) {
          await setDoc(adminRef, {
            uid: authUser.uid,
            email: authUser.email.slice(0, 254),
            role: 'super_admin',
            grantedByUid: authUser.uid,
            createdAt: serverTimestamp(),
            updatedAt: serverTimestamp(),
          });
        }
      } catch (err) {
        handleFirestoreError(err, OperationType.WRITE, adminPath);
      }

      const activeRateRef = doc(db, 'economy_config', 'active');
      try {
        const activeRateSnap = await getDoc(activeRateRef);
        if (!activeRateSnap.exists()) {
          const v1Id = 'rate_v1';
          const v1Ref = doc(db, 'economy_rate_versions', v1Id);
          await runTransaction(db, async (tx) => {
            const check = await tx.get(activeRateRef);
            if (check.exists()) return;
            tx.set(v1Ref, {
              versionId: v1Id,
              versionNumber: 1,
              phpToMcRate: 100,
              minLoadPhp: 50,
              maxLoadPhp: 5000,
              notes: 'Initial launch rate: 1 PHP = 100 MC',
              createdByUid: authUser.uid,
              createdByEmail: authUser.email || BOOTSTRAP_SUPER_ADMIN_EMAIL,
              createdAt: serverTimestamp(),
            });
            tx.set(activeRateRef, {
              activeVersionId: v1Id,
              versionNumber: 1,
              phpToMcRate: 100,
              minLoadPhp: 50,
              maxLoadPhp: 5000,
              updatedByUid: authUser.uid,
              updatedAt: serverTimestamp(),
            });
          });
        }
      } catch (err) {
        handleFirestoreError(err, OperationType.WRITE, 'economy_config/active');
      }
    }
  }, []);

  useEffect(() => {
    if (!authReady || !user) return;

    let cancelled = false;
    setBusy(true);
    setErrorMessage(null);

    ensurePlayerDocs(user)
      .catch((err: unknown) => {
        if (!cancelled) {
          setFatalError(err instanceof Error ? err : new Error(String(err)));
        }
      })
      .finally(() => {
        if (!cancelled) setBusy(false);
      });

    const pubPath = `players_public/${user.uid}`;
    const privPath = `players_private/${user.uid}`;
    const ledgerPath = `players_private/${user.uid}/mc_ledger`;
    const adminSelfPath = `admins/${user.uid}`;

    const unsubPub = onSnapshot(
      doc(db, 'players_public', user.uid),
      (snap) => {
        if (snap.exists()) setPublicProfile(snap.data() as PlayerPublicProfile);
      },
      (err) => {
        try {
          handleFirestoreError(err, OperationType.GET, pubPath);
        } catch (wrapped) {
          setFatalError(wrapped instanceof Error ? wrapped : new Error(String(wrapped)));
        }
      }
    );

    const unsubPriv = onSnapshot(
      doc(db, 'players_private', user.uid),
      (snap) => {
        if (snap.exists()) setPrivateAccount(snap.data() as PlayerPrivateAccount);
      },
      (err) => {
        try {
          handleFirestoreError(err, OperationType.GET, privPath);
        } catch (wrapped) {
          setFatalError(wrapped instanceof Error ? wrapped : new Error(String(wrapped)));
        }
      }
    );

    const unsubLedger = onSnapshot(
      query(
        collection(db, 'players_private', user.uid, 'mc_ledger'),
        where('uid', '==', user.uid),
        limit(50)
      ),
      (snap) => {
        const rows = snap.docs
          .map((d) => d.data() as McLedgerEntry)
          .sort((a, b) => (b.createdAt?.toMillis?.() ?? 0) - (a.createdAt?.toMillis?.() ?? 0));
        setLedgerEntries(rows);
      },
      (err) => {
        try {
          handleFirestoreError(err, OperationType.LIST, ledgerPath);
        } catch (wrapped) {
          setFatalError(wrapped instanceof Error ? wrapped : new Error(String(wrapped)));
        }
      }
    );

    const unsubAdminSelf = onSnapshot(
      doc(db, 'admins', user.uid),
      (snap) => {
        setAdminDoc(snap.exists() ? (snap.data() as AdminUserRecord) : null);
      },
      (err) => {
        try {
          handleFirestoreError(err, OperationType.GET, adminSelfPath);
        } catch (wrapped) {
          setFatalError(wrapped instanceof Error ? wrapped : new Error(String(wrapped)));
        }
      }
    );

    const unsubActiveRate = onSnapshot(
      doc(db, 'economy_config', 'active'),
      (snap) => {
        setActiveRateConfig(snap.exists() ? (snap.data() as EconomyActiveConfig) : null);
      },
      (err) => {
        try {
          handleFirestoreError(err, OperationType.GET, 'economy_config/active');
        } catch (wrapped) {
          setFatalError(wrapped instanceof Error ? wrapped : new Error(String(wrapped)));
        }
      }
    );

    const unsubReleaseConfig = user.emailVerified
      ? onSnapshot(
          doc(db, 'release_config', 'android'),
          (snap) => {
            setAndroidReleaseConfig(snap.exists() ? (snap.data() as AndroidReleaseConfig) : null);
          },
          (err) => {
            try {
              handleFirestoreError(err, OperationType.GET, 'release_config/android');
            } catch (wrapped) {
              setFatalError(wrapped instanceof Error ? wrapped : new Error(String(wrapped)));
            }
          }
        )
      : () => undefined;

    const unsubRateVersions = onSnapshot(
      query(collection(db, 'economy_rate_versions'), where('versionNumber', '>=', 1), limit(25)),
      (snap) => {
        const rows = snap.docs
          .map((d) => d.data() as EconomyRateVersion)
          .sort((a, b) => b.versionNumber - a.versionNumber);
        setRateVersions(rows);
      },
      (err) => {
        try {
          handleFirestoreError(err, OperationType.LIST, 'economy_rate_versions');
        } catch (wrapped) {
          setFatalError(wrapped instanceof Error ? wrapped : new Error(String(wrapped)));
        }
      }
    );

    const unsubMyLoads = onSnapshot(
      query(collection(db, 'load_requests'), where('uid', '==', user.uid), limit(30)),
      (snap) => {
        const rows = snap.docs
          .map((d) => d.data() as LoadRequestRecord)
          .sort((a, b) => (b.createdAt?.toMillis?.() ?? 0) - (a.createdAt?.toMillis?.() ?? 0));
        setMyLoadRequests(rows);
      },
      (err) => {
        try {
          handleFirestoreError(err, OperationType.LIST, 'load_requests');
        } catch (wrapped) {
          setFatalError(wrapped instanceof Error ? wrapped : new Error(String(wrapped)));
        }
      }
    );

    const inventoryPath = `players_private/${user.uid}/inventory`;
    const unsubInventory = onSnapshot(
      query(collection(db, 'players_private', user.uid, 'inventory'), where('uid', '==', user.uid), limit(100)),
      (snap) => {
        const rows = snap.docs
          .map((d) => d.data() as InventoryItemRecord)
          .sort((a, b) => (b.createdAt?.toMillis?.() ?? 0) - (a.createdAt?.toMillis?.() ?? 0));
        setInventoryItems(rows);
      },
      (err) => {
        try {
          handleFirestoreError(err, OperationType.LIST, inventoryPath);
        } catch (wrapped) {
          setFatalError(wrapped instanceof Error ? wrapped : new Error(String(wrapped)));
        }
      }
    );

    const unsubLeaderboard = user.emailVerified
      ? onSnapshot(
          query(
            collection(db, 'leaderboard_entries'),
            where('boardKey', 'in', [...VALID_BOARD_KEYS]),
            limit(120)
          ),
          (snap) => {
            const rows = snap.docs
              .map((d) => d.data() as LeaderboardEntryRecord)
              .sort((a, b) => a.bestTimeS - b.bestTimeS);
            setLeaderboardEntries(rows);
          },
          (err) => {
            try {
              handleFirestoreError(err, OperationType.LIST, 'leaderboard_entries');
            } catch (wrapped) {
              setFatalError(wrapped instanceof Error ? wrapped : new Error(String(wrapped)));
            }
          }
        )
      : () => undefined;

    const unsubCloudRooms = user.emailVerified
      ? onSnapshot(
          query(
            collection(db, 'multiplayer_rooms'),
            where('isPrivate', '==', false),
            limit(40)
          ),
          (snap) => {
            const rows = snap.docs
              .map((d) => d.data() as MultiplayerRoomCloudRecord)
              .filter((r) => r.status !== 'CLOSED')
              .sort((a, b) => (b.updatedAt?.toMillis?.() ?? 0) - (a.updatedAt?.toMillis?.() ?? 0));
            setCloudRooms(rows);
          },
          (err) => {
            try {
              handleFirestoreError(err, OperationType.LIST, 'multiplayer_rooms');
            } catch (wrapped) {
              setFatalError(wrapped instanceof Error ? wrapped : new Error(String(wrapped)));
            }
          }
        )
      : () => undefined;

    return () => {
      cancelled = true;
      unsubPub();
      unsubPriv();
      unsubLedger();
      unsubAdminSelf();
      unsubActiveRate();
      unsubReleaseConfig();
      unsubRateVersions();
      unsubMyLoads();
      unsubInventory();
      unsubLeaderboard();
      unsubCloudRooms();
    };
  }, [authReady, user, ensurePlayerDocs]);

  // Admin-only listeners
  useEffect(() => {
    if (!authReady || !user || !adminRole) {
      setAllLoadRequests([]);
      setAdminUsers([]);
      setAuditLogs([]);
      setAllPlayersPublic([]);
      return;
    }

    const unsubLoads = onSnapshot(
      query(collection(db, 'load_requests'), limit(100)),
      (snap) => {
        const rows = snap.docs
          .map((d) => d.data() as LoadRequestRecord)
          .sort((a, b) => (b.createdAt?.toMillis?.() ?? 0) - (a.createdAt?.toMillis?.() ?? 0));
        setAllLoadRequests(rows);
      },
      (err) => {
        try {
          handleFirestoreError(err, OperationType.LIST, 'load_requests');
        } catch (wrapped) {
          setFatalError(wrapped instanceof Error ? wrapped : new Error(String(wrapped)));
        }
      }
    );

    const unsubAdmins = onSnapshot(
      query(collection(db, 'admins'), limit(50)),
      (snap) => {
        setAdminUsers(snap.docs.map((d) => d.data() as AdminUserRecord));
      },
      (err) => {
        try {
          handleFirestoreError(err, OperationType.LIST, 'admins');
        } catch (wrapped) {
          setFatalError(wrapped instanceof Error ? wrapped : new Error(String(wrapped)));
        }
      }
    );

    const unsubAudit = onSnapshot(
      query(collection(db, 'admin_audit_logs'), limit(80)),
      (snap) => {
        const rows = snap.docs
          .map((d) => d.data() as AdminAuditLogRecord)
          .sort((a, b) => (b.createdAt?.toMillis?.() ?? 0) - (a.createdAt?.toMillis?.() ?? 0));
        setAuditLogs(rows);
      },
      (err) => {
        try {
          handleFirestoreError(err, OperationType.LIST, 'admin_audit_logs');
        } catch (wrapped) {
          setFatalError(wrapped instanceof Error ? wrapped : new Error(String(wrapped)));
        }
      }
    );

    const unsubPlayers = onSnapshot(
      query(collection(db, 'players_public'), limit(100)),
      (snap) => {
        setAllPlayersPublic(snap.docs.map((d) => d.data() as PlayerPublicProfile));
      },
      (err) => {
        try {
          handleFirestoreError(err, OperationType.LIST, 'players_public');
        } catch (wrapped) {
          setFatalError(wrapped instanceof Error ? wrapped : new Error(String(wrapped)));
        }
      }
    );

    return () => {
      unsubLoads();
      unsubAdmins();
      unsubAudit();
      unsubPlayers();
    };
  }, [authReady, user, adminRole]);

  const signInWithGoogle = useCallback(async () => {
    setBusy(true);
    setErrorMessage(null);
    setStatusMessage(null);
    try {
      await signInWithPopup(auth, googleProvider);
      setStatusMessage('Signed in with Google.');
    } catch (err) {
      const msg = err instanceof Error ? err.message : 'Google Sign-In failed.';
      setErrorMessage(msg);
    } finally {
      setBusy(false);
    }
  }, []);

  const signOutAccount = useCallback(async () => {
    setBusy(true);
    setErrorMessage(null);
    setStatusMessage(null);
    try {
      await signOut(auth);
      setStatusMessage('Signed out.');
    } catch (err) {
      setErrorMessage(err instanceof Error ? err.message : 'Sign out failed.');
    } finally {
      setBusy(false);
    }
  }, []);

  const updateRiderProfile = useCallback<FirebaseContextValue['updateRiderProfile']>(
    async (updates) => {
      if (!user || !publicProfile || !privateAccount) {
        setErrorMessage('Sign in first to update your rider account.');
        return false;
      }

      setBusy(true);
      setErrorMessage(null);
      setStatusMessage(null);

      try {
        const pubPatch: Record<string, unknown> = {};
        if (updates.riderTag !== undefined) {
          const cleanTag = updates.riderTag.trim();
          if (cleanTag.length < 3 || cleanTag.length > 24 || !RIDER_TAG_REGEX.test(cleanTag)) {
            setErrorMessage('Rider Callsign must be 3–24 characters using letters, numbers, spaces, _ or -.');
            return false;
          }
          pubPatch.riderTag = cleanTag;
        }
        if (updates.activeBikeId !== undefined) {
          pubPatch.activeBikeId = sanitizeBikeId(updates.activeBikeId);
        }
        if (updates.bestDrag402s !== undefined) {
          const num = Number(updates.bestDrag402s);
          pubPatch.bestDrag402s = Number.isFinite(num)
            ? Math.min(300, Math.max(0, Number(num.toFixed(3))))
            : 0;
        }

        if (Object.keys(pubPatch).length > 0) {
          pubPatch.updatedAt = serverTimestamp();
          const pubPath = `players_public/${user.uid}`;
          try {
            await updateDoc(doc(db, 'players_public', user.uid), pubPatch);
          } catch (err) {
            handleFirestoreError(err, OperationType.UPDATE, pubPath);
          }

          if (pubPatch.riderTag !== undefined || pubPatch.activeBikeId !== undefined) {
            try {
              await setDoc(
                doc(db, 'player_directory', publicProfile.playerId),
                {
                  playerId: publicProfile.playerId,
                  uid: user.uid,
                  riderTag: (pubPatch.riderTag as string | undefined) ?? publicProfile.riderTag,
                  activeBikeId: (pubPatch.activeBikeId as ValidBikeId | undefined) ?? publicProfile.activeBikeId,
                  updatedAt: serverTimestamp(),
                },
                { merge: true }
              );
            } catch {
              // ignore directory merge failures
            }
          }
        }

        const privPatch: Record<string, unknown> = {};
        if (updates.mcBalance !== undefined) {
          const bal = Math.trunc(Number(updates.mcBalance));
          if (Number.isFinite(bal) && bal >= 0 && bal <= 100000000) {
            const delta = bal - privateAccount.mcBalance;
            if (Math.abs(delta) <= 500000) {
              privPatch.mcBalance = bal;
            }
          }
        }
        if (updates.ownedBikes !== undefined && updates.ownedBikes.length > 0) {
          const cleanBikes = updates.ownedBikes
            .filter((b): b is string => typeof b === 'string' && b.length > 0 && b.length <= 32)
            .slice(0, 32);
          const sameBikes =
            cleanBikes.length === privateAccount.ownedBikes.length &&
            cleanBikes.every((b, idx) => b === privateAccount.ownedBikes[idx]);
          if (cleanBikes.length > 0 && !sameBikes) {
            privPatch.ownedBikes = cleanBikes;
          }
        }
        if (updates.syncedFromDevice !== undefined) {
          privPatch.syncedFromDevice =
            updates.syncedFromDevice.trim().slice(0, 64) || 'web-workbench';
        }

        if (Object.keys(privPatch).length > 0) {
          privPatch.updatedAt = serverTimestamp();
          const privPath = `players_private/${user.uid}`;
          try {
            await updateDoc(doc(db, 'players_private', user.uid), privPatch);
          } catch (err) {
            handleFirestoreError(err, OperationType.UPDATE, privPath);
          }
        }

        setStatusMessage('Cloud rider profile saved.');
        return true;
      } finally {
        setBusy(false);
      }
    },
    [user, publicProfile, privateAccount]
  );

  const executeMcTransaction = useCallback<FirebaseContextValue['executeMcTransaction']>(
    async (input) => {
      if (!user || !privateAccount) {
        setErrorMessage('Sign in first to record wallet transactions.');
        return 'rejected';
      }

      const rawTxId = (input.txId || generateId('web')).trim();
      if (!VALID_ID_REGEX.test(rawTxId)) {
        setErrorMessage('Invalid transaction ID format.');
        return 'rejected';
      }

      const intAmount = Math.trunc(Number(input.amount));
      if (!Number.isFinite(intAmount) || intAmount === 0 || Math.abs(intAmount) > 500000) {
        setErrorMessage('Transaction amount must be a non-zero integer within ±500,000 MC.');
        return 'rejected';
      }

      const cleanDesc =
        input.description
          .replace(/[\r\n\t]+/g, ' ')
          .trim()
          .slice(0, 120) || 'Workshop Transaction';
      const finalDesc = cleanDesc.length >= 2 ? cleanDesc : 'Workshop Transaction';
      const cleanSource =
        (input.sourceDevice || 'web-wallet').trim().slice(0, 64) || 'web-wallet';
      const txType = sanitizeTxType(input.txType);

      const privRef = doc(db, 'players_private', user.uid);
      const ledgerRef = doc(db, 'players_private', user.uid, 'mc_ledger', rawTxId);
      const ledgerPath = `players_private/${user.uid}/mc_ledger/${rawTxId}`;

      try {
        const outcome = await runTransaction(db, async (tx) => {
          const privSnap = await tx.get(privRef);
          if (!privSnap.exists()) return 'missing_account' as const;
          const existingTxSnap = await tx.get(ledgerRef);
          if (existingTxSnap.exists()) return 'duplicate' as const;

          const privData = privSnap.data() as PlayerPrivateAccount;
          const balanceBefore = Math.trunc(Number(privData.mcBalance ?? 0));
          const balanceAfter = balanceBefore + intAmount;

          if (balanceAfter < 0 || balanceAfter > 100000000) {
            return 'insufficient_funds' as const;
          }

          tx.update(privRef, {
            mcBalance: balanceAfter,
            syncedFromDevice: cleanSource,
            updatedAt: serverTimestamp(),
          });

          tx.set(ledgerRef, {
            txId: rawTxId,
            uid: user.uid,
            playerId: privData.playerId,
            txType,
            amount: intAmount,
            balanceBefore,
            balanceAfter,
            description: finalDesc,
            sourceDevice: cleanSource,
            createdAt: serverTimestamp(),
          });

          return 'applied' as const;
        });

        if (outcome === 'insufficient_funds') {
          setErrorMessage('Insufficient MOTO CASH balance for this transaction.');
          return 'rejected';
        }
        if (outcome === 'missing_account') {
          setErrorMessage('Private rider wallet not initialized yet.');
          return 'rejected';
        }
        return outcome;
      } catch (err) {
        handleFirestoreError(err, OperationType.WRITE, ledgerPath);
      }
    },
    [user, privateAccount]
  );

  const claimDailyBonus = useCallback(async () => {
    setBusy(true);
    setErrorMessage(null);
    setStatusMessage(null);
    try {
      const now = new Date();
      const yyyy = now.getFullYear();
      const mm = String(now.getMonth() + 1).padStart(2, '0');
      const dd = String(now.getDate()).padStart(2, '0');
      const txId = `daily_${yyyy}_${mm}_${dd}`;

      const result = await executeMcTransaction({
        txId,
        txType: 'DAILY_BONUS',
        amount: 2500,
        description: `Daily Track Practice Bonus (${yyyy}-${mm}-${dd})`,
        sourceDevice: 'web-wallet',
      });

      if (result === 'applied') {
        setStatusMessage('Claimed +2,500 MC Daily Track Practice Bonus!');
        return true;
      }
      if (result === 'duplicate') {
        setStatusMessage('Today’s +2,500 MC Daily Bonus was already claimed.');
        return false;
      }
      return false;
    } finally {
      setBusy(false);
    }
  }, [executeMcTransaction]);

  const submitLoadRequest = useCallback<FirebaseContextValue['submitLoadRequest']>(
    async ({ paymentMethod, referenceNumber, phpAmount }) => {
      if (!user || !publicProfile || !activeRateConfig) {
        setErrorMessage('Active PHP-to-MC conversion rate is not available yet.');
        return false;
      }

      const cleanRef = referenceNumber.trim();
      if (!REF_NUM_REGEX.test(cleanRef)) {
        setErrorMessage('Reference number must be 4–48 characters (letters, numbers, _ or -).');
        return false;
      }

      const intPhp = Math.trunc(Number(phpAmount));
      if (
        !Number.isFinite(intPhp) ||
        intPhp < activeRateConfig.minLoadPhp ||
        intPhp > activeRateConfig.maxLoadPhp
      ) {
        setErrorMessage(
          `Load amount must be between ${activeRateConfig.minLoadPhp} and ${activeRateConfig.maxLoadPhp} PHP.`
        );
        return false;
      }

      const expectedMcAmount = intPhp * activeRateConfig.phpToMcRate;
      if (expectedMcAmount > 500000) {
        setErrorMessage('Single load request cannot exceed 500,000 MC.');
        return false;
      }

      setBusy(true);
      setErrorMessage(null);
      setStatusMessage(null);

      const requestId = generateId('load');
      const reqPath = `load_requests/${requestId}`;
      try {
        await setDoc(doc(db, 'load_requests', requestId), {
          requestId,
          uid: user.uid,
          playerId: publicProfile.playerId,
          riderTag: publicProfile.riderTag,
          paymentMethod,
          referenceNumber: cleanRef,
          phpAmount: intPhp,
          rateVersionId: activeRateConfig.activeVersionId,
          phpToMcRate: activeRateConfig.phpToMcRate,
          expectedMcAmount,
          status: 'PENDING',
          reviewedByUid: '',
          reviewNote: '',
          createdAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        });
        setStatusMessage(
          `Submitted ${intPhp.toLocaleString()} PHP load request (${expectedMcAmount.toLocaleString()} MC) for Admin verification.`
        );
        return true;
      } catch (err) {
        handleFirestoreError(err, OperationType.CREATE, reqPath);
      } finally {
        setBusy(false);
      }
    },
    [user, publicProfile, activeRateConfig]
  );

  const publishRateVersion = useCallback<FirebaseContextValue['publishRateVersion']>(
    async ({ phpToMcRate, minLoadPhp, maxLoadPhp, notes }) => {
      if (!user || !user.email || !adminRole) {
        setErrorMessage('Admin privileges required to publish conversion rates.');
        return false;
      }

      const rate = Math.trunc(Number(phpToMcRate));
      const minPhp = Math.trunc(Number(minLoadPhp));
      const maxPhp = Math.trunc(Number(maxLoadPhp));
      const cleanNotes = notes.trim().slice(0, 160);

      if (!Number.isFinite(rate) || rate < 1 || rate > 10000) {
        setErrorMessage('PHP-to-MC rate must be an integer between 1 and 10,000.');
        return false;
      }
      if (!Number.isFinite(minPhp) || minPhp < 10 || maxPhp < minPhp || maxPhp > 100000) {
        setErrorMessage('PHP load bounds must satisfy 10 <= Min <= Max <= 100,000.');
        return false;
      }
      if (cleanNotes.length < 2) {
        setErrorMessage('Enter a brief changelog note for this rate version.');
        return false;
      }

      setBusy(true);
      setErrorMessage(null);
      setStatusMessage(null);

      try {
        const nextVersion = (activeRateConfig?.versionNumber ?? 0) + 1;
        const versionId = `rate_v${nextVersion}_${Date.now()}`;
        const logId = generateId('audit');

        await runTransaction(db, async (tx) => {
          const versionRef = doc(db, 'economy_rate_versions', versionId);
          const activeRef = doc(db, 'economy_config', 'active');
          const auditRef = doc(db, 'admin_audit_logs', logId);

          tx.set(versionRef, {
            versionId,
            versionNumber: nextVersion,
            phpToMcRate: rate,
            minLoadPhp: minPhp,
            maxLoadPhp: maxPhp,
            notes: cleanNotes,
            createdByUid: user.uid,
            createdByEmail: user.email || BOOTSTRAP_SUPER_ADMIN_EMAIL,
            createdAt: serverTimestamp(),
          });

          tx.set(activeRef, {
            activeVersionId: versionId,
            versionNumber: nextVersion,
            phpToMcRate: rate,
            minLoadPhp: minPhp,
            maxLoadPhp: maxPhp,
            updatedByUid: user.uid,
            updatedAt: serverTimestamp(),
          });

          tx.set(auditRef, {
            logId,
            action: 'PUBLISH_RATE',
            adminUid: user.uid,
            adminEmail: user.email || BOOTSTRAP_SUPER_ADMIN_EMAIL,
            targetUid: versionId,
            targetPlayerId: `v${nextVersion}`,
            deltaMc: 0,
            summary: `Published rate v${nextVersion}: 1 PHP = ${rate} MC (${minPhp}-${maxPhp} PHP) — ${cleanNotes}`.slice(0, 200),
            createdAt: serverTimestamp(),
          });
        });

        setStatusMessage(`Published Rate v${nextVersion}: 1 PHP = ${rate} MC.`);
        return true;
      } catch (err) {
        handleFirestoreError(err, OperationType.WRITE, 'economy_config/active');
      } finally {
        setBusy(false);
      }
    },
    [user, adminRole, activeRateConfig]
  );

  const publishAndroidRelease = useCallback<FirebaseContextValue['publishAndroidRelease']>(
    async ({ versionLabel, apkUrl, testerNotes }) => {
      if (!user || !user.emailVerified || !adminRole) {
        setErrorMessage('Admin privileges required to publish tester APK links.');
        return false;
      }

      const cleanVersion = versionLabel
        .replace(/[^a-zA-Z0-9._\- ]/g, '')
        .trim()
        .slice(0, 32);
      const cleanUrl = apkUrl.trim().slice(0, 512);
      const cleanNotes = testerNotes.trim().slice(0, 240);

      if (!cleanVersion) {
        setErrorMessage('Enter a version label (e.g., v1.0.0-tester).');
        return false;
      }
      if (cleanUrl && !cleanUrl.startsWith('https://')) {
        setErrorMessage('APK download link must start with https:// (e.g., GitHub Release or Google Drive link).');
        return false;
      }

      setBusy(true);
      setErrorMessage(null);
      setStatusMessage(null);

      try {
        await setDoc(doc(db, 'release_config', 'android'), {
          docId: 'android',
          versionLabel: cleanVersion,
          apkUrl: cleanUrl,
          testerNotes: cleanNotes,
          updatedByUid: user.uid,
          updatedAt: serverTimestamp(),
        });
        setStatusMessage(
          cleanUrl
            ? `Published Android Tester APK ${cleanVersion} for all signed-in testers.`
            : `Cleared Android APK link (${cleanVersion}).`
        );
        return true;
      } catch (err) {
        handleFirestoreError(err, OperationType.WRITE, 'release_config/android');
      } finally {
        setBusy(false);
      }
    },
    [user, adminRole]
  );

  const reviewLoadRequest = useCallback<FirebaseContextValue['reviewLoadRequest']>(
    async ({ requestId, approve, reviewNote }) => {
      if (!user || !user.email || !adminRole) {
        setErrorMessage('Admin privileges required to verify payment load requests.');
        return false;
      }

      setBusy(true);
      setErrorMessage(null);
      setStatusMessage(null);

      const cleanNote =
        reviewNote.trim().slice(0, 160) ||
        (approve ? 'Payment reference verified' : 'Payment reference could not be verified');
      const reqRef = doc(db, 'load_requests', requestId);
      const logId = generateId('audit');
      const auditRef = doc(db, 'admin_audit_logs', logId);

      try {
        const result = await runTransaction(db, async (tx) => {
          const reqSnap = await tx.get(reqRef);
          if (!reqSnap.exists()) return 'missing_request' as const;
          const req = reqSnap.data() as LoadRequestRecord;
          if (req.status !== 'PENDING') return 'already_reviewed' as const;

          if (approve) {
            const targetPrivRef = doc(db, 'players_private', req.uid);
            const targetPrivSnap = await tx.get(targetPrivRef);
            if (!targetPrivSnap.exists()) return 'missing_wallet' as const;
            const targetPriv = targetPrivSnap.data() as PlayerPrivateAccount;
            const balBefore = Math.trunc(Number(targetPriv.mcBalance ?? 0));
            const balAfter = balBefore + req.expectedMcAmount;
            if (balAfter > 100000000) return 'cap_exceeded' as const;

            const txId = `load_${requestId}`;
            const targetLedgerRef = doc(db, 'players_private', req.uid, 'mc_ledger', txId);

            tx.update(targetPrivRef, {
              mcBalance: balAfter,
              syncedFromDevice: 'admin-dashboard',
              updatedAt: serverTimestamp(),
            });

            tx.set(targetLedgerRef, {
              txId,
              uid: req.uid,
              playerId: req.playerId,
              txType: 'LOAD_VERIFIED',
              amount: req.expectedMcAmount,
              balanceBefore: balBefore,
              balanceAfter: balAfter,
              description: `${req.paymentMethod} ${req.phpAmount} PHP (${req.referenceNumber})`.slice(0, 120),
              sourceDevice: 'admin-dashboard',
              createdAt: serverTimestamp(),
            });

            tx.update(reqRef, {
              status: 'APPROVED',
              reviewedByUid: user.uid,
              reviewNote: cleanNote,
              updatedAt: serverTimestamp(),
            });

            tx.set(auditRef, {
              logId,
              action: 'APPROVE_LOAD',
              adminUid: user.uid,
              adminEmail: user.email || BOOTSTRAP_SUPER_ADMIN_EMAIL,
              targetUid: req.uid,
              targetPlayerId: req.playerId,
              deltaMc: req.expectedMcAmount,
              summary: `Approved ${req.paymentMethod} ${req.phpAmount} PHP (+${req.expectedMcAmount} MC) ref ${req.referenceNumber}`.slice(0, 200),
              createdAt: serverTimestamp(),
            });
            return 'approved' as const;
          } else {
            tx.update(reqRef, {
              status: 'REJECTED',
              reviewedByUid: user.uid,
              reviewNote: cleanNote,
              updatedAt: serverTimestamp(),
            });

            tx.set(auditRef, {
              logId,
              action: 'REJECT_LOAD',
              adminUid: user.uid,
              adminEmail: user.email || BOOTSTRAP_SUPER_ADMIN_EMAIL,
              targetUid: req.uid,
              targetPlayerId: req.playerId,
              deltaMc: 0,
              summary: `Rejected ${req.paymentMethod} ${req.phpAmount} PHP ref ${req.referenceNumber}: ${cleanNote}`.slice(0, 200),
              createdAt: serverTimestamp(),
            });
            return 'rejected' as const;
          }
        });

        if (result === 'already_reviewed') {
          setErrorMessage('This load request was already reviewed.');
          return false;
        }
        if (result === 'missing_wallet' || result === 'missing_request') {
          setErrorMessage('Target player wallet or request document no longer exists.');
          return false;
        }
        if (result === 'cap_exceeded') {
          setErrorMessage('Target wallet balance cap exceeded.');
          return false;
        }

        setStatusMessage(
          result === 'approved'
            ? 'Load request approved and MC credited atomically.'
            : 'Load request rejected and logged.'
        );
        return true;
      } catch (err) {
        handleFirestoreError(err, OperationType.WRITE, `load_requests/${requestId}`);
      } finally {
        setBusy(false);
      }
    },
    [user, adminRole]
  );

  const applyWalletCorrection = useCallback<FirebaseContextValue['applyWalletCorrection']>(
    async ({ targetUid, deltaMc, reason }) => {
      if (!user || !user.email || !adminRole) {
        setErrorMessage('Admin privileges required for wallet corrections.');
        return false;
      }

      const cleanUid = targetUid.trim();
      const intDelta = Math.trunc(Number(deltaMc));
      const cleanReason = reason.trim().slice(0, 120);

      if (!VALID_UID_REGEX.test(cleanUid)) {
        setErrorMessage('Select a valid player UID.');
        return false;
      }
      if (!Number.isFinite(intDelta) || intDelta === 0 || Math.abs(intDelta) > 500000) {
        setErrorMessage('Correction amount must be a non-zero integer within ±500,000 MC.');
        return false;
      }
      if (cleanReason.length < 3) {
        setErrorMessage('Provide an audit reason (minimum 3 characters).');
        return false;
      }

      setBusy(true);
      setErrorMessage(null);
      setStatusMessage(null);

      const targetPrivRef = doc(db, 'players_private', cleanUid);
      const txId = generateId('corr');
      const targetLedgerRef = doc(db, 'players_private', cleanUid, 'mc_ledger', txId);
      const logId = generateId('audit');
      const auditRef = doc(db, 'admin_audit_logs', logId);

      try {
        const result = await runTransaction(db, async (tx) => {
          const privSnap = await tx.get(targetPrivRef);
          if (!privSnap.exists()) return 'missing' as const;
          const priv = privSnap.data() as PlayerPrivateAccount;
          const balBefore = Math.trunc(Number(priv.mcBalance ?? 0));
          const balAfter = balBefore + intDelta;
          if (balAfter < 0 || balAfter > 100000000) return 'out_of_bounds' as const;

          tx.update(targetPrivRef, {
            mcBalance: balAfter,
            syncedFromDevice: 'admin-dashboard',
            updatedAt: serverTimestamp(),
          });

          tx.set(targetLedgerRef, {
            txId,
            uid: cleanUid,
            playerId: priv.playerId,
            txType: 'ADMIN_CORRECTION',
            amount: intDelta,
            balanceBefore: balBefore,
            balanceAfter: balAfter,
            description: `Admin Correction: ${cleanReason}`.slice(0, 120),
            sourceDevice: 'admin-dashboard',
            createdAt: serverTimestamp(),
          });

          tx.set(auditRef, {
            logId,
            action: 'WALLET_CORRECTION',
            adminUid: user.uid,
            adminEmail: user.email || BOOTSTRAP_SUPER_ADMIN_EMAIL,
            targetUid: cleanUid,
            targetPlayerId: priv.playerId,
            deltaMc: intDelta,
            summary: `Wallet correction ${intDelta > 0 ? `+${intDelta}` : intDelta} MC (${balBefore} -> ${balAfter}): ${cleanReason}`.slice(0, 200),
            createdAt: serverTimestamp(),
          });

          return 'applied' as const;
        });

        if (result === 'missing') {
          setErrorMessage('Target player private wallet not found.');
          return false;
        }
        if (result === 'out_of_bounds') {
          setErrorMessage('Resulting wallet balance cannot be negative or exceed 100,000,000 MC.');
          return false;
        }

        setStatusMessage('Wallet correction applied and recorded in audit log.');
        return true;
      } catch (err) {
        handleFirestoreError(err, OperationType.WRITE, `players_private/${cleanUid}`);
      } finally {
        setBusy(false);
      }
    },
    [user, adminRole]
  );

  const grantAdminRole = useCallback<FirebaseContextValue['grantAdminRole']>(
    async ({ targetUid, targetEmail, role }) => {
      if (!user || !user.email || adminRole !== 'super_admin') {
        setErrorMessage('Super Admin privileges required to manage admin roles.');
        return false;
      }
      const cleanUid = targetUid.trim();
      const cleanEmail = targetEmail.trim().slice(0, 254);
      if (!VALID_UID_REGEX.test(cleanUid) || cleanEmail.length < 3) {
        setErrorMessage('Provide a valid target UID and email.');
        return false;
      }

      setBusy(true);
      setErrorMessage(null);
      setStatusMessage(null);

      const adminRef = doc(db, 'admins', cleanUid);
      const logId = generateId('audit');
      const auditRef = doc(db, 'admin_audit_logs', logId);

      try {
        await runTransaction(db, async (tx) => {
          const existingSnap = await tx.get(adminRef);
          tx.set(adminRef, {
            uid: cleanUid,
            email: cleanEmail,
            role,
            grantedByUid: user.uid,
            createdAt: existingSnap.exists()
              ? existingSnap.data().createdAt
              : serverTimestamp(),
            updatedAt: serverTimestamp(),
          });

          tx.set(auditRef, {
            logId,
            action: 'GRANT_ADMIN',
            adminUid: user.uid,
            adminEmail: user.email || BOOTSTRAP_SUPER_ADMIN_EMAIL,
            targetUid: cleanUid,
            targetPlayerId: cleanEmail.slice(0, 32),
            deltaMc: 0,
            summary: `Granted ${role} to ${cleanEmail} (${cleanUid})`.slice(0, 200),
            createdAt: serverTimestamp(),
          });
        });

        setStatusMessage(`Granted ${role} role to ${cleanEmail}.`);
        return true;
      } catch (err) {
        handleFirestoreError(err, OperationType.WRITE, `admins/${cleanUid}`);
      } finally {
        setBusy(false);
      }
    },
    [user, adminRole]
  );

  const revokeAdminRole = useCallback<FirebaseContextValue['revokeAdminRole']>(
    async ({ targetUid, targetEmail }) => {
      if (!user || !user.email || adminRole !== 'super_admin') {
        setErrorMessage('Super Admin privileges required to revoke admin roles.');
        return false;
      }
      if (targetEmail === BOOTSTRAP_SUPER_ADMIN_EMAIL || targetUid === user.uid) {
        setErrorMessage('Cannot revoke the primary bootstrap Super Admin.');
        return false;
      }

      setBusy(true);
      setErrorMessage(null);
      setStatusMessage(null);

      const adminRef = doc(db, 'admins', targetUid);
      const logId = generateId('audit');
      const auditRef = doc(db, 'admin_audit_logs', logId);

      try {
        await runTransaction(db, async (tx) => {
          tx.delete(adminRef);
          tx.set(auditRef, {
            logId,
            action: 'REVOKE_ADMIN',
            adminUid: user.uid,
            adminEmail: user.email || BOOTSTRAP_SUPER_ADMIN_EMAIL,
            targetUid,
            targetPlayerId: targetEmail.slice(0, 32),
            deltaMc: 0,
            summary: `Revoked admin privileges from ${targetEmail} (${targetUid})`.slice(0, 200),
            createdAt: serverTimestamp(),
          });
        });
        setStatusMessage(`Revoked admin role from ${targetEmail}.`);
        return true;
      } catch (err) {
        handleFirestoreError(err, OperationType.DELETE, `admins/${targetUid}`);
      } finally {
        setBusy(false);
      }
    },
    [user, adminRole]
  );

  const purchaseBike = useCallback<FirebaseContextValue['purchaseBike']>(
    async (bikeId) => {
      if (!user || !privateAccount || !publicProfile) {
        setErrorMessage('Sign in first to purchase motorcycles from the Dealership.');
        return false;
      }
      const catalogBike = DEALERSHIP_BIKES.find((b) => b.id === bikeId);
      if (!catalogBike) {
        setErrorMessage('Selected motorcycle does not exist in the dealership catalog.');
        return false;
      }
      if (catalogBike.priceMc <= 0) {
        setErrorMessage('Invalid dealership bike pricing.');
        return false;
      }

      setBusy(true);
      setErrorMessage(null);
      setStatusMessage(null);

      const privRef = doc(db, 'players_private', user.uid);
      const invRef = doc(db, 'players_private', user.uid, 'inventory', catalogBike.id);
      const txId = generateId('bike');
      const ledgerRef = doc(db, 'players_private', user.uid, 'mc_ledger', txId);

      try {
        const result = await runTransaction(db, async (tx) => {
          const privSnap = await tx.get(privRef);
          if (!privSnap.exists()) return 'missing_account' as const;
          const invSnap = await tx.get(invRef);
          const privData = privSnap.data() as PlayerPrivateAccount;
          const currentBikes = Array.isArray(privData.ownedBikes) ? privData.ownedBikes : [];
          if (invSnap.exists() || currentBikes.includes(catalogBike.id)) {
            return 'already_owned' as const;
          }
          const balBefore = Math.trunc(Number(privData.mcBalance ?? 0));
          const balAfter = balBefore - catalogBike.priceMc;
          if (balAfter < 0) return 'insufficient_funds' as const;
          if (currentBikes.length >= 32) return 'garage_full' as const;

          const nextBikes = [...currentBikes, catalogBike.id];
          tx.update(privRef, {
            mcBalance: balAfter,
            ownedBikes: nextBikes,
            syncedFromDevice: 'web-dealership',
            updatedAt: serverTimestamp(),
          });

          tx.set(ledgerRef, {
            txId,
            uid: user.uid,
            playerId: privData.playerId,
            txType: 'BIKE_PURCHASE',
            amount: -catalogBike.priceMc,
            balanceBefore: balBefore,
            balanceAfter: balAfter,
            description: `Dealership: Bought ${catalogBike.displayName}`.slice(0, 120),
            sourceDevice: 'web-dealership',
            createdAt: serverTimestamp(),
          });

          tx.set(invRef, {
            itemId: catalogBike.id,
            uid: user.uid,
            itemKind: 'BIKE',
            category: catalogBike.categoryLabel.slice(0, 32),
            displayName: catalogBike.displayName.slice(0, 80),
            priceMc: catalogBike.priceMc,
            acquiredVia: 'DEALERSHIP',
            txId,
            createdAt: serverTimestamp(),
          });

          return 'purchased' as const;
        });

        if (result === 'already_owned') {
          setErrorMessage(`You already own ${catalogBike.displayName}.`);
          return false;
        }
        if (result === 'insufficient_funds') {
          setErrorMessage(`Need ${catalogBike.priceMc.toLocaleString()} MC to purchase ${catalogBike.displayName}.`);
          return false;
        }
        if (result === 'garage_full') {
          setErrorMessage('Maximum garage capacity (32 motorcycles) reached.');
          return false;
        }
        if (result === 'missing_account') {
          setErrorMessage('Rider wallet is not initialized yet.');
          return false;
        }

        await updateDoc(doc(db, 'players_public', user.uid), {
          activeBikeId: catalogBike.id,
          updatedAt: serverTimestamp(),
        });

        setStatusMessage(
          `Purchased ${catalogBike.displayName} for ${catalogBike.priceMc.toLocaleString()} MC and set as active ride!`
        );
        return true;
      } catch (err) {
        handleFirestoreError(err, OperationType.WRITE, `players_private/${user.uid}/inventory/${catalogBike.id}`);
      } finally {
        setBusy(false);
      }
    },
    [user, privateAccount, publicProfile]
  );

  const purchasePart = useCallback<FirebaseContextValue['purchasePart']>(
    async (partId) => {
      if (!user || !privateAccount) {
        setErrorMessage('Sign in first to purchase aftermarket parts.');
        return false;
      }
      const part = AFTERMARKET_PARTS.find((p) => p.partId === partId);
      if (!part || part.priceMc <= 0) {
        setErrorMessage('Selected upgrade part is not available.');
        return false;
      }

      setBusy(true);
      setErrorMessage(null);
      setStatusMessage(null);

      const privRef = doc(db, 'players_private', user.uid);
      const invRef = doc(db, 'players_private', user.uid, 'inventory', part.partId);
      const txId = generateId('part');
      const ledgerRef = doc(db, 'players_private', user.uid, 'mc_ledger', txId);

      try {
        const result = await runTransaction(db, async (tx) => {
          const privSnap = await tx.get(privRef);
          if (!privSnap.exists()) return 'missing_account' as const;
          const invSnap = await tx.get(invRef);
          if (invSnap.exists()) return 'already_owned' as const;

          const privData = privSnap.data() as PlayerPrivateAccount;
          const balBefore = Math.trunc(Number(privData.mcBalance ?? 0));
          const balAfter = balBefore - part.priceMc;
          if (balAfter < 0) return 'insufficient_funds' as const;

          tx.update(privRef, {
            mcBalance: balAfter,
            syncedFromDevice: 'web-dealership',
            updatedAt: serverTimestamp(),
          });

          tx.set(ledgerRef, {
            txId,
            uid: user.uid,
            playerId: privData.playerId,
            txType: 'PART_PURCHASE',
            amount: -part.priceMc,
            balanceBefore: balBefore,
            balanceAfter: balAfter,
            description: `Workshop: Bought ${part.displayName}`.slice(0, 120),
            sourceDevice: 'web-dealership',
            createdAt: serverTimestamp(),
          });

          tx.set(invRef, {
            itemId: part.partId,
            uid: user.uid,
            itemKind: 'PART',
            category: part.slotLabel.slice(0, 32),
            displayName: part.displayName.slice(0, 80),
            priceMc: part.priceMc,
            acquiredVia: 'WORKSHOP',
            txId,
            createdAt: serverTimestamp(),
          });

          return 'purchased' as const;
        });

        if (result === 'already_owned') {
          setErrorMessage(`You already own ${part.displayName} in your workshop inventory.`);
          return false;
        }
        if (result === 'insufficient_funds') {
          setErrorMessage(`Need ${part.priceMc.toLocaleString()} MC to buy ${part.displayName}.`);
          return false;
        }
        if (result === 'missing_account') {
          setErrorMessage('Rider wallet is not initialized yet.');
          return false;
        }

        setStatusMessage(`Purchased ${part.displayName} for ${part.priceMc.toLocaleString()} MC.`);
        return true;
      } catch (err) {
        handleFirestoreError(err, OperationType.WRITE, `players_private/${user.uid}/inventory/${part.partId}`);
      } finally {
        setBusy(false);
      }
    },
    [user, privateAccount]
  );

  const sellPart = useCallback<FirebaseContextValue['sellPart']>(
    async (partId) => {
      if (!user || !privateAccount) {
        setErrorMessage('Sign in first to manage workshop inventory.');
        return false;
      }
      const part = AFTERMARKET_PARTS.find((p) => p.partId === partId);
      if (!part) {
        setErrorMessage('Part not found in catalog.');
        return false;
      }

      setBusy(true);
      setErrorMessage(null);
      setStatusMessage(null);

      const privRef = doc(db, 'players_private', user.uid);
      const invRef = doc(db, 'players_private', user.uid, 'inventory', part.partId);
      const txId = generateId('sell');
      const ledgerRef = doc(db, 'players_private', user.uid, 'mc_ledger', txId);

      try {
        const result = await runTransaction(db, async (tx) => {
          const privSnap = await tx.get(privRef);
          if (!privSnap.exists()) return 'missing_account' as const;
          const invSnap = await tx.get(invRef);
          if (!invSnap.exists()) return 'not_owned' as const;
          const invData = invSnap.data() as InventoryItemRecord;
          if (invData.itemKind !== 'PART' || invData.priceMc <= 0) return 'not_sellable' as const;

          const refundMc = Math.round(invData.priceMc * 0.5);
          const privData = privSnap.data() as PlayerPrivateAccount;
          const balBefore = Math.trunc(Number(privData.mcBalance ?? 0));
          const balAfter = balBefore + refundMc;
          if (balAfter > 100000000) return 'cap_exceeded' as const;

          tx.update(privRef, {
            mcBalance: balAfter,
            syncedFromDevice: 'web-dealership',
            updatedAt: serverTimestamp(),
          });

          tx.set(ledgerRef, {
            txId,
            uid: user.uid,
            playerId: privData.playerId,
            txType: 'PART_SALE',
            amount: refundMc,
            balanceBefore: balBefore,
            balanceAfter: balAfter,
            description: `Workshop: Sold ${part.displayName}`.slice(0, 120),
            sourceDevice: 'web-dealership',
            createdAt: serverTimestamp(),
          });

          tx.delete(invRef);
          return refundMc;
        });

        if (result === 'not_owned') {
          setErrorMessage('This part is not in your workshop inventory.');
          return false;
        }
        if (result === 'not_sellable') {
          setErrorMessage('Factory starter items cannot be sold.');
          return false;
        }
        if (result === 'cap_exceeded' || result === 'missing_account') {
          setErrorMessage('Unable to complete part sale.');
          return false;
        }

        setStatusMessage(`Sold ${part.displayName} for +${Number(result).toLocaleString()} MC.`);
        return true;
      } catch (err) {
        handleFirestoreError(err, OperationType.DELETE, `players_private/${user.uid}/inventory/${part.partId}`);
      } finally {
        setBusy(false);
      }
    },
    [user, privateAccount]
  );

  const setActiveBike = useCallback<FirebaseContextValue['setActiveBike']>(
    async (bikeId) => {
      if (!user || !privateAccount || !publicProfile) {
        setErrorMessage('Sign in first to select an active motorcycle.');
        return false;
      }
      const ownedSet = new Set<string>([
        ...(privateAccount.ownedBikes || []),
        ...inventoryItems.filter((i) => i.itemKind === 'BIKE').map((i) => i.itemId),
      ]);
      if (!ownedSet.has(bikeId)) {
        setErrorMessage('Purchase this motorcycle in the Dealership before riding it.');
        return false;
      }
      return updateRiderProfile({ activeBikeId: bikeId });
    },
    [user, privateAccount, publicProfile, inventoryItems, updateRiderProfile]
  );

  const submitLeaderboardEntry = useCallback<FirebaseContextValue['submitLeaderboardEntry']>(
    async (input) => {
      if (!user || !user.emailVerified || !publicProfile) {
        setErrorMessage('Sign in with a verified account to post leaderboard records.');
        return 'rejected';
      }
      if (!(VALID_BOARD_KEYS as readonly string[]).includes(input.boardKey)) {
        setErrorMessage('Invalid leaderboard board selected.');
        return 'rejected';
      }
      const cleanTime = Number(Number(input.bestTimeS).toFixed(3));
      const cleanSpeed = Number(Number(input.trapSpeedKmh).toFixed(1));
      const cleanReaction = Number(Math.max(0, Math.min(10, Number(input.reactionTimeS))).toFixed(3));
      if (!Number.isFinite(cleanTime) || cleanTime < 4.0 || cleanTime > 900.0) {
        setErrorMessage('Run time failed physics validation bounds (4.0s – 900.0s).');
        return 'rejected';
      }
      if (!Number.isFinite(cleanSpeed) || cleanSpeed < 20 || cleanSpeed > 280) {
        setErrorMessage('Trap speed failed physics validation bounds (20 – 280 km/h).');
        return 'rejected';
      }

      const entryId = `${user.uid}_${input.boardKey}`;
      const entryRef = doc(db, 'leaderboard_entries', entryId);
      const bikeId = sanitizeBikeId(input.bikeId);
      const cleanRoom = (input.verifiedRoomCode || '').trim().slice(0, 24);

      try {
        const result = await runTransaction(db, async (tx) => {
          const existingSnap = await tx.get(entryRef);
          if (existingSnap.exists()) {
            const prev = existingSnap.data() as LeaderboardEntryRecord;
            if (cleanTime >= prev.bestTimeS) {
              return 'not_faster' as const;
            }
            tx.update(entryRef, {
              riderTag: publicProfile.riderTag,
              bikeId,
              bestTimeS: cleanTime,
              trapSpeedKmh: cleanSpeed,
              reactionTimeS: cleanReaction,
              sourceMode: input.sourceMode,
              verifiedRoomCode: cleanRoom,
              updatedAt: serverTimestamp(),
            });
          } else {
            tx.set(entryRef, {
              entryId,
              uid: user.uid,
              playerId: publicProfile.playerId,
              riderTag: publicProfile.riderTag,
              boardKey: input.boardKey,
              bikeId,
              bestTimeS: cleanTime,
              trapSpeedKmh: cleanSpeed,
              reactionTimeS: cleanReaction,
              sourceMode: input.sourceMode,
              verifiedRoomCode: cleanRoom,
              createdAt: serverTimestamp(),
              updatedAt: serverTimestamp(),
            });
          }

          if (
            input.boardKey === 'DRAG_402' &&
            (publicProfile.bestDrag402s === 0 || cleanTime < publicProfile.bestDrag402s)
          ) {
            tx.update(doc(db, 'players_public', user.uid), {
              bestDrag402s: cleanTime,
              updatedAt: serverTimestamp(),
            });
          }

          return 'saved' as const;
        });

        if (result === 'saved') {
          setStatusMessage(`Leaderboard record updated for ${input.boardKey}: ${cleanTime.toFixed(3)}s`);
        }
        return result;
      } catch (err) {
        handleFirestoreError(err, OperationType.WRITE, `leaderboard_entries/${entryId}`);
      }
    },
    [user, publicProfile]
  );

  const registerCloudRoom = useCallback<FirebaseContextValue['registerCloudRoom']>(
    async (input) => {
      if (!user || !user.emailVerified || !publicProfile) return false;
      const cleanRoomId = input.roomId.replace(/[^a-zA-Z0-9_-]/g, '').slice(0, 64);
      const cleanCode = input.roomCode.toUpperCase().replace(/[^A-Z0-9-]/g, '').slice(0, 12);
      if (cleanRoomId.length < 4 || cleanCode.length < 4) return false;
      const dist = Math.max(0, Math.min(50000, Math.trunc(input.distanceM)));
      const inferredBoard: BoardKey =
        input.boardKey ||
        (input.mode === 'MOTOCROSS'
          ? 'MX_PAMPANGA'
          : input.mode === 'CIRCUIT_GP'
            ? 'GP_CLARK'
            : (`DRAG_${[201, 402, 805, 1000, 2000].includes(dist) ? dist : 402}` as BoardKey));
      try {
        await setDoc(doc(db, 'multiplayer_rooms', cleanRoomId), {
          roomId: cleanRoomId,
          roomCode: cleanCode,
          hostUid: user.uid,
          hostPlayerId: publicProfile.playerId,
          hostRiderTag: publicProfile.riderTag,
          mode: input.mode,
          boardKey: inferredBoard,
          trackLabel: input.trackLabel.trim().slice(0, 48) || '402m Quarter Mile',
          distanceM: dist,
          laps: Math.max(1, Math.min(25, Math.trunc(input.laps ?? (input.mode === 'MOTOCROSS' || input.mode === 'CIRCUIT_GP' ? 2 : 1)))),
          isPrivate: input.isPrivate,
          maxPlayers: Math.max(2, Math.min(8, Math.trunc(input.maxPlayers))),
          playerCount: 1,
          betAmountMc: Math.max(0, Math.min(500000, Math.trunc(input.betAmountMc ?? 0))),
          payoutMode: input.payoutMode ?? 'WINNER_ALL',
          status: 'OPEN',
          enetHost: (input.enetHost || '').trim().slice(0, 64),
          enetPort: Math.max(0, Math.min(65535, Math.trunc(input.enetPort ?? 7777))),
          createdAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        });
        return true;
      } catch {
        return false;
      }
    },
    [user, publicProfile]
  );

  const closeCloudRoom = useCallback<FirebaseContextValue['closeCloudRoom']>(
    async (roomId) => {
      if (!user || !user.emailVerified) return;
      const cleanRoomId = roomId.replace(/[^a-zA-Z0-9_-]/g, '').slice(0, 64);
      if (cleanRoomId.length < 4) return;
      try {
        await updateDoc(doc(db, 'multiplayer_rooms', cleanRoomId), {
          status: 'CLOSED',
          updatedAt: serverTimestamp(),
        });
      } catch {
        // Ignore if room was never mirrored to Firestore or already closed
      }
    },
    [user]
  );

  const buildGodotAccountJson = useCallback(() => {
    if (!user || !publicProfile || !privateAccount) return '';
    const ownedBikeIds = Array.from(
      new Set<string>([
        ...(privateAccount.ownedBikes || []),
        ...inventoryItems.filter((i) => i.itemKind === 'BIKE').map((i) => i.itemId),
      ])
    );
    const ownedPartIds = inventoryItems
      .filter((i) => i.itemKind === 'PART')
      .map((i) => i.itemId);
    return JSON.stringify({
      uid: user.uid,
      playerId: publicProfile.playerId,
      riderTag: publicProfile.riderTag,
      email: privateAccount.email,
      activeBikeId: publicProfile.activeBikeId,
      mcBalance: privateAccount.mcBalance,
      ownedBikes: ownedBikeIds,
      ownedParts: ownedPartIds,
      syncedTxIds: ledgerEntries.slice(0, 50).map((entry) => entry.txId),
    });
  }, [user, publicProfile, privateAccount, inventoryItems, ledgerEntries]);

  const importGodotSyncJson = useCallback(
    async (rawJson: string) => {
      if (!user || !privateAccount) {
        setErrorMessage('Sign in first to sync Godot wallet data.');
        return false;
      }

      setBusy(true);
      setErrorMessage(null);
      setStatusMessage(null);

      try {
        let parsed: Record<string, unknown>;
        try {
          parsed = JSON.parse(rawJson.trim()) as Record<string, unknown>;
        } catch {
          setErrorMessage(
            'Invalid Garage Sync JSON. Copy it from the Garage Account & Wallet dialog in Godot.'
          );
          return false;
        }

        const activeBikeId = sanitizeBikeId(parsed.activeBikeId ?? parsed.active_bike_id);
        const bestRaw = parsed.bestDrag402s;
        const bestDrag402s = typeof bestRaw === 'number' && bestRaw > 0 ? bestRaw : undefined;
        const ownedRaw = parsed.ownedBikes ?? parsed.owned_bikes;
        const incomingBikes = Array.isArray(ownedRaw)
          ? ownedRaw.filter((x): x is string => typeof x === 'string')
          : [];

        const profileOk = await updateRiderProfile({
          activeBikeId,
          bestDrag402s,
          syncedFromDevice: 'godot-4-client',
        });
        if (!profileOk) return false;

        const dragRecordsRaw = parsed.dragRecords;
        let syncedBoards = 0;
        if (dragRecordsRaw && typeof dragRecordsRaw === 'object') {
          const distToBoard: Record<string, BoardKey> = {
            '201': 'DRAG_201',
            '402': 'DRAG_402',
            '805': 'DRAG_805',
            '1000': 'DRAG_1000',
            '2000': 'DRAG_2000',
          };
          for (const [distStr, recRaw] of Object.entries(dragRecordsRaw as Record<string, unknown>)) {
            const boardKey = distToBoard[distStr];
            if (!boardKey || !recRaw || typeof recRaw !== 'object') continue;
            const rec = recRaw as Record<string, unknown>;
            const etS = Number(rec.et_s ?? 0);
            const trapKmh = Number(rec.trap_kmh ?? 0);
            const rxS = Math.max(0, Number(rec.reaction_s ?? 0));
            if (etS >= 4.0 && etS <= 900.0 && trapKmh >= 20 && trapKmh <= 280) {
              const lbRes = await submitLeaderboardEntry({
                boardKey,
                bikeId: activeBikeId,
                bestTimeS: etS,
                trapSpeedKmh: trapKmh,
                reactionTimeS: rxS,
                sourceMode: 'GODOT_SYNC',
                verifiedRoomCode: 'GODOT-LOCAL',
              });
              if (lbRes === 'saved') syncedBoards++;
            }
          }
        }

        const pendingRaw = parsed.pendingLedger;
        let appliedCount = 0;
        let duplicateCount = 0;

        if (Array.isArray(pendingRaw) && pendingRaw.length > 0) {
          for (const rawEntry of pendingRaw) {
            if (!rawEntry || typeof rawEntry !== 'object') continue;
            const entry = rawEntry as Record<string, unknown>;
            const rawTxId = typeof entry.txId === 'string' ? entry.txId.trim() : '';
            const amount = Math.trunc(Number(entry.amount ?? 0));
            const txType = sanitizeTxType(entry.txType);
            const desc =
              typeof entry.description === 'string'
                ? entry.description
                : 'Godot Offline Activity';
            if (!VALID_ID_REGEX.test(rawTxId) || !Number.isFinite(amount) || amount === 0) {
              continue;
            }

            if (txType === 'BIKE_PURCHASE' && amount < 0) {
              const matchedBike = DEALERSHIP_BIKES.find(
                (b) => desc.includes(b.displayName) || (incomingBikes.includes(b.id) && b.priceMc === Math.abs(amount))
              );
              if (matchedBike) {
                const okBike = await runTransaction(db, async (tx) => {
                  const privRef = doc(db, 'players_private', user.uid);
                  const ledgerRef = doc(db, 'players_private', user.uid, 'mc_ledger', rawTxId);
                  const invRef = doc(db, 'players_private', user.uid, 'inventory', matchedBike.id);
                  const privSnap = await tx.get(privRef);
                  const ledgerSnap = await tx.get(ledgerRef);
                  const invSnap = await tx.get(invRef);
                  if (!privSnap.exists()) return 'rejected' as const;
                  if (ledgerSnap.exists()) return 'duplicate' as const;
                  const pData = privSnap.data() as PlayerPrivateAccount;
                  const balBefore = Math.trunc(Number(pData.mcBalance ?? 0));
                  const balAfter = balBefore + amount;
                  if (balAfter < 0) return 'rejected' as const;
                  const nextBikes = pData.ownedBikes.includes(matchedBike.id)
                    ? pData.ownedBikes
                    : [...pData.ownedBikes, matchedBike.id];
                  tx.update(privRef, {
                    mcBalance: balAfter,
                    ownedBikes: nextBikes,
                    syncedFromDevice: 'godot-4-client',
                    updatedAt: serverTimestamp(),
                  });
                  tx.set(ledgerRef, {
                    txId: rawTxId,
                    uid: user.uid,
                    playerId: pData.playerId,
                    txType: 'BIKE_PURCHASE',
                    amount,
                    balanceBefore: balBefore,
                    balanceAfter: balAfter,
                    description: desc.slice(0, 120),
                    sourceDevice: 'godot-4-client',
                    createdAt: serverTimestamp(),
                  });
                  if (!invSnap.exists()) {
                    tx.set(invRef, {
                      itemId: matchedBike.id,
                      uid: user.uid,
                      itemKind: 'BIKE',
                      category: matchedBike.categoryLabel.slice(0, 32),
                      displayName: matchedBike.displayName.slice(0, 80),
                      priceMc: Math.abs(amount),
                      acquiredVia: 'DEALERSHIP',
                      txId: rawTxId,
                      createdAt: serverTimestamp(),
                    });
                  }
                  return 'applied' as const;
                });
                if (okBike === 'applied') appliedCount++;
                else if (okBike === 'duplicate') duplicateCount++;
                continue;
              }
            }

            if (txType === 'PART_PURCHASE' && amount < 0) {
              const matchedPart = AFTERMARKET_PARTS.find(
                (p) => desc.includes(p.displayName) || p.priceMc === Math.abs(amount)
              );
              if (matchedPart) {
                const okPart = await runTransaction(db, async (tx) => {
                  const privRef = doc(db, 'players_private', user.uid);
                  const ledgerRef = doc(db, 'players_private', user.uid, 'mc_ledger', rawTxId);
                  const invRef = doc(db, 'players_private', user.uid, 'inventory', matchedPart.partId);
                  const privSnap = await tx.get(privRef);
                  const ledgerSnap = await tx.get(ledgerRef);
                  const invSnap = await tx.get(invRef);
                  if (!privSnap.exists()) return 'rejected' as const;
                  if (ledgerSnap.exists()) return 'duplicate' as const;
                  const pData = privSnap.data() as PlayerPrivateAccount;
                  const balBefore = Math.trunc(Number(pData.mcBalance ?? 0));
                  const balAfter = balBefore + amount;
                  if (balAfter < 0) return 'rejected' as const;
                  tx.update(privRef, {
                    mcBalance: balAfter,
                    syncedFromDevice: 'godot-4-client',
                    updatedAt: serverTimestamp(),
                  });
                  tx.set(ledgerRef, {
                    txId: rawTxId,
                    uid: user.uid,
                    playerId: pData.playerId,
                    txType: 'PART_PURCHASE',
                    amount,
                    balanceBefore: balBefore,
                    balanceAfter: balAfter,
                    description: desc.slice(0, 120),
                    sourceDevice: 'godot-4-client',
                    createdAt: serverTimestamp(),
                  });
                  if (!invSnap.exists()) {
                    tx.set(invRef, {
                      itemId: matchedPart.partId,
                      uid: user.uid,
                      itemKind: 'PART',
                      category: matchedPart.slotLabel.slice(0, 32),
                      displayName: matchedPart.displayName.slice(0, 80),
                      priceMc: Math.abs(amount),
                      acquiredVia: 'WORKSHOP',
                      txId: rawTxId,
                      createdAt: serverTimestamp(),
                    });
                  }
                  return 'applied' as const;
                });
                if (okPart === 'applied') appliedCount++;
                else if (okPart === 'duplicate') duplicateCount++;
                continue;
              }
            }

            if (txType === 'PART_SALE' && amount > 0) {
              const matchedPart = AFTERMARKET_PARTS.find((p) => desc.includes(p.displayName));
              if (matchedPart) {
                const okSale = await runTransaction(db, async (tx) => {
                  const privRef = doc(db, 'players_private', user.uid);
                  const ledgerRef = doc(db, 'players_private', user.uid, 'mc_ledger', rawTxId);
                  const invRef = doc(db, 'players_private', user.uid, 'inventory', matchedPart.partId);
                  const privSnap = await tx.get(privRef);
                  const ledgerSnap = await tx.get(ledgerRef);
                  const invSnap = await tx.get(invRef);
                  if (!privSnap.exists()) return 'rejected' as const;
                  if (ledgerSnap.exists()) return 'duplicate' as const;
                  const pData = privSnap.data() as PlayerPrivateAccount;
                  const balBefore = Math.trunc(Number(pData.mcBalance ?? 0));
                  const balAfter = balBefore + amount;
                  if (balAfter > 100000000) return 'rejected' as const;
                  tx.update(privRef, {
                    mcBalance: balAfter,
                    syncedFromDevice: 'godot-4-client',
                    updatedAt: serverTimestamp(),
                  });
                  tx.set(ledgerRef, {
                    txId: rawTxId,
                    uid: user.uid,
                    playerId: pData.playerId,
                    txType: 'PART_SALE',
                    amount,
                    balanceBefore: balBefore,
                    balanceAfter: balAfter,
                    description: desc.slice(0, 120),
                    sourceDevice: 'godot-4-client',
                    createdAt: serverTimestamp(),
                  });
                  if (invSnap.exists()) {
                    const invData = invSnap.data() as InventoryItemRecord;
                    if (invData.itemKind === 'PART' && invData.priceMc > 0 && amount <= invData.priceMc) {
                      tx.delete(invRef);
                    }
                  }
                  return 'applied' as const;
                });
                if (okSale === 'applied') appliedCount++;
                else if (okSale === 'duplicate') duplicateCount++;
                continue;
              }
            }

            const res = await executeMcTransaction({
              txId: rawTxId,
              txType,
              amount,
              description: desc,
              sourceDevice: 'godot-4-client',
            });
            if (res === 'applied') appliedCount++;
            else if (res === 'duplicate') duplicateCount++;
          }

          setStatusMessage(
            `Synced Godot garage & ledger: ${appliedCount} new transaction(s) committed` +
              (duplicateCount > 0 ? `, ${duplicateCount} already synced` : '') +
              (syncedBoards > 0 ? ` · ${syncedBoards} leaderboard record(s) updated.` : '.')
          );
          return true;
        }

        const mcRaw = parsed.mcBalance ?? parsed.local_mc_balance;
        if (typeof mcRaw === 'number') {
          const targetBal = Math.trunc(mcRaw);
          const delta = targetBal - privateAccount.mcBalance;
          if (delta !== 0 && Math.abs(delta) <= 500000) {
            const res = await executeMcTransaction({
              txId: generateId('sync'),
              txType: 'OFFLINE_SYNC',
              amount: delta,
              description: 'Godot Offline Balance Reconciliation',
              sourceDevice: 'godot-4-client',
            });
            if (res === 'applied') {
              setStatusMessage(
                `Synced Godot garage, ledger & ${syncedBoards} leaderboard record(s).`
              );
              return true;
            }
          }
        }

        setStatusMessage(
          syncedBoards > 0
            ? `Synced Godot garage & updated ${syncedBoards} cloud leaderboard record(s).`
            : 'Synced Godot garage progress to your cloud profile.'
        );
        return true;
      } finally {
        setBusy(false);
      }
    },
    [user, privateAccount, updateRiderProfile, executeMcTransaction, submitLeaderboardEntry]
  );

  return (
    <FirebaseContext.Provider
      value={{
        user,
        authReady,
        isConnected,
        publicProfile,
        privateAccount,
        ledgerEntries,
        inventoryItems,
        leaderboardEntries,
        cloudRooms,
        adminRole,
        activeRateConfig,
        androidReleaseConfig,
        rateVersions,
        myLoadRequests,
        allLoadRequests,
        adminUsers,
        auditLogs,
        allPlayersPublic,
        busy,
        statusMessage,
        errorMessage,
        signInWithGoogle,
        signOutAccount,
        updateRiderProfile,
        executeMcTransaction,
        claimDailyBonus,
        submitLoadRequest,
        publishRateVersion,
        publishAndroidRelease,
        reviewLoadRequest,
        applyWalletCorrection,
        grantAdminRole,
        revokeAdminRole,
        purchaseBike,
        purchasePart,
        sellPart,
        setActiveBike,
        submitLeaderboardEntry,
        registerCloudRoom,
        closeCloudRoom,
        buildGodotAccountJson,
        importGodotSyncJson,
      }}
    >
      {children}
    </FirebaseContext.Provider>
  );
}

export function useFirebase(): FirebaseContextValue {
  const ctx = useContext(FirebaseContext);
  if (!ctx) {
    throw new Error('useFirebase must be used inside FirebaseProvider');
  }
  return ctx;
}
