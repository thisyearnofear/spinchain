"use client";

import { memo, useEffect, useState, useCallback, useRef, Component, type ReactNode } from "react";
import dynamic from "next/dynamic";
import FocusRouteVisualizer from "@/app/components/features/route/focus-route-visualizer";
import type { WorkoutPlan, IntervalPhase } from "@/app/lib/workout-plan";
import { Z_LAYERS } from "@/app/lib/ui/z-layers";
import type { VisualizerTheme } from "@/app/components/features/route/route-visualizer";
import type {
  PanelKey,
  DesktopPanelKey,
  PanelPosition,
  PanelPositions,
  PanelState,
} from "@/app/hooks/ui/use-panel-state";
import type { HapticType } from "@/app/hooks/use-haptic";
import type { StoryBeat } from "@/app/components/features/route/route-visualizer";
import { useCoreMetrics } from "@/app/hooks/ride/use-telemetry-store";
import { useRideStore } from "@/app/stores/ride-store";

const RouteVisualizerRaw = dynamic(
  () => import("@/app/components/features/route/route-visualizer"),
  { ssr: false },
);

// Memoize to prevent WebGL context thrashing from parent re-renders
const RouteVisualizer = memo(RouteVisualizerRaw);

// ============================================================================
// Session-level WebGL Degradation Tracking
// ============================================================================
//
// The FIRST WebGL failure in any session permanently marks the session as
// degraded. This prevents the React #185 "Maximum update depth exceeded"
// loop: once 3D fails, we never attempt to mount the Canvas again.
//
const WEBGL_DEGRADE_KEY = "spinchain:webgl:degraded";

function markWebGLDegraded(): void {
  try {
    sessionStorage.setItem(WEBGL_DEGRADE_KEY, "true");
  } catch {
    // storage unavailable — proceed normally
  }
}

function isWebGLDegraded(): boolean {
  if (typeof window === "undefined") return false;
  try {
    return sessionStorage.getItem(WEBGL_DEGRADE_KEY) === "true";
  } catch {
    return false;
  }
}

/**
 * Probe WebGL availability with a throwaway canvas.
 * Returns false if context creation fails — avoids mounting R3F Canvas
 * on devices where WebGL will immediately fail and cause React #185.
 */
function probeWebGLAvailable(): boolean {
  if (typeof window === "undefined") return false;
  try {
    const c = document.createElement("canvas");
    const gl = c.getContext("webgl2") || c.getContext("webgl");
    if (!gl) return false;
    // Force context loss on the probe canvas to free GPU resources
    const ext = gl.getExtension("WEBGL_lose_context");
    ext?.loseContext();
    return true;
  } catch {
    return false;
  }
}

// ============================================================================
// WebGL Error Boundary — catches 3D failures, permanently degrades session
// ============================================================================
//
// Key insight: React #185 is "Maximum update depth exceeded" (not "Looping
// waitForRootToLoad detected"). This happens because R3F's Canvas internally
// calls setState when WebGL context is lost → re-render → re-initialize →
// context lost again → loop. Our fix:
//   1. Defer Canvas mounting to a post-mount effect (never part of initial render)
//   2. On first failure, mark session as degraded IMMEDIATELY (no 2-attempt
//      threshold) so the parent skips 3D on every subsequent re-render
//   3. Error boundary catches the crash, shows FocusRouteVisualizer (2D SVG)
//
class WebGLErrorBoundary extends Component<
  { children: ReactNode; fallback: ReactNode; onDegraded: () => void },
  { hasError: boolean }
> {
  state = { hasError: false };
  #degradedNotified = false;

  static getDerivedStateFromError() {
    return { hasError: true };
  }

  componentDidCatch(error: Error) {
    console.warn(
      `[WebGLErrorBoundary] 3D renderer failed — permanently degrading to 2D SVG for this session:`,
      error.message,
    );
    // Fire immediately on first failure to prevent any re-attempt loop
    if (!this.#degradedNotified) {
      this.#degradedNotified = true;
      this.props.onDegraded();
    }
  }

  render() {
    if (this.state.hasError) {
      return this.props.fallback;
    }
    return this.props.children;
  }
}

interface RideVisualizationProps {
  viewMode: "immersive" | "focus";
  deviceType: "mobile" | "tablet" | "desktop";
  isRiding: boolean;
  rideProgress?: number;
  elapsedTime?: number;
  routeElevationProfile: number[];
  routeCoordinates: { lat: number; lng: number; ele?: number }[];
  currentRouteCoordinate: { lat: number; lng: number; ele?: number } | null;
  classData: {
    name: string;
    route?: { route?: { storyBeats?: StoryBeat[] } } | null;
    metadata?: {
      route: { name?: string };
      rewards?: { threshold?: number };
    } | null;
  };
  workoutPlan: WorkoutPlan | null;
  currentIntervalIndex: number;
  currentInterval: { phase: IntervalPhase } | null;
  intervalProgress: number;
  routeTheme: VisualizerTheme;
  avatarId?: string;
  equipmentId?: string;
  panelState: PanelState;
  panelPositions: PanelPositions;
  onTogglePanel: (key: PanelKey) => void;
  onSetPanelPosition: (key: DesktopPanelKey, pos: PanelPosition) => void;
  onSnapPanel: (key: DesktopPanelKey) => void;
  onTrackWidgetInteraction: (action: "toggle" | "minimize" | "restore" | "drag", panel: PanelKey) => void;
  onExpandOne: (key: PanelKey) => void;
  onHaptic?: (type?: HapticType) => boolean;
  isPracticeMode: boolean;
  recentPowerHistory: number[];
}

