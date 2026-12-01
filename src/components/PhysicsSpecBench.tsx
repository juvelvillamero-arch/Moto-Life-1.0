import { useMemo, useState } from 'react';
import { Download, RotateCcw } from 'lucide-react';
import { STOCK_KALYE_125, type MotorcycleSpecParams } from '../types/workbench';

function evaluateEngineTorque(rpm: number, p: MotorcycleSpecParams): number {
  if (rpm < p.idleRpm * 0.7 || rpm > p.maxRpm + 200) return 0;
  const normalized = Math.min(1, Math.max(0, (rpm - p.idleRpm) / Math.max(1, p.maxRpm - p.idleRpm)));
  const peakNorm = Math.min(0.85, Math.max(0.15, (p.peakTorqueRpm - p.idleRpm) / Math.max(1, p.maxRpm - p.idleRpm)));
  const delta = (normalized - peakNorm) / 0.55;
  let curveFactor = Math.min(1, Math.max(0.48, 1 - delta * delta * 0.42));
  if (rpm > p.maxRpm * 0.96) {
    curveFactor *= Math.min(1, Math.max(0, 1 - (rpm - p.maxRpm * 0.96) / (p.maxRpm * 0.06)));
  }
  return p.peakTorqueNm * curveFactor;
}

export function PhysicsSpecBench() {
  const [params, setParams] = useState<MotorcycleSpecParams>(STOCK_KALYE_125);

  const dynoData = useMemo(() => {
    const points: { rpm: number; torqueNm: number; powerHp: number }[] = [];
    const step = 300;
    let peakHp = 0;
    let peakHpRpm = params.peakTorqueRpm;

    for (let rpm = params.idleRpm; rpm <= params.maxRpm; rpm += step) {
      const t = evaluateEngineTorque(rpm, params);
      const hp = (t * rpm) / 7127.0; // metric/mechanical HP: (Nm * RPM) / 7127
      if (hp > peakHp) {
        peakHp = hp;
        peakHpRpm = rpm;
      }
      points.push({ rpm, torqueNm: t, powerHp: hp });
    }

    // Forward Euler simulation matching motorcycle_controller.gd forces
    const totalMass = params.dryMassKg + params.riderMassKg;
    let v = 0; // m/s
    let dt = 0.02;
    let time0to60: number | null = null;
    let time0to100: number | null = null;
    let maxSpeedKmh = 0;
    let cvtRatio = params.cvtMaxRatio;

    for (let tSec = 0; tSec <= 40; tSec += dt) {
      const speedKmh = v * 3.6;
      if (speedKmh >= 60 && time0to60 === null) time0to60 = tSec;
      if (speedKmh >= 100 && time0to100 === null) time0to100 = tSec;
      if (speedKmh > maxSpeedKmh) maxSpeedKmh = speedKmh;

      const rearWheelRpm = (v / (2 * Math.PI * params.wheelRadiusM)) * 60;
      const speedFactor = Math.min(1, Math.max(0, (speedKmh - 14) / 72));
      const targetCvt = params.cvtMaxRatio + (params.cvtMinRatio - params.cvtMaxRatio) * speedFactor;
      cvtRatio += (targetCvt - cvtRatio) * Math.min(1, dt * 5);

      const effectiveRatio = cvtRatio * params.finalDriveRatio;
      const engineRpm = Math.min(params.maxRpm, Math.max(5800, rearWheelRpm * effectiveRatio));
      const engTorque = evaluateEngineTorque(engineRpm, params);
      const wheelTorque = engTorque * effectiveRatio * params.drivetrainEfficiency;
      const maxTraction = totalMass * 9.81 * 0.58 * params.tireLongitudinalGrip;
      const driveForce = Math.min(maxTraction, wheelTorque / params.wheelRadiusM);
      const aeroDrag = 0.5 * 1.225 * params.dragAreaCda * v * v;
      const rolling = totalMass * 9.81 * 0.015;
      const accel = (driveForce - aeroDrag - rolling) / totalMass;
      v = Math.max(0, v + accel * dt);
    }

    const powerToWeight = (peakHp / totalMass) * 1000; // HP per metric ton

    return {
      points,
      peakHp,
      peakHpRpm,
      totalMass,
      time0to60,
      time0to100,
      maxSpeedKmh,
      powerToWeight,
    };
  }, [params]);

  const svgWidth = 640;
  const svgHeight = 230;
  const pad = { top: 18, right: 20, bottom: 28, left: 42 };
  const plotW = svgWidth - pad.left - pad.right;
  const plotH = svgHeight - pad.top - pad.bottom;

  const maxTorqueAxis = Math.max(15, Math.ceil(params.peakTorqueNm * 1.25));
  const maxHpAxis = Math.max(15, Math.ceil(dynoData.peakHp * 1.25));

  const torquePath = useMemo(() => {
    return dynoData.points
      .map((pt, idx) => {
        const x = pad.left + ((pt.rpm - params.idleRpm) / Math.max(1, params.maxRpm - params.idleRpm)) * plotW;
        const y = pad.top + plotH - (pt.torqueNm / maxTorqueAxis) * plotH;
        return `${idx === 0 ? 'M' : 'L'} ${x.toFixed(1)} ${y.toFixed(1)}`;
      })
      .join(' ');
  }, [dynoData.points, params.idleRpm, params.maxRpm, maxTorqueAxis, plotW, plotH]);

  const hpPath = useMemo(() => {
    return dynoData.points
      .map((pt, idx) => {
        const x = pad.left + ((pt.rpm - params.idleRpm) / Math.max(1, params.maxRpm - params.idleRpm)) * plotW;
        const y = pad.top + plotH - (pt.powerHp / maxHpAxis) * plotH;
        return `${idx === 0 ? 'M' : 'L'} ${x.toFixed(1)} ${y.toFixed(1)}`;
      })
      .join(' ');
  }, [dynoData.points, params.idleRpm, params.maxRpm, maxHpAxis, plotW, plotH]);

  const exportTres = () => {
    const content = `[gd_resource type="Resource" script_class="MotorcycleSpec" load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/resources/motorcycle_spec.gd" id="1_spec"]

[resource]
script = ExtResource("1_spec")
id = "${params.id}"
display_name = "${params.displayName}"
category = 0
displacement_cc = ${params.displacementCc.toFixed(1)}
transmission = 0
dry_mass_kg = ${params.dryMassKg.toFixed(1)}
rider_mass_kg = ${params.riderMassKg.toFixed(1)}
wheelbase_m = 1.28
front_axle_offset_z = -0.64
rear_axle_offset_z = 0.64
center_of_mass_offset = Vector3(0, -0.14, 0.06)
wheel_radius_front_m = ${params.wheelRadiusM.toFixed(3)}
wheel_radius_rear_m = ${params.wheelRadiusM.toFixed(3)}
drag_area_cda = ${params.dragAreaCda.toFixed(2)}
idle_rpm = ${params.idleRpm.toFixed(1)}
max_rpm = ${params.maxRpm.toFixed(1)}
peak_torque_nm = ${params.peakTorqueNm.toFixed(2)}
peak_torque_rpm = ${params.peakTorqueRpm.toFixed(1)}
cvt_engagement_rpm = 2800.0
cvt_shift_rpm = 6900.0
cvt_min_ratio = ${params.cvtMinRatio.toFixed(2)}
cvt_max_ratio = ${params.cvtMaxRatio.toFixed(2)}
final_drive_ratio = ${params.finalDriveRatio.toFixed(2)}
manual_gear_ratios = PackedFloat32Array(2.83, 1.87, 1.41, 1.14, 0.96, 0.85)
drivetrain_efficiency = ${params.drivetrainEfficiency.toFixed(2)}
front_rest_length_m = 0.34
rear_rest_length_m = 0.32
front_spring_stiffness = ${params.frontSpringStiffness.toFixed(1)}
rear_spring_stiffness = ${params.rearSpringStiffness.toFixed(1)}
front_damping_compression = 1450.0
front_damping_rebound = 1850.0
rear_damping_compression = 1600.0
rear_damping_rebound = 2100.0
tire_longitudinal_grip = ${params.tireLongitudinalGrip.toFixed(2)}
tire_lateral_grip = 1.32
front_brake_max_torque_nm = 680.0
rear_brake_max_torque_nm = 420.0
abs_equipped = false
max_steer_angle_deg = 29.0
high_speed_steer_deg = 7.5
max_lean_angle_deg = ${params.maxLeanAngleDeg.toFixed(1)}
crash_lean_angle_deg = 68.0
lean_response_speed = 7.5
wheelie_torque_multiplier = 1.15
`;
    const blob = new Blob([content], { type: 'text/plain;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `${params.id}_spec.tres`;
    a.click();
    URL.revokeObjectURL(url);
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-col gap-4 border-b border-slate-800 pb-5 sm:flex-row sm:items-end sm:justify-between">
        <div>
          <h1 className="text-2xl font-semibold tracking-tight text-slate-50">
            MotorcycleSpec Dyno & Physics Bench
          </h1>
          <p className="mt-1 text-sm text-slate-400">
            Mathematical solver matching <code className="font-mono text-slate-200">motorcycle_spec.gd</code> and <code className="font-mono text-slate-200">motorcycle_controller.gd</code>. Export tuned <code className="font-mono text-slate-200">.tres</code> specs directly into Godot.
          </p>
        </div>
        <div className="flex items-center gap-2 shrink-0">
          <button
            type="button"
            onClick={() => setParams(STOCK_KALYE_125)}
            className="inline-flex items-center gap-1.5 rounded-md border border-slate-700 bg-[#121722] px-3 py-2 text-xs font-medium text-slate-200 hover:bg-slate-800 whitespace-nowrap shrink-0"
          >
            <RotateCcw className="h-3.5 w-3.5" />
            Reset Stock
          </button>
          <button
            type="button"
            onClick={exportTres}
            className="inline-flex items-center gap-1.5 rounded-md bg-orange-600 px-3.5 py-2 text-xs font-medium text-white hover:bg-orange-500 whitespace-nowrap shrink-0"
          >
            <Download className="h-3.5 w-3.5" />
            Export .tres Spec
          </button>
        </div>
      </div>

      {/* Key Computed Performance Metrics */}
      <div className="grid grid-cols-2 gap-4 sm:grid-cols-3 lg:grid-cols-6">
        <div className="rounded-lg border border-slate-800 bg-[#121722] p-4">
          <div className="text-xs text-slate-400">Peak Power</div>
          <div className="mt-1 font-mono text-xl font-semibold text-slate-50 tabular-nums">
            {dynoData.peakHp.toFixed(1)} HP
          </div>
          <div className="mt-0.5 text-xs text-slate-500 tabular-nums">@ {dynoData.peakHpRpm} RPM</div>
        </div>
        <div className="rounded-lg border border-slate-800 bg-[#121722] p-4">
          <div className="text-xs text-slate-400">Peak Torque</div>
          <div className="mt-1 font-mono text-xl font-semibold text-slate-50 tabular-nums">
            {params.peakTorqueNm.toFixed(1)} Nm
          </div>
          <div className="mt-0.5 text-xs text-slate-500 tabular-nums">@ {params.peakTorqueRpm} RPM</div>
        </div>
        <div className="rounded-lg border border-slate-800 bg-[#121722] p-4">
          <div className="text-xs text-slate-400">Est. Top Speed</div>
          <div className="mt-1 font-mono text-xl font-semibold text-orange-400 tabular-nums">
            {dynoData.maxSpeedKmh.toFixed(1)} km/h
          </div>
          <div className="mt-0.5 text-xs text-slate-500 tabular-nums">CdA {params.dragAreaCda.toFixed(2)}</div>
        </div>
        <div className="rounded-lg border border-slate-800 bg-[#121722] p-4">
          <div className="text-xs text-slate-400">0–60 km/h</div>
          <div className="mt-1 font-mono text-xl font-semibold text-slate-50 tabular-nums">
            {dynoData.time0to60 !== null ? `${dynoData.time0to60.toFixed(2)} s` : '—'}
          </div>
          <div className="mt-0.5 text-xs text-slate-500 tabular-nums">CVT launch</div>
        </div>
        <div className="rounded-lg border border-slate-800 bg-[#121722] p-4">
          <div className="text-xs text-slate-400">0–100 km/h</div>
          <div className="mt-1 font-mono text-xl font-semibold text-slate-50 tabular-nums">
            {dynoData.time0to100 !== null ? `${dynoData.time0to100.toFixed(2)} s` : 'N/A'}
          </div>
          <div className="mt-0.5 text-xs text-slate-500 tabular-nums">40s limit</div>
        </div>
        <div className="rounded-lg border border-slate-800 bg-[#121722] p-4">
          <div className="text-xs text-slate-400">Power / Weight</div>
          <div className="mt-1 font-mono text-xl font-semibold text-slate-50 tabular-nums">
            {dynoData.powerToWeight.toFixed(1)}
          </div>
          <div className="mt-0.5 text-xs text-slate-500 tabular-nums">HP/t · {dynoData.totalMass} kg</div>
        </div>
      </div>

      {/* Dyno Chart + Sliders */}
      <div className="grid grid-cols-1 gap-6 lg:grid-cols-12">
        <div className="rounded-lg border border-slate-800 bg-[#121722] p-5 lg:col-span-7">
          <div className="mb-4 flex items-center justify-between">
            <div>
              <h2 className="text-base font-semibold text-slate-100">Engine Torque & Power Curve</h2>
              <p className="text-xs text-slate-400">
                Orange: Horsepower (HP) · Slate Blue: Torque (Nm)
              </p>
            </div>
            <div className="text-xs font-mono text-slate-400 tabular-nums">
              {params.displacementCc.toFixed(1)} cc · Max {params.maxRpm} RPM
            </div>
          </div>

          <svg viewBox={`0 0 ${svgWidth} ${svgHeight}`} className="w-full overflow-visible">
            {[0, 0.25, 0.5, 0.75, 1].map((t) => {
              const y = pad.top + plotH * (1 - t);
              return (
                <g key={t}>
                  <line x1={pad.left} x2={pad.left + plotW} y1={y} y2={y} stroke="#1E293B" strokeWidth="1" />
                  <text
                    x={pad.left - 8}
                    y={y + 4}
                    textAnchor="end"
                    className="fill-slate-500 text-[10px] font-mono tabular-nums"
                  >
                    {(maxHpAxis * t).toFixed(0)}
                  </text>
                </g>
              );
            })}
            <path d={torquePath} fill="none" stroke="#60A5FA" strokeWidth="2.2" />
            <path d={hpPath} fill="none" stroke="#F97316" strokeWidth="2.5" />
            <text
              x={pad.left}
              y={svgHeight - 6}
              className="fill-slate-500 text-[10px] font-mono tabular-nums"
            >
              {params.idleRpm} RPM
            </text>
            <text
              x={pad.left + plotW / 2}
              y={svgHeight - 6}
              textAnchor="middle"
              className="fill-slate-500 text-[10px] font-mono tabular-nums"
            >
              {Math.round((params.idleRpm + params.maxRpm) / 2)} RPM
            </text>
            <text
              x={pad.left + plotW}
              y={svgHeight - 6}
              textAnchor="end"
              className="fill-slate-500 text-[10px] font-mono tabular-nums"
            >
              {params.maxRpm} RPM
            </text>
          </svg>
        </div>

        {/* Parameter Controls */}
        <div className="rounded-lg border border-slate-800 bg-[#121722] p-5 lg:col-span-5 space-y-4">
          <h2 className="text-base font-semibold text-slate-100">Tune Resource Parameters</h2>

          <SliderRow
            label="Peak Torque (Nm)"
            value={params.peakTorqueNm}
            min={7}
            max={26}
            step={0.2}
            unit="Nm"
            onChange={(v) => setParams({ ...params, peakTorqueNm: v })}
          />
          <SliderRow
            label="Rev Limit (RPM)"
            value={params.maxRpm}
            min={7500}
            max={12500}
            step={100}
            unit="RPM"
            onChange={(v) => setParams({ ...params, maxRpm: v })}
          />
          <SliderRow
            label="Dry Weight (kg)"
            value={params.dryMassKg}
            min={75}
            max={185}
            step={1}
            unit="kg"
            onChange={(v) => setParams({ ...params, dryMassKg: v })}
          />
          <SliderRow
            label="CVT Overdrive Ratio"
            value={params.cvtMinRatio}
            min={0.65}
            max={1.15}
            step={0.01}
            unit=":1"
            onChange={(v) => setParams({ ...params, cvtMinRatio: v })}
          />
          <SliderRow
            label="Final Drive Ratio"
            value={params.finalDriveRatio}
            min={7.0}
            max={12.5}
            step={0.05}
            unit=":1"
            onChange={(v) => setParams({ ...params, finalDriveRatio: v })}
          />
          <SliderRow
            label="Tire Longitudinal Grip"
            value={params.tireLongitudinalGrip}
            min={0.85}
            max={1.65}
            step={0.02}
            unit="μ"
            onChange={(v) => setParams({ ...params, tireLongitudinalGrip: v })}
          />
          <SliderRow
            label="Max Lean Angle"
            value={params.maxLeanAngleDeg}
            min={34}
            max={56}
            step={1}
            unit="°"
            onChange={(v) => setParams({ ...params, maxLeanAngleDeg: v })}
          />
        </div>
      </div>
    </div>
  );
}

interface SliderRowProps {
  label: string;
  value: number;
  min: number;
  max: number;
  step: number;
  unit: string;
  onChange: (val: number) => void;
}

function SliderRow({ label, value, min, max, step, unit, onChange }: SliderRowProps) {
  return (
    <div>
      <div className="mb-1 flex items-center justify-between text-xs">
        <span className="text-slate-300">{label}</span>
        <span className="font-mono text-slate-100 tabular-nums">
          {step >= 1 ? value.toFixed(0) : value.toFixed(2)} {unit}
        </span>
      </div>
      <input
        type="range"
        min={min}
        max={max}
        step={step}
        value={value}
        onChange={(e) => onChange(parseFloat(e.target.value))}
        className="h-1.5 w-full cursor-pointer appearance-none rounded-lg bg-slate-800 accent-orange-500"
      />
    </div>
  );
}
