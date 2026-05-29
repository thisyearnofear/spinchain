"use client";

import { useRef, memo } from "react";

/**
 * RideControls — HUD overlay, modals, loading/not-found states.
 * Subscribes to ride store for lifecycle state, connection, UI modals.
 * Renders RideHUDOverlay and RideModals with data from store + props.
 */

import { useRideStore } from "@/app/stores/ride-store";
import { RideLoading, RideNotFound } from "@/app/components/features/ride/ride-loading";
import { RideGestureZone } from "@/app/components/features/ride/ride-gesture-zone";
import { RideHUDOverlay } from "@/app/components/features/ride/ride-hud-overlay";
import { RideModals } from "@/app/components/features/ride/ride-modals";
import { NetworkStatusBanner } from "@/app/components/features/common/yellow-status-indicator";
import { SuiStatusBadge } from "@/app/components/features/ride/sui-status-badge";
import type { RewardMode, RewardStreamState } from "@/app/hooks/rewards/use-rewards";
import type { RewardClaimStatus } from "@/app/components/features/ride/ride-completion";
import type { RideSyncStatus } from "@/app/lib/analytics/ride-history";
import type { GhostState } from "@/app/lib/analytics/ghost-service";
import type { MultiGhostState } from "@/app/hooks/ride/use-multi-ghost";
import type { WorkoutPlan, IntervalPhase } from "@/app/lib/workout-plan";
import type { PanelKey, PanelState } from "@/app/hooks/ui/use-panel-state";
import type { HapticType } from "@/app/hooks/use-haptic";
import type { AgentDecision } from "@/app/lib/ai-types";
import type { AppRouterInstance } from "next/dist/shared/lib/app-router-context.shared-runtime";
import type { TelemetryData } from "@/app/components/features/ride/ride-hud";
import type { RideRecordPoint } from "@/app/lib/analytics/ride-recorder";

interface RideControlsProps {
  // Core
  classId: string;
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  classData?: any;
  isPracticeMode: boolean;
  practiceConfig?: { name?: string; instructor?: string; aiEnabled?: boolean } | null;
  rewardMode: RewardMode;
  deviceType?: "mobile" | "tablet" | "desktop";
  orientation?: "portrait" | "landscape";
  viewportHeight?: number;
  performanceTier?: "high" | "medium" | "low";
  isLoading?: boolean;
  isNotFound?: boolean;
  router?: AppRouterInstance;

  // Panel
  panelState?: {
    state: PanelState;
    toggle: (key: PanelKey) => void;
    expandOne: (key: PanelKey) => void;
    expandAll: () => void;
    collapseAll: () => void;
    isAllCollapsed: boolean;
    setMobileRideWidgetsMode: (mode: "expanded" | "collapsed" | "minimized") => void;
    resetLayout: () => void;
  };

  // Wallet
  walletConnected?: boolean;
  address?: string;

  // Haptic
  haptic?: { trigger: (type?: HapticType) => boolean };

  // Rewards
  rewards?: {
    formattedReward: string;
    isActive: boolean;
    clearNodeConnected?: boolean;
    streamState?: RewardStreamState;
    mode: RewardMode;
    accumulatedReward: bigint;
    streamingRate?: bigint;
  };
  simulatedRewards?: { isSimulating: boolean; formattedReward: string };

  // Telemetry
  telemetryHistory?: { power: number[]; cadence: number[]; heartRate: number[] };
  ghostState?: GhostState;
  multiGhostState?: MultiGhostState[];

  // AI
  currentInterval?: {
    phase: IntervalPhase;
    durationSeconds: number;
    coachCue?: string;
    targetRpm?: [number, number];
  } | null;
  aiLogs?: Array<{ timestamp: number; message: string; type: "info" | "action" | "alert" }>;
  aiActive?: boolean;
  agentName?: string;
  reasonerState?: string;
  lastDecision?: AgentDecision | null;
  thoughtLog?: string[];
  isSpeaking?: boolean;

  // Workout
  workoutPlan?: WorkoutPlan | null;
  currentIntervalIndex?: number;
  intervalProgress?: number;
  intervalRemaining?: number;

  // Tutorial
  showTutorial?: boolean;
  tutorialStep?: number;

