import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'
import { VitePWA } from 'vite-plugin-pwa'

export default defineConfig({
  plugins: [
    react(),
    VitePWA({
      registerType: 'autoUpdate',
      includeAssets: ['icon.svg', 'apple-touch-icon.png'],
      manifest: {
        name: "Ruby's Wardrobe",
        short_name: 'Wardrobe',
        description: 'Your closet, looks and lookbooks.',
        start_url: '/',
        display: 'standalone',
        orientation: 'portrait',
        background_color: '#ffffff',
        theme_color: '#ffffff',
        icons: [
          { src: 'icon-192.png', sizes: '192x192', type: 'image/png' },
          { src: 'icon-512.png', sizes: '512x512', type: 'image/png' },
          { src: 'icon-512.png', sizes: '512x512', type: 'image/png', purpose: 'maskable' },
        ],
      },
      workbox: {
        globPatterns: ['**/*.{js,css,html,svg,png,woff2}'],
        maximumFileSizeToCacheInBytes: 6 * 1024 * 1024,
        runtimeCaching: [
          {
            // Her cutouts, fetched from Supabase Storage through signed links.
            urlPattern: ({ url }) => url.pathname.includes('/storage/v1/object/'),
            handler: 'CacheFirst',
            options: {
              cacheName: 'cutouts',
              expiration: { maxEntries: 4000, maxAgeSeconds: 60 * 60 * 24 * 60 },
              cacheableResponse: { statuses: [0, 200] },
              plugins: [
                {
                  // Signed links change (their token); the file behind them
                  // does not, so cache by the path alone.
                  cacheKeyWillBeUsed: async ({ request }) => {
                    const url = new URL(request.url)
                    return url.origin + url.pathname
                  },
                },
              ],
            },
          },
          {
            // The background removal model, downloaded once.
            urlPattern: ({ url }) => url.hostname.includes('imgly'),
            handler: 'CacheFirst',
            options: { cacheName: 'lift-model', expiration: { maxEntries: 40 } },
          },
        ],
      },
    }),
  ],
})
