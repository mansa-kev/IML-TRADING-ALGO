import tailwindcss from '@tailwindcss/vite';
import react from '@vitejs/plugin-react';
import path from 'path';
import {defineConfig} from 'vite';
import {spawn} from 'child_process';

export default defineConfig(() => {
  return {
    plugins: [
      react(), 
      tailwindcss(),
      {
        name: 'start-backend',
        configureServer(server) {
          console.log('[start-backend] Spawning Express backend on port 3001...');
          const backend = spawn('npx', ['tsx', 'src/server.ts'], {
            stdio: 'inherit',
            shell: true,
            env: { ...process.env, PORT: '3001', NODE_ENV: 'development' }
          });
          
          server.httpServer?.on('close', () => {
            console.log('[start-backend] Shutting down Express backend...');
            backend.kill();
          });
        }
      }
    ],
    resolve: {
      alias: {
        '@': path.resolve(__dirname, '.'),
      },
    },
    server: {
      port: 3000,
      host: '0.0.0.0',
      proxy: {
        '/api': {
          target: 'http://127.0.0.1:3001',
          changeOrigin: true,
        },
      },
      // HMR is disabled in AI Studio via DISABLE_HMR env var.
      hmr: process.env.DISABLE_HMR !== 'true',
      // Disable file watching when DISABLE_HMR is true to save CPU during agent edits.
      watch: process.env.DISABLE_HMR === 'true' ? null : {},
    },
  };
});