  // Reward claim
  rewardClaimStatus?: RewardClaimStatus;
  telemetryAverages?: { avgHr: number; avgPower: number; avgEffort: number };
  telemetrySamples?: { current: { hr: number; power: number; effort: number }[] };
  ridePointsRef?: { current: RideRecordPoint[] };
  useChainlinkRewards?: boolean;
  chainlinkSuccess?: boolean;
  zkSuccess?: boolean;
  privacyScore?: number;
  privacyLevel?: string;
  isTrainingMode?: boolean;
  isGuestMode?: boolean;

  // Sui session status for HUD indicator
  suiSessionStatus?: {
    isConnected: boolean;
    isSessionActive: boolean;
    pendingTelemetryCount: number;
    totalTelemetrySubmitted: number;
    isSubmitting: boolean;
  };

  // Callbacks
  onStartRide?: () => void;
  onPauseRide?: () => void;
  onTogglePauseResume?: () => void;
  onExitRide?: () => void;
  onClaimRewards?: () => void;
  onBleMetrics?: (m: Partial<TelemetryData>) => void;
  onSimulatorMetrics?: (m: {
    heartRate: number;
    power: number;
    cadence: number;
    speed: number;
    effort: number;
    distance?: number;
    timestamp?: number;
  }) => void;
  onNextTutorial?: () => void;
  onDismissTutorial?: () => void;
  onSetWorkoutPlan?: (p: WorkoutPlan | null) => void;
  telemetryRawRef?: { current: { effort: number; cadence: number } };
  classDataRef?: { current: unknown };
  isRidingRef?: { current: boolean };
}

function formatTime(seconds: number) {
  const mins = Math.floor(seconds / 60);
  const secs = seconds % 60;
  return `${mins.toString().padStart(2, "0")}:${secs.toString().padStart(2, "0")}`;
}

