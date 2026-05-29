"use client";

/**
 * SuiStatusBadge — Subtle Sui connection indicator for the ride HUD.
 *
 * Shows real-time telemetry submission status:
 * - Connected but idle: total points submitted
 * - Pending data: count of points waiting to flush
 * - Submitting: brief animation during batch submission
 * - Disconnected: hidden entirely (graceful degradation)
 *
 * Core Principles:
 * - SUBTLE: No larger than a small badge, never blocks UI
 * - INFORMATIVE: Shows data flowing at a glance
 * - TRANSPARENT: Helps debug/test Sui integration
 */

import { motion } from "framer-motion";

interface SuiStatusBadgeProps {
  /** Whether a Sui wallet is connected. */
  isConnected: boolean;
  /** Whether a Sui session is currently active. */
  isSessionActive: boolean;
  /** Number of telemetry points waiting in the buffer. */
  pendingCount: number;
  /** Total telemetry points submitted this session. */
  totalSubmitted: number;
  /** Whether a batch submission is in-flight. */
  isSubmitting: boolean;
}

export function SuiStatusBadge({
  isConnected,
  isSessionActive,
  pendingCount,
  totalSubmitted,
  isSubmitting,
}: SuiStatusBadgeProps) {
  // Hide entirely when no Sui wallet or no session
  if (!isConnected) return null;

  // Determine visual state
  const hasPending = pendingCount > 0;

  // Colors: use a Sui-adjacent teal palette
  const dotColor = hasPending
    ? "text-cyan-400"
    : isSubmitting
      ? "text-cyan-300"
      : "text-cyan-500/60";

  const bgColor = hasPending || isSubmitting
    ? "bg-cyan-500/10"
    : "bg-cyan-500/5";

  const borderColor = hasPending || isSubmitting
    ? "border-cyan-500/25"
    : "border-cyan-500/10";

  return (
    <motion.div
      initial={{ opacity: 0, scale: 0.9 }}
      animate={{ opacity: 1, scale: 1 }}
      exit={{ opacity: 0, scale: 0.9 }}
      transition={{ duration: 0.2 }}
      className={`inline-flex items-center gap-1.5 px-2 py-1 rounded-full ${bgColor} border ${borderColor}`}
      title={
        isSessionActive
          ? `Sui: ${totalSubmitted} telemetry points submitted`
          : "Sui connected — awaiting session"
      }
    >
      {/* Animated dot */}
      <motion.span
        animate={
          hasPending
            ? { scale: [1, 1.3, 1] }
            : isSubmitting
              ? { scale: [1, 1.2, 1], opacity: [1, 0.6, 1] }
              : {}
        }
        transition={
          hasPending
            ? { duration: 1, repeat: Infinity }
            : isSubmitting
              ? { duration: 0.6, repeat: Infinity }
              : {}
        }
        className={`text-[10px] leading-none ${dotColor}`}
      >
        ●
      </motion.span>

      {/* Label — readable at a glance */}
      <span className="text-[11px] font-medium text-cyan-400/80 tracking-tight">
        {isSessionActive
          ? hasPending
            ? `${pendingCount} pending`
            : `${totalSubmitted} tx`
          : "Sui idle"}
      </span>
    </motion.div>
  );
}

export default SuiStatusBadge;
