# Damanah admin

The admin panel for Damanah: approvals, users, disputes, materials and labour pricing. Arabic and English, dark theme.

Built with Vite, React, TypeScript, Tailwind and shadcn/ui. Data comes from the Damanah API with React Query.

## Run it

```
npm install
npm run dev        # http://localhost:3000 (the API allows this origin)
```

The API address comes from `VITE_API_BASE_URL` or `REACT_APP_API_BASE_URL` (see `.env.production`). Without one it uses `http://localhost:5000`.

## Before committing

```
npm run build       # type check and production build into build/
npm run check:ar    # every English string has Arabic in src/lib/ar.ts
```

Deployed on Vercel from this folder (`vercel.json`: SPA rewrites and security headers).
