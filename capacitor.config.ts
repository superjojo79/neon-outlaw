import type { CapacitorConfig } from '@capacitor/cli';

const config: CapacitorConfig = {
  appId: 'io.github.superjojo79.neonoutlaw',
  appName: 'Neon Outlaw',
  webDir: 'dist',
  backgroundColor: '#0a0a0f',
  server: { androidScheme: 'https', cleartext: false },
  android: { allowMixedContent: false, webContentsDebuggingEnabled: false },
};
export default config;