export const RideControls = memo(function RideControls(props: RideControlsProps) {
  // Diagnostic: track render count to identify infinite loop source
  const renderCount = useRef(0);
  renderCount.current++;
  if (renderCount.current > 20) {
    console.error(`[RideControls] Render loop detected! Count: ${renderCount.current}`);
  }
  // Subscribe to ride store
  const isRiding = useRideStore((s) => s.isRiding);
  const isExiting = useRideStore((s) => s.isExiting);
  const rideProgress = useRideStore((s) => s.rideProgress);
  const elapsedTime = useRideStore((s) => s.elapsedTime);
  const bleConnected = useRideStore((s) => s.bleConnected);
  const useSimulator = useRideStore((s) => s.useSimulator);
  const connectionHint = useRideStore((s) => s.connectionHint);
  const viewMode = useRideStore((s) => s.viewMode);
  const showNoBikeModal = useRideStore((s) => s.showNoBikeModal);
  const showKeyboardHints = useRideStore((s) => s.showKeyboardHints);
  const showDemoModal = useRideStore((s) => s.showDemoModal);
  const showMilestone = useRideStore((s) => s.showMilestone);
  const rewardMode = useRideStore((s) => s.rewardMode);
  const completedRideId = useRideStore((s) => s.completedRideId);
  const completionSyncStatus = useRideStore((s) => s.completionSyncStatus);
  const completionPrimaryAction = useRideStore((s) => s.completionPrimaryAction);
  const workoutPlan = useRideStore((s) => s.workoutPlan);
  const demoStats = useRideStore((s) => s.demoStats);
  const deviceTypeFromStore = useRideStore((s) => "desktop" as const);

  const deviceType = props.deviceType || deviceTypeFromStore;

  // Loading state
  if (props.isLoading) {
    return (
      <RideLoading
        classId={props.classId}
        isPracticeMode={props.isPracticeMode}
        practiceClassName={props.practiceConfig?.name}
        rewardModeLabel={
          props.rewardMode === "yellow-stream"
            ? "Yellow Stream"
            : props.rewardMode === "zk-batch"
              ? "ZK Batch"
              : "Sui Native"
        }
        loadStartedAt={Date.now()}
        onPracticeMode={() => props.router?.push("/rider?mode=practice")}
        onBack={() => props.router?.push("/rider")}
      />
    );
  }

  // Not found state
  if (props.isNotFound) {
    return <RideNotFound onExit={props.onExitRide || (() => {})} />;
  }

  // Full ride UI
  const widgetsVisible = !isRiding || true; // TODO: from panel state
  const isGuestMode = props.isGuestMode || false;
  const isTrainingMode = props.isTrainingMode || false;

  return (
    <>
      {/* Status indicators — bottom-right corner, non-blocking */}
      <div className="fixed bottom-3 right-3 z-[60] flex items-end gap-2">
        <SuiStatusBadge
          isConnected={props.suiSessionStatus?.isConnected ?? false}
          isSessionActive={props.suiSessionStatus?.isSessionActive ?? false}
          pendingCount={props.suiSessionStatus?.pendingTelemetryCount ?? 0}
          totalSubmitted={props.suiSessionStatus?.totalTelemetrySubmitted ?? 0}
          isSubmitting={props.suiSessionStatus?.isSubmitting ?? false}
        />
        <NetworkStatusBanner />
      </div>

      <RideGestureZone
        enabled={deviceType === "mobile" && isRiding}
        onHaptic={props.haptic?.trigger}
      >
        {props.rewards && props.panelState && (
          <RideHUDOverlay
            classData={props.classData || { name: "", instructor: "" }}
            isPracticeMode={props.isPracticeMode}
            routeIsGenerated={props.classData?.routeIsGenerated}
            isRiding={isRiding}
            isExiting={isExiting}
            rideProgress={rideProgress}
            isTrainingMode={isTrainingMode}
            isGuestMode={isGuestMode}
            useSimulator={useSimulator}
            bleConnected={bleConnected}
            walletConnected={props.walletConnected || false}
            rewardMode={rewardMode}
            rewardsFormattedReward={props.rewards.formattedReward}
            rewardsIsActive={props.rewards.isActive}
            rewardsClearNodeConnected={props.rewards.clearNodeConnected}
            deviceType={deviceType}
            simulatedReward={props.simulatedRewards || { isSimulating: false, formattedReward: "0.0" }}
            telemetryHistory={props.telemetryHistory || { power: [], cadence: [], heartRate: [] }}
            ghostState={props.ghostState || { leadLagTime: 0, distanceGap: 0, ghostPoint: null }}
            currentInterval={props.currentInterval || null}
            aiLogs={props.aiLogs || []}
            aiActive={props.aiActive || false}
            agentName={props.agentName || "Coach"}
            reasonerState={props.reasonerState || "idle"}
            lastDecision={props.lastDecision || null}
            thoughtLog={props.thoughtLog || []}
            isSpeaking={props.isSpeaking || false}
            widgetsVisible={widgetsVisible}
            panelState={props.panelState.state}
            elapsedTime={elapsedTime}
            connectionHint={connectionHint}
            telemetryEffort={props.telemetryRawRef?.current.effort || 0}
            telemetryCadence={props.telemetryRawRef?.current.cadence || 0}
            workoutPlan={workoutPlan}
            currentIntervalIndex={props.currentIntervalIndex || 0}
            intervalProgress={props.intervalProgress || 0}
            intervalRemaining={props.intervalRemaining || 0}
            rewardsStreamState={props.rewards.streamState ?? null}
            rewardsMode={props.rewards.mode}
            orientation={props.orientation || "landscape"}
            onSetUseSimulator={(v) => useRideStore.setState({ useSimulator: v })}
            onSetRewardMode={(m) => useRideStore.setState({ rewardMode: m })}
            onExitRide={props.onExitRide || (() => {})}
            onResetPrefs={() => {}}
            onCollapseToggle={() => {}}
            isAllCollapsed={props.panelState.isAllCollapsed}
            onTogglePanel={props.panelState.toggle}
            onStartRide={props.onStartRide || (() => {})}
            onPauseRide={props.onPauseRide || (() => {})}
            onSetWorkoutPlan={props.onSetWorkoutPlan || (() => {})}
            onSetUseSimulator2={(v) => useRideStore.setState({ useSimulator: v })}
            onBleMetrics={props.onBleMetrics || (() => {})}
            onSimulatorMetrics={props.onSimulatorMetrics || (() => {})}
            onHaptic={props.haptic?.trigger || (() => false)}
            formatTime={formatTime}
            trackWidgetInteraction={() => {}}
            cycleRideWidgetsMode={() => {}}
            multiGhostState={props.multiGhostState || []}
            socialRiders={props.multiGhostState || []}
          />
        )}

        <RideModals
          rideProgress={rideProgress}
          isPracticeMode={props.isPracticeMode}
          isTrainingMode={isTrainingMode}
          isRiding={isRiding}
          elapsedTime={elapsedTime}
          telemetryAverages={props.telemetryAverages || { avgHr: 0, avgPower: 0, avgEffort: 0 }}
          bleConnected={bleConnected}
          useSimulator={useSimulator}
          classId={props.classId}
          classData={props.classData || null}
          practiceConfig={props.practiceConfig || null}
          rewardsFormattedReward={props.rewards?.formattedReward || "0.00"}
          handleClaimRewards={props.onClaimRewards || (() => {})}
          rewardClaimStatus={props.rewardClaimStatus}
          completionSyncStatus={completionSyncStatus}
          completionPrimaryAction={completionPrimaryAction}
          showMilestone={showMilestone}
          showNoBikeModal={showNoBikeModal}
          showKeyboardHints={showKeyboardHints}
          showDemoModal={showDemoModal}
          demoStats={demoStats}
          showTutorial={props.showTutorial || false}
          tutorialStep={props.tutorialStep || 0}
          agentName={props.agentName || "Coach"}
          aiPersonality={props.classData?.metadata?.ai?.personality || "data"}
          _rewardMode={rewardMode}
          _walletConnected={props.walletConnected || false}
          ridePointsRef={props.ridePointsRef || { current: [] }}
          router={props.router as AppRouterInstance || { push: () => {}, back: () => {}, forward: () => {}, refresh: () => {}, replace: () => {}, prefetch: () => {} } as AppRouterInstance}
          onExitRide={props.onExitRide || (() => {})}
          onEnableSimulatorFromModal={() => {
            useRideStore.setState({
              useSimulator: true,
              showNoBikeModal: false,
              showKeyboardHints: true,
              connectionHint: null,
            });
            // Auto-start ride after enabling simulator
            setTimeout(() => {
              props.onStartRide?.();
            }, 100);
          }}
          onDismissNoBike={() => useRideStore.setState({ showNoBikeModal: false })}
          onDismissKeyboardHints={() => useRideStore.setState({ showKeyboardHints: false })}
          onDemoModalClose={() => {
            useRideStore.setState({ showDemoModal: false });
            props.router?.push("/rider");
          }}
          onNextTutorial={props.onNextTutorial || (() => {})}
          onDismissTutorial={props.onDismissTutorial || (() => {})}
          onSimulatorMetrics={props.onSimulatorMetrics || (() => {})}
        />
      </RideGestureZone>
    </>
  );
}, (prev, next) => {
  // Custom comparator: only re-render when data props change, not callbacks.
  // This prevents the orchestrator's re-renders from cascading through
  // RideHUDOverlay's internal hooks (which subscribe to Zustand stores).
  return (
    prev.classId === next.classId &&
    prev.isPracticeMode === next.isPracticeMode &&
    prev.rewardMode === next.rewardMode &&
    prev.isLoading === next.isLoading &&
    prev.isNotFound === next.isNotFound &&
    prev.deviceType === next.deviceType &&
    prev.orientation === next.orientation &&
    prev.walletConnected === next.walletConnected &&
    prev.isTrainingMode === next.isTrainingMode &&
    prev.isGuestMode === next.isGuestMode &&
    prev.showTutorial === next.showTutorial &&
    prev.tutorialStep === next.tutorialStep &&
    prev.suiSessionStatus === next.suiSessionStatus &&
    prev.classData === next.classData &&
    prev.practiceConfig === next.practiceConfig &&
    prev.rewards === next.rewards &&
    prev.simulatedRewards === next.simulatedRewards &&
    prev.telemetryHistory === next.telemetryHistory &&
    prev.ghostState === next.ghostState &&
    prev.multiGhostState === next.multiGhostState &&
    prev.currentInterval === next.currentInterval &&
    prev.aiLogs === next.aiLogs &&
    prev.workoutPlan === next.workoutPlan &&
    prev.rewardClaimStatus === next.rewardClaimStatus &&
    prev.telemetryAverages === next.telemetryAverages
    // Intentionally NOT comparing callbacks (onStartRide, onExitRide, etc.)
    // They read from refs/store, so stale references are safe.
  );
});
