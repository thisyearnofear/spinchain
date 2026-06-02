import { EventBus } from "./event-bus";
import type { RewardEngineState, TelemetrySnapshot, RideSummary } from "./types";
import type { RewardMode } from "@/app/lib/rewards/types";
import { useRideStore } from "@/app/stores/ride-store";
import {
  createBatchAccumulator,
  addToBatch,
  prepareZKInputFromBatch,
  type BatchAccumulator,
} from "@/app/lib/rewards/zk";
import { getProver } from "@/app/lib/zk/prover";
import {
  openRewardChannel,
  closeRewardChannel,
  isChannelOpen,
  getNextSequence,
} from "@/app/lib/rewards/yellow/channel";
import {
  submitState,
  isClearNodeConnected,
} from "@/app/lib/rewards/yellow/clearnode";
import { calculateAccumulatedReward } from "@/app/lib/rewards/calculator";
import type { RewardChannel } from "@/app/lib/rewards/types";

export interface RewardsEngineConfig {
  mode: RewardMode;
  classId: string;
  isPracticeMode: boolean;
  riderAddress?: `0x${string}`;
  instructorAddress?: `0x${string}`;
  signUpdate?: (params: Record<string, unknown>) => Promise<string>;
  signFinalState?: (channelId: string, finalReward: bigint) => Promise<string>;
  settleOnChain?: (params: Record<string, unknown>) => Promise<{ success: boolean }>;
}

export class RewardsEngine {
  private bus: EventBus;
  private config: RewardsEngineConfig;
  private state: RewardEngineState;
  private batchAccumulator: BatchAccumulator | null = null;
  private simulatedTimerId: ReturnType<typeof setInterval> | null = null;
  private streamTimerId: ReturnType<typeof setInterval> | null = null;
  private unsubTelemetry: (() => void) | null = null;
  private channel: RewardChannel | null = null;
  private lastTelemetry: { heartRate: number; power: number; timestamp: number } | null = null;

  constructor(bus: EventBus, config: RewardsEngineConfig) {
    this.bus = bus;
    this.config = config;
    this.state = {
      mode: config.mode,
      active: false,
      accumulatedReward: 0n,
      streamStatus: "idle",
      zkBatchSize: 0,
      simulatedSpin: 0,
    };
  }

  start(): void {
    if (this.config.isPracticeMode) {
      this.startSimulated();
      return;
    }

    this.state.active = true;
    this.state.streamStatus = "streaming";
    this.syncState();

    this.unsubTelemetry = this.bus.on("telemetry:committed", (snapshot) => {
      this.recordEffort(snapshot);
    });

    if (this.config.mode === "zk-batch") {
      this.batchAccumulator = createBatchAccumulator();
    } else if (this.config.mode === "yellow-stream") {
      void this.startYellowStreaming();
    }

    this.bus.emit("rewards:started", {});
  }

  private recordEffort(snapshot: TelemetrySnapshot): void {
    if (!this.state.active) return;

    this.lastTelemetry = { heartRate: snapshot.heartRate, power: snapshot.power, timestamp: Date.now() };

    if (this.config.mode === "zk-batch" && this.batchAccumulator) {
      this.batchAccumulator = addToBatch(
        this.batchAccumulator,
        snapshot.heartRate,
        snapshot.power,
      );
      this.state.zkBatchSize = this.batchAccumulator.telemetryPoints.length;
      this.syncState();
    }
  }

  private async startYellowStreaming(): Promise<void> {
    const { riderAddress, instructorAddress } = this.config;
    if (!riderAddress || !instructorAddress) {
      console.warn("[RewardsEngine] Yellow mode requires wallet addresses");
      return;
    }

    try {
      this.channel = await openRewardChannel(
        riderAddress,
        instructorAddress,
        this.config.classId as `0x${string}`,
        BigInt(0),
      );

      this.streamTimerId = setInterval(() => {
        if (!this.lastTelemetry || !this.channel || !isChannelOpen()) return;

        const sequence = getNextSequence();
        const newAccumulated = calculateAccumulatedReward(
          { heartRate: this.lastTelemetry.heartRate, power: this.lastTelemetry.power },
          { heartRate: 0, power: 0, timestamp: this.lastTelemetry.timestamp },
          this.state.accumulatedReward,
        );
        this.state.accumulatedReward = newAccumulated;
        this.syncState();

        if (isClearNodeConnected()) {
          submitState(
            this.channel.id as `0x${string}`,
            riderAddress,
            newAccumulated,
            sequence,
            { ...this.lastTelemetry },
            this.channel.participants || [riderAddress, instructorAddress],
          ).catch((err) => console.warn("[RewardsEngine] ClearNode update failed:", err));
        }

        if (this.config.signUpdate) {
          this.config.signUpdate({
            channelId: this.channel.id,
            classId: this.config.classId,
            rider: riderAddress,
            instructor: instructorAddress,
            timestamp: Date.now(),
            sequence,
            accumulatedReward: newAccumulated,
            heartRate: this.lastTelemetry.heartRate,
            power: this.lastTelemetry.power,
          }).catch((err) => console.warn("[RewardsEngine] signUpdate failed:", err));
        }
      }, 10_000);
    } catch (err) {
      console.warn("[RewardsEngine] Yellow channel open failed:", err);
    }
  }

  private startSimulated(): void {
    this.state.active = true;
    this.state.streamStatus = "streaming";
    this.syncState();

    let ticks = 0;
    this.simulatedTimerId = setInterval(() => {
      ticks++;
      this.state.simulatedSpin = parseFloat((ticks * 0.1).toFixed(1));
      this.syncState();
      this.bus.emit("rewards:tick", { accumulated: BigInt(Math.floor(this.state.simulatedSpin * 1e18)) });
    }, 1000);
  }

  async finalize(summary: RideSummary): Promise<void> {
    this.state.active = false;
    this.state.streamStatus = "finalized";

    if (this.config.mode === "yellow-stream" && this.channel) {
      try {
        await closeRewardChannel(this.state.accumulatedReward);
      } catch (err) {
        console.warn("[RewardsEngine] Yellow channel close failed:", err);
      }
    }

    if (this.config.mode === "zk-batch" && this.batchAccumulator && this.config.settleOnChain) {
      try {
        const zkInput = prepareZKInputFromBatch(
          this.batchAccumulator,
          this.config.classId,
          this.config.riderAddress ?? "guest",
          180,
        );
        const prover = getProver();
        const proof = await prover.proveEffortThreshold(
          zkInput.heartRate,
          zkInput.threshold,
          zkInput.classId,
          zkInput.riderId,
          zkInput.duration,
        );
        await this.config.settleOnChain({ proof, summary });
      } catch (err) {
        console.warn("[RewardsEngine] ZK finalize failed:", err);
      }
    }

    this.syncState();
    this.bus.emit("rewards:finalized", {});
  }

  stop(): void {
    if (this.simulatedTimerId) { clearInterval(this.simulatedTimerId); this.simulatedTimerId = null; }
    if (this.streamTimerId) { clearInterval(this.streamTimerId); this.streamTimerId = null; }
  }

  dispose(): void {
    this.stop();
    if (this.unsubTelemetry) { this.unsubTelemetry(); this.unsubTelemetry = null; }
    this.batchAccumulator = null;
    this.channel = null;
  }

  get stateValue(): RewardEngineState {
    return this.state;
  }

  get batchAccumulatorValue(): BatchAccumulator | null {
    return this.batchAccumulator;
  }

  private syncState(): void {
    useRideStore.setState({ rewardState: { ...this.state } });
  }
}
