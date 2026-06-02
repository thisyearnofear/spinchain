"use client";

import { memo } from "react";
import { motion } from "framer-motion";
import { useRideStore } from "@/app/stores/ride-store";
import { SectionErrorBoundary } from "@/app/components/layout/error-boundary";
import { RideVisualization } from "@/app/components/features/ride/ride-visualization";
import { FlowBackground } from "@/app/components/features/ride/flow-background";
import { PerformanceGraph } from "@/app/components/features/ride/performance-graph";
import {
  getCurrentInterval,
  getIntervalProgress,
  type IntervalPhase,
} from "@/app/lib/workout-plan";
import type {
  PanelKey,
  PanelState,
  PanelPositions,
  PanelPosition,
  DesktopPanelKey,
} from "@/app/hooks/ui/use-panel-state";
import type { HapticType } from "@/app/hooks/use-haptic";
import type { StoryBeat } from "@/app/components/features/route/route-visualizer";

interface RideSceneProps {
  classId: string;
  classData: Record<string, unknown>;
  panelState: {
    state: PanelState;
    positions: PanelPositions;
    toggle: (key: PanelKey) => void;
    expandOne: (key: PanelKey) => void;
    setPanelPosition: (key: DesktopPanelKey, pos: PanelPosition) => void;
    snapPanelToEdge: (key: DesktopPanelKey, viewport: { width: number; height: number }) => void;
  };
  haptic: { trigger: (type?: HapticType) => boolean };
  avatarId?: string;
  equipmentId?: string;
}

export const RideScene = memo(function RideScene({
  classId: _classId,
  classData,
  panelState,
  haptic,
  avatarId,
  equipmentId,
}: RideSceneProps) {
  const isRiding = useRideStore((s) => s.isRiding);
  const viewMode = useRideStore((s) => s.viewMode);
  const flowIntensity = useRideStore((s) => s.flowIntensity);
  const workoutPlan = useRideStore((s) => s.workoutPlan);
  const elapsedTime = useRideStore((s) => s.elapsedTime);
  const telemetryHistory = useRideStore((s) => s.telemetryHistory);
  const recentPowerHistory = useRideStore((s) => s.recentPowerHistory);
  const multiGhostState = useRideStore((s) => s.multiGhostState);

  const currentIntervalIndex = workoutPlan
    ? getCurrentInterval(workoutPlan.intervals, elapsedTime)
    : 0;
  const currentInterval = workoutPlan
    ? workoutPlan.intervals[currentIntervalIndex] ?? null
    : null;
  const intervalProgress = workoutPlan
    ? getIntervalProgress(workoutPlan.intervals, elapsedTime)
    : 1;

  const routeData = (classData.route as Record<string, unknown>)?.route as Record<string, unknown> | undefined;
  const routeCoordinates = (routeData?.coordinates ?? []) as { lat: number; lng: number; ele?: number }[];
  const routeElevationProfile = (routeData?.elevationProfile ?? []) as number[];
  const storyBeats = (routeData?.storyBeats ?? []) as StoryBeat[];

  const vizClassData = {
    name: ((classData.metadata as Record<string, unknown>)?.name as string) ?? "SpinChain Ride",
    instructor: ((classData.metadata as Record<string, unknown>)?.instructor as string) ?? "Coach",
    route: { route: { storyBeats } },
    metadata: classData.metadata as { route: { name?: string }; rewards?: { threshold?: number } } | null,
  };

  const flowColor =
    currentInterval?.phase === "sprint"
      ? "bg-rose-500"
      : currentInterval?.phase === "recovery"
        ? "bg-sky-500"
        : "bg-yellow-500";

  const handleTogglePanel = (key: PanelKey) => panelState.toggle(key);
  const handleSnapPanel = (key: DesktopPanelKey) =>
    panelState.snapPanelToEdge(key, { width: window.innerWidth, height: window.innerHeight });

  return (
    <>
      <SectionErrorBoundary title="ride visualization">
        <RideVisualization
          viewMode={viewMode}
          deviceType="desktop"
          isRiding={isRiding}
          routeElevationProfile={routeElevationProfile}
          routeCoordinates={routeCoordinates}
          currentRouteCoordinate={null}
          classData={vizClassData}
          workoutPlan={workoutPlan}
          currentIntervalIndex={currentIntervalIndex}
          currentInterval={currentInterval as { phase: IntervalPhase } | null}
          intervalProgress={intervalProgress}
          routeTheme="neon"
          avatarId={avatarId}
          equipmentId={equipmentId}
          panelState={panelState.state}
          panelPositions={panelState.positions}
          onTogglePanel={handleTogglePanel}
          onSetPanelPosition={panelState.setPanelPosition}
          onSnapPanel={handleSnapPanel}
          onTrackWidgetInteraction={() => {}}
          onExpandOne={panelState.expandOne}
          onHaptic={haptic.trigger}
          isPracticeMode={false}
          recentPowerHistory={recentPowerHistory}
        />
      </SectionErrorBoundary>

      {isRiding && viewMode === "immersive" && (
        <div className="fixed top-32 right-6 z-40 flex flex-col gap-4">
          <PerformanceGraph data={telemetryHistory.power} color="text-yellow-400" label="Power" max={400} />
          <PerformanceGraph data={telemetryHistory.cadence} color="text-blue-400" label="Cadence" max={140} />
        </div>
      )}

      {isRiding && viewMode === "immersive" && multiGhostState.length > 0 && (
        <div className="fixed top-32 left-6 z-40 flex flex-col gap-3">
          {multiGhostState.map((rider) => (
            <motion.div
              key={rider.id}
              initial={{ opacity: 0, x: -20 }}
              animate={{ opacity: 1, x: 0 }}
              className="flex items-center gap-3 bg-black/40 backdrop-blur-xl border border-white/10 rounded-full pl-1.5 pr-4 py-1.5"
            >
              <div className="relative">
                <div className="w-8 h-8 rounded-full bg-indigo-500/20 border border-indigo-500/30 flex items-center justify-center text-[10px] font-black text-indigo-300">
                  {rider.name.substring(0, 2).toUpperCase()}
                </div>
                {rider.active && (
                  <span className="absolute -bottom-0.5 -right-0.5 w-2.5 h-2.5 bg-emerald-500 rounded-full border-2 border-black animate-pulse" />
                )}
              </div>
              <div className="flex flex-col">
                <span className="text-[10px] font-black text-white/80 leading-none">{rider.name}</span>
                <span className="text-[8px] font-bold text-white/30 uppercase tracking-widest mt-0.5">
                  {rider.power}W | {rider.leadLagTime > 0 ? "+" : ""}
                  {rider.leadLagTime.toFixed(1)}s
                </span>
              </div>
            </motion.div>
          ))}
        </div>
      )}

      <FlowBackground
        intensity={flowIntensity}
        color={flowColor}
        isRiding={isRiding && viewMode === "immersive"}
      />
    </>
  );
});