// Custom comparator: skip callback/handler props — they're only used on user
// interaction, not for rendering the 3D scene or SVG visualizer.
function vizPropsEqual(prev: RideVisualizationProps, next: RideVisualizationProps) {
  return (
    prev.viewMode === next.viewMode &&
    prev.deviceType === next.deviceType &&
    prev.isRiding === next.isRiding &&
    prev.routeTheme === next.routeTheme &&
    prev.currentIntervalIndex === next.currentIntervalIndex &&
    prev.intervalProgress === next.intervalProgress &&
    prev.isPracticeMode === next.isPracticeMode &&
    prev.routeElevationProfile === next.routeElevationProfile &&
    prev.routeCoordinates === next.routeCoordinates &&
    prev.currentRouteCoordinate === next.currentRouteCoordinate &&
    prev.classData === next.classData &&
    prev.workoutPlan === next.workoutPlan &&
    prev.recentPowerHistory === next.recentPowerHistory &&
    prev.panelState === next.panelState
  );
}

export const RideVisualization = memo(function RideVisualization({
  viewMode,
  deviceType,
  isRiding,
  rideProgress,
  elapsedTime,
  routeElevationProfile,
  routeCoordinates,
  currentRouteCoordinate,
  classData,
  workoutPlan,
  currentIntervalIndex,
  currentInterval,
  intervalProgress,
  routeTheme,
  avatarId,
  equipmentId,
  panelState,
  panelPositions,
  onTogglePanel,
  onSetPanelPosition,
  onSnapPanel,
  onTrackWidgetInteraction,
  onExpandOne,
  onHaptic,
  isPracticeMode,
  recentPowerHistory,
}: RideVisualizationProps) {
  // Subscribe directly to stores — avoids parent re-renders passing
  // high-frequency values as props (which caused per-second re-renders
  // of the entire 3D tree → WebGL context pressure → React #185).
  const telemetry = useCoreMetrics();
  const storeRideProgress = useRideStore((s) => s.rideProgress);
  const storeElapsedTime = useRideStore((s) => s.elapsedTime);
  const effectiveProgress = rideProgress ?? storeRideProgress;
  const effectiveElapsed = elapsedTime ?? storeElapsedTime;
  const routeProgress = isRiding || effectiveProgress > 0 ? effectiveProgress / 100 : 0;
  const visualizerMode: "preview" | "ride" | "finished" =
    effectiveProgress >= 100 ? "finished" : isRiding || effectiveProgress > 0 ? "ride" : "preview";

  // Probe WebGL on mount — if the GPU can't create a context, skip 3D
  // entirely. This prevents R3F's internal setState recovery loop from
  // ever triggering (root cause of React #185 on low-GPU devices).
  const [sceneReady, setSceneReady] = useState(false);
  const [force2D, setForce2D] = useState(isWebGLDegraded());
  const webglProbed = useRef(false);

  // Defer to next animation frame — after React's initial commit completes.
  // Also probe WebGL availability before allowing 3D mounting.
  useEffect(() => {
    if (webglProbed.current) return;
    webglProbed.current = true;

    // If already degraded, skip the probe entirely
    if (isWebGLDegraded()) {
      setForce2D(true);
      setSceneReady(true);
      return;
    }

    const rafId = requestAnimationFrame(() => {
      if (!probeWebGLAvailable()) {
        console.warn("[RideVisualization] WebGL unavailable — using 2D fallback");
        markWebGLDegraded();
        setForce2D(true);
      }
      setSceneReady(true);
    });
    return () => cancelAnimationFrame(rafId);
  }, []);

  // Called once by WebGLErrorBoundary on the first 3D failure
  const handleDegraded = useCallback(() => {
    setForce2D(true);
    markWebGLDegraded();
  }, []);

  const formatTime = (seconds: number) => {
    const mins = Math.floor(seconds / 60);
    const secs = seconds % 60;
    return `${mins.toString().padStart(2, "0")}:${secs.toString().padStart(2, "0")}`;
  };

  const focusFallback = (
    <FocusRouteVisualizer
      elevationProfile={routeElevationProfile}
      storyBeats={(classData.route?.route?.storyBeats ?? []).filter((b): b is StoryBeat => b != null)}
      progress={routeProgress}
      currentPower={telemetry.power}
      recentPower={recentPowerHistory}
      ftp={Math.max(classData?.metadata?.rewards?.threshold ?? 200, 200)}
      theme={routeTheme}
      stats={{
        hr: telemetry.heartRate,
        power: telemetry.power,
        cadence: telemetry.cadence,
      }}
      avatarId={avatarId}
      equipmentId={equipmentId}
      routeName={classData.metadata?.route?.name || classData.name}
      routeStartCoordinate={routeCoordinates[0] ?? null}
      currentCoordinate={currentRouteCoordinate}
      intervalPhase={currentInterval?.phase ?? null}
      className="h-full w-full"
      panelState={panelState}
      panelPositions={panelPositions}
      onTogglePanel={onTogglePanel}
      onSetPanelPosition={onSetPanelPosition}
      onSnapPanel={onSnapPanel}
      onTrackWidgetInteraction={onTrackWidgetInteraction}
      useAccordion={deviceType === "mobile"}
      onExpandOne={onExpandOne}
      onHaptic={deviceType === "mobile" ? onHaptic : undefined}
      showStreetView={!isPracticeMode}
    />
  );

  return (
    <div className="absolute inset-0">
      {viewMode === "focus" || force2D || !sceneReady ? (
        focusFallback
      ) : (
        <WebGLErrorBoundary fallback={focusFallback} onDegraded={handleDegraded}>
          <RouteVisualizer
            elevationProfile={routeElevationProfile}
            theme={routeTheme}
            storyBeats={(classData.route?.route?.storyBeats ?? []).filter((b): b is StoryBeat => b != null)}
            progress={routeProgress}
            mode={visualizerMode}
            stats={{
              hr: telemetry.heartRate,
              power: telemetry.power,
              cadence: telemetry.cadence,
            }}
            avatarId={avatarId}
            equipmentId={equipmentId}
            quality={deviceType === "mobile" ? "low" : "high"}
            className="h-full w-full"
            onWebGLContextLost={handleDegraded}
          />
        </WebGLErrorBoundary>
      )}

      {/* Mini Stats Bar - Mobile: Always visible during ride */}
      {isRiding && deviceType === "mobile" && (
        <div
          className="absolute bottom-3 left-3 right-3 flex items-center justify-between rounded-xl border border-white/10 bg-black/80 backdrop-blur-xl px-4 py-2 pointer-events-none"
          style={{ zIndex: Z_LAYERS.widgets + 10 }}
        >
          <div className="flex items-center gap-4">
            <div className="flex flex-col">
              <span className="text-[10px] uppercase tracking-wider text-white/40">Time</span>
              <span className="text-sm font-bold text-white">{formatTime(effectiveElapsed)}</span>
            </div>
            <div className="flex flex-col">
              <span className="text-[10px] uppercase tracking-wider text-white/40">Progress</span>
              <span className="text-sm font-bold text-white">{Math.round(effectiveProgress)}%</span>
            </div>
          </div>
          <div className="flex items-center gap-4">
            {telemetry.heartRate > 0 && (
              <div className="flex flex-col">
                <span className="text-[10px] uppercase tracking-wider text-white/40">HR</span>
                <span className="text-sm font-bold text-rose-400">{telemetry.heartRate}</span>
              </div>
            )}
            <div className="flex flex-col">
              <span className="text-[10px] uppercase tracking-wider text-white/40">Watts</span>
              <span className="text-sm font-bold text-yellow-400">{telemetry.power}</span>
            </div>
          </div>
        </div>
      )}

      {/* Progress Bar */}
      {(isRiding || effectiveProgress > 0) && (
        <div className="absolute inset-x-0 bottom-0 h-2 sm:h-3 bg-black/50 flex">
          {workoutPlan ? (
            workoutPlan.intervals.map((interval, i) => {
              const widthPct = (interval.durationSeconds / workoutPlan.totalDuration) * 100;
              const isCurrent = i === currentIntervalIndex;
              const isComplete = i < currentIntervalIndex;
              const phaseColor =
                interval.phase === "sprint" ? "bg-red-500"
                  : interval.phase === "interval" ? "bg-yellow-500"
                  : interval.phase === "warmup" ? "bg-green-500"
                  : interval.phase === "recovery" ? "bg-blue-500"
                  : interval.phase === "cooldown" ? "bg-indigo-400"
                  : "bg-purple-500";
              return (
                <div
                  key={i}
                  className="relative h-full border-r border-black/30 last:border-r-0"
                  style={{ width: `${widthPct}%` }}
                >
                  <div
                    className={`h-full transition-all duration-300 ${phaseColor} ${
                      isComplete ? "opacity-100" : isCurrent ? "opacity-80" : "opacity-20"
                    }`}
                    style={{
                      width: isCurrent ? `${intervalProgress * 100}%` : isComplete ? "100%" : "0%",
                    }}
                  />
                  {isCurrent && (
                    <div
                      className="absolute top-0 right-0 bottom-0 w-0.5 bg-white animate-pulse"
                      style={{ left: `${intervalProgress * 100}%` }}
                    />
                  )}
                </div>
              );
            })
          ) : (
            <div
              className="h-full bg-gradient-to-r from-indigo-500 to-purple-500 transition-all duration-300"
              style={{ width: `${effectiveProgress}%` }}
            />
          )}
        </div>
      )}
    </div>
  );
}, vizPropsEqual);
