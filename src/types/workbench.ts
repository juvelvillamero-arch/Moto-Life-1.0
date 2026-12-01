export type WorkbenchTab = 'admin' | 'files' | 'physics' | 'android' | 'roadmap';

export interface GodotFileEntry {
  path: string;
  name: string;
  category: string;
  sizeBytes: number;
  lineCount: number;
}

export interface MotorcycleSpecParams {
  id: string;
  displayName: string;
  displacementCc: number;
  dryMassKg: number;
  riderMassKg: number;
  idleRpm: number;
  maxRpm: number;
  peakTorqueNm: number;
  peakTorqueRpm: number;
  cvtMinRatio: number;
  cvtMaxRatio: number;
  finalDriveRatio: number;
  drivetrainEfficiency: number;
  wheelRadiusM: number;
  dragAreaCda: number;
  tireLongitudinalGrip: number;
  frontSpringStiffness: number;
  rearSpringStiffness: number;
  maxLeanAngleDeg: number;
}

export const STOCK_KALYE_125: MotorcycleSpecParams = {
  id: 'kalye_125',
  displayName: 'Manila Motors Kalye 125',
  displacementCc: 124.8,
  dryMassKg: 112.0,
  riderMassKg: 68.0,
  idleRpm: 1650,
  maxRpm: 8800,
  peakTorqueNm: 10.8,
  peakTorqueRpm: 5500,
  cvtMinRatio: 0.82,
  cvtMaxRatio: 2.45,
  finalDriveRatio: 9.45,
  drivetrainEfficiency: 0.86,
  wheelRadiusM: 0.255,
  dragAreaCda: 0.48,
  tireLongitudinalGrip: 1.18,
  frontSpringStiffness: 13500,
  rearSpringStiffness: 15800,
  maxLeanAngleDeg: 44,
};
