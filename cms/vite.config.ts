import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

// Disajikan Worker di /fe/cms/ (Workers Static Assets, backend/cms-assets). Hasil build langsung ke sana.
export default defineConfig({
  base: '/fe/cms/',
  plugins: [react()],
  build: { outDir: '../backend/cms-assets/fe/cms', emptyOutDir: true },
});
