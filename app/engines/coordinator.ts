import { EventBus } from "./event-bus";
import { LifecycleEngine } from "./lifecycle-engine";
import { TelemetryEngine } from "./telemetry-engine";
import { DeviceEngine } from "./device-engine";
import { CoachingEngine } from "./coaching-engine";
import { AudioEngine } from "./audio-engine";
import { RewardsEngine } from "./rewards-engine";
import { SuiEngine } from "./sui-engine";
import { SocialEngine } from "./social-engine";
import type { RideStartConfig, RideSummary } from "./types";
import { useRideStore } from "@/app/stores/ride-store";
import { useCoachingStore } from "@/app/stores/coaching-store";
import {
  createCanonicalRideSummary,
  enqueueRideSync,
  getRetentionSignals,
  processRideSyncQueue,
  saveRideSummary,
} from "@/app/lib/analytics/ride-history";
import { persistRideSummaryToWalrus } from "@/app/lib/walrus/ride-persistence";
import { trackEvent, ANALYTICS_EVENTS } from "@/app/lib/analytics/events";

export class RideCoordinator {
  readonly bus: EventBus;
  readonly lifecycle: LifecycleEngine;
  readonly telemetry: TelemetryEngine;
  readonly device: DeviceEngine;
  readonly coaching: CoachingEngine;
  readonly audio: AudioEngine;
  readonly rewards: RewardsEngine;
  readonly sui: SuiEngine;
  readonly social: SocialEngine;

  private config: RideStartConfig | null = null;
  private unsubTick: (() => void) | null = null;
  private unsubComplete: (() => void) | null = null;
  private marketStatsTimerId: ReturnType<typeof setInterval> | null = null;
  private flowTimerId: ReturnType<typeof setInterval> | null = null;
  private sampleTimerId: ReturnType<typeof setInterval> | null = null;
  private trackedEntry = false;
  private trackedCompletion = false;

  constructor() {
    this.bus = new EventBus();
    this.lifecycle = new LifecycleEngine(this.bus);
    this.telemetry = new TelemetryEngine(this.bus, {
      deviceType: "desktop",
      performanceTier: "high",
    });
    this.device = new DeviceEngine(this.bus);
    this.coaching = new CoachingEngine(this.bus, {
      agentName: "Coach",
      personality: "zen",
      workoutPlan: null,
      instructorProfile: null,
      marketStats: { ticketsSold: 0, revenue: 0, capacity: 50 },
      aiActive: false,
    });
    this.audio = new AudioEngine(this.bus);
    this.rewards = new RewardsEngine(this.bus, {
      mode: "zk-batch",
      classId: "",
      isPracticeMode: false,
    });
    this.sui = new SuiEngine(this.bus, { classId: "", walletConnected: false });
    this.social = new SocialEngine(this.bus);
  }

  async start(config: RideStartConfig): Promise<void> {
    this.config = config;

    const durationMinutes = config.classData?.metadata?.duration ?? 45;
    const durationSeconds = durationMinutes * 60;
    const routeCoords = config.classData?.route?.route?.coordinates ?? [];

    (this.telemetry as any).config = {
      deviceType: config.deviceType,
      performanceTier: config.performanceTier,
    };

    useRideStore.setState({
      rewardMode: config.rewardMode,
      workoutPlan: config.coachingConfig.workoutPlan,
      useSimulator: config.isPracticeMode,
    });

    (this.coaching as any).config = config.coachingConfig;
    useCoachingStore.setState({
      agentName: config.coachingConfig.agentName,
      personality: config.coachingConfig.personality,
    });

    (this.rewards as any).config = {
      mode: config.rewardMode,
      classId: config.classId,
      isPracticeMode: config.isPracticeMode,
    };
    (this.sui as any).config = {
      classId: config.classId,
      walletConnected: config.walletConnected,
    };

    this.wireCrossEngineEvents();

    this.lifecycle.start({ classId: config.classId, durationSeconds });

    if (config.isPracticeMode) {
      this.device.connectSimulator();
    }

    this.telemetry.start(routeCoords);
    this.telemetry.loadGhost(config.classId, config.ghostBlobId, config.address);

    this.coaching.start();
    this.audio.enable();

    setTimeout(() => {
      this.rewards.start();
    }, 3000);

    setTimeout(() => {
      this.sui.startSession(durationSeconds);
    }, 3000);

    this.social.start({
      classId: config.classId,
      routeCoordinates: routeCoords,
      riderAddress: config.address,
      ghostBlobId: config.ghostBlobId,
    });

    this.startAuxiliaryEffects(config.isPracticeMode);

    this.unsubComplete = this.bus.on("lifecycle:complete", () => {
      // Auto-completion handled by lifecycle engine
    });

    document.body.classList.add("ride-active");
  }

