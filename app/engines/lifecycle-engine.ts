import { EventBus } from "./event-bus";
import { useRideStore } from "@/app/stores/ride-store";

export interface LifecycleConfig {
  classId: string;
  durationSeconds: number;
}

export class LifecycleEngine {
  private bus: EventBus;
  private timerId: ReturnType<typeof setInterval> | null = null;
  private config: LifecycleConfig | null = null;
  private unsubProgress: (() => void) | null = null;

  constructor(bus: EventBus) {
    this.bus = bus;
  }

  start(config: LifecycleConfig): void {
    this.config = config;
    useRideStore.setState({
      isRiding: true,
      isStarting: false,
      isExiting: false,
      rideProgress: 0,
      elapsedTime: 0,
    });

    this.bus.emit("ride:started", {
      classId: config.classId,
      duration: config.durationSeconds,
    });

    this.unsubProgress = useRideStore.subscribe((state: { elapsedTime: number; isRiding: boolean; rideProgress: number }, prev: { elapsedTime: number }) => {
      if (state.elapsedTime === prev.elapsedTime) return;
      if (!state.isRiding || !this.config) return;

      const progress = Math.min(
        (state.elapsedTime / this.config.durationSeconds) * 100,
        100,
      );

      if (Math.abs(progress - state.rideProgress) > 0.001) {
        useRideStore.setState({ rideProgress: progress });
      }

      this.bus.emit("lifecycle:tick", {
        elapsed: state.elapsedTime,
        progress,
      });

      if (progress >= 100) {
        this.bus.emit("lifecycle:complete", {});
        useRideStore.setState({ isRiding: false });
      }
    });
  }

  startSimulatedTimer(): void {
    this.stopSimulatedTimer();
    this.timerId = setInterval(() => {
      const prev = useRideStore.getState().elapsedTime;
      useRideStore.setState({ elapsedTime: prev + 1 });
    }, 1000);
  }

  stopSimulatedTimer(): void {
    if (this.timerId !== null) {
      clearInterval(this.timerId);
      this.timerId = null;
    }
  }

  pause(): void {
    this.stopSimulatedTimer();
    useRideStore.setState({ isRiding: false });
    this.bus.emit("ride:paused", {});
  }

  resume(): void {
    useRideStore.setState({ isRiding: true });
    this.bus.emit("ride:resumed", {});
  }

  stop(): { elapsed: number; progress: number } {
    this.stopSimulatedTimer();
    const state = useRideStore.getState();
    useRideStore.setState({ isRiding: false, isExiting: false });
    return { elapsed: state.elapsedTime, progress: state.rideProgress };
  }

  reset(): void {
    this.stopSimulatedTimer();
    useRideStore.setState({
      isRiding: false,
      isStarting: false,
      isExiting: false,
      rideProgress: 0,
      elapsedTime: 0,
    });
  }

  dispose(): void {
    this.stopSimulatedTimer();
    if (this.unsubProgress) {
      this.unsubProgress();
      this.unsubProgress = null;
    }
    this.config = null;
  }
}
