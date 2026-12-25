// İstemci kripto hataları. Mesaj İÇERİĞİ asla hata mesajına konmaz (sızıntı yok).
export class CryptoError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'CryptoError';
  }
}

// AEAD doğrulaması başarısız (yanlış anahtar, bozulmuş/oynanmış envelope, replay).
export class DecryptError extends CryptoError {
  constructor(message = 'decryption failed') {
    super(message);
    this.name = 'DecryptError';
  }
}
