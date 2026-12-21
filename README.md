# SPECTRUM OS

A role-aware operations workspace for Spectrum teams.

## Stack
React, TypeScript, Vite, Supabase Auth, PostgreSQL, Edge Functions and Row Level Security.

## Local setup
1. Use Node.js 20 or newer.
2. Copy .env.example to .env.local and add the Supabase project URL and public anon/publishable key.
3. Run supabase/schema.sql in the Supabase SQL Editor on a fresh project.
4. Deploy the Edge Functions: login-account, activate-account and create-invite.
5. Configure Edge Function secrets: SUPABASE_URL, SUPABASE_ANON_KEY and SUPABASE_SERVICE_ROLE_KEY. The service-role key belongs only in Supabase Edge Function secrets, never in Vite or browser code.
6. Provision the first executive account through a trusted one-time admin process. The invite function is restricted to existing Chairman/Vice Chairman profiles.
7. Run npm install, then npm run dev.

## Account lifecycle
An executive administrator creates an invitation for a specific full name, unique access code, role and team. The raw one-time invitation token is returned only at creation; only its SHA-256 hash is stored. The invited person activates the account with the access code, token and a new password. Thereafter they sign in with their access code and password. The access code must identify one individual (for example, a person's name plus the shared role suffix); a suffix alone such as RE0 is not unique.

## Deployment
Build command: npm run build; output directory: dist. Configure VITE_SUPABASE_URL and VITE_SUPABASE_ANON_KEY in your host. Deploy the Supabase Edge Functions separately using the Supabase CLI.

## Security notes
Never expose the Supabase service-role key in the browser. Provision roles and team assignments only through trusted server-side processes. Passwords are handled by Supabase Auth; this app does not inspect or compare users' passwords. Review RLS policies and run authorization tests before adding real member data.

## Current implementation scope
The current slice includes role-aware navigation, overview metrics, team-scoped task listing/status updates, member directory, projects/events views, shared Logistics workspace, access-code login and invitation activation backend. The invitation creation backend is implemented; an executive-facing invitation management screen, task assignment/submission workflows, storage, excuse review UI, full CRUD, notifications, audit logging and end-to-end authorization tests remain follow-on work. This repository is not production-certified yet.
