"use client";

import { useEffect } from "react";
import { RideTopBar } from "./ride-top-bar";
import { RideHUD } from "./ride-hud";
import { RideBottomPanel } from "./ride-bottom-panel";
import { RideFocusControl } from "./ride-focus-control";
import { useRideFocusAdapter, useRideFocusVisibility } from "@/app/hooks/ui/use-ride-focus-adapter";
import { useRideFocusKeyboard } from "@/app/hooks/ui/use-ride-focus-mode";
import { useRideStore } from "@/app/stores/ride-store";
import { useCoachingStore } from "@/app/stores/coaching-store";
import {
  getCurrentInterval,
  getIntervalProgress,
  getIntervalRemaining,
  type IntervalPhase,
  type WorkoutPlan,
} from "@/app/lib/workout-plan";
import type { PanelKey, PanelState } from "@/app/hooks/ui/use-panel-state";
import type { RewardMode } from "@/app/hooks/rewards/use-rewards";
import type { HapticType } from "@/app/hooks/use-haptic";
import type { TelemetryData } from "./ride-hud";

interface RideHUDOverlayProps {
  classData: { name: string; instructor: string };
  isPracticeMode: boolean;
  isTrainingMode: boolean;
  isGuestMode: boolean;
  routeIsGenerated?: boolean;
  deviceType: "mobile" | "tablet" | "desktop";
  orientation: "portrait" | "landscape";
  walletConnected: boolean;
  simulatedReward: { isSimulating: boolean; formattedReward: string };
  rewardsClearNodeConnected?: boolean;
  isSpeaking: boolean;
  widgetsVisible: boolean;
  aiActive: boolean;
  reasonerState: string;
  panelState: PanelState;
  onTogglePanel: (key: PanelKey) => void;
  isAllCollapsed: boolean;
  onCollapseToggle: () => void;
  onResetPrefs: () => void;
  trackWidgetInteraction: (action: "toggle" | "minimize" | "restore" | "drag", panel: PanelKey) => void;
  cycleRideWidgetsMode: () => void;
  onExitRide: () => void;
  onStartRide: () => void;
  onPauseRide: () => void;
  onBleMetrics: (m: Partial<TelemetryData>) => void;
  onSimulatorMetrics: (m: {
    heartRate: number;
    power: number;
    cadence: number;
    speed: number;
    effort: number;
    distance?: number;
    timestamp?: number;
  }) => void;
  onHaptic: (type?: HapticType) => boolean;
  formatTime: (s: number) => string;
}

