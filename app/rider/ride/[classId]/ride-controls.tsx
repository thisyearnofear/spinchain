"use client";

import { memo } from "react";
import { useRideStore } from "@/app/stores/ride-store";
import { RideLoading, RideNotFound } from "@/app/components/features/ride/ride-loading";
import { RideGestureZone } from "@/app/components/features/ride/ride-gesture-zone";
import { RideHUDOverlay } from "@/app/components/features/ride/ride-hud-overlay";
import { RideModals } from "@/app/components/features/ride/ride-modals";
import { NetworkStatusBanner } from "@/app/components/features/common/yellow-status-indicator";
import { SuiStatusBadge } from "@/app/components/features/ride/sui-status-badge";
import type { PanelKey, PanelState } from "@/app/hooks/ui/use-panel-state";
import type { HapticType } from "@/app/hooks/use-haptic";
import type { AppRouterInstance } from "next/dist/shared/lib/app-router-context.shared-runtime";
import type { TelemetryData } from "@/app/components/features/ride/ride-hud";

interface RideControlsProps {
  classId: string;
  classData: Record<string, unknown> | null;
  isPracticeMode: boolean;
  practiceConfig?: { name?: string; instructor?: string; aiEnabled?: boolean } | null;
  deviceType?: "mobile" | "tablet" | "desktop";
  orientation?: "portrait" | "landscape";
  viewportHeight?: number;
  performanceTier?: "high" | "medium" | "low";
  isLoading?: boolean;
  isNotFound?: boolean;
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
  walletConnected?: boolean;
  address?: string;
  haptic?: { trigger: (type?: HapticType) => boolean };
  showTutorial?: boolean;
  tutorialStep?: number;
  router?: AppRouterInstance;
  onStartRide?: () => void;
  onExitRide?: () => void;
  onTogglePauseResume?: () => void;
  onBleMetrics?: (m: Partial<TelemetryData>) => void;
  onSimulatorMetrics?: (m: Partial<TelemetryData>) => void;
  onNextTutorial?: () => void;
  onDismissTutorial?: () => void;
}

function formatTime(seconds: number) {
  const mins = Math.floor(seconds / 60);
  const secs = seconds % 60;
  return `${mins.toString().padStart(2, "0")}:${secs.toString().padStart(2, "0")}`;
}

export const RideControls = memo(function RideControls(props: RideControlsProps) {
  const isRiding = useRideStore((s) => s.isRiding);
  const rewardMode = useRideStore((s) => s.rewardMode);
  const rewardState = useRideStore((s) => s.rewardState);

  const deviceType = props.deviceType || "desktop";

  if (props.isLoading) {
    return (
      <RideLoading
        classId={props.classId}
        isPracticeMode={props.isPracticeMode}
        practiceClassName={props.practiceConfig?.name}
        rewardModeLabel={
          rewardMode === "yellow-stream"
            ? "Yellow Stream"
            : rewardMode === "zk-batch"
              ? "ZK Batch"
              : "Sui Native"
        }
        loadStartedAt={Date.now()}
        onPracticeMode={() => props.router?.push("/rider?mode=practice")}
        onBack={() => props.router?.push("/rider")}
      />
    );
  }

  if (props.isNotFound) {
    return <RideNotFound onExit={props.onExitRide || (() => {})} />;
  }

  const classData = (props.classData || { name: "", instructor: "" }) as { name: string; instructor: string; [k: string]: unknown };
  const rewardModeLabel = rewardMode === "yellow-stream" ? "Yellow Stream" : rewardMode === "zk-batch" ? "ZK Batch" : "Sui Native";

  return (
    <>
      <div className="fixed bottom-3 right-3 z-[60] flex items-end gap-2">
        <SuiStatusBadge />
        <NetworkStatusBanner />
      </div>

      <RideGestureZone
        enabled={deviceType === "mobile" && isRiding}
        onHaptic={props.haptic?.trigger}
      >
        {props.panelState && (
          <RideHUDOverlay
            classData={classData}
            isPracticeMode={props.isPracticeMode}
            isTrainingMode={false}
            isGuestMode={false}
            routeIsGenerated={false}
            deviceType={deviceType}
            orientation={props.orientation || "landscape"}
            walletConnected={props.walletConnected || false}
            simulatedReward={{ isSimulating: false, formattedReward: "0.0" }}
            rewardsClearNodeConnected={false}
            isSpeaking={false}
            widgetsVisible={true}
            aiActive={true}
            reasonerState="idle"
            panelState={props.panelState.state}
            onTogglePanel={props.panelState.toggle}
            isAllCollapsed={props.panelState.isAllCollapsed}
            onCollapseToggle={() => {}}
            onResetPrefs={() => {}}
            trackWidgetInteraction={() => {}}
            cycleRideWidgetsMode={() => {}}
            onExitRide={props.onExitRide || (() => {})}
            onStartRide={props.onStartRide || (() => {})}
            onPauseRide={props.onTogglePauseResume || (() => {})}
            onBleMetrics={props.onBleMetrics || (() => {})}
            onSimulatorMetrics={props.onSimulatorMetrics || (() => {})}
            onHaptic={props.haptic?.trigger || (() => false)}
            formatTime={formatTime}
          />
        )}

        <RideModals
          isPracticeMode={props.isPracticeMode}
          isTrainingMode={false}
          classId={props.classId}
          classData={classData}
          practiceConfig={props.practiceConfig || null}
          rewardsFormattedReward={rewardState.active ? `${(Number(rewardState.accumulatedReward) / 1e18).toFixed(2)} SPIN` : "0.00"}
          handleClaimRewards={() => {}}
          ridePointsRef={{ current: [] }}
          router={props.router as AppRouterInstance || { push: () => {}, back: () => {}, forward: () => {}, refresh: () => {}, replace: () => {}, prefetch: () => {} } as AppRouterInstance}
          onExitRide={props.onExitRide || (() => {})}
          onSimulatorMetrics={props.onSimulatorMetrics || (() => {})}
          showTutorial={props.showTutorial || false}
          tutorialStep={props.tutorialStep || 0}
          onNextTutorial={props.onNextTutorial || (() => {})}
          onDismissTutorial={props.onDismissTutorial || (() => {})}
        />
      </RideGestureZone>
    </>
  );
});
