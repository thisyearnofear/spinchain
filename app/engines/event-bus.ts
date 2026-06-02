import type { RideEvents } from "./types";

type Handler<T> = (data: T) => void;
type Unsubscribe = () => void;

export class EventBus {
  private listeners = new Map<string, Set<Handler<unknown>>>();

  emit<K extends keyof RideEvents>(event: K, data: RideEvents[K]): void {
    const handlers = this.listeners.get(event);
    if (!handlers) return;
    for (const handler of handlers) {
      try {
        (handler as Handler<RideEvents[K]>)(data);
      } catch (err) {
        console.error(`[EventBus] handler error for "${String(event)}":`, err);
      }
    }
  }

  on<K extends keyof RideEvents>(
    event: K,
    handler: Handler<RideEvents[K]>,
  ): Unsubscribe {
    if (!this.listeners.has(event)) {
      this.listeners.set(event, new Set());
    }
    const handlers = this.listeners.get(event)!;
    handlers.add(handler as Handler<unknown>);
    return () => handlers.delete(handler as Handler<unknown>);
  }

  dispose(): void {
    this.listeners.clear();
  }
}
