"use client";

import { AnimatePresence, motion } from "framer-motion";
import { Sparkles } from "lucide-react";
import type { AppRouterInstance } from "next/dist/shared/lib/app-router-context.shared-runtime";
import { useRideStore } from "@/app/stores/ride-store";
import { useCoachingStore } from "@/app/stores/coaching-store";
import { RideCompletion } from "./ride-completion";
import { NoBikeModal } from "./no-bike-modal";
import { KeyboardShortcutOverlay } from "./keyboard-shortcut-overlay";
import { PedalSimulator } from "@/app/components/features/common/pedal-simulator";
import { DemoCompleteModal } from "@/app/components/features/common/demo-complete-modal";
import { RideTutorialOverlay, type TutorialStep } from "./ride-tutorial";
import { downloadTCX, type RideRecordPoint } from "@/app/lib/analytics/ride-recorder";
import type { EnhancedClassMetadata } from "@/app/lib/contracts";

interface RideModalsProps {
  isPracticeMode: boolean;
  isTrainingMode: boolean;
  classId: string;
  classData: { name: string; instructor: string; startTime?: number; metadata?: EnhancedClassMetadata | null } | null;
  practiceConfig: { name?: string; instructor?: string } | null;
  rewardsFormattedReward: string;
  handleClaimRewards: () => void;
  ridePointsRef: React.MutableRefObject<RideRecordPoint[]>;
  router: AppRouterInstance;
  onExitRide: () => void;
  onSimulatorMetrics: (m: {
    heartRate: number;
    power: number;
    cadence: number;
    speed: number;
    effort: number;
    distance?: number;
    timestamp?: number;
  }) => void;
  showTutorial: boolean;
  tutorialStep: TutorialStep;
  onNextTutorial: () => void;
  onDismissTutorial: () => void;
}

