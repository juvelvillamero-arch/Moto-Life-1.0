# MOTO LIFE Phases 5–9 — Firestore Security Specification

## 1. Data Invariants
1. **Identity Binding & Verified Email**: Every write requires `request.auth != null && request.auth.token.email_verified == true`.
2. **RBAC Admin Authority**: Super Admin (`juvelvillamero@gmail.com` or `admins/{uid}.role == 'super_admin'`) manages `/admins/{uid}`; Admins (`isAdmin()`) review `/load_requests/{requestId}`, publish `/economy_rate_versions/{versionId}` and `/economy_config/active`, apply atomic `/players_private/{uid}` wallet corrections, and write immutable `/admin_audit_logs/{logId}`.
3. **Self-Assigned Role Prevention**: Regular players cannot write `/admins/{uid}` or change `role` on `/players_private/{uid}`.
4. **Rate-Verified Manual Load Requests**: Players can create `/load_requests/{requestId}` ONLY with `status == 'PENDING'`, `reviewedByUid == ''`, `reviewNote == ''`, and `expectedMcAmount == phpAmount * phpToMcRate` matching an existing `/economy_rate_versions/{rateVersionId}` document.
5. **Terminal State Locking**: Once a `/load_requests/{requestId}` transitions out of `'PENDING'` to `'APPROVED'` or `'REJECTED'`, all further updates and deletes are strictly denied.
6. **Admin Ledger Isolation**: Regular users cannot create `'LOAD_VERIFIED'` or `'ADMIN_CORRECTION'` ledger entries; only `isAdmin()` can write those entries atomically with parent `players_private/{uid}.mcBalance`.
7. **Immutable History**: `/economy_rate_versions/{versionId}`, `/admin_audit_logs/{logId}`, and `/players_private/{uid}/mc_ledger/{txId}` forbid all `update` and `delete` operations.
8. **Dealership & Workshop Inventory Atomicity (Phase 8)**:
   - Creating any non-starter `/players_private/{uid}/inventory/{itemId}` entry (`acquiredVia in ['DEALERSHIP', 'WORKSHOP']`) requires `priceMc > 0`, an atomic `mc_ledger/{txId}` entry with `amount == -priceMc`, and a matching `getAfter(/players_private/{uid}).mcBalance == get(/players_private/{uid}).mcBalance - priceMc`.
   - Starter `'STARTER'` entries (`priceMc == 0`) are restricted exclusively to the 5 starter motorcycles (`kalye_125`, `aero_155`, `bullets_150`, `mx_250`, `gp_150`) and cannot be forged for premium bikes or aftermarket parts.
   - Deleting an inventory item is forbidden for motorcycles and permitted for aftermarket parts ONLY when paired with a positive `mcBalance` refund (`PART_SALE`).
   - Adding new non-starter motorcycles to `players_private/{uid}.ownedBikes` requires an atomic MC deduction (`mcBalance < existing().mcBalance`).
9. **Authoritative Leaderboards & Multiplayer Rooms (Phase 9)**:
   - `/leaderboard_entries/{entryId}` is deterministically keyed as `{uid}_{boardKey}`, binds `uid == request.auth.uid` and `playerId == players_public/{uid}.playerId`, enforces physics plausibility (`4.0s <= bestTimeS <= 900.0s`, `20 <= trapSpeedKmh <= 280`), forbids non-improving overwrites (`incoming().bestTimeS < existing().bestTimeS` for players), and restricts deletion to Admins.
   - `/multiplayer_rooms/{roomId}` binds `hostUid == request.auth.uid`, hides `isPrivate == true` rooms from public `list` queries, enforces terminal locking once `status == 'CLOSED'`, and only permits host or Admin mutations.

10. **Friends System & Exact-Key Player Directory**:
   - `/player_directory/{playerId}` forbids `list` queries (`allow list: if false`) to prevent user scraping, allowing only verified exact `get` lookups by valid `ML-XXXX-XXXX` Player ID, and restricts writes to the matching `uid == request.auth.uid`.
   - `/friend_requests/{reqId}` requires deterministic `{fromUid}_to_{toUid}` keys, forbids self-requests (`toUid != fromUid`), locks updates once `status != 'PENDING'`, and only allows the recipient (`toUid`) to transition to `'ACCEPTED'` or `'DECLINED'`.
   - `/players_public/{uid}/friends/{friendUid}` forbids creating friendship records without a corresponding `'ACCEPTED'` `friend_requests` document checked via `existsAfter`/`getAfter`, preventing unsolicited friend injection.

## 2. Dirty Dozen Adversarial Payloads (+ Phase 9 & Friends Guards)
1. **Unauthenticated Access**: Any read/write with `auth = null` -> DENIED.
2. **Unverified Email Admin Spoof**: `email = "juvelvillamero@gmail.com"` with `email_verified: false` -> DENIED.
3. **Non-Admin Creating `admins/{uid}`**: Player attempts to grant themselves `super_admin` -> DENIED.
4. **Player Forging `LOAD_VERIFIED` in Own Ledger**: Player attempts to write `txType: "LOAD_VERIFIED"` into `mc_ledger` -> DENIED.
5. **Player Approving Own `load_requests`**: Player attempts `update` on `load_requests` changing `status` to `APPROVED` -> DENIED.
6. **Double-Approve Replay on `load_requests`**: Admin attempts to update an already `APPROVED` load request -> DENIED (`existing().status == 'PENDING'`).
7. **Forged Conversion Rate on `load_requests`**: Player submits `phpAmount: 100, phpToMcRate: 9999, expectedMcAmount: 999900` -> DENIED (`get(/economy_rate_versions/$(rateVersionId))`).
8. **Mutating/Deleting Published Rate Version**: Even an Admin attempts to `update` or `delete` `/economy_rate_versions/{versionId}` -> DENIED.
9. **Mutating/Deleting Audit Log**: Anyone attempts to `update` or `delete` `/admin_audit_logs/{logId}` -> DENIED.
10. **Non-Atomic Ledger Write**: `mc_ledger` create without matching `getAfter(players_private).mcBalance == balanceAfter` -> DENIED.
11. **Free Dealership Bike / Part Unlock Spoof**: Player creates `/players_private/{uid}/inventory/r3_320` with `acquiredVia: 'STARTER'` or `priceMc: 0`, or appends `r3_320` to `ownedBikes` without decreasing `mcBalance` -> DENIED.
12. **Part Resale Without Refund / Bike Deletion / Ghost Field**: Deleting a bike from `inventory`, deleting a part without increasing `mcBalance`, or injecting extra fields -> DENIED.
13. **Impossible Physics Time / Cross-User Leaderboard Spoof**: Creating `leaderboard_entries` with `bestTimeS: 0.05` or `entryId` not matching `{uid}_{boardKey}`, or overwriting with a slower time -> DENIED.
14. **Private Friend Room Scraping / Closed Room Hijack**: Calling `list` on `multiplayer_rooms` matching `isPrivate == true` from a non-host player, or updating a `CLOSED` room -> DENIED.
15. **Player Directory Scraping / Unsolicited Friend Injection**: Listing `/player_directory`, sender accepting their own `friend_requests` (`toUid != request.auth.uid`), or writing `/players_public/{uid}/friends/{friendUid}` without an `'ACCEPTED'` `friend_requests` record -> DENIED.

