import { useMemo, useState } from 'react';
import {
  Download,
  FolderCode,
  Gamepad2,
  Gauge,
  Layers,
  Lock,
  LogIn,
  LogOut,
  Menu,
  ShieldAlert,
  ShieldCheck,
  Smartphone,
  UserCheck,
  X,
} from 'lucide-react';
import type { WorkbenchTab } from './types/workbench';
import { GodotFileExplorer } from './components/GodotFileExplorer';
import { PhysicsSpecBench } from './components/PhysicsSpecBench';
import { AndroidSetupGuide } from './components/AndroidSetupGuide';
import { RoadmapTracker } from './components/RoadmapTracker';
import { AdminDashboard } from './components/AdminDashboard';
import { GodotAuthBridge } from './components/GodotAuthBridge';
import { useFirebase } from './context/FirebaseContext';

const ADMIN_NAV_ITEMS: { id: WorkbenchTab; label: string; shortLabel: string; icon: typeof FolderCode }[] = [
  { id: 'admin', label: '01. Admin Operations', shortLabel: 'Admin', icon: ShieldAlert },
  { id: 'files', label: '02. Godot 4 Project Files', shortLabel: 'Project Files', icon: FolderCode },
  { id: 'physics', label: '03. Physics & Spec Bench', shortLabel: 'Physics Bench', icon: Gauge },
  { id: 'android', label: '04. Android & Desktop Guide', shortLabel: 'Android Guide', icon: Smartphone },
  { id: 'roadmap', label: '05. Phase 1–10 Roadmap', shortLabel: 'Roadmap', icon: Layers },
];

