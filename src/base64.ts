const CHUNK_SIZE = 0x8000;

export function bytesOfBase64(base64: string): Uint8Array {
  return Uint8Array.from(atob(base64), character => character.charCodeAt(0));
}

/** In chunks: spreading a large array into `String.fromCharCode` overflows the call stack. */
export function base64OfBytes(bytes: Uint8Array): string {
  const chunks: string[] = [];

  for (let offset = 0; offset < bytes.length; offset += CHUNK_SIZE) {
    chunks.push(String.fromCharCode(...bytes.subarray(offset, offset + CHUNK_SIZE)));
  }

  return btoa(chunks.join(''));
}
