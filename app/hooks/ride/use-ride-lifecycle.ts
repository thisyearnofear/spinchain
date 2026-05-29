"use client";

import { useRef, useEffect, useCallback } from "react";
import { useRideStore } from "@/app/stores/ride-store";

export interface UseRideLifecycleOptions {
  classData: { metadata?: { duration?: number } | null } | null;
  bleConnected: boolean;
  useSimulator: boolean;
}

/**
 * Ride lifecycle hook — "render-less" architecture.
 *
 * CRITICAL DESIGN DECISION (React #185 fix):
 * This hook does NOT subscribe to the Zustand store via React selectors for
 * high-frequency values (elapsedTime, rideProgress). These change every second
 * during a ride, and subscribing to them would cause the orchestrator to
 * re-render 28+ hooks per second, accumulating render depth until React's
 * 50-update limit is hit.
 *
 * Instead:
 * - Low-frequency values (isRiding, isStarting, isExiting) use selectors
 *   (they change 2-3x per session, safe to trigger renders)
 * - High-frequency values (elapsedTime, rideProgress) are exposed as REFS ONLY
 * - The progress derivation uses store.subscribe() (outside React render cycle)
 * - Sub-components that need reactive elapsedTime/rideProgress subscribe directly
 */
export function useRideLifecycle({
  classData,
  bleConnected,
  useSimulator,
}: UseRideLifecycleOptions) {
  const store = useRideStore;

  // LOW-FREQUENCY: React selectors (safe — these change 2-3x per session)
  const isRiding = useRideStore((s) => s.isRiding);
  const isStarting = useRideStore((s) => s.isStarting);
  const isExiting = useRideStore((s) => s.isExiting);

  // HIGH-FREQUENCY: Refs only (NO selectors — avoids per-second orchestrator re-renders)
  const elapsedTimeRef = useRef(store.getState().elapsedTime);
  const rideProgressRef = useRef(store.getState().rideProgress);

  // Keep refs synced via store subscription (outside React render cycle)
  useEffect(() => {
    return store.subscribe((state) => {
      elapsedTimeRef.current = state.elapsedTime;
      rideProgressRef.current = state.rideProgress;
    });
  }, []);

  // Refs for synchronous reads in setInterval / callbacks
  const isRidingRef = useRef(false);
  isRidingRef.current = isRiding;

  const classDataRef = useRef(classData);
  useEffect(() => {
    classDataRef.current = classData;
  }, [classData]);

  // Stable setters that write directly to the store (no local state)
  const setIsRiding = useCallback((v: boolean) => {
    store.setState({ isRiding: v });
  }, []);
  const setIsStarting = useCallback((v: boolean) => {
    store.setState({ isStarting: v });
  }, []);
  const setIsExiting = useCallback((v: boolean) => {
    store.setState({ isExiting: v });
  }, []);
  const setRideProgress = useCallback((v: number) => {
    store.setState({ rideProgress: v });
  }, []);
  const setElapsedTime = useCallback(
    (v: number | ((prev: number) => number)) => {
      if (typeof v === "function") {
        const prev = store.getState().elapsedTime;
        store.setState({ elapsedTime: v(prev) });
      } else {
        store.setState({ elapsedTime: v });
      }
    },
    [],
  );

  // Actions
  const startRide = useCallback(() => {
    store.setState({
      isRiding: true,
      isStarting: false,
      rideProgress: 0,
      elapsedTime: 0,
    });
  }, []);

  const pauseRide = useCallback(() => {
    store.setState({ isRiding: false });
  }, []);

  const resetRide = useCallback(() => {
    store.setState({
      isRiding: false,
      isStarting: false,
      isExiting: false,
      rideProgress: 0,
      elapsedTime: 0,
    });
  }, []);

  // Simulate ride progress (only when BLE not connected and not using simulator)
  // Uses store.getState() reads + store writes — never triggers React re-renders.
  useEffect(() => {
    if (!isRiding || !classData || bleConnected || useSimulator) return;

    const interval = setInterval(() => {
      const prev = store.getState().elapsedTime;
      store.setState({ elapsedTime: prev + 1 });
    }, 1000);

    return () => clearInterval(interval);
  }, [isRiding, classData, bleConnected, useSimulator]);

  // Derive ride progress from elapsed time — via store.subscribe() so it
  // runs OUTSIDE React's render cycle (no depth accumulation).
  const classDataForProgressRef = useRef(classData);
  classDataForProgressRef.current = classData;

  useEffect(() => {
    return store.subscribe((state, prevState) => {
      // Only react to elapsedTime changes
      if (state.elapsedTime === prevState.elapsedTime) return;
      if (!state.isRiding) return;

      const cd = classDataForProgressRef.current;
      if (!cd) return;

      const duration = (cd.metadata?.duration || 45) * 60;
      const newProgress = Math.min(
        (state.elapsedTime / duration) * 100,
        100,
      );

      // Only write if value actually changed (avoid no-op setState)
      if (Math.abs(newProgress - state.rideProgress) > 0.001) {
        store.setState({ rideProgress: newProgress });
      }

      if (newProgress >= 100) {
        store.setState({ isRiding: false });
      }
    });
  }, []);

  return {
    // Low-frequency reactive values (safe for orchestrator to consume)
    isRiding,
    isStarting,
    isExiting,
    // High-frequency values as REFS (orchestrator reads synchronously, never re-renders)
    elapsedTimeRef,
    rideProgressRef,
    // Stable setters
    setIsRiding,
    setIsStarting,
    setIsExiting,
    setRideProgress,
    setElapsedTime,
    // Refs
    isRidingRef,
    classDataRef,
    // Actions
    startRide,
    pauseRide,
    resetRide,
  };
}
