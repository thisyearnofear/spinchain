import { EventBus } from "./event-bus";
import type { TelemetrySnapshot, CoachingConfig, AILogEntry, ReasonerState, SocialEvent } from "./types";
import { useCoachingStore } from "@/app/stores/coaching-store";
import type { IntervalPhase, WorkoutInterval } from "@/app/lib/workout-plan";
import { getCurrentInterval, getIntervalProgress, getIntervalRemaining } from "@/app/lib/workout-plan";
import { getAIService } from "@/app/lib/ai-service";

interface CoachingSnapshot {
  heartRate: number;
  power: number;
  cadence: number;
  effort: number;
}

export class CoachingEngine {
  private bus: EventBus;
  private config: CoachingConfig;
  private latestTelemetry: CoachingSnapshot = { heartRate: 0, power: 0, cadence: 0, effort: 0 };
  private currentIntervalIndex = -1;
  private currentInterval: WorkoutInterval | null = null;
  private elapsedSeconds = 0;

  private reasoningTimerId: ReturnType<typeof setInterval> | null = null;
  private socialTimerId: ReturnType<typeof setInterval> | null = null;
  private hapticTimerId: ReturnType<typeof setInterval> | null = null;
  private countdownTimerId: ReturnType<typeof setInterval> | null = null;
  private messageTimerId: ReturnType<typeof setTimeout> | null = null;

  private socialIdCounter = 0;
  private lastSpokenBeat: string | null = null;
  private cadenceDriftMs = 0;
  private lastCadenceCheckMs = Date.now();
  private lastDriftNudgeTarget: string | null = null;

  private unsubTelemetry: (() => void) | null = null;

  constructor(bus: EventBus, config: CoachingConfig) {
    this.bus = bus;
    this.config = config;

    useCoachingStore.setState({
      agentName: config.agentName,
      personality: config.personality,
    });
  }

  start(): void {
    this.unsubTelemetry = this.bus.on("telemetry:committed", (snapshot) => {
      this.latestTelemetry = {
        heartRate: snapshot.heartRate,
        power: snapshot.power,
        cadence: snapshot.cadence,
        effort: snapshot.effort,
      };
    });

    if (this.config.aiActive) {
      this.reasoningTimerId = setInterval(() => this.runReasoning(), 20_000);
      this.socialTimerId = setInterval(() => this.runSocialAgency(), 45_000);
    }

    this.hapticTimerId = setInterval(() => this.runCadenceHaptics(), 1000);
    this.countdownTimerId = setInterval(() => this.runCountdownCheck(), 500);
  }

  updateElapsedTime(seconds: number): void {
    this.elapsedSeconds = seconds;

    if (!this.config.workoutPlan) return;

    const plan = this.config.workoutPlan;
    const index = getCurrentInterval(plan.intervals, seconds);

    if (index !== this.currentIntervalIndex && index >= 0 && index < plan.intervals.length) {
      this.currentIntervalIndex = index;
      this.currentInterval = plan.intervals[index];

      this.bus.emit("interval:changed", {
        index,
        phase: plan.intervals[index].phase,
        interval: plan.intervals[index],
      });

      if (plan.intervals[index].coachCue) {
        this.emitMessage(plan.intervals[index].coachCue!, "interval_cue");
      }
    }
  }

  private async runReasoning(): Promise<void> {
    if (!this.config.aiActive) return;

    const { heartRate, power } = this.latestTelemetry;
    if (heartRate === 0 && power === 0) return;

    try {
      const ai = getAIService({ preferredProvider: "gemini" });
      const decision = await ai.agentReasoning(
        this.config.agentName,
        this.config.personality,
        {
          telemetry: {
            avgBpm: heartRate,
            resistance: 0,
            duration: this.elapsedSeconds,
          },
          market: this.config.marketStats,
          recentDecisions: useCoachingStore.getState().thoughtLog.slice(-5),
        },
      );

      const reasonerState: ReasonerState = {
        thoughtProcess: decision.thoughtProcess,
        action: decision.action,
        confidence: decision.confidence,
        emotion: decision.emotion ?? this.deriveEmotion(),
        timestamp: Date.now(),
      };

      useCoachingStore.setState({ lastDecision: reasonerState });
      useCoachingStore.getState().addThought(decision.thoughtProcess);

      if (decision.action) {
        const log: AILogEntry = {
          type: "action",
          message: decision.action,
          timestamp: Date.now(),
          confidence: decision.confidence,
        };
        useCoachingStore.getState().addLog(log);
        this.emitMessage(decision.action, "ai_reasoning");
      }
    } catch {
      const thought = this.analyzeTelemetry();
      if (thought) {
        this.emitMessage(thought, "deterministic_fallback");
      }
    }
  }

