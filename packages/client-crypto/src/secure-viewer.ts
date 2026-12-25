// View-once secure viewer durum makinesi (CLIENT-side, transport/UI-agnostik).
// Kurallar:
//  - İlk açılış PASS; İKİNCİ açılış FAIL (view-once).
//  - TTL geçtiyse açılış FAIL → 'expired'.
//  - Capture (screenshot/recording/mirroring) veya app background → 'captured' (black overlay / locked).
//  - consume sonrası storage erişimi kapanır ('consumed').
//  - media key local memory dışında persist EDİLMEZ (bu sınıf anahtarı saklamaz — yalnız durum yönetir).

export type ViewerState = 'locked' | 'viewing' | 'captured' | 'consumed' | 'expired';

export class SecureMediaViewer {
  private _state: ViewerState = 'locked';
  private opened = false;

  constructor(private readonly expiresAtMs: number) {}

  get state(): ViewerState {
    return this._state;
  }

  /** İlk açılış. View-once: ikinci çağrı false. TTL geçtiyse 'expired' + false. */
  open(nowMs: number): boolean {
    if (nowMs >= this.expiresAtMs) {
      this._state = 'expired';
      return false;
    }
    if (this.opened) {
      return false; // view-once: ikinci açılış reddedilir
    }
    this.opened = true;
    this._state = 'viewing';
    return true;
  }

  /** Capture olayı → içerik karartılır (black). */
  onCaptureEvent(): void {
    if (this._state === 'viewing') this._state = 'captured';
  }

  /** App background / switcher → black/locked. */
  onBackground(): void {
    if (this._state === 'viewing') this._state = 'captured';
  }

  /** Görüntüleme bitti → consumed; storage erişimi kapanır. */
  consume(): void {
    if (this._state === 'viewing' || this._state === 'captured') this._state = 'consumed';
  }

  /** TTL/oda bitişi → expired. */
  expire(): void {
    this._state = 'expired';
  }
}
