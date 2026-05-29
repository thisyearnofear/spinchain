"use client";

// Single, reusable hook for ALL Sui transactions
// DRY: Mirrors use-transaction pattern but for Sui Move calls
// CLEAN: Clear separation - EVM vs Sui transactions

import { useSignAndExecuteTransaction, useSuiClient } from "@mysten/dapp-kit";
import { useEffect, useCallback, useState, useRef } from "react";
import { Transaction } from "@mysten/sui/transactions";
import { useToast } from "@/app/components/ui/toast";
import { SUI_CONFIG } from "@/app/config";

interface UseSuiTransactionOptions {
  successMessage?: string;
  pendingMessage?: string;
  errorMessage?: string;
  onSuccess?: (result: { digest: string; effects?: unknown }) => void;
  onError?: (error: Error) => void;
}

interface UseSuiTransactionReturn {
  execute: (tx: Transaction) => Promise<boolean>;
  isPending: boolean;
  isSuccess: boolean;
  error: Error | null;
  digest: string | null;
}

/**
 * Unified Sui transaction handler
 * Following Core Principles:
 * - DRY: Single toast/error handling for all Sui txs
 * - CLEAN: Separated from EVM transaction logic
 * - MODULAR: Can be used by any Sui-related hook
 */
export function useSuiTransaction(
  options: UseSuiTransactionOptions = {}
): UseSuiTransactionReturn {
  const toast = useToast();
  const client = useSuiClient();
  const { mutate: signAndExecute, isPending, data, error, reset } = useSignAndExecuteTransaction();

  const [digest, setDigest] = useState<string | null>(null);
  const [isSuccess, setIsSuccess] = useState(false);
  const [lastError, setLastError] = useState<Error | null>(null);

  // Stabilize options and toast via refs to prevent execute/effects from
  // recreating on every render (which cascades into React #185 via
  // unstable suiQueueTelemetry → effect restart → state change loop).
  const optionsRef = useRef(options);
  optionsRef.current = options;
  const toastRef = useRef(toast);
  toastRef.current = toast;

  // Handle success
  useEffect(() => {
    if (data && !isSuccess) {
      setDigest(data.digest);
      setIsSuccess(true);

      toastRef.current.success(
        optionsRef.current.successMessage || "Transaction confirmed",
        undefined,
        {
          label: "View",
          onClick: () => {
            const explorerUrl = SUI_CONFIG.network === "testnet"
              ? `https://suiscan.xyz/testnet/tx/${data.digest}`
              : `https://suiscan.xyz/mainnet/tx/${data.digest}`;
            window.open(explorerUrl, "_blank");
          },
        }
      );

      optionsRef.current.onSuccess?.(data);
    }
  }, [data, isSuccess]);

  // Handle errors
  useEffect(() => {
    if (error && !lastError) {
      const err = error instanceof Error ? error : new Error(String(error));
      setLastError(err);
      setIsSuccess(false);

      const errorMsg = optionsRef.current.errorMessage || "Transaction failed";
      toastRef.current.error("Transaction Failed", err.message || errorMsg);

      optionsRef.current.onError?.(err);
    }
  }, [error, lastError]);

  const execute = useCallback(async (tx: Transaction): Promise<boolean> => {
    // Reset previous state
    setDigest(null);
    setIsSuccess(false);
    setLastError(null);
    reset();

    try {
      toastRef.current.loading(
        optionsRef.current.pendingMessage || "Confirm in Sui wallet",
        "Waiting for signature..."
      );

      return new Promise((resolve) => {
        signAndExecute(
          { transaction: tx as unknown as Parameters<typeof signAndExecute>[0]['transaction'] },
          {
            onSuccess: () => resolve(true),
            onError: () => resolve(false),
          }
        );
      });
    } catch (err) {
      const error = err instanceof Error ? err : new Error(String(err));
      setLastError(error);
      toastRef.current.error("Transaction Error", error.message);
      optionsRef.current.onError?.(error);
      return false;
    }
  }, [signAndExecute, reset]);

  return {
    execute,
    isPending,
    isSuccess,
    error: lastError,
    digest,
  };
}

export default useSuiTransaction;
