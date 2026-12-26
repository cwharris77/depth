// @vitest-environment node
import { mkdir, mkdtemp, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import { MemoryStatFileTarget } from '../stat-files/targets';
import { ART_INDEX_KEY, listArtKeys, publishArt } from './publish';

let publicDir: string;

beforeEach(async () => {
  publicDir = await mkdtemp(join(tmpdir(), 'art-publish-'));
  await mkdir(join(publicDir, 'uniforms', 'views'), { recursive: true });
  await mkdir(join(publicDir, 'email'));
  await writeFile(join(publicDir, 'uniforms', 'manifest.json'), '{}');
  await writeFile(join(publicDir, 'uniforms', 'rams.webp'), 'rams');
  await writeFile(join(publicDir, 'uniforms', 'titans.webp'), 'titans');
  await writeFile(join(publicDir, 'uniforms', 'views', 'rams-front.webp'), 'front');
  await writeFile(join(publicDir, 'email', 'logo.png'), 'logo');
});

afterEach(async () => {
  await rm(publicDir, { recursive: true, force: true });
});

describe('art publish', () => {
  it('lists manifests after every file it can name', async () => {
    expect(await listArtKeys(publicDir)).toEqual([
      'email/logo.png',
      'uniforms/rams.webp',
      'uniforms/titans.webp',
      'uniforms/views/rams-front.webp',
      'uniforms/manifest.json',
    ]);
  });

  it('uploads each file with its headers, then only what changed', async () => {
    const target = new MemoryStatFileTarget();
    expect(await publishArt(target, publicDir)).toEqual({ uploaded: 5, skipped: 0 });
    expect(target.headersFor('uniforms/rams.webp')).toEqual({
      contentType: 'image/webp',
      cacheControl: 'public, max-age=3600',
    });
    expect(target.headersFor(ART_INDEX_KEY)?.cacheControl).toBe('no-store');

    await writeFile(join(publicDir, 'uniforms', 'rams.webp'), 'corrected');
    expect(await publishArt(target, publicDir)).toEqual({ uploaded: 1, skipped: 4 });
  });

  it('re-uploads a file reverted after a publish that failed partway', async () => {
    const target = new MemoryStatFileTarget();
    await publishArt(target, publicDir);
    await writeFile(join(publicDir, 'uniforms', 'rams.webp'), 'corrected');
    await writeFile(join(publicDir, 'uniforms', 'titans.webp'), 'corrected');
    const put = target.put.bind(target);
    target.put = async (key, body, headers) => {
      if (key === 'uniforms/titans.webp') throw new Error('upload failed');
      await put(key, body, headers);
    };
    await expect(publishArt(target, publicDir)).rejects.toThrow('upload failed');

    target.put = put;
    await writeFile(join(publicDir, 'uniforms', 'rams.webp'), 'rams');
    await writeFile(join(publicDir, 'uniforms', 'titans.webp'), 'titans');
    await publishArt(target, publicDir);
    expect(Buffer.from((await target.get('uniforms/rams.webp'))!).toString()).toBe('rams');
  });

  it('refuses a file type it has no content type for, before uploading anything', async () => {
    await writeFile(join(publicDir, 'uniforms', 'notes.txt'), 'x');
    const target = new MemoryStatFileTarget();
    await expect(publishArt(target, publicDir)).rejects.toThrow('uniforms/notes.txt');
    expect(target.keys()).toEqual([]);
  });
});