  async stop(): Promise<{ summary: RideSummary | null; isPracticeMode: boolean }> {
    const config = this.config;
    const state = useRideStore.getState();

    if (state.rideProgress === 0 && state.elapsedTime === 0) {
      this.dispose();
      return { summary: null, isPracticeMode: config?.isPracticeMode ?? false };
    }

    useRideStore.setState({ isExiting: true });
    this.audio.stopAll();
    this.clearAuxiliaryEffects();

    await this.sui.endSession();

    const averages = this.telemetry.refreshAverages();
    const samples = this.telemetry.telemetrySamplesRef;
    const ridePoints = this.telemetry.ridePointsRef;

    const avgHR = averages.avgHr;
    const maxHR = samples.length > 0 ? Math.max(...samples.map((s) => s.hr)) : 0;
    const effortScore = Math.min(1000, Math.round((avgHR / 200) * 1000));

    const summary: RideSummary = {
      classId: config?.classId ?? "",
      duration: state.elapsedTime,
      avgHeartRate: avgHR,
      maxHeartRate: maxHR,
      avgPower: averages.avgPower,
      avgEffort: averages.avgEffort,
      totalDistance: this.telemetry.rawSnapshot.distance,
      ridePoints,
      telemetrySource: state.bleConnected
        ? "live-bike"
        : config?.isPracticeMode && state.useSimulator
          ? "simulator"
          : "estimated",
      effortScore,
      completedAt: Date.now(),
    };

    await this.rewards.finalize(summary);

    if (config) {
      const potentialReward = 10 + (effortScore * 90) / 1000;
      const displaySpin = potentialReward.toFixed(1);
      const metadata = (config.classData?.metadata ?? {}) as Record<string, any>;
      const rewardsConfig = (metadata.rewards ?? {}) as Record<string, any>;
      const threshold = rewardsConfig.threshold ?? 180;
      const zoneThreshold = Math.max(160, Math.round(threshold * 0.8));
      const zoneSprint = Math.max(190, Math.round(threshold * 1.05));
      const hrValues = samples.map((s) => s.hr);
      const zoneCounts = hrValues.reduce(
        (acc, hr) => {
          if (hr >= zoneSprint) acc.sprint += 1;
          else if (hr >= zoneThreshold) acc.threshold += 1;
          else if (hr >= 120) acc.endurance += 1;
          else acc.recovery += 1;
          return acc;
        },
        { recovery: 0, endurance: 0, threshold: 0, sprint: 0 },
      );
      const totalSamples = Math.max(1, samples.length);

      const canonicalSummary = createCanonicalRideSummary({
        id: `${config.classId}-${Date.now()}`,
        riderId: config.address ?? "guest",
        classId: config.classId,
        className: metadata.name || "SpinChain Ride",
        instructor: metadata.instructor || config.coachingConfig.agentName,
        completedAt: Date.now(),
        durationSec: state.elapsedTime,
        avgHeartRate: avgHR,
        avgPower: averages.avgPower,
        avgEffort: averages.avgEffort,
        spinEarned: Number(displaySpin),
        telemetrySource: summary.telemetrySource,
        effortTier:
          averages.avgEffort >= 800
            ? "platinum"
            : averages.avgEffort >= 650
              ? "gold"
              : averages.avgEffort >= 500
                ? "silver"
                : "bronze",
        zones: {
          recovery: Math.round((zoneCounts.recovery / totalSamples) * 100),
          endurance: Math.round((zoneCounts.endurance / totalSamples) * 100),
          threshold: Math.round((zoneCounts.threshold / totalSamples) * 100),
          sprint: Math.round((zoneCounts.sprint / totalSamples) * 100),
        },
        proof: { mode: "none", status: "idle", isVerified: false, privacyScore: 0, privacyLevel: "low" },
        settlement: { attempted: config.walletConnected, status: config.walletConnected ? "pending" : "skipped" },
      });

      const saved = saveRideSummary(canonicalSummary);
      void persistRideSummaryToWalrus(canonicalSummary);
      const latest =
        saved.find((r) => r.id === canonicalSummary.id) ?? canonicalSummary;
      const queued = enqueueRideSync(latest);

      useRideStore.setState({
        completedRideId: canonicalSummary.id,
        completionSyncStatus: queued.sync.status,
        completionPrimaryAction: getRetentionSignals(saved).ctaPrimary,
      });
      void processRideSyncQueue();

      if (config.isPracticeMode) {
        useRideStore.setState({
          demoStats: {
            duration: state.elapsedTime,
            avgHeartRate: avgHR,
            maxHeartRate: maxHR,
            effortScore,
            spinEarned: displaySpin,
            rewardsWereActive: true,
          },
          isExiting: false,
          showDemoModal: true,
        });
      }
    }

    this.lifecycle.stop();
    this.telemetry.stop();
    this.coaching.stop();
    this.social.stop();
    this.bus.emit("ride:stopped", { summary });

    document.body.classList.remove("ride-active");

    return { summary, isPracticeMode: config?.isPracticeMode ?? false };
  }

