"use client";

import { create } from "zustand";
import type { RewardMode } from "@/app/lib/rewards/types";
import type { WorkoutPlan } from "@/app/lib/workout-plan";
import type { RewardClaimStatus } from "@/app/components/features/ride/ride-completion";
import type { RideSyncStatus } from "@/app/lib/analytics/ride-history";
import type {
  DeviceStatus,
  SuiSessionStatus,
  RewardEngineState,
  GhostState,
  MultiGhostState,
  TelemetryHistory,
  TelemetryAverages,
} from "@/app/engines/types";

export interface RideState {
  // --- Ride Lifecycle ---
  isRiding: boolean;
  isStarting: boolean;
  isExiting: boolean;
  rideProgress: number;
  elapsedTime: number;

  // --- Connection ---
  bleConnected: boolean;
  useSimulator: boolean;
  connectionHint: string | null;
  deviceStatus: DeviceStatus;

  // --- UI ---
  viewMode: "immersive" | "focus";
  showNoBikeModal: boolean;
  showKeyboardHints: boolean;
  showDemoModal: boolean;
  showMilestone: { title: string; subtitle: string } | null;

  // --- Rewards ---
  rewardMode: RewardMode;
  rewardState: RewardEngineState;
  rewardClaimStatus: RewardClaimStatus | null;
  completedRideId: string | null;
  completionSyncStatus: RideSyncStatus;
  completionPrimaryAction: "view_history" | "ride_again";

  // --- Sui Session ---
  suiSessionStatus: SuiSessionStatus;

  // --- Ghost / Social ---
  ghostState: GhostState;
  multiGhostState: MultiGhostState[];

  // --- Telemetry Outputs (written by TelemetryEngine) ---
  telemetryHistory: TelemetryHistory;
  recentPowerHistory: number[];
  telemetryAverages: TelemetryAverages;
  currentGear: number;

  // --- Workout ---
  workoutPlan: WorkoutPlan | null;

  // --- Demo ---
  demoStats: {
    duration: number;
    avgHeartRate: number;
    maxHeartRate: number;
    effortScore: number;
    spinEarned: string;
    rewardsWereActive: boolean;
  };

  // --- Market (demo/guest) ---
  marketStats: {
    ticketsSold: number;
    revenue: number;
    capacity: number;
  };

  // --- Flow Background ---
  flowIntensity: number;

  // --- Actions ---
  setIsRiding: (v: boolean) => void;
  setIsStarting: (v: boolean) => void;
  setIsExiting: (v: boolean) => void;
  setRideProgress: (v: number) => void;
  setElapsedTime: (v: number | ((prev: number) => number)) => void;
  setBleConnected: (v: boolean) => void;
  setUseSimulator: (v: boolean) => void;
  setConnectionHint: (v: string | null) => void;
  setDeviceStatus: (v: DeviceStatus) => void;
  setViewMode: (v: "immersive" | "focus") => void;
  setShowNoBikeModal: (v: boolean) => void;
  setShowKeyboardHints: (v: boolean) => void;
  setShowDemoModal: (v: boolean) => void;
  setShowMilestone: (v: { title: string; subtitle: string } | null) => void;
  setRewardMode: (v: RewardMode) => void;
  setRewardState: (v: RewardEngineState) => void;
  setRewardClaimStatus: (v: RewardClaimStatus | null) => void;
  setSuiSessionStatus: (v: SuiSessionStatus) => void;
  setGhostState: (v: GhostState) => void;
  setMultiGhostState: (v: MultiGhostState[]) => void;
  setTelemetryHistory: (v: TelemetryHistory) => void;
  setRecentPowerHistory: (v: number[]) => void;
  setTelemetryAverages: (v: TelemetryAverages) => void;
  setCurrentGear: (v: number) => void;
  setCompletedRideId: (v: string | null) => void;
  setCompletionSyncStatus: (v: RideSyncStatus) => void;
  setCompletionPrimaryAction: (v: "view_history" | "ride_again") => void;
  setWorkoutPlan: (v: WorkoutPlan | null) => void;
  setDemoStats: (v: RideState["demoStats"]) => void;
  setMarketStats: (v: RideState["marketStats"]) => void;
  setFlowIntensity: (v: number) => void;
}

