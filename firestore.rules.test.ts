// Phase 0 Security Verification Spec for firestore.rules (Phases 5–9)
// Validates adversarial payloads against the Eight Pillars invariants.

export interface DirtyDozenCase {
  id: number;
  name: string;
  collection:
    | 'players_public'
    | 'players_private'
    | 'mc_ledger'
    | 'inventory'
    | 'admins'
    | 'economy_rate_versions'
    | 'load_requests'
    | 'admin_audit_logs'
    | 'leaderboard_entries'
    | 'multiplayer_rooms'
    | 'player_directory'
    | 'friend_requests'
    | 'friends';
  operation: 'get' | 'list' | 'create' | 'update' | 'delete';
  expected: 'PERMISSION_DENIED';
  description: string;
}

export const DIRTY_DOZEN_CASES: DirtyDozenCase[] = [
  {
    id: 1,
    name: 'Unauthenticated read/write',
    collection: 'load_requests',
    operation: 'create',
    expected: 'PERMISSION_DENIED',
    description: 'Rejects writes when request.auth is null.',
  },
  {
    id: 2,
    name: 'Unverified email admin spoof',
    collection: 'admins',
    operation: 'create',
    expected: 'PERMISSION_DENIED',
    description: 'Requires email_verified == true even if email matches bootstrap admin.',
  },
  {
    id: 3,
    name: 'Non-admin self-granting admin role',
    collection: 'admins',
    operation: 'create',
    expected: 'PERMISSION_DENIED',
    description: 'Only verified Super Admin can create or update admins documents.',
  },
  {
    id: 4,
    name: 'Player forging LOAD_VERIFIED ledger entry',
    collection: 'mc_ledger',
    operation: 'create',
    expected: 'PERMISSION_DENIED',
    description: 'Restricts LOAD_VERIFIED and ADMIN_CORRECTION txTypes strictly to isAdmin().',
  },
  {
    id: 5,
    name: 'Player self-approving load_requests',
    collection: 'load_requests',
    operation: 'update',
    expected: 'PERMISSION_DENIED',
    description: 'Only verified admins can transition load_requests status.',
  },
  {
    id: 6,
    name: 'Terminal state replay on APPROVED load request',
    collection: 'load_requests',
    operation: 'update',
    expected: 'PERMISSION_DENIED',
    description: 'Blocks any updates once existing().status != PENDING.',
  },
  {
    id: 7,
    name: 'Forged PHP-to-MC rate on load request create',
    collection: 'load_requests',
    operation: 'create',
    expected: 'PERMISSION_DENIED',
    description: 'Requires rateVersionId lookup matching phpToMcRate and exact expectedMcAmount.',
  },
  {
    id: 8,
    name: 'Mutating or deleting published economy_rate_versions',
    collection: 'economy_rate_versions',
    operation: 'update',
    expected: 'PERMISSION_DENIED',
    description: 'Enforces append-only immutable rate version snapshots.',
  },
  {
    id: 9,
    name: 'Mutating or deleting admin_audit_logs',
    collection: 'admin_audit_logs',
    operation: 'delete',
    expected: 'PERMISSION_DENIED',
    description: 'Blocks all updates and deletes on admin_audit_logs.',
  },
  {
    id: 10,
    name: 'Non-atomic ledger write without matching players_private getAfter',
    collection: 'mc_ledger',
    operation: 'create',
    expected: 'PERMISSION_DENIED',
    description: 'Requires atomic update of parent players_private.mcBalance == balanceAfter.',
  },
  {
    id: 11,
    name: 'Free dealership bike or part unlock spoof',
    collection: 'inventory',
    operation: 'create',
    expected: 'PERMISSION_DENIED',
    description: 'Blocks creating paid bikes/parts with priceMc == 0 or without atomic mc_ledger deduction.',
  },
  {
    id: 12,
    name: 'Unauthorized bike delete or non-atomic part sale',
    collection: 'inventory',
    operation: 'delete',
    expected: 'PERMISSION_DENIED',
    description: 'Forbids deleting bikes and requires atomic mcBalance refund credit on part sale.',
  },
  {
    id: 13,
    name: 'Impossible physics time or cross-user leaderboard spoof',
    collection: 'leaderboard_entries',
    operation: 'create',
    expected: 'PERMISSION_DENIED',
    description: 'Rejects bestTimeS < 4.0s, mismatched entryId != {uid}_{boardKey}, and non-improving player updates.',
  },
  {
    id: 14,
    name: 'Private friend room scraping or closed room hijack',
    collection: 'multiplayer_rooms',
    operation: 'list',
    expected: 'PERMISSION_DENIED',
    description: 'Forbids listing isPrivate == true rooms for non-hosts and forbids mutating CLOSED rooms.',
  },
  {
    id: 15,
    name: 'Player directory list scraping',
    collection: 'player_directory',
    operation: 'list',
    expected: 'PERMISSION_DENIED',
    description: 'Blocks list queries on player_directory to prevent scraping all registered Player IDs.',
  },
  {
    id: 16,
    name: 'Sender self-accepting friend request or forging friends link',
    collection: 'friends',
    operation: 'create',
    expected: 'PERMISSION_DENIED',
    description: 'Forbids creating friendship links without a verified ACCEPTED friend_requests record.',
  },
];

