import { EventBus } from "./event-bus";
import type { MultiGhostState, GeoCoord } from "./types";
import {
  fetchGhostWithFallback,
  calculateGhostState,
  type GhostPerformance,
} from "@/app/lib/analytics/ghost-service";
import { useRideStore } from "@/app/stores/ride-store";

interface GhostDef {
  id: string;
  name: string;
  ghostType: "personal_best" | "leaderboard" | "instructor";
  targetPace: number;
}

const GHOST_DEFS: GhostDef[] = [
  { id: "pb", name: "Personal Best", ghostType: "personal_best", targetPace: 30 },
  { id: "leader", name: "Leaderboard", ghostType: "leaderboard", targetPace: 25 },
  { id: "instructor", name: "Instructor", ghostType: "instructor", targetPace: 22 },
];

export class SocialEngine {
  private bus: EventBus;
  private ghosts: MultiGhostState[] = [];
  private ghostPerformances: Map<string, GhostPerformance> = new Map();
  private updateTimerId: ReturnType<typeof setInterval> | null = null;
  private currentDistanceM = 0;
  private currentElapsedS = 0;
  private unsubTick: (() => void) | null = null;

  constructor(bus: EventBus) {
    this.bus = bus;
  }

  async start(config: {
    classId: string;
    routeCoordinates: GeoCoord[];
    riderAddress?: string;
    ghostBlobId?: string;
  }): Promise<void> {
    if (config.routeCoordinates.length === 0) return;

    const results = await Promise.allSettled(
      GHOST_DEFS.map((def) =>
        fetchGhostWithFallback(
          config.routeCoordinates,
          {
            classId: config.ghostBlobId ?? config.classId,
            riderAddress: config.riderAddress as `0x${string}` | undefined,
            routeBlobId: config.ghostBlobId,
            ghostType: def.ghostType,
          },
          def.targetPace,
        ),
      ),
    );

    results.forEach((result, i) => {
      if (result.status === "fulfilled" && result.value) {
        this.ghostPerformances.set(GHOST_DEFS[i].id, result.value);
        this.ghosts.push({
          id: GHOST_DEFS[i].id,
          name: GHOST_DEFS[i].name,
          leadLagTime: 0,
          distanceGap: 0,
          active: true,
          power: 0,
        });
      }
    });

    this.syncGhosts();

    this.unsubTick = this.bus.on("lifecycle:tick", ({ elapsed }) => {
      this.currentElapsedS = elapsed;
    });

    this.updateTimerId = setInterval(() => this.update(), 1000);
  }

  updatePosition(distanceM: number, elapsedS: number): void {
    this.currentDistanceM = distanceM;
    this.currentElapsedS = elapsedS;
  }

  private update(): void {
    let changed = false;

    for (const def of GHOST_DEFS) {
      const perf = this.ghostPerformances.get(def.id);
      if (!perf) continue;

      const ghost = calculateGhostState(
        perf.points,
        this.currentDistanceM,
        this.currentElapsedS,
      );

      const existing = this.ghosts.find((g) => g.id === def.id);
      if (!existing) continue;

      if (
        existing.leadLagTime !== ghost.leadLagTime ||
        existing.distanceGap !== ghost.distanceGap
      ) {
        existing.leadLagTime = ghost.leadLagTime;
        existing.distanceGap = ghost.distanceGap;
        changed = true;
      }
    }

    if (changed) this.syncGhosts();
  }

  stop(): void {
    if (this.updateTimerId) {
      clearInterval(this.updateTimerId);
      this.updateTimerId = null;
    }
  }

  dispose(): void {
    this.stop();
    if (this.unsubTick) {
      this.unsubTick();
      this.unsubTick = null;
    }
    this.ghosts = [];
    this.ghostPerformances.clear();
  }

  get ghostsValue(): MultiGhostState[] {
    return this.ghosts;
  }

  private syncGhosts(): void {
    useRideStore.setState({ multiGhostState: [...this.ghosts] });
  }
}
