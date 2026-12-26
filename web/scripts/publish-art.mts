// Usage: npm run art:publish -- --bucket <name>
// Credentials come from R2_ACCOUNT_ID, R2_ACCESS_KEY_ID and R2_SECRET_ACCESS_KEY.
import { fileURLToPath } from 'node:url';
import { publishArt } from '../lib/art-publish/publish';
import { r2StatFileTargetFromEnv } from '../lib/stat-files/targets';

const flag = process.argv.indexOf('--bucket');
const bucket = flag === -1 ? undefined : process.argv[flag + 1];
if (!bucket) {
  console.error('Usage: npm run art:publish -- --bucket <name>');
  process.exit(1);
}

const target = r2StatFileTargetFromEnv({ ...process.env, R2_BUCKET: bucket });
try {
  const counts = await publishArt(target, fileURLToPath(new URL('../public', import.meta.url)));
  console.log(`art publish to ${bucket}: ${counts.uploaded} uploaded, ${counts.skipped} unchanged`);
} finally {
  target.destroy();
}