export function RideHUDOverlay(props: RideHUDOverlayProps) {
  const isRiding = useRideStore((s) => s.isRiding);
  const isExiting = useRideStore((s) => s.isExiting);
  const rideProgress = useRideStore((s) => s.rideProgress);
  const elapsedTime = useRideStore((s) => s.elapsedTime);
  const bleConnected = useRideStore((s) => s.bleConnected);
  const useSimulator = useRideStore((s) => s.useSimulator);
  const connectionHint = useRideStore((s) => s.connectionHint);
  const rewardMode = useRideStore((s) => s.rewardMode);
  const rewardState = useRideStore((s) => s.rewardState);
  const workoutPlan = useRideStore((s) => s.workoutPlan);
  const ghostState = useRideStore((s) => s.ghostState);
  const multiGhostState = useRideStore((s) => s.multiGhostState);

  const aiLogs = useCoachingStore((s) => s.logs);
  const agentName = useCoachingStore((s) => s.agentName);
  const lastDecision = useCoachingStore((s) => s.lastDecision);
  const thoughtLog = useCoachingStore((s) => s.thoughtLog);

  const currentIntervalIndex = workoutPlan
    ? getCurrentInterval(workoutPlan.intervals, elapsedTime)
    : 0;
  const currentInterval = workoutPlan
    ? workoutPlan.intervals[currentIntervalIndex] ?? null
    : null;
  const intervalProgress = workoutPlan
    ? getIntervalProgress(workoutPlan.intervals, elapsedTime)
    : 0;
  const intervalRemaining = workoutPlan
    ? getIntervalRemaining(workoutPlan.intervals, elapsedTime)
    : 0;

  const rewardsFormattedReward = rewardState.active
    ? `${(Number(rewardState.accumulatedReward) / 1e18).toFixed(2)} SPIN`
    : "0.00";
  const rewardsIsActive = rewardState.active;

  const focusAdapter = useRideFocusAdapter(props.deviceType);
  const visibility = useRideFocusVisibility();
  const keyboardHandler = useRideFocusKeyboard();

  useEffect(() => {
    if (!isRiding) return;
    window.addEventListener("keydown", keyboardHandler);
    return () => window.removeEventListener("keydown", keyboardHandler);
  }, [isRiding, keyboardHandler]);

  return (
    <div className="absolute inset-0 pointer-events-none z-30">
      {visibility.showTopBar && (
        <RideTopBar
          className={props.classData.name}
          instructor={props.classData.instructor}
          isPracticeMode={props.isPracticeMode}
          routeIsGenerated={props.routeIsGenerated}
          isRiding={isRiding}
          isExiting={isExiting}
          rideProgress={rideProgress}
          isTrainingMode={props.isTrainingMode}
          isGuestMode={props.isGuestMode}
          useSimulator={useSimulator}
          bleConnected={bleConnected}
          walletConnected={props.walletConnected}
          rewardMode={rewardMode}
          rewardsFormattedReward={rewardsFormattedReward}
          rewardsIsActive={rewardsIsActive}
          rewardsClearNodeConnected={props.rewardsClearNodeConnected}
          viewMode={focusAdapter.viewMode}
          hudMode={focusAdapter.hudMode}
          simulatedReward={props.simulatedReward}
          onSetUseSimulator={(v) => useRideStore.setState({ useSimulator: v })}
          onSetRewardMode={(m) => useRideStore.setState({ rewardMode: m })}
          onExitRide={props.onExitRide}
          onResetPrefs={props.onResetPrefs}
          onCollapseToggle={props.onCollapseToggle}
          isAllCollapsed={props.isAllCollapsed}
          showClassInfo={visibility.showClassInfo}
        />
      )}

        {visibility.showCenterMetrics && (!isRiding || props.deviceType !== "mobile" || props.widgetsVisible) && (
          <RideHUD
            deviceType={props.deviceType}
            orientation={props.orientation}
            hudMode={focusAdapter.hudMode}
            isRiding={isRiding}
            rideProgress={rideProgress}
            rewardsActive={rewardsIsActive}
            rewardsStreamState={null}
            rewardsMode={rewardMode}
            intervalPhase={currentInterval?.phase ?? null}
            aiLog={aiLogs[0]}
            ghostState={visibility.showGhostPacer ? ghostState : undefined}
            multiGhostState={visibility.showGhostPacer ? multiGhostState : []}
            targetRpm={currentInterval?.targetRpm}
            showBottomPanel={visibility.showBottomPanel}
          />
        )}

      {isRiding && (
        <RideFocusControl
          position="bottom-right"
          size="md"
          onHaptic={props.onHaptic}
        />
      )}

      {visibility.showBottomPanel && (
        <RideBottomPanel
          isRiding={isRiding}
          isStarting={false}
          rideProgress={rideProgress}
          elapsedTime={elapsedTime}
          hudMode={focusAdapter.hudMode}
          deviceType={props.deviceType}
          widgetsMode={focusAdapter.widgetsMode}
          useSimulator={useSimulator}
          isPracticeMode={props.isPracticeMode}
          isTrainingMode={props.isTrainingMode}
          bleConnected={bleConnected}
          walletConnected={props.walletConnected}
          connectionHint={connectionHint}
          telemetryEffort={0}
          telemetryCadence={0}
          workoutPlan={workoutPlan}
          currentInterval={currentInterval}
          currentIntervalIndex={currentIntervalIndex}
          intervalRemaining={intervalRemaining}
          aiActive={props.aiActive}
          agentName={agentName}
          reasonerState={props.reasonerState}
          lastDecision={lastDecision}
          thoughtLog={thoughtLog}
          isSpeaking={props.isSpeaking}
          panelState={props.panelState}
          onTogglePanel={props.onTogglePanel}
          onStartRide={props.onStartRide}
          onPauseRide={props.onPauseRide}
          onSetWorkoutPlan={(p: WorkoutPlan | null) => useRideStore.setState({ workoutPlan: p })}
          onSetUseSimulator={(v) => useRideStore.setState({ useSimulator: v })}
          onBleMetrics={props.onBleMetrics}
          onSimulatorMetrics={props.onSimulatorMetrics}
          onHaptic={props.onHaptic}
          formatTime={props.formatTime}
          showIntervalBanner={visibility.showIntervalBanner}
          showAiCoach={visibility.showAiCoach}
        />
      )}
    </div>
  );
}
