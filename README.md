# SPECTRUM OS

A role-aware operations workspace for Spectrum teams.

Stack: React, TypeScript, Vite, Supabase Auth, PostgreSQL and Row Level Security.

Local setup:
1. Use Node.js 20 or newer.
2. Copy .env.example to .env.local and add your Supabase project URL and public anon/publishable key.
3. Run supabase/schema.sql in the Supabase SQL Editor.
4. Provision Auth users and matching public.profiles rows through a trusted admin process.
5. Run npm install, then npm run dev.

Deployment: build command npm run build; output directory dist. Configure VITE_SUPABASE_URL and VITE_SUPABASE_ANON_KEY in your host.

Security: never expose the Supabase service-role key in the browser. Provision roles and team assignments only through a trusted server-side admin process.

Scope: first application slice includes authentication, role-aware navigation, overview metrics, task listing/status updates, member directory, projects/events views and shared Logistics workspace. Invite activation, storage workflows, excuse review UI, full CRUD, notifications, audit logging and end-to-end authorization tests remain to be implemented. This repository is not production-certified yet.
