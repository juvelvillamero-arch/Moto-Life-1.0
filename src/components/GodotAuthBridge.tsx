import { useEffect, useRef, useState } from 'react';
import { CheckCircle2, ExternalLink, Gamepad2, LogIn } from 'lucide-react';
import { useFirebase } from '../context/FirebaseContext';

interface GodotAuthBridgeProps {
  sessionId: string | null;
  godotPort: number | null;
  authState: string;
}

export function GodotAuthBridge({ sessionId, godotPort, authState }: GodotAuthBridgeProps) {
  const {
    user,
    authReady,
    publicProfile,
    privateAccount,
    inventoryItems,
    busy,
    errorMessage,
    signInWithGoogle,
    signOutAccount,
  } = useFirebase();

  const [handoffState, setHandoffState] = useState<'waiting_auth' | 'sending' | 'completed' | 'error'>(
    'waiting_auth'
  );
  const [handoffError, setHandoffError] = useState<string | null>(null);
  const [loopbackFallbackUrl, setLoopbackFallbackUrl] = useState<string | null>(null);
  const sentRef = useRef(false);

  useEffect(() => {
    if (!authReady || !user || !publicProfile || !privateAccount || sentRef.current) return;

    let cancelled = false;
    sentRef.current = true;
    setHandoffState('sending');
    setHandoffError(null);

    const pushToGodot = async () => {
      try {
        const idToken = await user.getIdToken(true);
        const ownedBikes = Array.from(
          new Set<string>([
            ...(privateAccount.ownedBikes || []),
            ...inventoryItems.filter((i) => i.itemKind === 'BIKE').map((i) => i.itemId),
          ])
        );
        const ownedParts = inventoryItems
          .filter((i) => i.itemKind === 'PART')
          .map((i) => i.itemId);

        const accountPayload = {
          uid: user.uid,
          email: user.email || privateAccount.email || '',
          displayName: user.displayName || privateAccount.displayName || 'MOTO LIFE Rider',
          idToken,
          refreshToken: user.refreshToken || '',
          playerId: publicProfile.playerId,
          riderTag: publicProfile.riderTag,
          activeBikeId: publicProfile.activeBikeId,
          mcBalance: privateAccount.mcBalance,
          ownedBikes,
          ownedParts,
        };

        if (godotPort) {
          const fallbackUrl = `http://127.0.0.1:${godotPort}/auth?state=${encodeURIComponent(
            authState
          )}&data=${encodeURIComponent(JSON.stringify(accountPayload))}`;
          if (!cancelled) {
            setLoopbackFallbackUrl(fallbackUrl);
          }

          let postDelivered = false;
          try {
            const ctrl = new AbortController();
            const timer = window.setTimeout(() => ctrl.abort(), 1400);
            const res = await fetch(`http://127.0.0.1:${godotPort}/auth`, {
              method: 'POST',
              headers: { 'Content-Type': 'application/json' },
              body: JSON.stringify({ state: authState, account: accountPayload }),
              signal: ctrl.signal,
            });
            window.clearTimeout(timer);
            if (res.ok) {
              postDelivered = true;
            }
          } catch {
            // Browser blocked background PNA fetch or mobile OS paused Godot in background;
            // fall through to top-level 127.0.0.1 navigation which buffers in OS socket until app resumes.
          }

          if (!cancelled) {
            setHandoffState('completed');
            if (!postDelivered) {
              window.location.href = fallbackUrl;
            }
          }
          return;
        }

        if (!sessionId) {
          throw new Error('Missing game link session.');
        }

        const res = await fetch('/api/godot-auth/complete', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            sessionId,
            ...accountPayload,
          }),
        });

        const data = (await res.json()) as { ok?: boolean; error?: string };
        if (!res.ok || !data.ok) {
          throw new Error(data.error || 'Could not sign in to the game session.');
        }

        if (!cancelled) {
          setHandoffState('completed');
        }
      } catch (err) {
        if (!cancelled) {
          sentRef.current = false;
          setHandoffState('error');
          setHandoffError(err instanceof Error ? err.message : 'Unable to finish Google sign-in.');
        }
      }
    };

    void pushToGodot();
    return () => {
      cancelled = true;
    };
  }, [authReady, user, publicProfile, privateAccount, inventoryItems, sessionId, godotPort, authState]);

  return (
    <div className="min-h-screen bg-[#0B0E14] text-slate-100 flex items-center justify-center p-6">
      <div className="w-full max-w-md rounded-2xl border border-slate-800 bg-[#121722] p-8 shadow-2xl space-y-6">
        <div className="flex items-start justify-between gap-4 border-b border-slate-800 pb-5">
          <div>
            <div className="text-xs font-semibold uppercase tracking-wider text-orange-400">
              MOTO LIFE
            </div>
            <h1 className="mt-1 text-xl font-bold tracking-tight text-slate-50">
              Sign in with Google
            </h1>
            <p className="mt-1.5 text-xs text-slate-400 leading-relaxed">
              Sign in below to unlock your Garage, Wallet, Friends, and Online Multiplayer in the game.
            </p>
          </div>
          <div className="rounded-lg bg-orange-600/15 p-3 text-orange-400 shrink-0">
            <Gamepad2 className="h-5 w-5" />
          </div>
        </div>

        {(errorMessage || handoffError) && (
          <div className="rounded-lg border border-red-800/70 bg-red-950/30 px-4 py-3 text-xs text-red-200">
            {handoffError || errorMessage}
          </div>
        )}

        {!authReady && (
          <div className="text-center text-sm text-slate-400 py-4">
            Loading Google Sign-In...
          </div>
        )}

        {authReady && !user && (
          <button
            type="button"
            disabled={busy}
            onClick={() => void signInWithGoogle()}
            className="w-full inline-flex items-center justify-center gap-2.5 rounded-lg bg-orange-600 px-5 py-3.5 text-sm font-semibold text-white hover:bg-orange-500 disabled:opacity-50 transition-colors"
          >
            <LogIn className="h-4 w-4" />
            {busy ? 'Signing in...' : 'Continue with Google'}
          </button>
        )}

        {authReady && user && handoffState === 'sending' && (
          <div className="rounded-xl border border-slate-800 bg-[#0B0E14] p-5 text-center space-y-1.5">
            <div className="text-sm font-semibold text-slate-100">
              Signing in {publicProfile?.riderTag || user.displayName || 'Rider'}...
            </div>
            <div className="text-xs text-slate-400">
              Almost done, sending you back to the game.
            </div>
          </div>
        )}

        {authReady && user && handoffState === 'completed' && publicProfile && privateAccount && (
          <div className="space-y-4">
            <div className="rounded-xl border border-emerald-800/60 bg-emerald-950/25 p-5 space-y-2.5">
              <div className="flex items-center gap-2 text-sm font-semibold text-emerald-300">
                <CheckCircle2 className="h-5 w-5" />
                Signed in! Return to MOTO LIFE
              </div>
              <div className="text-xs text-slate-300 space-y-1">
                <div>
                  Rider: <span className="font-semibold text-white">{publicProfile.riderTag}</span>
                </div>
                <div>
                  Player ID: <span className="font-mono text-orange-300">{publicProfile.playerId}</span>
                </div>
                <div>
                  Balance: <span className="font-mono text-emerald-300">{privateAccount.mcBalance.toLocaleString()} MC</span>
                </div>
              </div>
              <p className="text-xs text-slate-300 pt-1">
                Switch back to the MOTO LIFE game now — your Garage will open automatically.
              </p>
            </div>
            {loopbackFallbackUrl && (
              <a
                href={loopbackFallbackUrl}
                className="w-full inline-flex items-center justify-center gap-2 rounded-lg bg-orange-600 px-4 py-2.5 text-xs font-semibold text-white hover:bg-orange-500 transition-colors"
              >
                <ExternalLink className="h-3.5 w-3.5" />
                Send Login to Game App
              </a>
            )}
            <button
              type="button"
              onClick={() => void signOutAccount()}
              className="w-full rounded-lg border border-slate-700 bg-[#0B0E14] px-4 py-2 text-xs text-slate-300 hover:bg-slate-800"
            >
              Switch Google Account
            </button>
          </div>
        )}

        {authReady && user && handoffState === 'error' && (
          <div className="flex gap-2">
            <button
              type="button"
              onClick={() => {
                sentRef.current = false;
                setHandoffState('waiting_auth');
                setHandoffError(null);
              }}
              className="flex-1 rounded-lg bg-orange-600 px-4 py-2.5 text-xs font-semibold text-white hover:bg-orange-500"
            >
              Try Again
            </button>
            <button
              type="button"
              onClick={() => void signOutAccount()}
              className="rounded-lg border border-slate-700 bg-[#0B0E14] px-4 py-2.5 text-xs text-slate-300 hover:bg-slate-800"
            >
              Sign Out
            </button>
          </div>
        )}
      </div>
    </div>
  );
}
