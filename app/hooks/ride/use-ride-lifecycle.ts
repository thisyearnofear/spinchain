"use client";

import { useRef, useEffect, useCallback } from "react";
import { useRideStore } from "@/app/stores/ride-store";

export interface UseRideLifecycleOptions {
  classData: { metadata?: { duration?: number } | null } | null;
  bleConnected: boolean;
  useSimulator: boolean;
}

/**
 * Ride lifecycle hook — writes directly to the Zustand store.
 *
 * Previously this hook owned local useState for isRiding, isStarting, etc.
 * and the orchestrator synced them to the store via effects. That created a
 * dual-source-of-truth where every store subscriber re-rendering the
 * orchestrator would re-fire the sync effects, contributing to React #185.
 *
 * Now the store IS the single source of truth; this hook only provides
 * refs (for synchronous reads in intervals/callbacks) and stable actions.
 */
export function useRideLifecycle({
  classData,
  bleConnected,
  useSimulator,
}: UseRideLifecycleOptions) {
  const store = useRideStore;

  // Read current values from store (targeted selectors — no object spread)
  const isRiding = useRideStore((s) => s.isRiding);
  const isStarting = useRideStore((s) => s.isStarting);
  const isExiting = useRideStore((s) => s.isExiting);
  const rideProgress = useRideStore((s) => s.rideProgress);
  const elapsedTime = useRideStore((s) => s.elapsedTime);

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
  // Uses ref reads + store writes — never triggers React re-render cascades.
  useEffect(() => {
    if (!isRiding || !classData || bleConnected || useSimulator) return;

    const interval = setInterval(() => {
      const prev = store.getState().elapsedTime;
      store.setState({ elapsedTime: prev + 1 });
    }, 1000);

    return () => clearInterval(interval);
  }, [isRiding, classData, bleConnected, useSimulator]);

  // Derive ride progress and auto-stop from elapsed time (separate effect)
  useEffect(() => {
    if (!isRiding || !classData) return;
    const duration = (classData.metadata?.duration || 45) * 60;
    const newProgress = Math.min((elapsedTime / duration) * 100, 100);
    store.setState({ rideProgress: newProgress });

    if (newProgress >= 100) {
      store.setState({ isRiding: false });
    }
  }, [isRiding, classData, elapsedTime]);

  return {
    isRiding,
    setIsRiding,
    isRidingRef,
    classDataRef,
    isStarting,
    setIsStarting,
    isExiting,
    setIsExiting,
    rideProgress,
    setRideProgress,
    elapsedTime,
    setElapsedTime,
    startRide,
    pauseRide,
    resetRide,
  };
}
