import { EventBus } from "./event-bus";
import type { SuiSessionStatus, TelemetrySnapshot } from "./types";
import { useRideStore } from "@/app/stores/ride-store";
import { Transaction } from "@mysten/sui/transactions";
import { SUI_CONFIG } from "@/app/config";

const MODULE_NAME = "spinsession";

interface SuiTelemetryPoint {
  hr: number;
  power: number;
  cadence: number;
}

export interface SuiEngineConfig {
  classId: string;
  walletConnected: boolean;
  riderAddress?: `0x${string}`;
  signAndExecute?: (txb: Transaction) => Promise<{ digest: string; success: boolean }>;
}

export class SuiEngine {
  private bus: EventBus;
  private config: SuiEngineConfig;
  private status: SuiSessionStatus = {
    active: false,
    sessionId: null,
    pendingBatches: 0,
    submittedBatches: 0,
    error: null,
  };
  private buffer: SuiTelemetryPoint[] = [];
  private flushTimerId: ReturnType<typeof setInterval> | null = null;
  private unsubTelemetry: (() => void) | null = null;
  private totalSubmitted = 0;

  constructor(bus: EventBus, config: SuiEngineConfig) {
    this.bus = bus;
    this.config = config;
  }

  async startSession(durationSeconds: number): Promise<boolean> {
    if (!this.config.walletConnected || !this.config.signAndExecute || !this.config.riderAddress) {
      return false;
    }

    try {
      const txb = new Transaction();
      
      txb.moveCall({
        target: `${SUI_CONFIG.packageId}::${MODULE_NAME}::create_session`,
        arguments: [
          txb.pure.string(this.config.classId),
          txb.pure.address(this.config.riderAddress),
          txb.pure.u64(durationSeconds),
          txb.pure.u64(Date.now()),
        ],
      });

      const result = await this.config.signAndExecute(txb);
      
      if (!result.success) {
        throw new Error("Session creation transaction failed");
      }

      this.status.active = true;
      this.status.sessionId = result.digest;
      this.syncStatus();

      this.unsubTelemetry = this.bus.on("telemetry:committed", (snapshot) => {
        this.queueTelemetry(snapshot);
      });

      this.flushTimerId = setInterval(() => this.flush(), 5000);

      this.bus.emit("sui:session-started", { sessionId: result.digest });

      return true;
    } catch (err) {
      this.status.error = err instanceof Error ? err.message : "Session creation failed";
      this.syncStatus();
      return false;
    }
  }

  private queueTelemetry(snapshot: TelemetrySnapshot): void {
    this.buffer.push({
      hr: snapshot.heartRate,
      power: snapshot.power,
      cadence: snapshot.cadence,
    });
    this.status.pendingBatches = this.buffer.length;
    this.syncStatus();

    if (this.buffer.length >= 50) {
      this.flush();
    }
  }

  private async flush(): Promise<void> {
    if (this.buffer.length === 0 || !this.config.signAndExecute || !this.status.sessionId) return;

    const batch = [...this.buffer];
    this.buffer = [];

    try {
      const txb = new Transaction();
      
      for (const point of batch) {
        txb.moveCall({
          target: `${SUI_CONFIG.packageId}::${MODULE_NAME}::update_telemetry`,
          arguments: [
            txb.pure.string(this.status.sessionId),
            txb.pure.u64(point.hr),
            txb.pure.u64(point.power),
            txb.pure.u64(point.cadence),
            txb.pure.u64(Date.now()),
          ],
        });
      }

      const result = await this.config.signAndExecute(txb);
      
      if (!result.success) {
        throw new Error("Telemetry update transaction failed");
      }

      this.totalSubmitted += batch.length;
      this.status.submittedBatches++;
      this.status.pendingBatches = 0;
      this.syncStatus();
    } catch (err) {
      this.buffer.unshift(...batch);
      this.status.error = err instanceof Error ? err.message : "Flush failed";
      this.syncStatus();
    }
  }

  async endSession(): Promise<void> {
    if (this.flushTimerId) {
      clearInterval(this.flushTimerId);
      this.flushTimerId = null;
    }
    await this.flush();

    if (this.config.signAndExecute && this.status.sessionId) {
      try {
        const txb = new Transaction();
        
        txb.moveCall({
          target: `${SUI_CONFIG.packageId}::${MODULE_NAME}::close_session`,
          arguments: [
            txb.pure.string(this.status.sessionId),
            txb.pure.u64(Date.now()),
          ],
        });

        await this.config.signAndExecute(txb);
        this.bus.emit("sui:session-ended", { sessionId: this.status.sessionId });
      } catch (err) {
        this.status.error = err instanceof Error ? err.message : "Session close failed";
        this.syncStatus();
      }
    }

    this.status.active = false;
    this.syncStatus();
  }

  dispose(): void {
    if (this.flushTimerId) {
      clearInterval(this.flushTimerId);
      this.flushTimerId = null;
    }
    if (this.unsubTelemetry) {
      this.unsubTelemetry();
      this.unsubTelemetry = null;
    }
    this.buffer = [];
  }

  get statusValue(): SuiSessionStatus {
    return this.status;
  }

  get totalSubmittedValue(): number {
    return this.totalSubmitted;
  }

  private syncStatus(): void {
    useRideStore.setState({ suiSessionStatus: { ...this.status } });
  }
}
