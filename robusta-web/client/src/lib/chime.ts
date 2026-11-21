/**
 * The "new ticket" sound for the Live orders board, synthesised with Web Audio
 * so there is no sound file to ship or cache.
 *
 * Browsers keep audio muted until the page has had a click or key press. The
 * context is created (or resumed) on the first one, so any tap on the board
 * unlocks it; the board's sound button does the same thing on purpose, and is
 * also how staff mute it.
 */
export type SoundState = 'locked' | 'on' | 'muted';

const MUTE_KEY = 'robusta:board-muted';

let ctx: AudioContext | null = null;
let muted = readMuted();
const listeners = new Set<() => void>();

function readMuted(): boolean {
  try {
    return localStorage.getItem(MUTE_KEY) === '1';
  } catch {
    return false;
  }
}

function writeMuted(value: boolean): void {
  try {
    if (value) localStorage.setItem(MUTE_KEY, '1');
    else localStorage.removeItem(MUTE_KEY);
  } catch {
    // Private mode or blocked storage: the choice just lasts until reload.
  }
}

function notify(): void {
  listeners.forEach((l) => l());
}

function unlock(): void {
  if (!ctx) {
    ctx = new AudioContext();
    ctx.onstatechange = notify;
  }
  if (ctx.state === 'suspended') void ctx.resume();
}

if (typeof window !== 'undefined') {
  window.addEventListener('pointerdown', unlock, { passive: true });
  window.addEventListener('keydown', unlock);
}

export function getSoundState(): SoundState {
  if (muted) return 'muted';
  return ctx?.state === 'running' ? 'on' : 'locked';
}

/** For useSyncExternalStore. */
export function subscribeSound(listener: () => void): () => void {
  listeners.add(listener);
  return () => listeners.delete(listener);
}

/** Unmutes and unlocks audio, then plays the chime so staff hear what to listen for. */
export async function enableSound(): Promise<void> {
  muted = false;
  writeMuted(false);
  unlock();
  await ctx?.resume();
  notify();
  playNewOrderChime();
}

export function muteSound(): void {
  muted = true;
  writeMuted(true);
  notify();
}

/** Two rising notes, short and bright enough to hear over a milk steamer. */
export function playNewOrderChime(): void {
  if (muted || !ctx || ctx.state !== 'running') return;
  const start = ctx.currentTime;
  [
    { freq: 880, at: 0 },
    { freq: 1318.5, at: 0.16 },
  ].forEach(({ freq, at }) => {
    const osc = ctx!.createOscillator();
    const gain = ctx!.createGain();
    osc.type = 'sine';
    osc.frequency.value = freq;
    const t = start + at;
    gain.gain.setValueAtTime(0.0001, t);
    gain.gain.exponentialRampToValueAtTime(0.35, t + 0.02);
    gain.gain.exponentialRampToValueAtTime(0.0001, t + 0.45);
    osc.connect(gain).connect(ctx!.destination);
    osc.start(t);
    osc.stop(t + 0.5);
  });
}

const ALARM_EVERY_MS = 5_000;
let alarm: ReturnType<typeof setInterval> | null = null;

/**
 * Chimes now and every few seconds after, while app orders wait to be
 * accepted. Calling it again restarts the rhythm (a new order arrived); it
 * never stacks a second alarm. Mute and the browser's audio lock still apply.
 */
export function startPendingAlarm(): void {
  stopPendingAlarm();
  playNewOrderChime();
  alarm = setInterval(playNewOrderChime, ALARM_EVERY_MS);
}

export function stopPendingAlarm(): void {
  if (alarm) clearInterval(alarm);
  alarm = null;
}
