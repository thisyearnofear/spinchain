import { EventBus } from "./event-bus";
import type { DeviceStatus, TelemetrySnapshot } from "./types";
import { useRideStore } from "@/app/stores/ride-store";
import { getUnifiedBleService, type UnifiedBleService } from "@/app/lib/mobile-bridge";
import type { FitnessMetrics, ConnectionStatus } from "@/app/lib/ble/types";

export class DeviceEngine {
  private bus: EventBus;
  private ble: UnifiedBleService | null = null;
  private status: DeviceStatus = { type: "none", connected: false, hint: null };

  constructor(bus: EventBus) {
    this.bus = bus;
  }

  async connectBLE(): Promise<void> {
    try {
      this.ble = getUnifiedBleService();
      this.setStatus({ type: "ble", connected: false, hint: "Scanning..." });

      this.ble.setCallbacks({
        onMetricsUpdate: (metrics: FitnessMetrics) => {
          this.bus.emit("telemetry:ingest", this.fitnessToTelemetry(metrics));
        },
        onStatusChange: (status) => {
          const connected = status === "connected";
          this.setStatus({
            type: "ble",
            connected,
            hint: connected ? null : status === "scanning" ? "Scanning..." : status,
          });
          useRideStore.setState({ bleConnected: connected });
          if (connected) {
            this.bus.emit("device:connected", this.status);
          } else {
            this.bus.emit("device:disconnected", {});
          }
        },
      });

      await this.ble.connect();
    } catch (err) {
      this.setStatus({
        type: "ble",
        connected: false,
        hint: err instanceof Error ? err.message : "Connection failed",
      });
    }
  }

  connectSimulator(): void {
    this.setStatus({ type: "simulator", connected: true, hint: null });
    useRideStore.setState({ useSimulator: true, bleConnected: false });
    this.bus.emit("device:connected", this.status);
  }

  connectKeyboard(): void {
    this.setStatus({ type: "keyboard", connected: true, hint: "Use keyboard to pedal" });
    useRideStore.setState({ useSimulator: true, bleConnected: false });
    this.bus.emit("device:connected", this.status);
  }

  ingestSimulatorMetrics(metrics: Partial<TelemetrySnapshot>): void {
    this.bus.emit("telemetry:ingest", metrics);
  }

  async setResistance(level: number): Promise<boolean> {
    if (!this.ble) return false;
    try {
      await this.ble.setResistance(level);
      return true;
    } catch {
      return false;
    }
  }

  disconnect(): void {
    if (this.ble) {
      this.ble.disconnect?.();
      this.ble = null;
    }
    this.setStatus({ type: "none", connected: false, hint: null });
    useRideStore.setState({ bleConnected: false, useSimulator: false });
    this.bus.emit("device:disconnected", {});
  }

  get statusValue(): DeviceStatus {
    return this.status;
  }

  private setStatus(status: DeviceStatus): void {
    this.status = status;
    useRideStore.setState({
      deviceStatus: status,
      connectionHint: status.hint,
    });
  }

  private fitnessToTelemetry(m: FitnessMetrics): Partial<TelemetrySnapshot> {
    return {
      heartRate: m.heartRate,
      power: m.power,
      cadence: m.cadence,
      speed: m.speed,
      distance: m.distance,
      resistance: m.resistance,
      wBal: m.wBal,
      wBalPercentage: m.wBalPercentage,
      currentGear: m.currentGear,
      gearRatio: m.gearRatio,
      timestamp: m.timestamp,
    };
  }

  dispose(): void {
    this.disconnect();
  }
}
