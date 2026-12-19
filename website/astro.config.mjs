import { defineConfig } from 'astro/config';
import { site, placeholders } from './src/site.config.mjs';

const missing = placeholders();
if (missing.length) {
  throw new Error(`[kastrel] Fill in these values in src/site.config.mjs before building: ${missing.join(', ')}`);
}
if (!site.downloadUrl) {
  console.warn('\n[kastrel] downloadUrl is empty: the site shows "Coming soon" instead of an App Store button.\n');
}

export default defineConfig({
  site: site.url,
  trailingSlash: 'always',
  build: { format: 'directory' },
});
