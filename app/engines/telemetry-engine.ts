import { EventBus } from "./event-bus";
import type {
  TelemetrySnapshot,
  TelemetryAverages,
  TelemetryHistory,
  DeviceType,
  PerformanceTier,
  GeoCoord,
  GhostState,
} from "./types";
import {
  calculateNextWBal,
  DEFAULT_WBAL_CONFIG,
  getWBalPercentage,
  getGearRatio,
  calculateVirtualSpeed,
  type WBalConfig,
} from "@/app/lib/analytics/physiological-models";
import {
  calculateGhostState,
  fetchGhostWithFallback,
  type GhostPerformance,
} from "@/app/lib/analytics/ghost-service";
import type { RideRecordPoint } from "@/app/lib/analytics/ride-recorder";
import { useTelemetryStore } from "@/app/hooks/ride/use-telemetry-store";
import { useRideStore } from "@/app/stores/ride-store";

class RingBuffer {
  private buffer: Float32Array;
  private index = 0;
  private size: number;
  private filled = false;

  constructor(size: number) {
    this.size = size;
    this.buffer = new Float32Array(size);
  }

  push(value: number): void {
    this.buffer[this.index] = value;
    this.index = (this.index + 1) % this.size;
    if (this.index === 0) this.filled = true;
  }

  toArray(): number[] {
    if (!this.filled) return Array.from(this.buffer.slice(0, this.index));
    const result = new Array(this.size);
    for (let i = 0; i < this.size; i++) {
      result[i] = this.buffer[(this.index + i) % this.size];
    }
    return result;
  }

  clear(): void {
    this.index = 0;
    this.filled = false;
    this.buffer.fill(0);
  }
}

const INITIAL_TELEMETRY: TelemetrySnapshot = {
  heartRate: 0,
  power: 0,
  cadence: 0,
  speed: 0,
  effort: 0,
  wBal: DEFAULT_WBAL_CONFIG.wPrime,
  wBalPercentage: 100,
  currentGear: 10,
  gearRatio: 1.0,
  distance: 0,
  resistance: 0,
  timestamp: Date.now(),
};

export interface TelemetryEngineConfig {
  deviceType: DeviceType;
  performanceTier: PerformanceTier;
  maxRidePoints?: number;
  historyUpdateIntervalMs?: number;
}

export class TelemetryEngine {
  private bus: EventBus;
  private config: TelemetryEngineConfig;

  private raw: TelemetrySnapshot = { ...INITIAL_TELEMETRY };
  private wBalRef = DEFAULT_WBAL_CONFIG.wPrime;
  private wBalConfig: WBalConfig = DEFAULT_WBAL_CONFIG;
  private lastWBalUpdateMs = 0;
  private lastTelemetryCommitMs = 0;
  private lastHistoryCommitMs = 0;
  private lastRidePointCommitSec = -1;
  private currentGear = INITIAL_TELEMETRY.currentGear;

  private powerBuffer = new RingBuffer(30);
  private cadenceBuffer = new RingBuffer(30);
  private hrBuffer = new RingBuffer(30);
  private recentPowerBuffer = new RingBuffer(20);

  private ridePoints: RideRecordPoint[] = [];
  private telemetrySamples: { hr: number; power: number; effort: number }[] = [];

  private history: TelemetryHistory = { power: [], cadence: [], heartRate: [] };
  private recentPower: number[] = [];
  private averages: TelemetryAverages = { avgHr: 0, avgPower: 0, avgEffort: 0 };

  private ghostPerformance: GhostPerformance | null = null;
  private ghostState: GhostState = { leadLagTime: 0, distanceGap: 0, ghostPoint: null };

  private rafId: number | null = null;
  private running = false;

  private routeCoords: GeoCoord[] = [];
  private currentCoord: GeoCoord | null = null;
  private elapsedSeconds = 0;

  private unsubIngest: (() => void) | null = null;

  constructor(bus: EventBus, config: TelemetryEngineConfig) {
    this.bus = bus;
    this.config = config;
  }

