import { resolve } from 'node:path';
import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

const API = 'http://localhost:4100';

export default defineConfig({
  plugins: [
    react(),
    {
      // So the owner app lives at /owner rather than /owner.html in dev. The
      // built site is two separate HTML entries either way.
      name: 'owner-entry-route',
      configureServer(server) {
        server.middlewares.use((req, _res, next) => {
          if (req.url === '/owner' || req.url === '/owner/') req.url = '/owner.html';
          next();
        });
      },
    },
  ],
  build: {
    rollupOptions: {
      // Two entries, two bundles: staff code never pulls in the owner panel.
      input: {
        staff: resolve(__dirname, 'index.html'),
        owner: resolve(__dirname, 'owner.html'),
      },
    },
  },
  server: {
    port: 5183,
    allowedHosts: true,
    proxy: {
      '/api': { target: API, changeOrigin: true },
      // Menu photos are served by the API, not by Vite — without this every
      // uploaded image 404s in development.
      '/uploads': { target: API, changeOrigin: true },
    },
  },
});