export function RideModals(props: RideModalsProps) {
  const rideProgress = useRideStore((s) => s.rideProgress);
  const isRiding = useRideStore((s) => s.isRiding);
  const elapsedTime = useRideStore((s) => s.elapsedTime);
  const telemetryAverages = useRideStore((s) => s.telemetryAverages);
  const bleConnected = useRideStore((s) => s.bleConnected);
  const useSimulator = useRideStore((s) => s.useSimulator);
  const rewardClaimStatus = useRideStore((s) => s.rewardClaimStatus);
  const completionSyncStatus = useRideStore((s) => s.completionSyncStatus);
  const completionPrimaryAction = useRideStore((s) => s.completionPrimaryAction);
  const showMilestone = useRideStore((s) => s.showMilestone);
  const showNoBikeModal = useRideStore((s) => s.showNoBikeModal);
  const showKeyboardHints = useRideStore((s) => s.showKeyboardHints);
  const showDemoModal = useRideStore((s) => s.showDemoModal);
  const demoStats = useRideStore((s) => s.demoStats);

  const agentName = useCoachingStore((s) => s.agentName);
  const personality = useCoachingStore((s) => s.personality);

  return (
    <>
      {/* Milestone Celebration Overlay */}
      <AnimatePresence>
        {showMilestone && (
          <motion.div
            initial={{ opacity: 0, scale: 0.5, y: 100 }}
            animate={{ opacity: 1, scale: 1, y: 0 }}
            exit={{ opacity: 0, scale: 1.5, filter: "blur(20px)" }}
            className="fixed inset-0 flex items-center justify-center z-[100] pointer-events-none"
          >
            <div className="relative">
              <div className="absolute inset-0 bg-indigo-500/40 blur-[120px] animate-pulse rounded-full scale-150" />
              <div className="relative bg-black/80 backdrop-blur-3xl border-2 border-indigo-500/50 rounded-[3rem] px-12 py-10 text-center shadow-[0_0_100px_rgba(99,102,241,0.4)]">
                <motion.div
                  animate={{ rotate: [0, -10, 10, -10, 10, 0] }}
                  transition={{ duration: 0.5, repeat: 2 }}
                  className="inline-block mb-4"
                >
                  <Sparkles className="w-16 h-16 text-indigo-400" />
                </motion.div>
                <h2 className="text-5xl font-black text-white tracking-tighter mb-2 italic uppercase">
                  {showMilestone.title}
                </h2>
                <p className="text-indigo-300 font-bold text-lg uppercase tracking-widest opacity-80">
                  {showMilestone.subtitle}
                </p>
              </div>
            </div>
          </motion.div>
        )}
      </AnimatePresence>

      {/* Completion Modal */}
      {rideProgress >= 100 && (
        <RideCompletion
          isPracticeMode={props.isPracticeMode}
          elapsedTime={elapsedTime}
          avgHeartRate={telemetryAverages.avgHr}
          avgPower={telemetryAverages.avgPower}
          avgEffort={telemetryAverages.avgEffort}
          telemetrySource={
            bleConnected ? "live-bike" : useSimulator ? "simulator" : "estimated"
          }
          onExit={props.onExitRide}
          onRideAgain={() => props.router.push(`/rider/ride/${props.classId}`)}
          onShare={() => {
            if (typeof window === "undefined") return;
            const spinText = props.isTrainingMode ? "Training Mode" : `${props.rewardsFormattedReward} SPIN`;
            const text = `Just finished ${props.classData?.name || "a SpinChain ride"} — ${telemetryAverages.avgEffort}/1000 effort, ${spinText}.`;
            if (navigator.share) {
              navigator.share({ title: "SpinChain Ride Complete", text, url: window.location.origin + "/rider/journey" }).catch(() => {});
              return;
            }
            navigator.clipboard.writeText(text).catch(() => {});
          }}
          onDeploy={props.isPracticeMode ? () => props.router.push("/instructor/builder") : undefined}
          onUpgrade={
            !props.isPracticeMode && !props.isTrainingMode
              ? () => props.router.push("/rider/journey?upgrade=analytics")
              : undefined
          }
          onClaimRewards={!props.isPracticeMode && !props.isTrainingMode ? props.handleClaimRewards : undefined}
          rewardClaimStatus={rewardClaimStatus ?? undefined}
          spinEarned={props.isTrainingMode ? "0" : props.rewardsFormattedReward}
          agentName={agentName}
          agentPersonality={personality || "data"}
          syncStatus={completionSyncStatus}
          primaryAction={completionPrimaryAction}
          onExportTCX={() => {
            downloadTCX(
              {
                id: props.classId,
                name: props.classData?.name || "SpinChain Ride",
                startTime: props.classData?.startTime ? props.classData.startTime * 1000 : Date.now(),
                instructor: props.classData?.instructor,
              },
              props.ridePointsRef.current,
            );
          }}
        />
      )}

      {/* No Bike Connected Modal */}
      <NoBikeModal
        open={showNoBikeModal}
        onEnableSimulator={() => {
          useRideStore.setState({ useSimulator: true, showNoBikeModal: false, showKeyboardHints: true, connectionHint: null });
          setTimeout(() => { props.onExitRide; }, 100);
        }}
        onDismiss={() => useRideStore.setState({ showNoBikeModal: false })}
      />

      {/* Keyboard Shortcut Overlay */}
      <KeyboardShortcutOverlay
        show={showKeyboardHints}
        onDismiss={() => useRideStore.setState({ showKeyboardHints: false })}
      />

      {/* Pedal Simulator */}
      {useSimulator && (
        <PedalSimulator
          isActive={isRiding}
          onMetricsUpdate={props.onSimulatorMetrics}
        />
      )}

      {/* Demo Complete Modal */}
      <DemoCompleteModal
        isOpen={showDemoModal}
        onClose={() => {
          useRideStore.setState({ showDemoModal: false });
          props.router.push("/rider");
        }}
        stats={demoStats}
      />

      {/* Onboarding Tutorial Overlay */}
      {props.showTutorial && (
        <RideTutorialOverlay
          step={props.tutorialStep}
          onNext={props.onNextTutorial}
          onDismiss={props.onDismissTutorial}
        />
      )}
    </>
  );
}