  pause(): void {
    this.lifecycle.pause();
  }

  resume(): void {
    this.lifecycle.resume();
  }

  dispose(): void {
    this.clearAuxiliaryEffects();
    this.lifecycle.dispose();
    this.telemetry.dispose();
    this.device.dispose();
    this.coaching.dispose();
    this.audio.dispose();
    this.rewards.dispose();
    this.sui.dispose();
    this.social.dispose();
    if (this.unsubTick) { this.unsubTick(); this.unsubTick = null; }
    if (this.unsubComplete) { this.unsubComplete(); this.unsubComplete = null; }
    this.bus.dispose();
    document.body.classList.remove("ride-active");
  }

  private wireCrossEngineEvents(): void {
    this.unsubTick = this.bus.on("lifecycle:tick", ({ elapsed, progress }) => {
      this.coaching.updateElapsedTime(elapsed);
      this.telemetry.setElapsedSeconds(elapsed);
      this.social.updatePosition(this.telemetry.rawSnapshot.distance * 1000, elapsed);
    });
  }

  private startAuxiliaryEffects(isPracticeMode: boolean): void {
    this.flowTimerId = setInterval(() => {
      const state = useRideStore.getState();
      if (!state.isRiding) return;
      const snapshot = this.telemetry.rawSnapshot;
      const intensity = Math.min(1, (snapshot.heartRate / 200 + snapshot.power / 500) / 2);
      useRideStore.setState({ flowIntensity: intensity });
    }, 500);

    this.sampleTimerId = setInterval(() => {
      const state = useRideStore.getState();
      if (!state.isRiding) return;
      const snapshot = this.telemetry.rawSnapshot;
      this.telemetry.addSample(snapshot.heartRate, snapshot.power, snapshot.effort);
    }, 1000);

    if (isPracticeMode) {
      this.marketStatsTimerId = setInterval(() => {
        const effort = this.telemetry.rawSnapshot.effort;
        const intensityFactor = effort / 100;
        const newTickets = Math.random() < 0.1 + intensityFactor * 0.2 ? 1 : 0;
        useRideStore.setState((prev: { marketStats: { ticketsSold: number; capacity: number; revenue: number } }) => ({
          marketStats: {
            ...prev.marketStats,
            ticketsSold: Math.min(prev.marketStats.capacity, prev.marketStats.ticketsSold + newTickets),
            revenue: prev.marketStats.revenue + newTickets * 15,
          },
        }));
      }, 15000);
    }

    if (!this.trackedEntry && this.config) {
      this.trackedEntry = true;
      trackEvent(ANALYTICS_EVENTS.RIDE_ENTRY_VIEWED, {
        classId: this.config.classId,
        practiceMode: isPracticeMode,
      });
    }
  }

  private clearAuxiliaryEffects(): void {
    if (this.flowTimerId) { clearInterval(this.flowTimerId); this.flowTimerId = null; }
    if (this.sampleTimerId) { clearInterval(this.sampleTimerId); this.sampleTimerId = null; }
    if (this.marketStatsTimerId) { clearInterval(this.marketStatsTimerId); this.marketStatsTimerId = null; }
  }
}
