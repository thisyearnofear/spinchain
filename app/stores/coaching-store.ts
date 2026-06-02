"use client";

import { create } from "zustand";
import type { AILogEntry, ReasonerState, SocialEvent } from "@/app/engines/types";

interface CoachingState {
  logs: AILogEntry[];
  lastMessage: string | null;
  lastDecision: ReasonerState | null;
  thoughtLog: string[];
  socialEvents: SocialEvent[];
  isListening: boolean;
  agentName: string;
  personality: "zen" | "drill-sergeant" | "data";

  setLogs: (logs: AILogEntry[]) => void;
  addLog: (log: AILogEntry) => void;
  setMessage: (msg: string | null) => void;
  setDecision: (decision: ReasonerState | null) => void;
  addThought: (thought: string) => void;
  setSocialEvents: (events: SocialEvent[]) => void;
  addSocialEvent: (event: SocialEvent) => void;
  setIsListening: (v: boolean) => void;
  setAgentConfig: (name: string, personality: "zen" | "drill-sergeant" | "data") => void;
  reset: () => void;
}

export const useCoachingStore = create<CoachingState>((set) => ({
  logs: [],
  lastMessage: null,
  lastDecision: null,
  thoughtLog: [],
  socialEvents: [],
  isListening: false,
  agentName: "Coach",
  personality: "zen",

  setLogs: (logs) => set({ logs }),
  addLog: (log) => set((s) => ({ logs: [...s.logs, log] })),
  setMessage: (msg) => set({ lastMessage: msg }),
  setDecision: (decision) => set({ lastDecision: decision }),
  addThought: (thought) => set((s) => ({ thoughtLog: [...s.thoughtLog, thought] })),
  setSocialEvents: (events) => set({ socialEvents: events }),
  addSocialEvent: (event) => set((s) => ({ socialEvents: [...s.socialEvents, event] })),
  setIsListening: (v) => set({ isListening: v }),
  setAgentConfig: (name, personality) => set({ agentName: name, personality }),
  reset: () =>
    set({
      logs: [],
      lastMessage: null,
      lastDecision: null,
      thoughtLog: [],
      socialEvents: [],
      isListening: false,
    }),
}));
