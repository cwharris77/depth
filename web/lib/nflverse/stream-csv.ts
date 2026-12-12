// Streams a remote CSV through `parseCsvStream` without holding the file in memory.

import { parseCsvStream } from './csv';

// `stream: true` lets TextDecoder hold back a partial multi-byte UTF-8 sequence split
// across chunk boundaries, decoding it once the rest arrives instead of corrupting it.
async function* textChunks(body: ReadableStream<Uint8Array>): AsyncGenerator<string> {
  const reader = body.getReader();
  const decoder = new TextDecoder();
  for (;;) {
    const { done, value } = await reader.read();
    if (done) {
      const tail = decoder.decode();
      if (tail) yield tail;
      return;
    }
    yield decoder.decode(value, { stream: true });
  }
}

/** `onHeader` runs before the first row, so a header check can throw before any fold. */
export async function streamCsv(
  url: string,
  onRow: (row: Record<string, string>) => void,
  onHeader?: (header: string[]) => void
): Promise<void> {
  const res = await fetch(url);
  if (!res.ok || !res.body) throw new Error(`${res.status} ${url}`);
  await parseCsvStream(textChunks(res.body), onRow, onHeader);
}