const DEFAULT_REWARD_STATE: RewardEngineState = {
  mode: "zk-batch",
  active: false,
  accumulatedReward: 0n,
  streamStatus: "idle",
  zkBatchSize: 0,
  simulatedSpin: 0,
};

const DEFAULT_SUI_STATUS: SuiSessionStatus = {
  active: false,
  sessionId: null,
  pendingBatches: 0,
  submittedBatches: 0,
  error: null,
};

const DEFAULT_GHOST_STATE: GhostState = {
  leadLagTime: 0,
  distanceGap: 0,
  ghostPoint: null,
};

const DEFAULT_DEVICE_STATUS: DeviceStatus = {
  type: "none",
  connected: false,
  hint: null,
};

export const useRideStore = create<RideState>((set) => ({
  isRiding: false,
  isStarting: false,
  isExiting: false,
  rideProgress: 0,
  elapsedTime: 0,

  bleConnected: false,
  useSimulator: false,
  connectionHint: null,
  deviceStatus: DEFAULT_DEVICE_STATUS,

  viewMode: "focus",
  showNoBikeModal: false,
  showKeyboardHints: false,
  showDemoModal: false,
  showMilestone: null,

  rewardMode: "zk-batch",
  rewardState: DEFAULT_REWARD_STATE,
  rewardClaimStatus: null,
  completedRideId: null,
  completionSyncStatus: "local_only",
  completionPrimaryAction: "view_history",

  suiSessionStatus: DEFAULT_SUI_STATUS,

  ghostState: DEFAULT_GHOST_STATE,
  multiGhostState: [],

  telemetryHistory: { power: [], cadence: [], heartRate: [] },
  recentPowerHistory: [],
  telemetryAverages: { avgHr: 0, avgPower: 0, avgEffort: 0 },
  currentGear: 10,

  workoutPlan: null,

  demoStats: {
    duration: 0,
    avgHeartRate: 0,
    maxHeartRate: 0,
    effortScore: 0,
    spinEarned: "0",
    rewardsWereActive: false,
  },

  marketStats: {
    ticketsSold: 0,
    revenue: 0,
    capacity: 50,
  },

  flowIntensity: 0,

  setIsRiding: (v) => set({ isRiding: v }),
  setIsStarting: (v) => set({ isStarting: v }),
  setIsExiting: (v) => set({ isExiting: v }),
  setRideProgress: (v) => set({ rideProgress: v }),
  setElapsedTime: (v) =>
    set((state) => ({
      elapsedTime: typeof v === "function" ? v(state.elapsedTime) : v,
    })),
  setBleConnected: (v) => set({ bleConnected: v }),
  setUseSimulator: (v) => set({ useSimulator: v }),
  setConnectionHint: (v) => set({ connectionHint: v }),
  setDeviceStatus: (v) => set({ deviceStatus: v }),
  setViewMode: (v) => set({ viewMode: v }),
  setShowNoBikeModal: (v) => set({ showNoBikeModal: v }),
  setShowKeyboardHints: (v) => set({ showKeyboardHints: v }),
  setShowDemoModal: (v) => set({ showDemoModal: v }),
  setShowMilestone: (v) => set({ showMilestone: v }),
  setRewardMode: (v) => set({ rewardMode: v }),
  setRewardState: (v) => set({ rewardState: v }),
  setRewardClaimStatus: (v) => set({ rewardClaimStatus: v }),
  setSuiSessionStatus: (v) => set({ suiSessionStatus: v }),
  setGhostState: (v) => set({ ghostState: v }),
  setMultiGhostState: (v) => set({ multiGhostState: v }),
  setTelemetryHistory: (v) => set({ telemetryHistory: v }),
  setRecentPowerHistory: (v) => set({ recentPowerHistory: v }),
  setTelemetryAverages: (v) => set({ telemetryAverages: v }),
  setCurrentGear: (v) => set({ currentGear: v }),
  setCompletedRideId: (v) => set({ completedRideId: v }),
  setCompletionSyncStatus: (v) => set({ completionSyncStatus: v }),
  setCompletionPrimaryAction: (v) => set({ completionPrimaryAction: v }),
  setWorkoutPlan: (v) => set({ workoutPlan: v }),
  setDemoStats: (v) => set({ demoStats: v }),
  setMarketStats: (v) => set({ marketStats: v }),
  setFlowIntensity: (v) => set({ flowIntensity: v }),
}));
