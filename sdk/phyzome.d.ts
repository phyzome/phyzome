// Types for window.phyzome. Optional: lay this file beside your code. The words on elements (data-dance) need no types.
interface PhyzomeMoment { time: number; beat: number; bar: number; section: string; progress: number }
interface Phyzome {
  play(options?: { song?: string; from?: string | number; loop?: boolean }): Promise<boolean>
  toggle(options?: { song?: string; from?: string | number; loop?: boolean }): Promise<boolean>
  stop(): void
  load(song?: string): Promise<unknown>
  readonly playing: boolean
  readonly state: 'rest' | 'wait' | 'play' | 'error'
  readonly still: boolean
  readonly parts: string[]
  readonly sections: { name: string; from: number; to: number; strong: boolean }[]
  now(): PhyzomeMoment | null
  level(part?: string): number
  hit(part?: string, fall?: number): number
  on(kind: 'frame', call: (moment: PhyzomeMoment & { on: number }) => void): () => void
  on(kind: 'note', part: string, call: (note: PhyzomeMoment & { part: string; strength: number; flash: boolean }) => void): () => void
  on(kind: 'section', call: (section: PhyzomeMoment & { name: string; strong: boolean }) => void): () => void
  on(kind: 'state', call: (state: 'rest' | 'wait' | 'play' | 'error') => void): () => void
  on(kind: 'end', call: () => void): () => void
  on(kind: 'error', call: (error: Error) => void): () => void
}
interface Window { phyzome?: Phyzome }
interface WindowEventMap { phyzome: Event }
declare var phyzome: Phyzome
