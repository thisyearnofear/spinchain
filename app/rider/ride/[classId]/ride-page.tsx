"use client";

import { useEffect, useRef, useCallback } from "react";
import { useParams, useRouter, useSearchParams } from "next/navigation";
import { useAccount } from "wagmi";
import { RideCoordinator } from "@/app/engines/coordinator";
import type { RideStartConfig, CoachingConfig } from "@/app/engines/types";
import { useRideStore } from "@/app/stores/ride-store";
import { useClass } from "@/app/hooks/evm/use-class-data";
import { usePracticeConfig } from "@/app/hooks/ride/use-practice-config";
import { usePanelState } from "@/app/hooks/ui/use-panel-state";
import { useRideTutorial } from "@/app/components/features/ride/ride-tutorial";
import { useWakeLock } from "@/app/hooks/use-wake-lock";
import { useHaptic } from "@/app/hooks/use-haptic";
import {
  useDeviceType,
  useOrientation,
  useActualViewportHeight,
  usePerformanceTier,
} from "@/app/lib/responsive";
import { PRESET_WORKOUTS, type WorkoutPlan } from "@/app/lib/workout-plan";
import { RideScene } from "./ride-scene";
import { RideControls } from "./ride-controls";
import { RideOverlays } from "./ride-overlays";
import type { TelemetryData } from "@/app/components/features/ride/ride-hud";