  start(routeCoordinates: GeoCoord[]): void {
    this.routeCoords = routeCoordinates;
    this.running = true;

    this.unsubIngest = this.bus.on("telemetry:ingest", (metrics) => {
      this.ingestMetrics(metrics);
    });

    let uiHz: number;
    if (this.config.deviceType === "mobile") {
      uiHz =
        this.config.performanceTier === "low"
          ? 1
          : this.config.performanceTier === "medium"
            ? 1.5
            : 2;
    } else {
      uiHz =
        this.config.performanceTier === "low"
          ? 2
          : this.config.performanceTier === "medium"
            ? 3
            : 4;
    }
    const hudIntervalMs = Math.floor(1000 / uiHz);
    const historyIntervalMs = this.config.historyUpdateIntervalMs ?? 1000;
    const maxRidePoints = this.config.maxRidePoints ?? 10_800;

    let lastCalculationMs = 0;

    const loop = () => {
      if (!this.running) return;
      this.rafId = requestAnimationFrame(loop);

      const now = Date.now();
      if (now - lastCalculationMs < hudIntervalMs) return;

      const deltaSeconds =
        this.lastWBalUpdateMs > 0
          ? (now - this.lastWBalUpdateMs) / 1000
          : hudIntervalMs / 1000;

      this.lastWBalUpdateMs = now;
      lastCalculationMs = now;

      const power = this.raw.power;
      const nextWBal = calculateNextWBal(
        this.wBalRef,
        power,
        deltaSeconds,
        this.wBalConfig,
      );
      this.wBalRef = nextWBal;
      const percentage = getWBalPercentage(nextWBal, this.wBalConfig.wPrime);

      const { ratio } = getGearRatio(this.currentGear);
      const virtualSpeed = calculateVirtualSpeed(this.raw.cadence, ratio);

      this.raw.speed = virtualSpeed > 0 ? virtualSpeed : this.raw.speed;
      this.raw.distance += (virtualSpeed * deltaSeconds) / 3600;
      this.raw.wBal = nextWBal;
      this.raw.wBalPercentage = percentage;
      this.raw.currentGear = this.currentGear;
      this.raw.gearRatio = ratio;
      this.raw.timestamp = now;

      this.powerBuffer.push(this.raw.power);
      this.cadenceBuffer.push(this.raw.cadence);
      this.hrBuffer.push(this.raw.heartRate);
      if (this.raw.power > 0) {
        this.recentPowerBuffer.push(this.raw.power);
      }

      const nowSec = Math.floor(now / 1000);
      if (nowSec !== this.lastRidePointCommitSec) {
        this.lastRidePointCommitSec = nowSec;
        this.ridePoints.push({
          timestamp: now,
          heartRate: this.raw.heartRate,
          power: this.raw.power,
          cadence: this.raw.cadence,
          speed: this.raw.speed,
          distance: this.raw.distance,
          latitude: this.currentCoord?.lat,
          longitude: this.currentCoord?.lng,
          altitude: this.currentCoord?.ele,
        });
        if (this.ridePoints.length > maxRidePoints) {
          this.ridePoints.splice(0, this.ridePoints.length - maxRidePoints);
        }
      }

      if (this.ghostPerformance) {
        const nextGhost = calculateGhostState(
          this.ghostPerformance.points,
          this.raw.distance * 1000,
          this.elapsedSeconds,
        );
        if (
          this.ghostState.leadLagTime !== nextGhost.leadLagTime ||
          this.ghostState.distanceGap !== nextGhost.distanceGap ||
          this.ghostState.ghostPoint !== nextGhost.ghostPoint
        ) {
          this.ghostState = nextGhost;
          useRideStore.setState({ ghostState: nextGhost });
        }
      }

      if (now - this.lastTelemetryCommitMs >= hudIntervalMs) {
        this.lastTelemetryCommitMs = now;
        useTelemetryStore.getState().updateMetrics({
          heartRate: this.raw.heartRate,
          power: this.raw.power,
          cadence: this.raw.cadence,
          speed: this.raw.speed,
          effort: this.raw.effort,
          wBal: this.raw.wBal,
          wBalPercentage: this.raw.wBalPercentage,
          distance: this.raw.distance,
          currentGear: this.raw.currentGear,
          gearRatio: this.raw.gearRatio,
          resistance: this.raw.resistance,
          timestamp: this.raw.timestamp,
        });

        this.bus.emit("telemetry:committed", { ...this.raw });
      }

      if (now - this.lastHistoryCommitMs >= historyIntervalMs) {
        this.lastHistoryCommitMs = now;
        const nextPower = this.powerBuffer.toArray();
        const nextCadence = this.cadenceBuffer.toArray();
        const nextHr = this.hrBuffer.toArray();

        if (
          this.history.power.length !== nextPower.length ||
          this.history.power[this.history.power.length - 1] !== nextPower[nextPower.length - 1]
        ) {
          this.history = { power: nextPower, cadence: nextCadence, heartRate: nextHr };
          useRideStore.setState({ telemetryHistory: this.history });
        }

        const nextRecent = this.recentPowerBuffer.toArray();
        if (
          this.recentPower.length !== nextRecent.length ||
          this.recentPower[this.recentPower.length - 1] !== nextRecent[nextRecent.length - 1]
        ) {
          this.recentPower = nextRecent;
          useRideStore.setState({ recentPowerHistory: nextRecent });
        }
      }
    };

    this.rafId = requestAnimationFrame(loop);
  }