export default function App() {
  const godotAuthParams = useMemo(() => {
    const params = new URLSearchParams(window.location.search);
    const linkVal = params.get('godot_link')?.trim() || '';
    const portRaw = params.get('godot_port')?.trim() || '';
    const stateVal = params.get('state')?.trim() || '';
    const portNum = Number(portRaw);
    const validPort = Number.isInteger(portNum) && portNum >= 1024 && portNum <= 65535 ? portNum : null;
    return {
      sessionId: linkVal || null,
      godotPort: validPort,
      authState: stateVal,
    };
  }, []);

  const [activeTab, setActiveTab] = useState<WorkbenchTab>('admin');
  const [mobileNavOpen, setMobileNavOpen] = useState<boolean>(false);
  const {
    user,
    authReady,
    isConnected,
    publicProfile,
    adminRole,
    androidReleaseConfig,
    busy,
    errorMessage,
    signInWithGoogle,
    signOutAccount,
  } = useFirebase();

  if (godotAuthParams.sessionId || godotAuthParams.godotPort) {
    return (
      <GodotAuthBridge
        sessionId={godotAuthParams.sessionId}
        godotPort={godotAuthParams.godotPort}
        authState={godotAuthParams.authState}
      />
    );
  }

  const handleTabChange = (tab: WorkbenchTab) => {
    setActiveTab(tab);
    setMobileNavOpen(false);
  };

  if (!authReady) {
    return (
      <div className="min-h-screen bg-[#0B0E14] text-slate-100 flex items-center justify-center p-6">
        <div className="w-full max-w-md rounded-xl border border-slate-800 bg-[#121722] p-8 text-center space-y-3">
          <div className="text-lg font-bold tracking-tight text-slate-50">MOTO LIFE</div>
          <div className="text-sm text-slate-400">Checking administrator session...</div>
        </div>
      </div>
    );
  }

  if (!user) {
    return (
      <div className="min-h-screen bg-[#0B0E14] text-slate-100 flex flex-col justify-center items-center p-6">
        <div className="w-full max-w-lg rounded-2xl border border-slate-800 bg-[#121722] p-8 shadow-2xl space-y-6">
          <div className="flex items-start justify-between gap-4 border-b border-slate-800 pb-5">
            <div>
              <div className="text-xs font-semibold uppercase tracking-wider text-orange-400">
                MOTO LIFE · Player &amp; Tester Portal
              </div>
              <h1 className="mt-1 text-2xl font-bold tracking-tight text-slate-50">
                Install MOTO LIFE &amp; Link Rider ID
              </h1>
              <p className="mt-1.5 text-sm text-slate-400">
                Sign in with Google to get your Rider ID and download the Android tester APK, or open the Admin Console if you manage economy rates and releases.
              </p>
            </div>
            <div className="rounded-lg bg-orange-600/15 p-3 text-orange-400 shrink-0">
              <Lock className="h-5 w-5" />
            </div>
          </div>

          {!isConnected && (
            <div className="rounded-lg border border-amber-800/70 bg-amber-950/30 px-4 py-3 text-xs text-amber-200">
              Firestore reported offline mode. Verify your network connection before signing in.
            </div>
          )}

          {errorMessage && (
            <div className="rounded-lg border border-red-800/70 bg-red-950/30 px-4 py-3 text-xs text-red-200">
              {errorMessage}
            </div>
          )}

          <div className="rounded-xl border border-slate-800 bg-[#0B0E14] p-4 space-y-2.5 text-sm text-slate-300">
            <div className="flex items-center gap-2 text-xs font-semibold uppercase tracking-wide text-slate-400">
              <ShieldCheck className="h-4 w-4 text-orange-400" />
              How Testers &amp; Admins Use This Portal
            </div>
            <ul className="space-y-1.5 text-xs text-slate-300 leading-relaxed">
              <li>• Testers &amp; Players: Sign in with Google to unlock the 1-tap Android <code className="font-mono text-slate-200">.apk</code> installer (no Godot needed) and get your Cloud Rider ID</li>
              <li>• Admins: Verify PHP payment loads, publish PHP-to-MC rates, publish the latest tester APK link, and manage source files</li>
            </ul>
          </div>

          <div className="flex flex-col sm:flex-row gap-3">
            <button
              type="button"
              disabled={busy}
              onClick={() => void signInWithGoogle()}
              className="flex-1 inline-flex items-center justify-center gap-2.5 rounded-lg bg-orange-600 px-5 py-3 text-sm font-semibold text-white hover:bg-orange-500 disabled:opacity-50 transition-colors"
            >
              <LogIn className="h-4 w-4" />
              {busy ? 'Signing in...' : 'Sign in with Google'}
            </button>
            <a
              href="/api/godot/download-zip"
              className="inline-flex items-center justify-center gap-2 rounded-lg border border-slate-700 bg-[#0B0E14] px-4 py-3 text-xs font-semibold text-slate-200 hover:bg-slate-800 transition-colors"
            >
              <Download className="h-4 w-4 text-orange-400" />
              Godot Source (.zip)
            </a>
          </div>
        </div>
      </div>
    );
  }

  if (!adminRole) {
    const hasApk = Boolean(androidReleaseConfig?.apkUrl);
    return (
      <div className="min-h-screen bg-[#0B0E14] text-slate-100 flex flex-col justify-center items-center p-6">
        <div className="w-full max-w-lg rounded-2xl border border-slate-800 bg-[#121722] p-8 shadow-2xl space-y-6">
          <div className="flex items-start justify-between gap-4 border-b border-slate-800 pb-5">
            <div>
              <div className="text-xs font-semibold uppercase tracking-wider text-orange-400">
                Player &amp; Tester Account Verified
              </div>
              <h1 className="mt-1 text-2xl font-bold tracking-tight text-slate-50">
                Download &amp; Play MOTO LIFE
              </h1>
              <p className="mt-1.5 text-sm text-slate-400 leading-relaxed">
                Install the compiled Android app on your phone (no Godot app needed), then sign in with Google inside MOTO LIFE to access your wallet, garage, friends, and Online/LAN races.
              </p>
            </div>
            <div className="rounded-lg bg-orange-600/15 p-3 text-orange-400 shrink-0">
              <Gamepad2 className="h-5 w-5" />
            </div>
          </div>

          <div className="rounded-xl border border-slate-800 bg-[#0B0E14] p-4 space-y-2 text-xs">
            <div className="flex items-center justify-between">
              <span className="text-slate-400">Rider Tag</span>
              <span className="font-semibold text-slate-100">
                {publicProfile?.riderTag || user.displayName || 'Rider'}
              </span>
            </div>
            <div className="flex items-center justify-between">
              <span className="text-slate-400">Player ID (Share with Friends)</span>
              <span className="font-mono text-orange-300">
                {publicProfile?.playerId || 'Initializing...'}
              </span>
            </div>
            <div className="flex items-center justify-between">
              <span className="text-slate-400">Signed-In Google Email</span>
              <span className="text-slate-300">{user.email}</span>
            </div>
          </div>

          {hasApk ? (
            <div className="rounded-xl border border-emerald-800/60 bg-emerald-950/20 p-4 space-y-3">
              <div className="flex items-center justify-between gap-2">
                <div className="flex items-center gap-2 text-xs font-semibold uppercase tracking-wider text-emerald-300">
                  <Smartphone className="h-4 w-4 text-emerald-400" />
                  Android Tester Build Ready
                </div>
                <span className="font-mono text-xs text-emerald-300">
                  {androidReleaseConfig?.versionLabel || 'v1.0.0-tester'}
                </span>
              </div>
              <p className="text-xs text-slate-300 leading-relaxed">
                {androidReleaseConfig?.testerNotes ||
                  'Tap the downloaded .apk file on Android, allow Install Unknown Apps if prompted, and sign in with Google inside MOTO LIFE.'}
              </p>
              <a
                href={androidReleaseConfig?.apkUrl}
                target="_blank"
                rel="noopener noreferrer"
                className="w-full inline-flex items-center justify-center gap-2 rounded-lg bg-orange-600 px-5 py-3 text-sm font-semibold text-white hover:bg-orange-500 transition-colors"
              >
                <Download className="h-4 w-4" />
                Download MOTO LIFE Android APK ({androidReleaseConfig?.versionLabel || 'v1.0.0'})
              </a>
            </div>
          ) : (
            <div className="rounded-xl border border-amber-800/60 bg-amber-950/20 p-4 space-y-2 text-xs">
              <div className="font-semibold text-amber-300">
                Android APK Link Not Published Yet
              </div>
              <p className="text-slate-300 leading-relaxed">
                The administrator has not linked the compiled <code className="font-mono text-slate-200">.apk</code> installer yet. Ask the admin to build the APK using the included GitHub workflow and paste the download link in the Admin Dashboard, or download the Godot 4 source archive below.
              </p>
            </div>
          )}

          <div className="flex flex-col sm:flex-row gap-3">
            <a
              href="/api/godot/download-zip"
              className="flex-1 inline-flex items-center justify-center gap-2 rounded-lg border border-slate-700 bg-[#0B0E14] px-4 py-2.5 text-xs font-semibold text-slate-200 hover:bg-slate-800 transition-colors"
            >
              <Download className="h-4 w-4 text-orange-400" />
              Download Godot 4 Source (.zip)
            </a>
            <button
              type="button"
              disabled={busy}
              onClick={() => void signOutAccount()}
              className="inline-flex items-center justify-center gap-2 rounded-lg border border-slate-700 bg-[#0B0E14] px-4 py-2.5 text-xs font-semibold text-slate-200 hover:bg-slate-800"
            >
              <LogOut className="h-4 w-4 text-slate-400" />
              Sign Out
            </button>
          </div>
        </div>
      </div>
    );
  }

  return (
    <div className="min-h-screen bg-[#0B0E14] text-slate-100 flex flex-col">
      <header className="sticky top-0 z-30 flex items-center justify-between gap-8 border-b border-slate-800 bg-[#0B0E14]/95 px-6 py-3.5 backdrop-blur">
        <div className="flex items-center gap-3 shrink-0">
          <button
            type="button"
            onClick={() => setMobileNavOpen(!mobileNavOpen)}
            aria-label="Toggle navigation menu"
            className="rounded-md p-1.5 text-slate-300 hover:bg-slate-800 lg:hidden"
          >
            {mobileNavOpen ? <X className="h-5 w-5" /> : <Menu className="h-5 w-5" />}
          </button>
          <a
            href="#top"
            onClick={(e) => {
              e.preventDefault();
              handleTabChange('admin');
            }}
            className="text-lg font-bold tracking-tight text-slate-50 whitespace-nowrap shrink-0"
          >
            MOTO LIFE · ADMIN
          </a>
        </div>

        <nav className="hidden md:flex items-center gap-6 text-sm font-medium text-slate-400">
          {ADMIN_NAV_ITEMS.map((item) => (
            <button
              key={item.id}
              type="button"
              onClick={() => handleTabChange(item.id)}
              className={`whitespace-nowrap shrink-0 transition-colors ${
                activeTab === item.id
                  ? 'text-slate-50 underline underline-offset-8 decoration-orange-500 decoration-2'
                  : 'hover:text-slate-100'
              }`}
            >
              {item.shortLabel}
            </button>
          ))}
        </nav>

        <div className="flex items-center gap-3 shrink-0">
          <div className="hidden sm:inline-flex items-center gap-1.5 rounded-md border border-slate-700 bg-[#121722] px-3 py-2 text-xs font-medium text-slate-200 whitespace-nowrap shrink-0">
            <UserCheck className="h-3.5 w-3.5 text-orange-400" />
            {publicProfile?.riderTag || user.displayName || 'Admin'}
          </div>
          <a
            href="/api/godot/download-zip"
            className="inline-flex items-center gap-2 rounded-md bg-orange-600 px-4 py-2 text-xs font-semibold text-white hover:bg-orange-500 transition-colors whitespace-nowrap shrink-0"
          >
            <Download className="h-3.5 w-3.5" />
            Download Godot .zip
          </a>
          <button
            type="button"
            disabled={busy}
            onClick={() => void signOutAccount()}
            title="Sign Out"
            className="inline-flex items-center gap-1.5 rounded-md border border-slate-700 bg-[#121722] px-3 py-2 text-xs font-medium text-slate-300 hover:bg-slate-800 transition-colors whitespace-nowrap shrink-0"
          >
            <LogOut className="h-3.5 w-3.5" />
            <span className="hidden xl:inline">Sign Out</span>
          </button>
        </div>
      </header>

      <div className="flex flex-1">
        <aside className="hidden lg:flex w-[260px] shrink-0 flex-col justify-between border-r border-slate-800 bg-[#0E131C] p-5">
          <div className="space-y-6">
            <div>
              <div className="text-xs font-medium text-slate-500">Admin Console</div>
              <div className="mt-1 text-sm font-semibold text-slate-100">
                {adminRole === 'super_admin' ? 'Super Administrator' : 'Administrator'}
              </div>
              <div className="mt-1 text-xs text-slate-400 truncate">
                {user.email}
              </div>
            </div>

            <div className="space-y-1">
              {ADMIN_NAV_ITEMS.map((item) => {
                const Icon = item.icon;
                const isActive = activeTab === item.id;
                return (
                  <button
                    key={item.id}
                    type="button"
                    onClick={() => handleTabChange(item.id)}
                    className={`flex w-full items-center gap-2.5 rounded-md px-3 py-2.5 text-left text-sm font-medium transition-colors whitespace-nowrap ${
                      isActive
                        ? 'bg-slate-800/80 text-white'
                        : 'text-slate-400 hover:bg-slate-800/40 hover:text-slate-100'
                    }`}
                  >
                    <Icon className={`h-4 w-4 shrink-0 ${isActive ? 'text-orange-400' : 'text-slate-500'}`} />
                    <span className="truncate">{item.label}</span>
                  </button>
                );
              })}
            </div>
          </div>

          <div className="border-t border-slate-800 pt-4 text-xs text-slate-500 leading-relaxed">
            Admin-only portal for PHP load approvals, rate governance, and Godot 4 release packaging.
          </div>
        </aside>

        {mobileNavOpen && (
          <div className="fixed inset-x-0 top-[57px] z-20 border-b border-slate-800 bg-[#0E131C] p-4 lg:hidden">
            <div className="space-y-1">
              {ADMIN_NAV_ITEMS.map((item) => {
                const Icon = item.icon;
                const isActive = activeTab === item.id;
                return (
                  <button
                    key={item.id}
                    type="button"
                    onClick={() => handleTabChange(item.id)}
                    className={`flex w-full items-center gap-2.5 rounded-md px-3 py-2.5 text-left text-sm font-medium ${
                      isActive ? 'bg-slate-800 text-white' : 'text-slate-400'
                    }`}
                  >
                    <Icon className={`h-4 w-4 shrink-0 ${isActive ? 'text-orange-400' : 'text-slate-500'}`} />
                    <span>{item.label}</span>
                  </button>
                );
              })}
            </div>
          </div>
        )}

        <main className="flex-1 min-w-0 p-6 lg:p-8 max-w-[1280px]">
          {activeTab === 'admin' && <AdminDashboard />}
          {activeTab === 'files' && <GodotFileExplorer />}
          {activeTab === 'physics' && <PhysicsSpecBench />}
          {activeTab === 'android' && <AndroidSetupGuide />}
          {activeTab === 'roadmap' && <RoadmapTracker />}
        </main>
      </div>
    </div>
  );
}
