import { EventBus } from "./event-bus";
import {
  generateSpeech,
  generateSoundEffect,
  getAudioMixer,
  COACH_VOICES,
  WORKOUT_SOUNDS,
  AUDIO_PRIORITIES,
  DEFAULT_GAINS,
  type AudioMixer,
  type VoiceSettings,
} from "@/app/lib/elevenlabs";

export class AudioEngine {
  private bus: EventBus;
  private enabled = false;
  private mixer: AudioMixer | null = null;
  private ttsCallCount = 0;
  private readonly TTS_BUDGET = 20;
  private speechCache = new Map<string, ArrayBuffer>();
  private unsubSound: (() => void) | null = null;
  private unsubMessage: (() => void) | null = null;
  private layerCounter = 0;

  constructor(bus: EventBus) {
    this.bus = bus;
  }

  async enable(): Promise<void> {
    this.enabled = true;
    try {
      this.mixer = getAudioMixer();
      await this.mixer.initialize();
    } catch (err) {
      console.warn("[AudioEngine] mixer init failed:", err);
      this.mixer = null;
    }

    this.unsubSound = this.bus.on("coaching:sound", ({ type }) => {
      void this.playSound(type);
    });
    this.unsubMessage = this.bus.on("coaching:message", ({ text }) => {
      void this.speak(text);
    });
  }

  disable(): void {
    this.enabled = false;
    if (this.unsubSound) { this.unsubSound(); this.unsubSound = null; }
    if (this.unsubMessage) { this.unsubMessage(); this.unsubMessage = null; }
  }

  async playSound(type: string): Promise<void> {
    if (!this.enabled || !this.mixer) return;

    const prompt = (WORKOUT_SOUNDS as Record<string, string>)[type] ?? type;
    try {
      const buffer = await generateSoundEffect({ text: prompt });
      if (buffer.byteLength > 0) {
        const id = `sfx-${++this.layerCounter}`;
        await this.mixer.createLayer(id, buffer, "sfx", AUDIO_PRIORITIES.sfx);
        this.mixer.setLayerVolume(id, DEFAULT_GAINS.sfx);
        this.mixer.playLayer(id);
      }
    } catch (err) {
      console.warn("[AudioEngine] playSound failed:", err);
    }
  }

  async speak(text: string, emotion?: string): Promise<void> {
    if (!this.enabled || !this.mixer) return;
    if (this.ttsCallCount >= this.TTS_BUDGET) return;

    const cacheKey = `${text}:${emotion ?? "neutral"}`;
    let buffer = this.speechCache.get(cacheKey);

    if (!buffer) {
      try {
        const voiceId = COACH_VOICES[0]?.id ?? "default";
        const voiceSettings: VoiceSettings = {
          stability: 0.5,
          similarity_boost: 0.75,
          style: 0.5,
          use_speaker_boost: true,
        };
        buffer = await generateSpeech({ text, voice_id: voiceId, voice_settings: voiceSettings });
        if (buffer.byteLength > 0) {
          this.speechCache.set(cacheKey, buffer);
        }
      } catch (err) {
        console.warn("[AudioEngine] speak failed:", err);
        return;
      }
    }

    if (buffer && buffer.byteLength > 0) {
      this.ttsCallCount++;
      const id = `voice-${++this.layerCounter}`;
      await this.mixer.createLayer(id, buffer, "voice", AUDIO_PRIORITIES.voice);
      this.mixer.setLayerVolume(id, DEFAULT_GAINS.voice);
      this.mixer.playLayer(id);
    }
  }

  setMusicSpeed(factor: number): void {
    if (!this.enabled || !this.mixer) return;
    this.mixer.setLayerPlaybackRate("music", factor);
  }

  stopAll(): void {
    this.mixer?.stopAll();
  }

  dispose(): void {
    this.disable();
    this.stopAll();
    this.speechCache.clear();
    this.mixer?.dispose();
    this.mixer = null;
  }
}
