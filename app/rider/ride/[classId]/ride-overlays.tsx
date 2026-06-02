"use client";

import { useRideStore } from "@/app/stores/ride-store";
import { RiderSocialFeed } from "@/app/components/features/ride/social-feed";
import { CoachMessageOverlay } from "@/app/components/features/ride/coach-message-overlay";
import { SettlementStream } from "@/app/components/features/ride/settlement-stream";
import { getCurrentInterval } from "@/app/lib/workout-plan";

export function RideOverlays() {
  const isRiding = useRideStore((s) => s.isRiding);
  const workoutPlan = useRideStore((s) => s.workoutPlan);
  const elapsedTime = useRideStore((s) => s.elapsedTime);
  const rewardState = useRideStore((s) => s.rewardState);

  const currentIntervalIndex = workoutPlan
    ? getCurrentInterval(workoutPlan.intervals, elapsedTime)
    : -1;
  const currentInterval = workoutPlan && currentIntervalIndex >= 0
    ? workoutPlan.intervals[currentIntervalIndex] ?? null
    : null;

  return (
    <>
      <RiderSocialFeed />

      <SettlementStream
        isActive={
          isRiding &&
          rewardState.mode === "yellow-stream" &&
          rewardState.active
        }
        accumulated={Number(rewardState.accumulatedReward)}
        rate={0}
      />

      <CoachMessageOverlay />

      {isRiding && currentInterval?.phase === "sprint" && (
        <div className="absolute inset-0 pointer-events-none rounded-none border-4 border-red-500/60 animate-pulse" />
      )}
    </>
  );
}
