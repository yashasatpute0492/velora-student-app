# Velora — Make your college days flow.

**Velora** is a responsive web app for first-year college students. It brings together a student's daily class schedule, assignments, 24-hour deadline reminders, upcoming tests, unit-organized notes & syllabus topics, a focus timer with break reminders, and a personal weekly progress chart in one private, near-black and purple workspace.

---

## Stack

- **Frontend:** React 19, TypeScript, Vite, Tailwind CSS v4, Lucide Icons
- **Auth & Cloud Storage:** Supabase Auth + PostgreSQL with **Row Level Security (RLS)**
- **Testing:** Vitest

---

## Local Development Setup

### 1. Prerequisites
- **Node.js 18+** (LTS v22 recommended) and `npm`
- A free [Supabase](https://supabase.com) project (optional if you just want to explore the local **Demo Preview Mode**)

### 2. Install dependencies
```bash
npm install
```

### 3. Configure Supabase Database & Row Level Security (RLS)
1. Create a new project in the [Supabase Dashboard](https://supabase.com/dashboard).
2. Open **SQL Editor** in your Supabase project and run the full script in [`supabase/schema.sql`](./supabase/schema.sql).
   This creates:
   - `profiles` (student name, daily task/focus goals, focus & break timer lengths, plus automatic creation on sign-up)
   - `assignments`
   - `class_schedules`
   - `tests`
   - `notes`
   - `focus_sessions`
   - `routine_items`
   - **Row Level Security (RLS)** enabled on every private student table with `SELECT`, `INSERT`, `UPDATE`, and `DELETE` policies scoped strictly to `authenticated` users where `auth.uid() = user_id` (or `auth.uid() = id` on `profiles`). Unauthenticated visitors cannot read or modify any student records.
   - `hackathon_opportunities` — A **shared, read-only** directory table (separate from private student data) where verified Unstop hackathon listings and `last_checked_at` timestamps can be curated via SQL Editor or synced by an authorized server-side job. Authenticated students can `SELECT` active listings; they cannot modify shared listings.

### 4. Opportunities → Hackathons Data Source (Optional)
- No official public Unstop API is configured by default, and Velora never scrapes Unstop or invents fake listings.
- **Option A (Curated shared table):** Insert verified Unstop listings into `public.hackathon_opportunities` (see the commented template at the bottom of `supabase/schema.sql`).
- **Option B (Future authorized feed):** Set `VITE_OPPORTUNITIES_FEED_URL` in `.env.local` to a backend proxy / Supabase Edge Function returning normalized JSON listings (`title`, `organizer`, `registration_deadline`, `mode`, `eligibility`, `summary`, `unstop_url`, `last_checked_at`).
- When neither source has active listings, Velora displays an honest empty/setup state with a direct **Explore hackathons on Unstop** link.

### 5. Configure Supabase Authentication
1. In your Supabase project, go to **Authentication → Providers → Email** and ensure Email/Password sign-in is enabled.
2. Go to **Authentication → URL Configuration**:
   - Set **Site URL** to your local dev URL (`http://localhost:5173`) during testing, or your production deployment URL when live.
   - Add both `http://localhost:5173` and your production URL (e.g., `https://your-app.vercel.app`) to **Redirect URLs** so sign-up confirmation emails and **password reset** links redirect back cleanly.

### 6. Connect Environment Variables
1. Copy `.env.example` to `.env.local`:
   ```bash
   cp .env.example .env.local
   ```
2. In Supabase **Project Settings → API**, copy:
   - **Project URL** → `VITE_SUPABASE_URL`
   - **anon / public key** → `VITE_SUPABASE_ANON_KEY`

> **Security Note:** Never place a Supabase `service_role` secret key in `.env.local` or any `VITE_` variable. Only the public `anon` key belongs in browser code; RLS policies enforce per-student data isolation on the server.

### 7. Run Locally & Run Tests
On Windows, you can double-click **[`Open Velora.bat`](./Open%20Velora.bat)** in the project folder to start the Vite dev server automatically and open `http://localhost:5173/` in Chrome without typing commands. (The app requires the Vite server or an HTTPS deployment and does not run directly from `file://`.)

Or run manually from a terminal:
```bash
npm run dev      # Start Vite dev server at http://localhost:5173
npm test         # Run unit tests (date/urgency logic, reminders, weekly chart, streak, opportunities)
npm run build    # Type-check and build production bundle into dist/
```

---

## Deploying to Production

You can deploy Velora as a static SPA to any modern host:

### Option A: Vercel
1. Push this repository to GitHub/GitLab/Bitbucket.
2. Import the project in [Vercel](https://vercel.com) (Framework preset: **Vite**, Build Command: `npm run build`, Output Directory: `dist`).
3. Add environment variables in Vercel Project Settings:
   - `VITE_SUPABASE_URL`
   - `VITE_SUPABASE_ANON_KEY`
4. Deploy, then add your Vercel URL to Supabase **Authentication → URL Configuration → Redirect URLs**.

### Option B: Netlify / Cloudflare Pages
- **Build command:** `npm run build`
- **Publish / Output directory:** `dist`
- **Environment variables:** `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`
- Add a SPA fallback rule if needed (Netlify/Cloudflare serve `index.html` automatically if configured, or add `/* /index.html 200` in `_redirects`).

---

## Installing Velora as a PWA (Android & iPhone)

Once deployed to a public HTTPS URL (such as Vercel, Netlify, or Cloudflare Pages):

- **Android (Chrome / Edge / Samsung Internet):** Open the Velora HTTPS link, then tap **Install app** (from the browser prompt or the `⋮` menu → **Install app** / **Add to Home screen**).
- **iPhone / iPad (Safari):** Open the Velora HTTPS link in **Safari**, tap the **Share** button, and choose **Add to Home Screen** → **Add**.
- **Laptop / Desktop (Chrome / Edge):** Click the install icon in the address bar if you also want Velora in its own desktop window.

---

## Notes on Notifications & Privacy

- **In-App 24-Hour Reminders:** Always active inside the Dashboard and Assignments view for any assignment due within 24 hours or overdue.
- **Browser Notifications:** Optional opt-in via the browser Notification API (`Notification.requestPermission()`). Delivery depends on the student's browser and OS notification settings and **only fires while Velora is open** (background Web Push with a service worker + push server is not configured).
- **Demo Preview Mode:** Accessible from the signed-out screen to preview the app with sample data. Demo data stays purely in browser memory and is never mixed with real authenticated student records.
