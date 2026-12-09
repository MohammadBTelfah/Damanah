import path from 'node:path'
import tailwindcss from '@tailwindcss/vite'
import react from '@vitejs/plugin-react'
import { defineConfig } from 'vite'

export default defineConfig({
  plugins: [react(), tailwindcss()],
  resolve: { alias: { '@': path.resolve(import.meta.dirname, 'src') } },
  // REACT_APP_ keeps the existing .env.production working
  envPrefix: ['VITE_', 'REACT_APP_'],
  // Vercel's project was set up for CRA, which builds into build/
  build: { outDir: 'build' },
  server: { port: 3000, strictPort: true },
})
