interface PhaseItem {
  phase: number;
  title: string;
  status: 'Completed' | 'Next' | 'Planned';
  deliverables: string;
}

const PHASES: PhaseItem[] = [
  {
    phase: 1,
    title: 'Playable Motorcycle Prototype',
    status: 'Completed',
    deliverables:
      'Godot 4.3 project, Kalye 125 modular scooter prototype, RigidBody3D motorcycle physics, dual suspension, countersteer leaning, 1st/3rd person cameras, mobile touch/tilt HUD, and 1.8 km test loop.',
  },
  {
    phase: 2,
    title: '3D Interactive Garage & Part-by-Part Customization',
    status: 'Completed',
    deliverables:
      'Interactive 3D workshop camera, 3 bikes (Kalye 125, Aero 155, Bullets R150), 17 customizable 3D part slots, Full/Partial/Stripped panels, compatibility rules, exhaust sound profiles, paint/liveries, Stock vs. Modified comparison, and Drag/MX/Circuit presets.',
  },
  {
    phase: 3,
    title: 'Drag Racing Mode (201m – 2,000m)',
    status: 'Completed',
    deliverables:
      'All five distances (201m, 402m, 805m, 1000m, 2000m), 3D Christmas tree starting lights, false-start detection, reaction time, 0–60/0–100 telemetry, trap speed, personal records, MC payouts, and side-by-side AI opponents.',
  },
  {
    phase: 4,
    title: 'Motocross & Professional Circuit Racing',
    status: 'Completed',
    deliverables:
      'Cordillera MX 250 & Subic GP 150R bikes, 2 dirt MX tracks with jumps/berms/hills/mud traction, 2 GP asphalt circuits with kerbs/racing lines/pit lane, tire wear & brake heat fade, 8 checkpoints, and 3 AI racers.',
  },
  {
    phase: 5,
    title: 'Firebase Account System & Google Sign-In',
    status: 'Completed',
    deliverables:
      'Google Sign-In, unique MOTO LIFE Player ID, Firestore profile sync with PII isolation, strict security rules, and Godot Account link.',
  },
  {
    phase: 6,
    title: 'MOTO CASH Economy & Player Wallet',
    status: 'Completed',
    deliverables:
      'Integer MC ledger, atomic Firestore transactions with rules enforcement, offline eligible reward synchronization from Godot 4, idempotent daily bonus, and immutable transaction history.',
  },
  {
    phase: 7,
    title: 'Administrator Web Dashboard',
    status: 'Completed',
    deliverables:
      'Super Admin & Admin RBAC registry, manual payment load verification, configurable PHP-to-MC rate versioning, atomic wallet corrections, and immutable audit logs.',
  },
  {
    phase: 8,
    title: 'Motorcycle Dealership & Upgrade Shop',
    status: 'Completed',
    deliverables:
      'Atomic MC dealership & aftermarket shop, expandable 9-bike catalog (scooters, maxi-scooters, commuters, underbones, motocross, sport), and Firestore workshop inventory.',
  },
  {
    phase: 9,
    title: 'Authoritative Online Multiplayer',
    status: 'Completed',
    deliverables:
      'ENet multiplayer rooms, WebSocket relay (/ws/multiplayer), 1v1 & room drag racing, motocross/circuit lobbies, private friend rooms, matchmaking, and server-validated leaderboards.',
  },
  {
    phase: 10,
    title: 'Final Android Low-Spec Profiling & APK Release',
    status: 'Completed',
    deliverables:
      'Distance LOD & shadow culling pass, ObjectPool MultiMesh skidmarks & scaled FX, 128px mobile normal cap + shared tire mesh VRAM cache, ETC2/ASTC & Android network permissions, security verification, and v1.0.0 signed release APK preset.',
  },
];

export function RoadmapTracker() {
  return (
    <div className="space-y-6">
      <div className="border-b border-slate-800 pb-5">
        <h1 className="text-2xl font-semibold tracking-tight text-slate-50">
          10-Phase Engineering Roadmap
        </h1>
        <p className="mt-1 text-sm text-slate-400">
          Phase-by-phase delivery plan. All 10 phases are complete across <code className="font-mono text-slate-200">/godot_project/</code>, Rider Account, Wallet, Admin Dashboard, Dealership, Authoritative Online Multiplayer, and the v1.0.0 Android Release Candidate.
        </p>
      </div>

      <div className="rounded-lg border border-slate-800 bg-[#121722] overflow-hidden">
        <div className="overflow-x-auto">
          <table className="w-full text-left text-sm">
            <thead>
              <tr className="border-b border-slate-800 text-xs text-slate-400">
                <th className="px-5 py-3 font-medium">Phase</th>
                <th className="px-5 py-3 font-medium">Milestone</th>
                <th className="px-5 py-3 font-medium">Status</th>
                <th className="px-5 py-3 font-medium">Scope & Deliverables</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-800/70">
              {PHASES.map((item) => (
                <tr key={item.phase} className="hover:bg-slate-800/25">
                  <td className="px-5 py-3.5 font-mono text-xs text-slate-400 tabular-nums whitespace-nowrap">
                    Phase {String(item.phase).padStart(2, '0')}
                  </td>
                  <td className="px-5 py-3.5 font-medium text-slate-100 whitespace-nowrap">
                    {item.title}
                  </td>
                  <td className="px-5 py-3.5 whitespace-nowrap">
                    <span
                      className={`text-xs font-medium ${
                        item.status === 'Completed'
                          ? 'text-emerald-400'
                          : item.status === 'Next'
                          ? 'text-orange-400'
                          : 'text-slate-500'
                      }`}
                    >
                      {item.status}
                    </span>
                  </td>
                  <td className="px-5 py-3.5 text-slate-300 leading-relaxed">
                    {item.deliverables}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  );
}
