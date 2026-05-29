"use client";

/**
 * Sui Ride Session Hook
 *
 * Composite hook that manages the full Sui session lifecycle during a ride:
 * 1. createSession + joinSession on ride start
 * 2. queueTelemetry during ride (batched, auto-flushed every 5s)
 * 3. closeSession + flush on ride end
 *
 * Core Principle: ENHANCEMENT FIRST — extends the existing ride lifecycle
 * without modifying the core telemetry or reward hooks.
 */

import { useCallback, useRef, useState, useEffect, useMemo } from "react";
import { useCurrentAccount } from "@mysten/dapp-kit";
import { useSuiSession } from "./use-sui-session";
import { useSuiTelemetryBatch } from "./use-sui-telemetry-batch";

interface UseSuiRideSessionReturn {
  /** Create + join a Sui session. Returns true if successful. */
  startSession: (durationSeconds: number) => Promise<boolean>;
  /** Close the session and flush any remaining telemetry. */
  endSession: () => Promise<void>;
  /** Queue a telemetry point for batched submission. */
  queueTelemetry: (data: { hr: number; power: number; cadence: number }) => void;
  /** Force-flush the telemetry buffer immediately. */
  flushTelemetry: () => Promise<boolean>;
  /** Whether a Sui session is currently active (sessionId + statsObjectId set). */
  isSessionActive: boolean;
  /** Whether the session creation transaction is pending. */
  isCreating: boolean;
  /** Whether the join transaction is pending. */
  isJoining: boolean;
  /** Whether a Sui wallet is connected. */
  isConnected: boolean;
  /** Number of telemetry points waiting to be submitted. */
  pendingTelemetryCount: number;
  /** Total telemetry points submitted this session. */
  totalTelemetrySubmitted: number;
  /** Whether a batch submission is in-flight. */
  isSubmitting: boolean;
}

/**
 * Hook for managing a Sui session throughout a ride's lifecycle.
 *
 * Usage:
 * ```tsx
 * const suiSession = useSuiRideSession(classId);
 *
 * // On ride start:
 * await suiSession.startSession(3600); // 60 min
 *
 * // Queue telemetry during ride (batched, no gas per point):
 * suiSession.queueTelemetry({ hr: 145, power: 250, cadence: 85 });
 *
 * // On ride end:
 * await suiSession.endSession();
 * ```
 */
export function useSuiRideSession(classId: string): UseSuiRideSessionReturn {
  const account = useCurrentAccount();
  const {
    createSession,
    joinSession,
    closeSession,
    isCreating,
    isJoining,
    isConnected: sessionConnected,
  } = useSuiSession();

  const [sessionId, setSessionId] = useState<string | null>(null);
  const [statsObjectId, setStatsObjectId] = useState<string | null>(null);

  // Refs to avoid stale closures in callbacks
  const sessionIdRef = useRef<string | null>(null);
  const statsObjectIdRef = useRef<string | null>(null);
  sessionIdRef.current = sessionId;
  statsObjectIdRef.current = statsObjectId;

  // Batch telemetry hook — only starts submitting when both sessionId and statsObjectId are set
  const batchTelemetry = useSuiTelemetryBatch(sessionId, statsObjectId);

  // Stabilize batch functions via refs to prevent cascading callback instability
  const flushBufferRef = useRef(batchTelemetry.flushBuffer);
  flushBufferRef.current = batchTelemetry.flushBuffer;
  const queueTelemetryRef = useRef(batchTelemetry.queueTelemetry);
  queueTelemetryRef.current = batchTelemetry.queueTelemetry;

  const startSession = useCallback(
    async (durationSeconds: number): Promise<boolean> => {
      if (!account) {
        console.log("[SuiRideSession] No Sui wallet connected, skipping");
        return false;
      }

      console.log("[SuiRideSession] Creating Sui session...");

      // Step 1: Create the session
      const sid = await createSession(classId, durationSeconds);
      if (!sid) {
        console.warn("[SuiRideSession] Failed to create session on Sui");
        return false;
      }
      setSessionId(sid);

      // Step 2: Join the session as a rider (gets back a RiderStats object ID)
      const statsId = await joinSession(sid);
      if (!statsId) {
        console.warn("[SuiRideSession] Failed to join session on Sui");
        return false;
      }
      setStatsObjectId(statsId);

      console.log("[SuiRideSession] Session active:", {
        sessionId: sid,
        statsObjectId: statsId,
      });
      return true;
    },
    [account, classId, createSession, joinSession],
  );

  const endSession = useCallback(async (): Promise<void> => {
    const sid = sessionIdRef.current;
    if (!sid) {
      console.log("[SuiRideSession] No active session to close");
      return;
    }

    // Flush any remaining telemetry before closing
    await flushBufferRef.current();

    // Close the session on Sui
    await closeSession(sid);

    setSessionId(null);
    setStatsObjectId(null);
    console.log("[SuiRideSession] Session closed:", sid);
  }, [closeSession]);

  // Stable queue function that reads from ref
  const queueTelemetry = useCallback(
    (data: { hr: number; power: number; cadence: number }) => {
      queueTelemetryRef.current(data);
    },
    [],
  );

  const flushTelemetry = useCallback(
    () => flushBufferRef.current(),
    [],
  );

  return useMemo(() => ({
    startSession,
    endSession,
    queueTelemetry,
    flushTelemetry,
    isSessionActive: !!sessionId && !!statsObjectId,
    isCreating,
    isJoining,
    isConnected: !!account && sessionConnected,
    pendingTelemetryCount: batchTelemetry.pendingCount,
    totalTelemetrySubmitted: batchTelemetry.totalSubmitted,
    isSubmitting: batchTelemetry.isSubmitting,
  }), [
    startSession, endSession, queueTelemetry, flushTelemetry,
    sessionId, statsObjectId, isCreating, isJoining,
    account, sessionConnected,
    batchTelemetry.pendingCount, batchTelemetry.totalSubmitted, batchTelemetry.isSubmitting,
  ]);
}

export default useSuiRideSession;
