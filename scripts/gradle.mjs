import { spawnSync } from 'node:child_process';
import { existsSync } from 'node:fs';
import { join } from 'node:path';

const task = process.argv[2];
if (!['assembleDebug', 'bundleRelease'].includes(task)) throw new Error('Unknown Android build task');
const win = process.platform === 'win32';
if (win && !process.env.ANDROID_HOME && process.env.LOCALAPPDATA) {
  const sdk = join(process.env.LOCALAPPDATA, 'Android', 'Sdk');
  if (existsSync(sdk)) process.env.ANDROID_HOME = sdk;
}
const result = spawnSync(win ? 'gradlew.bat' : './gradlew', [task], {
  cwd: new URL('../android/', import.meta.url), stdio: 'inherit', shell: win,
});
if (result.error) throw result.error;
process.exitCode = result.status ?? 1;
