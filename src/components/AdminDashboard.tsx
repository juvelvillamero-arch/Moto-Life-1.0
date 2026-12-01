import { useEffect, useMemo, useState } from 'react';
import {
  CheckCircle2,
  ClipboardList,
  ExternalLink,
  Scale,
  ShieldAlert,
  Sliders,
  Smartphone,
  UserPlus,
  XCircle,
} from 'lucide-react';
import { useFirebase } from '../context/FirebaseContext';

export function AdminDashboard() {
  const {
    user,
    adminRole,
    activeRateConfig,
    androidReleaseConfig,
    rateVersions,
    allLoadRequests,
    adminUsers,
    auditLogs,
    allPlayersPublic,
    busy,
    statusMessage,
    errorMessage,
    publishRateVersion,
    publishAndroidRelease,
    reviewLoadRequest,
    applyWalletCorrection,
    grantAdminRole,
    revokeAdminRole,
  } = useFirebase();

  const [reviewNotes, setReviewNotes] = useState<Record<string, string>>({});

  const [ratePhpToMc, setRatePhpToMc] = useState<string>(
    String(activeRateConfig?.phpToMcRate ?? 100)
  );
  const [minLoadPhp, setMinLoadPhp] = useState<string>(
    String(activeRateConfig?.minLoadPhp ?? 50)
  );
  const [maxLoadPhp, setMaxLoadPhp] = useState<string>(
    String(activeRateConfig?.maxLoadPhp ?? 5000)
  );
  const [rateNotes, setRateNotes] = useState<string>('');

  const [apkVersion, setApkVersion] = useState<string>('v1.0.0-tester');
  const [apkUrl, setApkUrl] = useState<string>('');
  const [apkNotes, setApkNotes] = useState<string>(
    'Install the APK on Android, allow Unknown Apps if prompted, then sign in with Google inside MOTO LIFE to sync your Rider ID and join Cloud or LAN rooms.'
  );
  const [apkFormDirty, setApkFormDirty] = useState<boolean>(false);

  const [selectedUid, setSelectedUid] = useState<string>('');
  const [deltaMc, setDeltaMc] = useState<string>('1000');
  const [correctionReason, setCorrectionReason] = useState<string>('');

  const [newAdminUid, setNewAdminUid] = useState<string>('');
  const [newAdminEmail, setNewAdminEmail] = useState<string>('');
  const [newAdminRole, setNewAdminRole] = useState<'admin' | 'super_admin'>('admin');

  useEffect(() => {
    if (!androidReleaseConfig || apkFormDirty) return;
    setApkVersion(androidReleaseConfig.versionLabel || 'v1.0.0-tester');
    setApkUrl(androidReleaseConfig.apkUrl || '');
    if (androidReleaseConfig.testerNotes) {
      setApkNotes(androidReleaseConfig.testerNotes);
    }
  }, [androidReleaseConfig, apkFormDirty]);

  const pendingLoads = useMemo(
    () => allLoadRequests.filter((r) => r.status === 'PENDING'),
    [allLoadRequests]
  );

  if (!adminRole) {
    return (
      <div className="rounded-xl border border-red-900/60 bg-[#121722] p-8 text-center space-y-2">
        <ShieldAlert className="h-8 w-8 text-rose-400 mx-auto" />
        <h2 className="text-lg font-semibold text-slate-100">Admin Access Required</h2>
        <p className="text-sm text-slate-400">
          Your Google account does not hold Admin or Super Admin privileges.
        </p>
      </div>
    );
  }

  const effectiveTargetUid = selectedUid || allPlayersPublic[0]?.uid || user?.uid || '';

  const handlePublishRate = async (e: React.FormEvent) => {
    e.preventDefault();
    const ok = await publishRateVersion({
      phpToMcRate: Number(ratePhpToMc),
      minLoadPhp: Number(minLoadPhp),
      maxLoadPhp: Number(maxLoadPhp),
      notes: rateNotes,
    });
    if (ok) setRateNotes('');
  };

  const handleCorrection = async (e: React.FormEvent) => {
    e.preventDefault();
    const ok = await applyWalletCorrection({
      targetUid: effectiveTargetUid,
      deltaMc: Number(deltaMc),
      reason: correctionReason,
    });
    if (ok) setCorrectionReason('');
  };

  const handleGrantAdmin = async (e: React.FormEvent) => {
    e.preventDefault();
    const ok = await grantAdminRole({
      targetUid: newAdminUid,
      targetEmail: newAdminEmail,
      role: newAdminRole,
    });
    if (ok) {
      setNewAdminUid('');
      setNewAdminEmail('');
    }
  };

  const handlePublishApk = async (e: React.FormEvent) => {
    e.preventDefault();
    const ok = await publishAndroidRelease({
      versionLabel: apkVersion,
      apkUrl,
      testerNotes: apkNotes,
    });
    if (ok) {
      setApkFormDirty(false);
    }
  };

  return (
    <div className="space-y-6">
      <div className="border-b border-slate-800 pb-5 flex flex-wrap items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-semibold tracking-tight text-slate-50">
            Phase 7 · Administrator Web Dashboard
          </h1>
          <p className="mt-1 text-sm text-slate-400">
            Manual payment load verification, versioned PHP-to-MC rate governance, atomic wallet corrections, and immutable audit logs.
          </p>
        </div>

        <div className="rounded-lg border border-orange-800/60 bg-orange-950/30 px-3.5 py-2 text-xs font-mono text-orange-300">
          Role: {adminRole === 'super_admin' ? 'SUPER ADMIN' : 'ADMIN'} · {user?.email}
        </div>
      </div>

      {errorMessage && (
        <div className="rounded-lg border border-red-800/70 bg-red-950/30 px-4 py-3 text-xs text-red-200">
          {errorMessage}
        </div>
      )}

      {statusMessage && (
        <div className="rounded-lg border border-emerald-800/70 bg-emerald-950/30 px-4 py-3 text-xs text-emerald-200">
          {statusMessage}
        </div>
      )}

      {/* Admin KPI Summary */}
      <div className="grid gap-4 sm:grid-cols-3">
        <div className="rounded-xl border border-slate-800 bg-[#121722] p-5">
          <div className="text-xs text-slate-400">Pending Load Verifications</div>
          <div className="mt-1.5 font-mono text-2xl font-bold text-amber-400 tabular-nums">
            {pendingLoads.length}
          </div>
          <div className="mt-1 text-xs text-slate-500">
            {allLoadRequests.length} total load submission(s)
          </div>
        </div>

        <div className="rounded-xl border border-slate-800 bg-[#121722] p-5">
          <div className="text-xs text-slate-400">Active PHP-to-MC Rate</div>
          <div className="mt-1.5 font-mono text-2xl font-bold text-orange-400 tabular-nums">
            {activeRateConfig ? `1 PHP = ${activeRateConfig.phpToMcRate} MC` : 'Unset'}
          </div>
          <div className="mt-1 text-xs text-slate-500">
            {activeRateConfig
              ? `Version v${activeRateConfig.versionNumber} (${activeRateConfig.minLoadPhp}–${activeRateConfig.maxLoadPhp} PHP)`
              : 'Publish Rate v1 below'}
          </div>
        </div>

        <div className="rounded-xl border border-slate-800 bg-[#121722] p-5">
          <div className="text-xs text-slate-400">Registered Riders & Audit Events</div>
          <div className="mt-1.5 font-mono text-2xl font-bold text-slate-100 tabular-nums">
            {allPlayersPublic.length} riders
          </div>
          <div className="mt-1 text-xs text-slate-500">
            {auditLogs.length} immutable audit log entries
          </div>
        </div>
      </div>

      {/* Tester Android APK Distribution */}
      <form
        onSubmit={(e) => void handlePublishApk(e)}
        className="rounded-xl border border-slate-800 bg-[#121722] p-6 space-y-4"
      >
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div className="flex items-center gap-2.5">
            <Smartphone className="h-4 w-4 text-orange-400" />
            <div>
              <h2 className="text-base font-semibold text-slate-100">
                Tester Android APK Distribution
              </h2>
              <p className="text-xs text-slate-400">
                Publish a compiled <code className="font-mono text-slate-200">.apk</code> link (from GitHub Actions / GitHub Releases / Google Drive) so phone testers can install MOTO LIFE in 1 tap without opening Godot.
              </p>
            </div>
          </div>
          <span
            className={`font-mono text-xs font-semibold ${
              androidReleaseConfig?.apkUrl ? 'text-emerald-400' : 'text-amber-400'
            }`}
          >
            {androidReleaseConfig?.apkUrl
              ? `LIVE · ${androidReleaseConfig.versionLabel}`
              : 'NO APK LINK PUBLISHED'}
          </span>
        </div>

        <div className="grid gap-3 md:grid-cols-3">
          <div>
            <label className="block text-xs font-medium text-slate-300 mb-1">
              Release Version Label
            </label>
            <input
              type="text"
              value={apkVersion}
              onChange={(e) => {
                setApkFormDirty(true);
                setApkVersion(e.target.value);
              }}
              placeholder="v1.0.0-tester"
              maxLength={40}
              className="w-full rounded-md border border-slate-700 bg-[#0B0E14] px-3 py-2 font-mono text-xs text-slate-100 focus:border-orange-500 focus:outline-none"
            />
          </div>
          <div className="md:col-span-2">
            <label className="block text-xs font-medium text-slate-300 mb-1">
              Direct HTTPS APK Download URL
            </label>
            <input
              type="url"
              value={apkUrl}
              onChange={(e) => {
                setApkFormDirty(true);
                setApkUrl(e.target.value);
              }}
              placeholder="https://github.com/your-org/moto-life/releases/download/v1.0.0/moto_life_v1_0_0_tester.apk"
              maxLength={500}
              className="w-full rounded-md border border-slate-700 bg-[#0B0E14] px-3 py-2 font-mono text-xs text-slate-100 focus:border-orange-500 focus:outline-none"
            />
          </div>
        </div>

        <div>
          <label className="block text-xs font-medium text-slate-300 mb-1">
            Tester Install Notes (Shown on Player Portal)
          </label>
          <input
            type="text"
            value={apkNotes}
            onChange={(e) => {
              setApkFormDirty(true);
              setApkNotes(e.target.value);
            }}
            placeholder="Tap Download APK, allow Install Unknown Apps, and sign in with Google."
            maxLength={300}
            className="w-full rounded-md border border-slate-700 bg-[#0B0E14] px-3 py-2 text-xs text-slate-100 focus:border-orange-500 focus:outline-none"
          />
        </div>

        <div className="flex flex-wrap items-center gap-3">
          <button
            type="submit"
            disabled={busy || !apkVersion.trim()}
            className="inline-flex items-center gap-2 rounded-md bg-orange-600 px-4 py-2 text-xs font-semibold text-white hover:bg-orange-500 disabled:opacity-50"
          >
            Publish Tester APK Link
          </button>
          {androidReleaseConfig?.apkUrl && (
            <a
              href={androidReleaseConfig.apkUrl}
              target="_blank"
              rel="noopener noreferrer"
              className="inline-flex items-center gap-1.5 rounded-md border border-slate-700 bg-[#0B0E14] px-3 py-2 text-xs font-medium text-slate-200 hover:bg-slate-800"
            >
              <ExternalLink className="h-3.5 w-3.5 text-orange-400" />
              Test Live APK Link
            </a>
          )}
        </div>
      </form>

      {/* 1. Manual Payment Load Verification Queue */}
      <div className="rounded-xl border border-slate-800 bg-[#121722] p-6 space-y-4">
        <div className="flex items-center justify-between gap-2">
          <div className="flex items-center gap-2.5">
            <Scale className="h-4 w-4 text-orange-400" />
            <h2 className="text-base font-semibold text-slate-100">
              Manual Payment Load Verification Queue
            </h2>
          </div>
          <span className="font-mono text-xs text-slate-400">
            {pendingLoads.length} pending
          </span>
        </div>

        {allLoadRequests.length === 0 ? (
          <div className="rounded-lg border border-slate-800 bg-[#0B0E14] p-6 text-center text-xs text-slate-400">
            No manual payment load requests submitted yet. Players can submit requests from the Wallet tab.
          </div>
        ) : (
          <div className="space-y-3">
            {allLoadRequests.map((req) => (
              <div
                key={req.requestId}
                className="rounded-lg border border-slate-800 bg-[#0B0E14] p-4 flex flex-col lg:flex-row lg:items-center justify-between gap-4"
              >
                <div className="space-y-1 text-xs">
                  <div className="flex items-center gap-2 flex-wrap">
                    <span className="font-semibold text-slate-100">{req.riderTag}</span>
                    <span className="font-mono text-slate-400">{req.playerId}</span>
                    <span
                      className={`font-mono font-semibold ${
                        req.status === 'APPROVED'
                          ? 'text-emerald-400'
                          : req.status === 'REJECTED'
                          ? 'text-rose-400'
                          : 'text-amber-400'
                      }`}
                    >
                      [{req.status}]
                    </span>
                  </div>
                  <div className="text-slate-300">
                    {req.paymentMethod} ·{' '}
                    <span className="font-mono text-slate-100">{req.phpAmount.toLocaleString()} PHP</span>{' '}
                    →{' '}
                    <span className="font-mono text-orange-400">
                      +{req.expectedMcAmount.toLocaleString()} MC
                    </span>{' '}
                    (Rate {req.rateVersionId})
                  </div>
                  <div className="font-mono text-[11px] text-slate-400">
                    Ref: {req.referenceNumber} · UID: {req.uid}
                  </div>
                </div>

                {req.status === 'PENDING' ? (
                  <div className="flex flex-wrap items-center gap-2">
                    <input
                      type="text"
                      value={reviewNotes[req.requestId] ?? ''}
                      onChange={(e) =>
                        setReviewNotes((prev) => ({
                          ...prev,
                          [req.requestId]: e.target.value,
                        }))
                      }
                      placeholder="Verification note..."
                      maxLength={160}
                      className="rounded-md border border-slate-700 bg-[#121722] px-3 py-1.5 text-xs text-slate-100 focus:border-orange-500 focus:outline-none"
                    />
                    <button
                      type="button"
                      disabled={busy}
                      onClick={() =>
                        void reviewLoadRequest({
                          requestId: req.requestId,
                          approve: true,
                          reviewNote: reviewNotes[req.requestId] ?? '',
                        })
                      }
                      className="inline-flex items-center gap-1.5 rounded-md bg-emerald-700 px-3 py-1.5 text-xs font-semibold text-white hover:bg-emerald-600 disabled:opacity-50"
                    >
                      <CheckCircle2 className="h-3.5 w-3.5" />
                      Approve & Credit
                    </button>
                    <button
                      type="button"
                      disabled={busy}
                      onClick={() =>
                        void reviewLoadRequest({
                          requestId: req.requestId,
                          approve: false,
                          reviewNote: reviewNotes[req.requestId] ?? '',
                        })
                      }
                      className="inline-flex items-center gap-1.5 rounded-md bg-rose-800 px-3 py-1.5 text-xs font-semibold text-white hover:bg-rose-700 disabled:opacity-50"
                    >
                      <XCircle className="h-3.5 w-3.5" />
                      Reject
                    </button>
                  </div>
                ) : (
                  <div className="text-xs text-slate-400">
                    Reviewed: {req.reviewNote || req.status}
                  </div>
                )}
              </div>
            ))}
          </div>
        )}
      </div>

      {/* 2. Rate Versioning + 3. Wallet Corrections */}
      <div className="grid gap-6 lg:grid-cols-2">
        <form
          onSubmit={(e) => void handlePublishRate(e)}
          className="rounded-xl border border-slate-800 bg-[#121722] p-6 space-y-4"
        >
          <div className="flex items-center gap-2.5">
            <Sliders className="h-4 w-4 text-orange-400" />
            <div>
              <h2 className="text-base font-semibold text-slate-100">
                Configurable PHP-to-MC Rate Versioning
              </h2>
              <p className="text-xs text-slate-400">
                Publishes an immutable version snapshot and updates `economy_config/active`.
              </p>
            </div>
          </div>

          <div className="grid gap-3 sm:grid-cols-3">
            <div>
              <label className="block text-xs font-medium text-slate-300 mb-1">
                MC per 1 PHP
              </label>
              <input
                type="number"
                min={1}
                max={10000}
                value={ratePhpToMc}
                onChange={(e) => setRatePhpToMc(e.target.value)}
                className="w-full rounded-md border border-slate-700 bg-[#0B0E14] px-3 py-2 font-mono text-xs text-slate-100 focus:border-orange-500 focus:outline-none"
              />
            </div>
            <div>
              <label className="block text-xs font-medium text-slate-300 mb-1">
                Min PHP
              </label>
              <input
                type="number"
                min={10}
                max={100000}
                value={minLoadPhp}
                onChange={(e) => setMinLoadPhp(e.target.value)}
                className="w-full rounded-md border border-slate-700 bg-[#0B0E14] px-3 py-2 font-mono text-xs text-slate-100 focus:border-orange-500 focus:outline-none"
              />
            </div>
            <div>
              <label className="block text-xs font-medium text-slate-300 mb-1">
                Max PHP
              </label>
              <input
                type="number"
                min={10}
                max={100000}
                value={maxLoadPhp}
                onChange={(e) => setMaxLoadPhp(e.target.value)}
                className="w-full rounded-md border border-slate-700 bg-[#0B0E14] px-3 py-2 font-mono text-xs text-slate-100 focus:border-orange-500 focus:outline-none"
              />
            </div>
          </div>

          <div>
            <label className="block text-xs font-medium text-slate-300 mb-1">
              Version Notes
            </label>
            <input
              type="text"
              value={rateNotes}
              onChange={(e) => setRateNotes(e.target.value)}
              placeholder="e.g. Weekend GP promo rate"
              maxLength={160}
              className="w-full rounded-md border border-slate-700 bg-[#0B0E14] px-3 py-2 text-xs text-slate-100 focus:border-orange-500 focus:outline-none"
            />
          </div>

          <button
            type="submit"
            disabled={busy || !rateNotes.trim()}
            className="inline-flex items-center gap-2 rounded-md bg-orange-600 px-4 py-2 text-xs font-semibold text-white hover:bg-orange-500 disabled:opacity-50"
          >
            Publish Rate v{(activeRateConfig?.versionNumber ?? 0) + 1}
          </button>

          {rateVersions.length > 0 && (
            <div className="border-t border-slate-800 pt-3 space-y-1.5 max-h-[140px] overflow-y-auto">
              {rateVersions.map((rv) => (
                <div
                  key={rv.versionId}
                  className="flex items-center justify-between text-[11px] text-slate-400"
                >
                  <span>
                    <strong className="text-slate-200">v{rv.versionNumber}</strong> · 1 PHP ={' '}
                    <span className="font-mono text-orange-300">{rv.phpToMcRate} MC</span> ({rv.notes})
                  </span>
                  <span className="font-mono">{rv.versionId}</span>
                </div>
              ))}
            </div>
          )}
        </form>

        <form
          onSubmit={(e) => void handleCorrection(e)}
          className="rounded-xl border border-slate-800 bg-[#121722] p-6 space-y-4"
        >
          <div>
            <h2 className="text-base font-semibold text-slate-100">
              Atomic Player Wallet Correction
            </h2>
            <p className="text-xs text-slate-400">
              Credits or debits a player’s Firestore MC balance with an `ADMIN_CORRECTION` ledger entry and audit record.
            </p>
          </div>

          <div>
            <label className="block text-xs font-medium text-slate-300 mb-1">
              Target Rider Account
            </label>
            <select
              value={effectiveTargetUid}
              onChange={(e) => setSelectedUid(e.target.value)}
              className="w-full rounded-md border border-slate-700 bg-[#0B0E14] px-3 py-2 text-xs text-slate-100 focus:border-orange-500 focus:outline-none"
            >
              {allPlayersPublic.map((p) => (
                <option key={p.uid} value={p.uid}>
                  {p.riderTag} ({p.playerId}) — {p.uid.slice(0, 10)}...
                </option>
              ))}
            </select>
          </div>

          <div>
            <label className="block text-xs font-medium text-slate-300 mb-1">
              Signed MC Adjustment (±500,000)
            </label>
            <input
              type="number"
              min={-500000}
              max={500000}
              value={deltaMc}
              onChange={(e) => setDeltaMc(e.target.value)}
              className="w-full rounded-md border border-slate-700 bg-[#0B0E14] px-3 py-2 font-mono text-xs text-slate-100 focus:border-orange-500 focus:outline-none"
            />
          </div>

          <div>
            <label className="block text-xs font-medium text-slate-300 mb-1">
              Mandatory Audit Reason
            </label>
            <input
              type="text"
              value={correctionReason}
              onChange={(e) => setCorrectionReason(e.target.value)}
              placeholder="e.g. Tournament podium adjustment"
              maxLength={120}
              className="w-full rounded-md border border-slate-700 bg-[#0B0E14] px-3 py-2 text-xs text-slate-100 focus:border-orange-500 focus:outline-none"
            />
          </div>

          <button
            type="submit"
            disabled={busy || !effectiveTargetUid || correctionReason.trim().length < 3}
            className="inline-flex items-center gap-2 rounded-md bg-slate-800 px-4 py-2 text-xs font-semibold text-slate-100 hover:bg-slate-700 disabled:opacity-50"
          >
            Apply Atomic Wallet Correction
          </button>
        </form>
      </div>

      {/* 4. Super Admin Role Management */}
      {adminRole === 'super_admin' && (
        <div className="rounded-xl border border-slate-800 bg-[#121722] p-6 space-y-4">
          <div className="flex items-center gap-2.5">
            <UserPlus className="h-4 w-4 text-orange-400" />
            <div>
              <h2 className="text-base font-semibold text-slate-100">
                Super Admin & Admin Role Registry
              </h2>
              <p className="text-xs text-slate-400">
                Grant or revoke role documents in `/admins/{'{uid}'}` with immutable audit logging.
              </p>
            </div>
          </div>

          <form
            onSubmit={(e) => void handleGrantAdmin(e)}
            className="grid gap-3 md:grid-cols-4 items-end"
          >
            <div>
              <label className="block text-xs font-medium text-slate-300 mb-1">
                Firebase UID
              </label>
              <input
                type="text"
                value={newAdminUid}
                onChange={(e) => setNewAdminUid(e.target.value)}
                placeholder="Target Firebase UID"
                className="w-full rounded-md border border-slate-700 bg-[#0B0E14] px-3 py-2 font-mono text-xs text-slate-100 focus:border-orange-500 focus:outline-none"
              />
            </div>
            <div>
              <label className="block text-xs font-medium text-slate-300 mb-1">
                Verified Google Email
              </label>
              <input
                type="email"
                value={newAdminEmail}
                onChange={(e) => setNewAdminEmail(e.target.value)}
                placeholder="admin@example.com"
                className="w-full rounded-md border border-slate-700 bg-[#0B0E14] px-3 py-2 text-xs text-slate-100 focus:border-orange-500 focus:outline-none"
              />
            </div>
            <div>
              <label className="block text-xs font-medium text-slate-300 mb-1">
                Role
              </label>
              <select
                value={newAdminRole}
                onChange={(e) => setNewAdminRole(e.target.value as 'admin' | 'super_admin')}
                className="w-full rounded-md border border-slate-700 bg-[#0B0E14] px-3 py-2 text-xs text-slate-100 focus:border-orange-500 focus:outline-none"
              >
                <option value="admin">Admin</option>
                <option value="super_admin">Super Admin</option>
              </select>
            </div>
            <button
              type="submit"
              disabled={busy || !newAdminUid.trim() || !newAdminEmail.trim()}
              className="rounded-md bg-orange-600 px-4 py-2 text-xs font-semibold text-white hover:bg-orange-500 disabled:opacity-50"
            >
              Grant Role
            </button>
          </form>

          {adminUsers.length > 0 && (
            <div className="divide-y divide-slate-800 rounded-lg border border-slate-800 bg-[#0B0E14]">
              {adminUsers.map((adm) => (
                <div
                  key={adm.uid}
                  className="px-4 py-2.5 flex items-center justify-between gap-3 text-xs"
                >
                  <div>
                    <span className="font-medium text-slate-100">{adm.email}</span>{' '}
                    <span className="font-mono text-orange-300">[{adm.role}]</span>
                    <div className="font-mono text-[11px] text-slate-500">{adm.uid}</div>
                  </div>
                  {adm.uid !== user?.uid && (
                    <button
                      type="button"
                      disabled={busy}
                      onClick={() =>
                        void revokeAdminRole({ targetUid: adm.uid, targetEmail: adm.email })
                      }
                      className="rounded border border-rose-800/70 px-2.5 py-1 text-[11px] font-medium text-rose-300 hover:bg-rose-950/50"
                    >
                      Revoke
                    </button>
                  )}
                </div>
              ))}
            </div>
          )}
        </div>
      )}

      {/* 5. Immutable Admin Audit Logs */}
      <div className="rounded-xl border border-slate-800 bg-[#121722] overflow-hidden">
        <div className="border-b border-slate-800 px-5 py-4 flex items-center justify-between">
          <div className="flex items-center gap-2">
            <ClipboardList className="h-4 w-4 text-orange-400" />
            <h2 className="text-sm font-semibold text-slate-100">
              Immutable Administrator Audit Logs
            </h2>
          </div>
          <span className="font-mono text-xs text-slate-400">{auditLogs.length} logs</span>
        </div>

        {auditLogs.length === 0 ? (
          <div className="p-8 text-center text-sm text-slate-400">
            No administrative actions recorded yet.
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead>
                <tr className="border-b border-slate-800 text-slate-400">
                  <th className="px-5 py-3 font-medium">Action</th>
                  <th className="px-5 py-3 font-medium">Admin</th>
                  <th className="px-5 py-3 font-medium">Target</th>
                  <th className="px-5 py-3 font-medium text-right">Delta MC</th>
                  <th className="px-5 py-3 font-medium">Summary</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-800/70">
                {auditLogs.map((log) => (
                  <tr key={log.logId} className="hover:bg-slate-800/25">
                    <td className="px-5 py-3 whitespace-nowrap font-mono text-orange-300">
                      {log.action}
                    </td>
                    <td className="px-5 py-3 whitespace-nowrap text-slate-300">
                      {log.adminEmail}
                    </td>
                    <td className="px-5 py-3 whitespace-nowrap font-mono text-slate-400">
                      {log.targetPlayerId || log.targetUid}
                    </td>
                    <td className="px-5 py-3 whitespace-nowrap text-right font-mono text-slate-200 tabular-nums">
                      {log.deltaMc === 0
                        ? '—'
                        : `${log.deltaMc > 0 ? `+${log.deltaMc.toLocaleString()}` : log.deltaMc.toLocaleString()} MC`}
                    </td>
                    <td className="px-5 py-3 text-slate-300">{log.summary}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>
    </div>
  );
}