export default function RidePage() {
  const { classId } = useParams<{ classId: string }>();
  const router = useRouter();
  const searchParams = useSearchParams();
  const coordinatorRef = useRef<RideCoordinator | null>(null);

  const { isPracticeMode, practiceConfig, practiceClassData } = usePracticeConfig(classId);
  const { classData: fetchedClassData, isLoading } = useClass(classId as `0x${string}`);
  const classData = isPracticeMode ? practiceClassData : fetchedClassData;
  const deviceType = useDeviceType();
  const orientation = useOrientation();
  const viewportHeight = useActualViewportHeight();
  const performanceTier = usePerformanceTier();
  const { isConnected: walletConnected, address } = useAccount();
  const panelState = usePanelState(deviceType);
  const { showTutorial, tutorialStep, nextStep, dismiss: dismissTutorial } = useRideTutorial();
  const { request: requestWakeLock, release: releaseWakeLock } = useWakeLock();
  const haptic = useHaptic();

  const isRiding = useRideStore((s) => s.isRiding);
  const rewardMode = useRideStore((s) => s.rewardMode);

  useEffect(() => {
    const coordinator = new RideCoordinator();
    coordinatorRef.current = coordinator;
    void requestWakeLock();
    return () => {
      coordinator.dispose();
      void releaseWakeLock();
    };
  }, []);

  useEffect(() => {
    if (isRiding) {
      document.body.classList.add("ride-active");
    } else {
      document.body.classList.remove("ride-active");
    }
    return () => document.body.classList.remove("ride-active");
  }, [isRiding]);

  const handleStartRide = useCallback(async () => {
    const coord = coordinatorRef.current;
    if (!coord || !classData) return;

    const isGuestMode =
      typeof window !== "undefined" &&
      localStorage.getItem("spin-guest-mode") === "true" &&
      !walletConnected;

    const workoutPlan: WorkoutPlan | null =
      useRideStore.getState().workoutPlan ??
      PRESET_WORKOUTS[0] ??
      null;

    const coachingConfig: CoachingConfig = {
      agentName: "Coach Kai",
      personality: "zen",
      workoutPlan,
      instructorProfile: ((classData.metadata as unknown as Record<string, unknown>)?.instructorProfile as Record<string, unknown>) ?? null,
      marketStats: useRideStore.getState().marketStats,
      aiActive: !isPracticeMode && !isGuestMode,
    };

    const config: RideStartConfig = {
      classId,
      classData: classData as RideStartConfig["classData"],
      deviceType,
      performanceTier,
      isPracticeMode,
      walletConnected,
      address,
      rewardMode,
      coachingConfig,
      ghostBlobId: (classData.route as unknown as Record<string, unknown>)?.ghostBlobId as string | undefined,
    };

    await coord.start(config);

    if (!isPracticeMode && !isGuestMode) {
      await coord.device.connectBLE().catch(() => {
        coord.device.connectKeyboard();
      });
    } else {
      coord.device.connectSimulator();
    }

    coord.lifecycle.startSimulatedTimer();
  }, [classId, classData, deviceType, performanceTier, isPracticeMode, walletConnected, address, rewardMode]);

  const handleExitRide = useCallback(async () => {
    const coord = coordinatorRef.current;
    if (!coord) {
      router.push("/rider");
      return;
    }

    const result = await coord.stop();
    if (!result.summary) {
      router.push("/rider");
    } else if (result.isPracticeMode) {
      // Demo modal is now showing via store state
    } else {
      router.push("/rider/journey?completed=true");
    }
  }, [router]);

  const handlePauseResume = useCallback(() => {
    const coord = coordinatorRef.current;
    if (!coord) return;
    useRideStore.getState().isRiding ? coord.pause() : coord.resume();
  }, []);

  const handleBleMetrics = useCallback(
    (metrics: Partial<TelemetryData>) => {
      coordinatorRef.current?.device.ingestSimulatorMetrics(metrics);
      useRideStore.setState({ bleConnected: true });
    },
    [],
  );

  const handleSimulatorMetrics = useCallback(
    (metrics: Partial<TelemetryData>) => {
      coordinatorRef.current?.device.ingestSimulatorMetrics(metrics);
    },
    [],
  );

  if (isLoading && !isPracticeMode) {
    return (
      <RideControls
        classId={classId}
        classData={null}
        isLoading
        isPracticeMode={isPracticeMode}
        practiceConfig={practiceConfig}
        deviceType={deviceType}
        orientation={orientation}
        viewportHeight={viewportHeight}
        performanceTier={performanceTier}
        panelState={panelState}
        walletConnected={walletConnected}
        address={address}
        haptic={haptic}
        showTutorial={false}
        tutorialStep={0}
        router={router}
        onStartRide={handleStartRide}
        onExitRide={handleExitRide}
        onTogglePauseResume={handlePauseResume}
        onBleMetrics={handleBleMetrics}
        onSimulatorMetrics={handleSimulatorMetrics}
        onNextTutorial={nextStep}
        onDismissTutorial={dismissTutorial}
      />
    );
  }

  if (!classData || !(classData as unknown as Record<string, unknown>).route) {
    return (
      <RideControls
        classId={classId}
        classData={null}
        isNotFound
        isPracticeMode={isPracticeMode}
        practiceConfig={practiceConfig}
        deviceType={deviceType}
        orientation={orientation}
        viewportHeight={viewportHeight}
        performanceTier={performanceTier}
        panelState={panelState}
        walletConnected={walletConnected}
        address={address}
        haptic={haptic}
        showTutorial={false}
        tutorialStep={0}
        router={router}
        onStartRide={handleStartRide}
        onExitRide={handleExitRide}
        onTogglePauseResume={handlePauseResume}
        onBleMetrics={handleBleMetrics}
        onSimulatorMetrics={handleSimulatorMetrics}
        onNextTutorial={nextStep}
        onDismissTutorial={dismissTutorial}
      />
    );
  }

  return (
    <div className="fixed inset-0 bg-black" style={{ height: "100vh" }}>
      <RideScene
        classId={classId}
        classData={classData as unknown as Record<string, unknown>}
        panelState={panelState}
        haptic={haptic}
        avatarId={searchParams.get("avatarId") || undefined}
        equipmentId={searchParams.get("equipmentId") || undefined}
      />

      <RideOverlays />

      <RideControls
        classId={classId}
        classData={classData as unknown as Record<string, unknown>}
        isPracticeMode={isPracticeMode}
        practiceConfig={practiceConfig}
        deviceType={deviceType}
        orientation={orientation}
        viewportHeight={viewportHeight}
        performanceTier={performanceTier}
        panelState={panelState}
        walletConnected={walletConnected}
        address={address}
        haptic={haptic}
        showTutorial={showTutorial}
        tutorialStep={tutorialStep}
        router={router}
        onStartRide={handleStartRide}
        onExitRide={handleExitRide}
        onTogglePauseResume={handlePauseResume}
        onBleMetrics={handleBleMetrics}
        onSimulatorMetrics={handleSimulatorMetrics}
        onNextTutorial={nextStep}
        onDismissTutorial={dismissTutorial}
      />
    </div>
  );
}