  private runSocialAgency(): void {
    if (!this.config.aiActive) return;

    const { power, effort } = this.latestTelemetry;
    if (power < 50 && effort < 200) return;

    const id = String(++this.socialIdCounter);
    const event: SocialEvent = {
      id,
      type: power > 300 ? "high_five" : "recommendation",
      message:
        power > 300
          ? `Great power output: ${Math.round(power)}W!`
          : "Try pushing a bit harder on the next interval!",
      timestamp: Date.now(),
      from: this.config.agentName,
    };
    useCoachingStore.getState().addSocialEvent(event);
  }

  private runCadenceHaptics(): void {
    if (!this.currentInterval?.targetRpm) return;

    const targetMin = this.currentInterval.targetRpm[0];
    if (this.latestTelemetry.cadence < targetMin) {
      const intervalMs = Math.max(60, Math.round(60000 / targetMin));
      navigator.vibrate?.(10);
      void intervalMs;
    }
  }

  private runCountdownCheck(): void {
    if (!this.config.workoutPlan || !this.currentInterval) return;

    const remaining = getIntervalRemaining(this.config.workoutPlan.intervals, this.elapsedSeconds);
    if (remaining !== null && remaining <= 5 && remaining > 0) {
      this.bus.emit("coaching:sound", { type: "countdown" });
    }
  }

  handleHighFive(riderId: string): void {
    const event: SocialEvent = {
      id: String(++this.socialIdCounter),
      type: "high_five",
      message: `High five returned to ${riderId}!`,
      timestamp: Date.now(),
    };
    useCoachingStore.getState().addSocialEvent(event);
  }

  private analyzeTelemetry(): string | null {
    const { heartRate, power, cadence } = this.latestTelemetry;
    if (heartRate === 0 && power === 0) return null;

    if (heartRate > 180) return `Heart rate is high at ${heartRate} BPM — consider easing back.`;
    if (this.currentInterval?.phase === "sprint" && power < 200) return "Sprint phase — push the power up!";
    if (cadence > 0 && this.currentInterval?.targetRpm && cadence < this.currentInterval.targetRpm[0]) {
      return `Cadence below target — aim for ${this.currentInterval.targetRpm[0]}+ RPM.`;
    }
    return null;
  }

  private deriveAction(thought: string): string | undefined {
    if (thought.includes("easing back")) return "Recovery suggestion";
    if (thought.includes("push")) return "Effort encouragement";
    if (thought.includes("Cadence")) return "Cadence correction";
    return undefined;
  }

  private deriveEmotion(): "calm" | "focused" | "intense" | "celebratory" {
    if (!this.currentInterval) return "calm";
    switch (this.currentInterval.phase) {
      case "sprint": return "intense";
      case "interval": return "focused";
      case "recovery":
      case "cooldown": return "calm";
      default: return "focused";
    }
  }

  private emitMessage(text: string, source: string): void {
    if (this.messageTimerId) clearTimeout(this.messageTimerId);

    useCoachingStore.setState({ lastMessage: text });
    this.bus.emit("coaching:message", { text, source });

    this.messageTimerId = setTimeout(() => {
      useCoachingStore.setState({ lastMessage: null });
    }, 8000);
  }

  stop(): void {
    this.clearTimers();
  }

  dispose(): void {
    this.clearTimers();
    if (this.unsubTelemetry) {
      this.unsubTelemetry();
      this.unsubTelemetry = null;
    }
  }

  private clearTimers(): void {
    if (this.reasoningTimerId) { clearInterval(this.reasoningTimerId); this.reasoningTimerId = null; }
    if (this.socialTimerId) { clearInterval(this.socialTimerId); this.socialTimerId = null; }
    if (this.hapticTimerId) { clearInterval(this.hapticTimerId); this.hapticTimerId = null; }
    if (this.countdownTimerId) { clearInterval(this.countdownTimerId); this.countdownTimerId = null; }
    if (this.messageTimerId) { clearTimeout(this.messageTimerId); this.messageTimerId = null; }
  }
}
