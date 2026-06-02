export type { GhostState, GhostPerformance } from "@/app/lib/analytics/ghost-service";
export type { RideRecordPoint } from "@/app/lib/analytics/ride-recorder";
export type { FitnessMetrics } from "@/app/lib/ble/types";
export type { IntervalPhase, WorkoutPlan, WorkoutInterval } from "@/app/lib/workout-plan";
export type { RewardMode } from "@/app/lib/rewards/types";

import type { RideRecordPoint } from "@/app/lib/analytics/ride-recorder";
import type { RewardMode } from "@/app/lib/rewards/types";
import type { WorkoutPlan, WorkoutInterval, IntervalPhase } from "@/app/lib/workout-plan";

export type DeviceType = "mobile" | "tablet" | "desktop";
export type PerformanceTier = "high" | "medium" | "low";

export interface GeoCoord {
  lat: number;
  lng: number;
  ele?: number;
}

export interface TelemetrySnapshot {
  heartRate: number;
  power: number;
  cadence: number;
  speed: number;
  effort: number;
  wBal: number;
  wBalPercentage: number;
  currentGear: number;
  gearRatio: number;
  distance: number;
  resistance: number;
  timestamp: number;
}

export interface TelemetryAverages {
  avgHr: number;
  avgPower: number;
  avgEffort: number;
}

export interface TelemetryHistory {
  power: number[];
  cadence: number[];
  heartRate: number[];
}

export interface RideSummary {
  classId: string;
  duration: number;
  avgHeartRate: number;
  maxHeartRate: number;
  avgPower: number;
  avgEffort: number;
  totalDistance: number;
  ridePoints: RideRecordPoint[];
  telemetrySource: "live-bike" | "simulator" | "estimated";
  effortScore: number;
  completedAt: number;
}

export interface AILogEntry {
  type: "observation" | "action" | "encouragement" | "correction";
  message: string;
  timestamp: number;
  confidence?: number;
}

export interface ReasonerState {
  thoughtProcess: string;
  action?: string;
  confidence?: number;
  emotion?: string;
  timestamp: number;
}

export interface SocialEvent {
  id: string;
  type: "high_five" | "recommendation" | "nudge";
  message: string;
  timestamp: number;
  from?: string;
}

export interface MultiGhostState {
  id: string;
  name: string;
  leadLagTime: number;
  distanceGap: number;
  active: boolean;
  power: number;
}

export interface DeviceStatus {
  type: "ble" | "simulator" | "keyboard" | "none";
  connected: boolean;
  hint: string | null;
}

export interface SuiSessionStatus {
  active: boolean;
  sessionId: string | null;
  pendingBatches: number;
  submittedBatches: number;
  error: string | null;
}

export interface RewardEngineState {
  mode: RewardMode;
  active: boolean;
  accumulatedReward: bigint;
  streamStatus: "idle" | "streaming" | "finalized";
  zkBatchSize: number;
  simulatedSpin: number;
}

export interface CoachingConfig {
  agentName: string;
  personality: "zen" | "drill-sergeant" | "data";
  workoutPlan: WorkoutPlan | null;
  instructorProfile: Record<string, unknown> | null;
  marketStats: { ticketsSold: number; revenue: number; capacity: number };
  aiActive: boolean;
  setResistance?: (level: number) => void;
}

export interface RideStartConfig {
  classId: string;
  classData: {
    metadata?: { duration?: number; name?: string; instructor?: string } | null;
    route?: {
      route?: {
        coordinates?: GeoCoord[];
        elevationProfile?: number[];
        storyBeats?: Array<{ progress: number; label: string; type: string }>;
      };
    } | null;
  } | null;
  deviceType: DeviceType;
  performanceTier: PerformanceTier;
  isPracticeMode: boolean;
  walletConnected: boolean;
  address?: string;
  rewardMode: RewardMode;
  coachingConfig: CoachingConfig;
  ghostBlobId?: string;
}

export interface RideEvents {
  "ride:started": { classId: string; duration: number };
  "ride:paused": Record<string, never>;
  "ride:resumed": Record<string, never>;
  "ride:stopped": { summary: RideSummary | null };
  "telemetry:ingest": Partial<TelemetrySnapshot>;
  "telemetry:committed": TelemetrySnapshot;
  "lifecycle:tick": { elapsed: number; progress: number };
  "lifecycle:complete": Record<string, never>;
  "interval:changed": { index: number; phase: IntervalPhase; interval: WorkoutInterval };
  "device:connected": DeviceStatus;
  "device:disconnected": Record<string, never>;
  "coaching:message": { text: string; source: string };
  "coaching:sound": { type: string };
  "rewards:started": Record<string, never>;
  "rewards:tick": { accumulated: bigint };
  "rewards:finalized": Record<string, never>;
  "sui:session-started": { sessionId: string };
  "sui:session-ended": { sessionId: string };
}