  async loadGhost(classId: string, ghostBlobId?: string, riderAddress?: string): Promise<void> {
    if (this.routeCoords.length === 0 || this.ghostPerformance) return;
    this.ghostPerformance = await fetchGhostWithFallback(
      this.routeCoords,
      {
        classId: ghostBlobId ?? classId,
        riderAddress: riderAddress as `0x${string}` | undefined,
        routeBlobId: ghostBlobId,
        ghostType: "personal_best",
      },
      25,
    );
  }

  ingestMetrics(metrics: Partial<TelemetrySnapshot>): void {
    if (metrics.heartRate !== undefined) this.raw.heartRate = metrics.heartRate;
    if (metrics.power !== undefined) this.raw.power = metrics.power;
    if (metrics.cadence !== undefined) this.raw.cadence = metrics.cadence;
    if (metrics.speed !== undefined) this.raw.speed = metrics.speed;
    if (metrics.effort !== undefined) this.raw.effort = metrics.effort;
    if (metrics.distance !== undefined) this.raw.distance = metrics.distance;
    if (metrics.resistance !== undefined) this.raw.resistance = metrics.resistance;
    this.raw.timestamp = metrics.timestamp ?? Date.now();
  }

  setCurrentCoord(coord: GeoCoord | null): void {
    this.currentCoord = coord;
  }

  setElapsedSeconds(seconds: number): void {
    this.elapsedSeconds = seconds;
  }

  setCurrentGear(gear: number): void {
    this.currentGear = gear;
    useRideStore.setState({ currentGear: gear });
  }

  addSample(hr: number, power: number, effort: number): void {
    this.telemetrySamples.push({ hr, power, effort });
  }

  refreshAverages(): TelemetryAverages {
    const samples = this.telemetrySamples;
    if (samples.length === 0) {
      this.averages = { avgHr: 0, avgPower: 0, avgEffort: 0 };
    } else {
      const sum = samples.reduce(
        (acc, s) => ({
          hr: acc.hr + s.hr,
          power: acc.power + s.power,
          effort: acc.effort + s.effort,
        }),
        { hr: 0, power: 0, effort: 0 },
      );
      this.averages = {
        avgHr: Math.round(sum.hr / samples.length),
        avgPower: Math.round(sum.power / samples.length),
        avgEffort: Math.round(sum.effort / samples.length),
      };
    }
    useRideStore.setState({ telemetryAverages: this.averages });
    return this.averages;
  }

  stop(): void {
    this.running = false;
    if (this.rafId !== null) {
      cancelAnimationFrame(this.rafId);
      this.rafId = null;
    }
  }

  reset(): void {
    this.stop();
    this.raw = { ...INITIAL_TELEMETRY, timestamp: Date.now() };
    this.wBalRef = DEFAULT_WBAL_CONFIG.wPrime;
    this.lastWBalUpdateMs = 0;
    this.lastTelemetryCommitMs = 0;
    this.lastHistoryCommitMs = 0;
    this.lastRidePointCommitSec = -1;
    this.currentGear = INITIAL_TELEMETRY.currentGear;
    this.powerBuffer.clear();
    this.cadenceBuffer.clear();
    this.hrBuffer.clear();
    this.recentPowerBuffer.clear();
    this.ridePoints = [];
    this.telemetrySamples = [];
    this.history = { power: [], cadence: [], heartRate: [] };
    this.recentPower = [];
    this.averages = { avgHr: 0, avgPower: 0, avgEffort: 0 };
    this.ghostState = { leadLagTime: 0, distanceGap: 0, ghostPoint: null };

    useRideStore.setState({
      telemetryHistory: this.history,
      recentPowerHistory: [],
      telemetryAverages: this.averages,
      currentGear: this.currentGear,
      ghostState: this.ghostState,
    });
    useTelemetryStore.getState().updateMetrics({ ...INITIAL_TELEMETRY });
  }

  dispose(): void {
    this.stop();
    if (this.unsubIngest) {
      this.unsubIngest();
      this.unsubIngest = null;
    }
  }

  get rawSnapshot(): TelemetrySnapshot {
    return { ...this.raw };
  }

  get ridePointsRef(): RideRecordPoint[] {
    return this.ridePoints;
  }

  get telemetrySamplesRef(): { hr: number; power: number; effort: number }[] {
    return this.telemetrySamples;
  }

  get ghostStateValue(): GhostState {
    return this.ghostState;
  }

  get historyValue(): TelemetryHistory {
    return this.history;
  }

  get recentPowerValue(): number[] {
    return this.recentPower;
  }

  get averagesValue(): TelemetryAverages {
    return this.averages;
  }
}
