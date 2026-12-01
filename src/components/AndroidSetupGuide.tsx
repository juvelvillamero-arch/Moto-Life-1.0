import { Smartphone, Terminal, ShieldCheck, Wifi, Cpu, KeyRound } from 'lucide-react';

export function AndroidSetupGuide() {
  return (
    <div className="space-y-6">
      <div className="border-b border-slate-800 pb-5">
        <h1 className="text-2xl font-semibold tracking-tight text-slate-50">
          Phase 10 · Android Profiling, ENet LAN Testing & Release APK
        </h1>
        <p className="mt-1 text-sm text-slate-400">
          How to test ENet LAN &amp; Cloud multiplayer directly inside Godot 4 right now, audit low-spec Android performance, and export a signed release APK from <code className="font-mono text-slate-200">/godot_project/</code>.
        </p>
      </div>

      {/* Best Way for Many Phone Testers: Compiled APK */}
      <div className="rounded-lg border border-orange-800/60 bg-orange-950/20 p-5 space-y-3">
        <div className="flex items-center gap-2 text-sm font-semibold text-orange-300">
          <Smartphone className="h-4 w-4 text-orange-400" />
          Best Way for Many Phone Testers (1-Tap Android APK — No Godot App Needed)
        </div>
        <p className="text-sm text-slate-300 leading-relaxed">
          Asking testers to install Godot and import <code className="font-mono text-xs text-slate-200">project.godot</code> is slow. Instead, compile a single universal <code className="font-mono text-xs text-slate-200">.apk</code> (already configured for both 64-bit <code className="font-mono text-xs text-slate-200">arm64-v8a</code> and 32-bit <code className="font-mono text-xs text-slate-200">armeabi-v7a</code> phones) and share it through your Player Portal:
        </p>
        <div className="grid grid-cols-1 gap-4 md:grid-cols-3 pt-1">
          <div className="rounded-md border border-slate-800 bg-[#0E131C] p-4 space-y-1.5">
            <div className="text-xs font-semibold uppercase tracking-wider text-orange-400">
              1A. Cloud Auto-Build (No PC SDK Needed)
            </div>
            <p className="text-xs text-slate-300 leading-relaxed">
              The project <code className="font-mono text-slate-200">.zip</code> includes <code className="font-mono text-slate-200">.github/workflows/build-android-apk.yml</code>. Push the folder to a GitHub repo and run <strong>Actions → Build MOTO LIFE Android APK</strong> to generate <code className="font-mono text-slate-200">moto_life_v1_0_0_tester.apk</code> in ~3 minutes.
            </p>
          </div>
          <div className="rounded-md border border-slate-800 bg-[#0E131C] p-4 space-y-1.5">
            <div className="text-xs font-semibold uppercase tracking-wider text-orange-400">
              1B. Or 1-Click Godot Desktop Export
            </div>
            <p className="text-xs text-slate-300 leading-relaxed">
              Open the project in Godot 4.3+ on PC/Mac, open <strong>Project → Export → Android</strong>, check <strong>Export With Debug</strong> (no release <code className="font-mono text-slate-200">.jks</code> needed for testers), and export your <code className="font-mono text-slate-200">.apk</code>.
            </p>
          </div>
          <div className="rounded-md border border-slate-800 bg-[#0E131C] p-4 space-y-1.5">
            <div className="text-xs font-semibold uppercase tracking-wider text-orange-400">
              2. Publish Link to Tester Portal
            </div>
            <p className="text-xs text-slate-300 leading-relaxed">
              Upload the <code className="font-mono text-slate-200">.apk</code> to GitHub Releases or Google Drive, then paste its HTTPS download link into <strong>01. Admin Operations → Tester Android APK Distribution</strong>. Every tester signing into your shared link gets a 1-tap install button.
            </p>
          </div>
        </div>
      </div>

      {/* Top Highlight: ENet LAN & Cloud Relay directly in Godot */}
      <div className="rounded-lg border border-emerald-800/60 bg-emerald-950/20 p-5 space-y-3">
        <div className="flex items-center gap-2 text-sm font-semibold text-emerald-300">
          <Wifi className="h-4 w-4 text-emerald-400" />
          Play ENet LAN &amp; Cloud Multiplayer Immediately in Godot 4 (No Publish Required)
        </div>
        <p className="text-sm text-slate-300 leading-relaxed">
          You do <strong>not</strong> need to wait until publishing or Play Store release to play multiplayer. Both <strong>ENet LAN</strong> and <strong>Cloud Relay</strong> work immediately from the Godot 4 editor on PC or the Godot Engine 4 Android app:
        </p>
        <div className="grid grid-cols-1 gap-4 md:grid-cols-2 pt-1">
          <div className="rounded-md border border-slate-800 bg-[#0E131C] p-4 space-y-2">
            <div className="text-xs font-semibold uppercase tracking-wider text-orange-400">
              Option A · ENet Direct LAN (Same Wi-Fi / Hotspot)
            </div>
            <ol className="space-y-1.5 text-xs text-slate-300 list-decimal list-inside leading-relaxed">
              <li>Connect both devices (PC + Phone, or Phone + Phone) to the same Wi-Fi router or mobile hotspot.</li>
              <li>On Device 1, open <strong>Online MP</strong> in the garage and click <strong>Host ENet Room</strong>. Godot displays the host&apos;s detected LAN IPv4 address (UDP port <code className="font-mono text-slate-200">7777</code>).</li>
              <li>On Device 2, open <strong>Online MP</strong>, type that IPv4 address into the ENet host box, and tap <strong>Join ENet IP</strong>.</li>
              <li><code className="font-mono text-slate-200">export_presets.cfg</code> also enables Android <code className="font-mono text-slate-200">INTERNET</code> &amp; <code className="font-mono text-slate-200">ACCESS_NETWORK_STATE</code> permissions for exported APKs.</li>
            </ol>
          </div>
          <div className="rounded-md border border-slate-800 bg-[#0E131C] p-4 space-y-2">
            <div className="text-xs font-semibold uppercase tracking-wider text-orange-400">
              Option B · Cloud WebSocket Relay (Any Network)
            </div>
            <ol className="space-y-1.5 text-xs text-slate-300 list-decimal list-inside leading-relaxed">
              <li>Open <strong>Online MP</strong> inside Godot 4 and tap <strong>Use Cloud WSS</strong> (pre-fills the authoritative <code className="font-mono text-slate-200">/ws/multiplayer</code> endpoint) then click <strong>Connect WS Relay</strong>.</li>
              <li>Create a public room, start Quick Match, or share a 6-character Private Room code with friends on cellular data or another Wi-Fi network.</li>
              <li>Web players in the browser <strong>Multiplayer</strong> tab and Godot 4 riders share the exact same live rooms and race telemetry.</li>
            </ol>
          </div>
        </div>
      </div>

      <div className="grid grid-cols-1 gap-6 lg:grid-cols-3">
        <div className="rounded-lg border border-slate-800 bg-[#121722] p-5 space-y-3">
          <div className="flex items-center gap-2 text-sm font-semibold text-slate-100">
            <Terminal className="h-4 w-4 text-orange-400" />
            01. Run in Godot 4.3+ (PC or Android)
          </div>
          <ol className="space-y-2 text-sm text-slate-300 list-decimal list-inside leading-relaxed">
            <li>Click <strong>Download Godot .zip</strong> and extract <code className="font-mono text-xs text-slate-200">moto_life_v1_0_0_release/</code>.</li>
            <li>On Android without a PC: open the <strong>Godot Engine 4</strong> app (4.3+), tap <strong>Import</strong>, select <code className="font-mono text-xs text-slate-200">project.godot</code>, and tap <strong>Play</strong>.</li>
            <li>If an older Mali/Adreno GPU renders black geometry, switch the top-right renderer from <strong>Mobile</strong> to <strong>Compatibility</strong>.</li>
          </ol>
        </div>

        <div className="rounded-lg border border-slate-800 bg-[#121722] p-5 space-y-3">
          <div className="flex items-center gap-2 text-sm font-semibold text-slate-100">
            <Cpu className="h-4 w-4 text-orange-400" />
            02. Phase 10 Low-Spec Profiling
          </div>
          <ul className="space-y-2 text-sm text-slate-300 list-disc list-inside leading-relaxed">
            <li><strong>LOD &amp; Shadow Culling:</strong> Micro-parts (bolts, vents, calipers, blinkers) cull at 28m (17m on LOW), roadside buildings/props cull cleanly via <code className="font-mono text-xs text-slate-200">visibility_range_end</code>, and AI/LOW meshes disable shadow casting.</li>
            <li><strong>Zero-Alloc ObjectPool:</strong> <code className="font-mono text-xs text-slate-200">ObjectPool</code> pre-allocates a fixed MultiMesh skidmark ring buffer (72 LOW / 180 MED-HIGH) with particle scaling.</li>
            <li><strong>VRAM &amp; Texture Audit:</strong> Shared tire <code className="font-mono text-xs text-slate-200">ArrayMesh</code> + automotive paint cache, 128px mobile procedural normal cap, and ETC2/ASTC enabled.</li>
          </ul>
        </div>

        <div className="rounded-lg border border-slate-800 bg-[#121722] p-5 space-y-3">
          <div className="flex items-center gap-2 text-sm font-semibold text-slate-100">
            <KeyRound className="h-4 w-4 text-orange-400" />
            03. Signed Release APK Export
          </div>
          <ol className="space-y-2 text-sm text-slate-300 list-decimal list-inside leading-relaxed">
            <li>Generate a private keystore locally (never commit passwords or <code className="font-mono text-xs text-slate-200">.jks</code> files):<br />
              <code className="block mt-1 rounded bg-[#0B0E14] p-2 font-mono text-[11px] text-slate-200 overflow-x-auto">
                keytool -genkeypair -v -keystore moto_life_release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias motolife
              </code>
            </li>
            <li>Set the keystore path, alias, and password inside Godot&apos;s <strong>Project → Export → Android</strong> UI (or via env vars in CI).</li>
            <li>Export <code className="font-mono text-xs text-slate-200">build/moto_life_v1_0_0_release.apk</code> (<code className="font-mono text-xs text-slate-200">versionCode 10</code>, <code className="font-mono text-xs text-slate-200">v1.0.0</code>, <code className="font-mono text-xs text-slate-200">arm64-v8a</code>). See <code className="font-mono text-xs text-slate-200">RELEASE_CHECKLIST.md</code> for full steps.</li>
          </ol>
        </div>
      </div>

      {/* Security & Release Readiness Strip */}
      <div className="rounded-lg border border-slate-800 bg-[#121722] p-5 flex flex-col gap-2 sm:flex-row sm:items-center sm:justify-between">
        <div className="flex items-start gap-3">
          <ShieldCheck className="h-5 w-5 text-emerald-400 shrink-0 mt-0.5" />
          <div>
            <div className="text-sm font-semibold text-slate-100">
              Security &amp; Firestore Rules Verified
            </div>
            <p className="text-xs text-slate-400 mt-0.5 leading-relaxed">
              Release keystore credentials are omitted from source control, <code className="font-mono text-slate-300">firestore.rules</code> enforces verified auth + ownership + wallet balance bounds, and server WS/REST routes clamp all physics &amp; path inputs.
            </p>
          </div>
        </div>
        <div className="flex items-center gap-2 text-xs font-mono text-slate-300 shrink-0">
          <Smartphone className="h-4 w-4 text-orange-400" />
          <span>v1.0.0 · Build 10</span>
        </div>
      </div>

      {/* Controls Reference Table */}
      <div className="rounded-lg border border-slate-800 bg-[#121722] overflow-hidden">
        <div className="border-b border-slate-800 px-5 py-3.5">
          <h2 className="text-base font-semibold text-slate-100">Control Mapping Reference</h2>
        </div>
        <div className="overflow-x-auto">
          <table className="w-full text-left text-sm">
            <thead>
              <tr className="border-b border-slate-800 text-xs text-slate-400">
                <th className="px-5 py-3 font-medium">Action</th>
                <th className="px-5 py-3 font-medium">Desktop Key</th>
                <th className="px-5 py-3 font-medium">Android Touch / Sensor</th>
                <th className="px-5 py-3 font-medium">Physics Effect</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-800/70 text-slate-300">
              <tr className="hover:bg-slate-800/30">
                <td className="px-5 py-3 font-medium text-slate-100">Throttle</td>
                <td className="px-5 py-3 font-mono text-xs">W / Up Arrow</td>
                <td className="px-5 py-3">GAS button (bottom right)</td>
                <td className="px-5 py-3 text-slate-400">CVT / clutch engagement &amp; rear wheel drive torque</td>
              </tr>
              <tr className="hover:bg-slate-800/30">
                <td className="px-5 py-3 font-medium text-slate-100">Front Brake</td>
                <td className="px-5 py-3 font-mono text-xs">S / Down Arrow</td>
                <td className="px-5 py-3">FRONT BRAKE button</td>
                <td className="px-5 py-3 text-slate-400">Front brake torque + fork compression dive</td>
              </tr>
              <tr className="hover:bg-slate-800/30">
                <td className="px-5 py-3 font-medium text-slate-100">Rear Brake</td>
                <td className="px-5 py-3 font-mono text-xs">Space</td>
                <td className="px-5 py-3">REAR BRAKE button</td>
                <td className="px-5 py-3 text-slate-400">Rear brake + rear lateral slip allowance</td>
              </tr>
              <tr className="hover:bg-slate-800/30">
                <td className="px-5 py-3 font-medium text-slate-100">Steer &amp; Lean</td>
                <td className="px-5 py-3 font-mono text-xs">A / D or Left / Right</td>
                <td className="px-5 py-3">LEFT / RIGHT or Accelerometer Tilt</td>
                <td className="px-5 py-3 text-slate-400">Speed-scaled steering, countersteer &amp; camber yaw</td>
              </tr>
              <tr className="hover:bg-slate-800/30">
                <td className="px-5 py-3 font-medium text-slate-100">Weight Shift / Wheelie</td>
                <td className="px-5 py-3 font-mono text-xs">Shift</td>
                <td className="px-5 py-3">LEAN BACK button</td>
                <td className="px-5 py-3 text-slate-400">Rearward pitch moment for wheelies &amp; jump control</td>
              </tr>
              <tr className="hover:bg-slate-800/30">
                <td className="px-5 py-3 font-medium text-slate-100">Camera Switch</td>
                <td className="px-5 py-3 font-mono text-xs">C</td>
                <td className="px-5 py-3">CAM button (top bar)</td>
                <td className="px-5 py-3 text-slate-400">Toggles 3rd-Person Chase and 1st-Person Helmet cam</td>
              </tr>
              <tr className="hover:bg-slate-800/30">
                <td className="px-5 py-3 font-medium text-slate-100">Reset Upright</td>
                <td className="px-5 py-3 font-mono text-xs">R</td>
                <td className="px-5 py-3">RESET button (top bar)</td>
                <td className="px-5 py-3 text-slate-400">Restores bike upright at last safe road heading</td>
              </tr>
            </tbody>
          </table>
        </div>
      </div>
    </div>
  );
}
