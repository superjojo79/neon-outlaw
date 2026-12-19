// Aperçu hors ligne indépendant de l'APK. Aucun serveur requis.
import { build } from 'vite';
import { mkdir, writeFile } from 'node:fs/promises';

const result = await build({
  build: {
    write: false,
    assetsInlineLimit: 3_000_000,
    modulePreload: false,
    rolldownOptions: { output: { codeSplitting: false } },
  },
});
const files = (Array.isArray(result) ? result : [result]).flatMap(r => r.output);
const html = files.find(f => f.fileName === 'index.html').source;
const code = files.filter(f => f.type === 'chunk');
const css = files.filter(f => f.fileName.endsWith('.css'));
const extra = files.filter(f => f.type === 'asset' && f.fileName !== 'index.html' && !f.fileName.endsWith('.css'));
if (code.length !== 1 || css.length !== 1 || extra.length > 0) throw Error('Ressources externes inattendues');
const page = html
  .replace(/<script type="module"[^>]*><\/script>/, () => '<script type="module">' + code[0].code.replaceAll('</script', '<\\/script') + '</script>')
  .replace(/<link rel="stylesheet"[^>]*>/, () => '<style>' + css[0].source + '</style>');
if (page.includes('src="/assets/') || page.includes('href="/assets/')) throw Error('Aperçu incomplet');
await mkdir('dist-preview', { recursive: true });
await writeFile('dist-preview/neon-outlaw.html', page);
