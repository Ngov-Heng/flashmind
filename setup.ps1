# FlashMind Auto Setup Script
# Run with: powershell -ExecutionPolicy Bypass -File setup.ps1

Write-Host "🃏 Creating FlashMind files..." -ForegroundColor Cyan

# ── next.config.js ──────────────────────────────────────────────
Set-Content "next.config.js" @'
/** @type {import('next').NextConfig} */
const securityHeaders = [
  { key: 'X-DNS-Prefetch-Control', value: 'on' },
  { key: 'X-Frame-Options', value: 'DENY' },
  { key: 'X-Content-Type-Options', value: 'nosniff' },
  { key: 'Referrer-Policy', value: 'strict-origin-when-cross-origin' },
  { key: 'Permissions-Policy', value: 'camera=(), microphone=(), geolocation=()' },
  {
    key: 'Content-Security-Policy',
    value: [
      "default-src 'self'",
      "script-src 'self' 'unsafe-eval' 'unsafe-inline'",
      "style-src 'self' 'unsafe-inline'",
      "connect-src 'self' " + process.env.NEXT_PUBLIC_SUPABASE_URL + " wss://*.supabase.co",
      "img-src 'self' data: blob:",
      "font-src 'self'",
      "frame-ancestors 'none'",
    ].join('; '),
  },
];

const nextConfig = {
  async headers() {
    return [{ source: '/(.*)', headers: securityHeaders }];
  },
};

module.exports = nextConfig;
'@

# ── tailwind.config.js ──────────────────────────────────────────
Set-Content "tailwind.config.js" @'
/** @type {import('tailwindcss').Config} */
module.exports = {
  darkMode: 'class',
  content: [
    './pages/**/*.{js,ts,jsx,tsx,mdx}',
    './components/**/*.{js,ts,jsx,tsx,mdx}',
    './app/**/*.{js,ts,jsx,tsx,mdx}',
  ],
  theme: {
    extend: {
      fontFamily: { sans: ['Inter', 'system-ui', 'sans-serif'] },
      animation: {
        'flip-in': 'flipIn 0.4s ease-out',
        'slide-up': 'slideUp 0.3s ease-out',
        'fade-in': 'fadeIn 0.3s ease-out',
      },
      keyframes: {
        flipIn: { '0%': { transform: 'rotateY(90deg)', opacity: 0 }, '100%': { transform: 'rotateY(0)', opacity: 1 } },
        slideUp: { '0%': { transform: 'translateY(10px)', opacity: 0 }, '100%': { transform: 'translateY(0)', opacity: 1 } },
        fadeIn: { '0%': { opacity: 0 }, '100%': { opacity: 1 } },
      },
    },
  },
  plugins: [],
};
'@

# ── middleware.ts ────────────────────────────────────────────────
Set-Content "middleware.ts" @'
import { createServerClient } from '@supabase/ssr';
import { NextResponse } from 'next/server';
import type { NextRequest } from 'next/server';

const rateLimitMap = new Map<string, { count: number; resetAt: number }>();

function rateLimit(ip: string, limit: number, windowMs: number): boolean {
  const now = Date.now();
  const entry = rateLimitMap.get(ip);
  if (!entry || now > entry.resetAt) {
    rateLimitMap.set(ip, { count: 1, resetAt: now + windowMs });
    return true;
  }
  if (entry.count >= limit) return false;
  entry.count++;
  return true;
}

export async function middleware(request: NextRequest) {
  const ip = request.headers.get('x-forwarded-for')?.split(',')[0] ?? 'unknown';
  if (!rateLimit(ip, 120, 60_000)) {
    return new NextResponse('Too Many Requests', { status: 429 });
  }
  if (request.nextUrl.pathname.startsWith('/api/')) {
    if (!rateLimit(`api:${ip}`, 30, 60_000)) {
      return NextResponse.json({ error: 'Rate limit exceeded' }, { status: 429 });
    }
  }

  let response = NextResponse.next({ request: { headers: request.headers } });
  const supabase = createServerClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!,
    {
      cookies: {
        get: (name) => request.cookies.get(name)?.value,
        set: (name, value, options) => {
          request.cookies.set({ name, value, ...options });
          response = NextResponse.next({ request: { headers: request.headers } });
          response.cookies.set({ name, value, ...options });
        },
        remove: (name, options) => {
          request.cookies.set({ name, value: '', ...options });
          response = NextResponse.next({ request: { headers: request.headers } });
          response.cookies.set({ name, value: '', ...options });
        },
      },
    }
  );

  const { data: { session } } = await supabase.auth.getSession();
  const protectedPaths = ['/dashboard', '/decks', '/stats'];
  const isProtected = protectedPaths.some(p => request.nextUrl.pathname.startsWith(p));
  const isApiProtected = request.nextUrl.pathname.startsWith('/api/') &&
    !request.nextUrl.pathname.startsWith('/api/auth');

  if ((isProtected || isApiProtected) && !session) {
    if (isApiProtected) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 });
    return NextResponse.redirect(new URL('/login', request.url));
  }
  const authPaths = ['/login', '/signup'];
  if (authPaths.includes(request.nextUrl.pathname) && session) {
    return NextResponse.redirect(new URL('/dashboard', request.url));
  }
  return response;
}

export const config = {
  matcher: ['/((?!_next/static|_next/image|favicon.ico).*)'],
};
'@

# ── supabase/schema.sql ─────────────────────────────────────────
Set-Content "supabase\schema.sql" @'
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

CREATE TABLE profiles (
  id UUID REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
  email TEXT NOT NULL,
  display_name TEXT CHECK (char_length(display_name) <= 50),
  streak_count INT DEFAULT 0,
  last_studied_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE decks (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  name TEXT NOT NULL CHECK (char_length(name) BETWEEN 1 AND 100),
  description TEXT CHECK (char_length(description) <= 500),
  color TEXT DEFAULT '#6366f1' CHECK (color ~ '^#[0-9a-fA-F]{6}$'),
  card_count INT DEFAULT 0 CHECK (card_count >= 0),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE cards (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  deck_id UUID REFERENCES decks(id) ON DELETE CASCADE NOT NULL,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  front TEXT NOT NULL CHECK (char_length(front) BETWEEN 1 AND 500),
  back TEXT NOT NULL CHECK (char_length(back) BETWEEN 1 AND 1000),
  hint TEXT CHECK (char_length(hint) <= 200),
  ease_factor FLOAT DEFAULT 2.5 CHECK (ease_factor >= 1.3),
  interval_days INT DEFAULT 1 CHECK (interval_days >= 1),
  repetitions INT DEFAULT 0 CHECK (repetitions >= 0),
  due_date TIMESTAMPTZ DEFAULT NOW(),
  total_reviews INT DEFAULT 0,
  correct_reviews INT DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE study_sessions (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  deck_id UUID REFERENCES decks(id) ON DELETE CASCADE NOT NULL,
  cards_studied INT DEFAULT 0,
  cards_correct INT DEFAULT 0,
  duration_seconds INT DEFAULT 0,
  completed_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE study_logs (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  card_id UUID REFERENCES cards(id) ON DELETE CASCADE NOT NULL,
  deck_id UUID REFERENCES decks(id) ON DELETE CASCADE NOT NULL,
  rating INT NOT NULL CHECK (rating >= 0 AND rating <= 3),
  reviewed_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE profiles       ENABLE ROW LEVEL SECURITY;
ALTER TABLE decks          ENABLE ROW LEVEL SECURITY;
ALTER TABLE cards          ENABLE ROW LEVEL SECURITY;
ALTER TABLE study_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE study_logs     ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Own profile select" ON profiles FOR SELECT USING (auth.uid() = id);
CREATE POLICY "Own profile insert" ON profiles FOR INSERT WITH CHECK (auth.uid() = id);
CREATE POLICY "Own profile update" ON profiles FOR UPDATE USING (auth.uid() = id);

CREATE POLICY "Own decks select" ON decks FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Own decks insert" ON decks FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Own decks update" ON decks FOR UPDATE USING (auth.uid() = user_id);
CREATE POLICY "Own decks delete" ON decks FOR DELETE USING (auth.uid() = user_id);

CREATE POLICY "Own cards select" ON cards FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Own cards insert" ON cards FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Own cards update" ON cards FOR UPDATE USING (auth.uid() = user_id);
CREATE POLICY "Own cards delete" ON cards FOR DELETE USING (auth.uid() = user_id);

CREATE POLICY "Own sessions select" ON study_sessions FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Own sessions insert" ON study_sessions FOR INSERT WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Own logs select" ON study_logs FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Own logs insert" ON study_logs FOR INSERT WITH CHECK (auth.uid() = user_id);

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.profiles (id, email) VALUES (NEW.id, NEW.email) ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

CREATE OR REPLACE FUNCTION public.update_deck_card_count()
RETURNS TRIGGER AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    UPDATE decks SET card_count = card_count + 1, updated_at = NOW() WHERE id = NEW.deck_id;
  ELSIF TG_OP = 'DELETE' THEN
    UPDATE decks SET card_count = GREATEST(card_count - 1, 0), updated_at = NOW() WHERE id = OLD.deck_id;
  END IF;
  RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE TRIGGER on_card_change
  AFTER INSERT OR DELETE ON cards FOR EACH ROW EXECUTE FUNCTION public.update_deck_card_count();

CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER AS $$ BEGIN NEW.updated_at = NOW(); RETURN NEW; END; $$ LANGUAGE plpgsql;

CREATE TRIGGER decks_updated_at BEFORE UPDATE ON decks FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER cards_updated_at BEFORE UPDATE ON cards FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE INDEX idx_decks_user_id ON decks(user_id);
CREATE INDEX idx_cards_deck_id ON cards(deck_id);
CREATE INDEX idx_cards_user_id ON cards(user_id);
CREATE INDEX idx_cards_due_date ON cards(due_date);
CREATE INDEX idx_study_logs_user_id ON study_logs(user_id, reviewed_at DESC);
CREATE INDEX idx_study_sessions_user_id ON study_sessions(user_id, completed_at DESC);
'@

# ── types/index.ts ───────────────────────────────────────────────
Set-Content "types\index.ts" @'
export interface Profile {
  id: string;
  email: string;
  display_name: string | null;
  streak_count: number;
  last_studied_at: string | null;
  created_at: string;
}

export interface Deck {
  id: string;
  user_id: string;
  name: string;
  description: string | null;
  color: string;
  card_count: number;
  created_at: string;
  updated_at: string;
  due_count?: number;
}

export interface Card {
  id: string;
  deck_id: string;
  user_id: string;
  front: string;
  back: string;
  hint: string | null;
  ease_factor: number;
  interval_days: number;
  repetitions: number;
  due_date: string;
  total_reviews: number;
  correct_reviews: number;
  created_at: string;
  updated_at: string;
}

export interface StudySession {
  id: string;
  user_id: string;
  deck_id: string;
  cards_studied: number;
  cards_correct: number;
  duration_seconds: number;
  completed_at: string;
}

export interface StudyLog {
  id: string;
  user_id: string;
  card_id: string;
  deck_id: string;
  rating: 0 | 1 | 2 | 3;
  reviewed_at: string;
}

export interface SRSResult {
  ease_factor: number;
  interval_days: number;
  repetitions: number;
  due_date: string;
}

export type Rating = 0 | 1 | 2 | 3;
export const RatingLabel: Record<Rating, string> = { 0: 'Again', 1: 'Hard', 2: 'Good', 3: 'Easy' };
export const RatingColor: Record<Rating, string> = {
  0: 'bg-red-500 hover:bg-red-600',
  1: 'bg-orange-500 hover:bg-orange-600',
  2: 'bg-green-500 hover:bg-green-600',
  3: 'bg-blue-500 hover:bg-blue-600',
};
'@

# ── lib/srs.ts ───────────────────────────────────────────────────
Set-Content "lib\srs.ts" @'
import type { SRSResult, Rating } from '@/types';

export function calculateSRS(rating: Rating, easeFactor: number, intervalDays: number, repetitions: number): SRSResult {
  let ef = easeFactor, interval = intervalDays, reps = repetitions;
  switch (rating) {
    case 0: interval = 1; reps = 0; ef = Math.max(1.3, ef - 0.2); break;
    case 1: interval = Math.max(1, Math.ceil(interval * 1.2)); ef = Math.max(1.3, ef - 0.15); reps += 1; break;
    case 2:
      if (reps === 0) interval = 1;
      else if (reps === 1) interval = 6;
      else interval = Math.ceil(interval * ef);
      reps += 1; break;
    case 3:
      if (reps === 0) interval = 4;
      else if (reps === 1) interval = 8;
      else interval = Math.ceil(interval * ef * 1.3);
      ef = Math.min(4.0, ef + 0.15); reps += 1; break;
  }
  const dueDate = new Date();
  dueDate.setDate(dueDate.getDate() + interval);
  return { ease_factor: Math.round(ef * 1000) / 1000, interval_days: interval, repetitions: reps, due_date: dueDate.toISOString() };
}
'@

# ── lib/sanitize.ts ──────────────────────────────────────────────
Set-Content "lib\sanitize.ts" @'
export function sanitizeText(input: unknown, maxLength: number): string {
  if (typeof input !== 'string') return '';
  return input
    .replace(/<[^>]*>/g, '')
    .replace(/javascript:/gi, '')
    .replace(/on\w+\s*=/gi, '')
    .replace(/\\/g, '')
    .trim()
    .slice(0, maxLength);
}

export function sanitizeColor(input: unknown): string {
  if (typeof input !== 'string') return '#6366f1';
  const clean = input.trim();
  return /^#[0-9a-fA-F]{6}$/.test(clean) ? clean : '#6366f1';
}
'@

# ── lib/utils.ts ─────────────────────────────────────────────────
Set-Content "lib\utils.ts" @'
import { clsx, type ClassValue } from 'clsx';
import { twMerge } from 'tailwind-merge';

export function cn(...inputs: ClassValue[]) { return twMerge(clsx(inputs)); }

export function formatDate(iso: string): string {
  return new Date(iso).toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric' });
}

export function formatDue(iso: string): string {
  const diff = Math.floor((new Date(iso).getTime() - Date.now()) / 86400000);
  if (diff < 0) return 'Overdue';
  if (diff === 0) return 'Due today';
  if (diff === 1) return 'Due tomorrow';
  return `Due in ${diff} days`;
}

export function getRetentionRate(correct: number, total: number): number {
  if (total === 0) return 0;
  return Math.round((correct / total) * 100);
}
'@

# ── lib/supabase-browser.ts ──────────────────────────────────────
Set-Content "lib\supabase-browser.ts" @'
import { createBrowserClient } from '@supabase/ssr';

export function createClient() {
  return createBrowserClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!
  );
}
'@

# ── lib/supabase-server.ts ───────────────────────────────────────
Set-Content "lib\supabase-server.ts" @'
import { createServerClient } from '@supabase/ssr';
import { cookies } from 'next/headers';

export function createClient() {
  const cookieStore = cookies();
  return createServerClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!,
    {
      cookies: {
        get: (name) => cookieStore.get(name)?.value,
        set: (name, value, options) => { try { cookieStore.set({ name, value, ...options }); } catch {} },
        remove: (name, options) => { try { cookieStore.set({ name, value: '', ...options }); } catch {} },
      },
    }
  );
}

export async function getSession() {
  const supabase = createClient();
  const { data: { session }, error } = await supabase.auth.getSession();
  if (error || !session) return null;
  return session;
}

export async function requireAuth() {
  const session = await getSession();
  if (!session) throw new Error('Unauthorized');
  return session;
}
'@

# ── app/globals.css ──────────────────────────────────────────────
Set-Content "app\globals.css" @'
@tailwind base;
@tailwind components;
@tailwind utilities;

@import url('https://fonts.googleapis.com/css2?family=Inter:wght@300;400;500;600;700&display=swap');

:root { --foreground: #111827; --background: #f9fafb; --card-bg: #ffffff; --border: #e5e7eb; --muted: #6b7280; }
.dark { --foreground: #f9fafb; --background: #0f172a; --card-bg: #1e293b; --border: #334155; --muted: #94a3b8; }
* { box-sizing: border-box; }
body { font-family: "Inter", system-ui, sans-serif; background-color: var(--background); color: var(--foreground); transition: background-color 0.2s, color 0.2s; }

.perspective { perspective: 1000px; }
.card-inner { position: relative; width: 100%; height: 100%; transition: transform 0.5s cubic-bezier(0.4,0,0.2,1); transform-style: preserve-3d; }
.card-inner.flipped { transform: rotateY(180deg); }
.card-face { position: absolute; inset: 0; backface-visibility: hidden; -webkit-backface-visibility: hidden; border-radius: 1rem; display: flex; align-items: center; justify-content: center; }
.card-back { transform: rotateY(180deg); }

@keyframes flicker { 0%,100%{opacity:1;transform:scale(1)} 50%{opacity:0.8;transform:scale(1.05)} }
.streak-icon { animation: flicker 1.5s ease-in-out infinite; }
::-webkit-scrollbar { width: 6px; }
::-webkit-scrollbar-track { background: transparent; }
::-webkit-scrollbar-thumb { background: var(--border); border-radius: 3px; }
'@

# ── app/layout.tsx ───────────────────────────────────────────────
Set-Content "app\layout.tsx" @'
import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "FlashMind — Smart Flashcards",
  description: "Master anything with spaced repetition flashcards.",
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" suppressHydrationWarning>
      <body>
        <script dangerouslySetInnerHTML={{ __html: `(function(){try{var t=localStorage.getItem("theme");if(t==="dark"||(!t&&window.matchMedia("(prefers-color-scheme: dark)").matches)){document.documentElement.classList.add("dark")}}catch(e){}})();` }} />
        {children}
      </body>
    </html>
  );
}
'@

# ── app/page.tsx ─────────────────────────────────────────────────
Set-Content "app\page.tsx" @'
import { redirect } from "next/navigation";
import { getSession } from "@/lib/supabase-server";

export default async function Home() {
  const session = await getSession();
  redirect(session ? "/dashboard" : "/login");
}
'@

# ── app/(auth)/login/page.tsx ────────────────────────────────────
Set-Content "app\(auth)\login\page.tsx" @'
"use client";
import { useState } from "react";
import { useRouter } from "next/navigation";
import Link from "next/link";
import { createClient } from "@/lib/supabase-browser";
import { Brain } from "lucide-react";

export default function LoginPage() {
  const router = useRouter();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState("");

  const handleLogin = async (e: React.FormEvent) => {
    e.preventDefault();
    setError("");
    if (!email.includes("@") || password.length < 6) { setError("Please enter a valid email and password."); return; }
    setLoading(true);
    const supabase = createClient();
    const { error: authError } = await supabase.auth.signInWithPassword({ email, password });
    if (authError) { setError("Invalid email or password."); setLoading(false); return; }
    router.push("/dashboard");
    router.refresh();
  };

  return (
    <div className="min-h-screen flex items-center justify-center bg-gray-50 dark:bg-slate-900 px-4">
      <div className="w-full max-w-md">
        <div className="text-center mb-8">
          <div className="inline-flex items-center justify-center w-14 h-14 bg-indigo-600 rounded-2xl mb-4">
            <Brain className="text-white" size={28} />
          </div>
          <h1 className="text-3xl font-bold text-gray-900 dark:text-white">FlashMind</h1>
          <p className="text-gray-500 dark:text-slate-400 mt-1">Welcome back</p>
        </div>
        <div className="bg-white dark:bg-slate-800 rounded-2xl shadow-sm border border-gray-200 dark:border-slate-700 p-8">
          <form onSubmit={handleLogin} className="space-y-5">
            {error && <div className="bg-red-50 dark:bg-red-900/20 text-red-600 dark:text-red-400 text-sm rounded-lg px-4 py-3">{error}</div>}
            <div>
              <label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-1">Email</label>
              <input type="email" value={email} onChange={e => setEmail(e.target.value.slice(0,254))} required autoComplete="email"
                className="w-full px-4 py-2.5 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-indigo-500 focus:border-transparent outline-none transition"
                placeholder="you@example.com" />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-1">Password</label>
              <input type="password" value={password} onChange={e => setPassword(e.target.value.slice(0,128))} required autoComplete="current-password"
                className="w-full px-4 py-2.5 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-indigo-500 focus:border-transparent outline-none transition"
                placeholder="••••••••" />
            </div>
            <button type="submit" disabled={loading} className="w-full bg-indigo-600 hover:bg-indigo-700 disabled:opacity-60 text-white font-semibold py-2.5 rounded-lg transition">
              {loading ? "Signing in…" : "Sign In"}
            </button>
          </form>
          <p className="text-center text-sm text-gray-500 dark:text-slate-400 mt-6">
            No account?{" "}<Link href="/signup" className="text-indigo-600 dark:text-indigo-400 font-medium hover:underline">Sign up free</Link>
          </p>
        </div>
      </div>
    </div>
  );
}
'@

# ── app/(auth)/signup/page.tsx ───────────────────────────────────
Set-Content "app\(auth)\signup\page.tsx" @'
"use client";
import { useState } from "react";
import { useRouter } from "next/navigation";
import Link from "next/link";
import { createClient } from "@/lib/supabase-browser";
import { Brain } from "lucide-react";

export default function SignupPage() {
  const router = useRouter();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [name, setName] = useState("");
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState("");
  const [success, setSuccess] = useState(false);

  const handleSignup = async (e: React.FormEvent) => {
    e.preventDefault();
    setError("");
    if (!email.includes("@")) { setError("Enter a valid email."); return; }
    if (password.length < 8) { setError("Password must be at least 8 characters."); return; }
    if (!/[A-Z]/.test(password) || !/[0-9]/.test(password)) { setError("Password must include an uppercase letter and a number."); return; }
    setLoading(true);
    const supabase = createClient();
    const { error: authError } = await supabase.auth.signUp({ email, password, options: { data: { display_name: name.trim().slice(0,50) } } });
    if (authError) { setError(authError.message); setLoading(false); return; }
    setSuccess(true);
  };

  if (success) return (
    <div className="min-h-screen flex items-center justify-center bg-gray-50 dark:bg-slate-900 px-4">
      <div className="text-center max-w-md">
        <div className="text-5xl mb-4">📬</div>
        <h2 className="text-2xl font-bold text-gray-900 dark:text-white mb-2">Check your email</h2>
        <p className="text-gray-500 dark:text-slate-400">We sent a confirmation link to <strong>{email}</strong>.</p>
        <Link href="/login" className="mt-6 inline-block text-indigo-600 font-medium hover:underline">Back to Login</Link>
      </div>
    </div>
  );

  return (
    <div className="min-h-screen flex items-center justify-center bg-gray-50 dark:bg-slate-900 px-4">
      <div className="w-full max-w-md">
        <div className="text-center mb-8">
          <div className="inline-flex items-center justify-center w-14 h-14 bg-indigo-600 rounded-2xl mb-4"><Brain className="text-white" size={28} /></div>
          <h1 className="text-3xl font-bold text-gray-900 dark:text-white">Create account</h1>
          <p className="text-gray-500 dark:text-slate-400 mt-1">Start learning smarter today</p>
        </div>
        <div className="bg-white dark:bg-slate-800 rounded-2xl shadow-sm border border-gray-200 dark:border-slate-700 p-8">
          <form onSubmit={handleSignup} className="space-y-5">
            {error && <div className="bg-red-50 dark:bg-red-900/20 text-red-600 dark:text-red-400 text-sm rounded-lg px-4 py-3">{error}</div>}
            <div>
              <label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-1">Name</label>
              <input type="text" value={name} onChange={e => setName(e.target.value.slice(0,50))} autoComplete="name"
                className="w-full px-4 py-2.5 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-indigo-500 outline-none transition" placeholder="Your name" />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-1">Email</label>
              <input type="email" value={email} onChange={e => setEmail(e.target.value.slice(0,254))} required autoComplete="email"
                className="w-full px-4 py-2.5 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-indigo-500 outline-none transition" placeholder="you@example.com" />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-1">Password</label>
              <input type="password" value={password} onChange={e => setPassword(e.target.value.slice(0,128))} required autoComplete="new-password"
                className="w-full px-4 py-2.5 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-indigo-500 outline-none transition" placeholder="Min 8 chars, 1 uppercase, 1 number" />
            </div>
            <button type="submit" disabled={loading} className="w-full bg-indigo-600 hover:bg-indigo-700 disabled:opacity-60 text-white font-semibold py-2.5 rounded-lg transition">
              {loading ? "Creating account…" : "Create Account"}
            </button>
          </form>
          <p className="text-center text-sm text-gray-500 dark:text-slate-400 mt-6">
            Already have an account?{" "}<Link href="/login" className="text-indigo-600 dark:text-indigo-400 font-medium hover:underline">Sign in</Link>
          </p>
        </div>
      </div>
    </div>
  );
}
'@

# ── components/ThemeToggle.tsx ───────────────────────────────────
Set-Content "components\ThemeToggle.tsx" @'
"use client";
import { useEffect, useState } from "react";
import { Sun, Moon } from "lucide-react";

export default function ThemeToggle() {
  const [dark, setDark] = useState(false);
  useEffect(() => { setDark(document.documentElement.classList.contains("dark")); }, []);
  const toggle = () => {
    const next = !dark; setDark(next);
    document.documentElement.classList.toggle("dark", next);
    try { localStorage.setItem("theme", next ? "dark" : "light"); } catch {}
  };
  return (
    <button onClick={toggle} className="p-2 rounded-lg text-gray-500 dark:text-slate-400 hover:bg-gray-100 dark:hover:bg-slate-800 transition">
      {dark ? <Sun size={18} /> : <Moon size={18} />}
    </button>
  );
}
'@

# ── components/Navbar.tsx ────────────────────────────────────────
Set-Content "components\Navbar.tsx" @'
"use client";
import Link from "next/link";
import { useRouter, usePathname } from "next/navigation";
import { createClient } from "@/lib/supabase-browser";
import ThemeToggle from "./ThemeToggle";
import { Brain, LayoutDashboard, BookOpen, BarChart2, LogOut } from "lucide-react";

interface Props { user?: { email?: string } | null; }

export default function Navbar({ user }: Props) {
  const router = useRouter();
  const pathname = usePathname();
  const handleSignOut = async () => {
    const supabase = createClient();
    await supabase.auth.signOut();
    router.push("/login"); router.refresh();
  };
  const links = [
    { href: "/dashboard", label: "Dashboard", icon: LayoutDashboard },
    { href: "/decks", label: "Decks", icon: BookOpen },
    { href: "/stats", label: "Stats", icon: BarChart2 },
  ];
  return (
    <nav className="sticky top-0 z-50 bg-white/80 dark:bg-slate-900/80 backdrop-blur-md border-b border-gray-200 dark:border-slate-700">
      <div className="max-w-6xl mx-auto px-4 flex items-center h-14 gap-6">
        <Link href="/dashboard" className="flex items-center gap-2 font-bold text-gray-900 dark:text-white">
          <div className="w-7 h-7 bg-indigo-600 rounded-lg flex items-center justify-center"><Brain size={16} className="text-white" /></div>
          FlashMind
        </Link>
        <div className="flex items-center gap-1 flex-1">
          {links.map(({ href, label, icon: Icon }) => (
            <Link key={href} href={href} className={`flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-sm font-medium transition ${pathname.startsWith(href) ? "bg-indigo-50 dark:bg-indigo-900/30 text-indigo-600 dark:text-indigo-400" : "text-gray-600 dark:text-slate-400 hover:bg-gray-100 dark:hover:bg-slate-800"}`}>
              <Icon size={16} />{label}
            </Link>
          ))}
        </div>
        <div className="flex items-center gap-2">
          <ThemeToggle />
          {user && (
            <button onClick={handleSignOut} className="flex items-center gap-1.5 text-sm text-gray-500 dark:text-slate-400 hover:text-gray-700 dark:hover:text-slate-200 px-2 py-1.5 rounded-lg hover:bg-gray-100 dark:hover:bg-slate-800 transition">
              <LogOut size={16} /> Sign out
            </button>
          )}
        </div>
      </div>
    </nav>
  );
}
'@

# ── components/FlashCard.tsx ─────────────────────────────────────
Set-Content "components\FlashCard.tsx" @'
"use client";
import { useState, useEffect } from "react";
import type { Card } from "@/types";
import { Lightbulb } from "lucide-react";

interface Props { card: Card; onFlip?: (flipped: boolean) => void; }

export default function FlashCard({ card, onFlip }: Props) {
  const [flipped, setFlipped] = useState(false);
  const [showHint, setShowHint] = useState(false);
  useEffect(() => { setFlipped(false); setShowHint(false); }, [card.id]);
  const handleFlip = () => { const next = !flipped; setFlipped(next); onFlip?.(next); };
  return (
    <div className="w-full">
      <div className="perspective w-full" style={{ height: "320px" }} onClick={handleFlip}>
        <div className={`card-inner w-full h-full cursor-pointer ${flipped ? "flipped" : ""}`}>
          <div className="card-face bg-white dark:bg-slate-800 border-2 border-gray-200 dark:border-slate-700 shadow-sm">
            <div className="text-center p-8 w-full relative">
              <p className="text-xs font-semibold uppercase tracking-widest text-indigo-500 mb-4">Question</p>
              <p className="text-xl font-semibold text-gray-900 dark:text-white leading-relaxed">{card.front}</p>
              {card.hint && !showHint && !flipped && (
                <button onClick={e => { e.stopPropagation(); setShowHint(true); }} className="mt-6 flex items-center gap-1.5 text-sm text-amber-600 hover:text-amber-700 mx-auto">
                  <Lightbulb size={15} /> Show hint
                </button>
              )}
              {showHint && card.hint && <p className="mt-4 text-sm text-amber-600 italic">💡 {card.hint}</p>}
              <p className="absolute bottom-4 text-xs text-gray-400 left-0 right-0 text-center">Click to reveal</p>
            </div>
          </div>
          <div className="card-face card-back bg-indigo-50 dark:bg-indigo-900/20 border-2 border-indigo-200 dark:border-indigo-800 shadow-sm">
            <div className="text-center p-8 w-full">
              <p className="text-xs font-semibold uppercase tracking-widest text-indigo-500 mb-4">Answer</p>
              <p className="text-xl text-gray-900 dark:text-white leading-relaxed">{card.back}</p>
            </div>
          </div>
        </div>
      </div>
      <p className="text-center text-xs text-gray-400 mt-2">Press Space to flip</p>
    </div>
  );
}
'@

# ── components/StudySession.tsx ──────────────────────────────────
Set-Content "components\StudySession.tsx" @'
"use client";
import { useState, useEffect, useCallback } from "react";
import type { Card, Rating } from "@/types";
import { RatingLabel, RatingColor } from "@/types";
import FlashCard from "./FlashCard";

interface Props { cards: Card[]; deckId: string; onComplete: (stats: { studied: number; correct: number }) => void; }

export default function StudySession({ cards, deckId, onComplete }: Props) {
  const [queue] = useState<Card[]>([...cards]);
  const [current, setCurrent] = useState(0);
  const [flipped, setFlipped] = useState(false);
  const [studied, setStudied] = useState(0);
  const [correct, setCorrect] = useState(0);
  const [loading, setLoading] = useState(false);
  const [startTime] = useState(Date.now());
  const currentCard = queue[current];
  const progress = Math.round((current / queue.length) * 100);

  const handleRate = useCallback(async (rating: Rating) => {
    if (!currentCard || loading || !flipped) return;
    setLoading(true);
    await fetch("/api/study/review", {
      method: "POST", headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ card_id: currentCard.id, deck_id: deckId, rating }),
    });
    const isCorrect = rating >= 2;
    const newStudied = studied + 1, newCorrect = correct + (isCorrect ? 1 : 0);
    setStudied(newStudied); setCorrect(newCorrect);
    if (current + 1 >= queue.length) {
      onComplete({ studied: newStudied, correct: newCorrect });
    } else {
      setCurrent(p => p + 1); setFlipped(false); setLoading(false);
    }
  }, [currentCard, loading, flipped, studied, correct, current, queue.length, deckId, onComplete]);

  useEffect(() => {
    const handler = (e: KeyboardEvent) => {
      if (e.target instanceof HTMLInputElement || e.target instanceof HTMLTextAreaElement) return;
      if (e.key === " " || e.code === "Space") { e.preventDefault(); if (!flipped) setFlipped(true); }
      if (flipped) {
        if (e.key === "1") handleRate(0);
        if (e.key === "2") handleRate(1);
        if (e.key === "3") handleRate(2);
        if (e.key === "4") handleRate(3);
      }
    };
    window.addEventListener("keydown", handler);
    return () => window.removeEventListener("keydown", handler);
  }, [flipped, handleRate]);

  if (!currentCard) return null;
  return (
    <div className="animate-fade-in">
      <div className="mb-6">
        <div className="flex justify-between text-sm text-gray-500 dark:text-slate-400 mb-2">
          <span>{current + 1} / {queue.length}</span><span>{progress}%</span>
        </div>
        <div className="h-2 bg-gray-200 dark:bg-slate-700 rounded-full overflow-hidden">
          <div className="h-full bg-indigo-600 transition-all duration-300 rounded-full" style={{ width: `${progress}%` }} />
        </div>
      </div>
      <FlashCard card={currentCard} onFlip={setFlipped} />
      {flipped && (
        <div className="mt-6 animate-slide-up">
          <p className="text-center text-sm text-gray-500 dark:text-slate-400 mb-3">How well did you know this?</p>
          <div className="grid grid-cols-4 gap-3">
            {([0,1,2,3] as Rating[]).map(r => (
              <button key={r} onClick={() => handleRate(r)} disabled={loading}
                className={`${RatingColor[r]} text-white font-semibold py-3 rounded-xl transition disabled:opacity-50`}>
                <span className="block text-lg">{r+1}</span>
                <span className="block text-xs mt-0.5">{RatingLabel[r]}</span>
              </button>
            ))}
          </div>
          <p className="text-center text-xs text-gray-400 mt-3">Keyboard: 1 Again · 2 Hard · 3 Good · 4 Easy</p>
        </div>
      )}
    </div>
  );
}
'@

# ── components/StatsChart.tsx ────────────────────────────────────
Set-Content "components\StatsChart.tsx" @'
"use client";
import { BarChart, Bar, XAxis, YAxis, Tooltip, ResponsiveContainer, LineChart, Line } from "recharts";

interface DataPoint { date: string; studied: number; correct: number; retention: number; }

export default function StatsChart({ data }: { data: DataPoint[] }) {
  return (
    <div className="space-y-6">
      <div>
        <p className="text-sm text-gray-500 dark:text-slate-400 mb-3">Cards Studied Per Day</p>
        <ResponsiveContainer width="100%" height={160}>
          <BarChart data={data} margin={{ left: -20 }}>
            <XAxis dataKey="date" tick={{ fontSize: 11 }} tickLine={false} axisLine={false} />
            <YAxis tick={{ fontSize: 11 }} tickLine={false} axisLine={false} />
            <Tooltip contentStyle={{ fontSize: 12, borderRadius: 8, border: "none", boxShadow: "0 4px 20px rgba(0,0,0,0.1)" }} />
            <Bar dataKey="studied" fill="#6366f1" radius={[4,4,0,0]} name="Studied" />
            <Bar dataKey="correct" fill="#10b981" radius={[4,4,0,0]} name="Correct" />
          </BarChart>
        </ResponsiveContainer>
      </div>
      <div>
        <p className="text-sm text-gray-500 dark:text-slate-400 mb-3">Retention Rate %</p>
        <ResponsiveContainer width="100%" height={120}>
          <LineChart data={data} margin={{ left: -20 }}>
            <XAxis dataKey="date" tick={{ fontSize: 11 }} tickLine={false} axisLine={false} />
            <YAxis tick={{ fontSize: 11 }} tickLine={false} axisLine={false} domain={[0,100]} />
            <Tooltip formatter={(v: number) => `${v}%`} contentStyle={{ fontSize: 12, borderRadius: 8, border: "none" }} />
            <Line type="monotone" dataKey="retention" stroke="#6366f1" strokeWidth={2} dot={false} name="Retention %" />
          </LineChart>
        </ResponsiveContainer>
      </div>
    </div>
  );
}
'@

# ── components/ImportCSV.tsx ─────────────────────────────────────
Set-Content "components\ImportCSV.tsx" @'
"use client";
import { useState, useRef } from "react";
import Papa from "papaparse";
import { Upload, X, AlertCircle } from "lucide-react";

interface Props { deckId: string; onClose: () => void; onImported: () => void; }

export default function ImportCSV({ deckId, onClose, onImported }: Props) {
  const fileRef = useRef<HTMLInputElement>(null);
  const [preview, setPreview] = useState<{ front: string; back: string; hint: string }[]>([]);
  const [error, setError] = useState("");
  const [loading, setLoading] = useState(false);
  const [success, setSuccess] = useState(false);

  const handleFile = (file: File) => {
    setError("");
    if (file.size > 1048576) { setError("File too large (max 1MB)."); return; }
    if (!file.name.endsWith(".csv")) { setError("Only CSV files are accepted."); return; }
    Papa.parse(file, {
      header: true, skipEmptyLines: true,
      complete: ({ data }: { data: any[] }) => {
        const rows = data.slice(0,500).map((row: any) => ({
          front: String(row.front ?? row.Front ?? row[Object.keys(row)[0]] ?? "").trim().slice(0,500),
          back: String(row.back ?? row.Back ?? row[Object.keys(row)[1]] ?? "").trim().slice(0,1000),
          hint: String(row.hint ?? row.Hint ?? row[Object.keys(row)[2]] ?? "").trim().slice(0,200),
        })).filter((r: any) => r.front && r.back);
        if (rows.length === 0) { setError("No valid rows. Columns needed: front, back, hint"); return; }
        setPreview(rows);
      },
      error: () => setError("Failed to parse CSV."),
    });
  };

  const handleImport = async () => {
    setLoading(true);
    const res = await fetch("/api/import", {
      method: "POST", headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ deck_id: deckId, rows: preview }),
    });
    const data = await res.json();
    if (!res.ok) { setError(data.error ?? "Import failed."); setLoading(false); return; }
    setSuccess(true);
    setTimeout(() => { onClose(); onImported(); }, 1500);
  };

  return (
    <div className="fixed inset-0 bg-black/50 flex items-center justify-center z-50 p-4">
      <div className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 w-full max-w-lg shadow-xl">
        <div className="flex items-center justify-between p-5 border-b border-gray-200 dark:border-slate-700">
          <h3 className="font-semibold text-gray-900 dark:text-white">Import CSV</h3>
          <button onClick={onClose}><X size={20} className="text-gray-400 hover:text-gray-600" /></button>
        </div>
        <div className="p-5 space-y-4">
          <p className="text-sm text-gray-500 dark:text-slate-400">Columns: <code className="bg-gray-100 dark:bg-slate-700 px-1 rounded text-xs">front</code>, <code className="bg-gray-100 dark:bg-slate-700 px-1 rounded text-xs">back</code>, <code className="bg-gray-100 dark:bg-slate-700 px-1 rounded text-xs">hint</code> (optional). Max 500 rows.</p>
          {error && <div className="flex items-center gap-2 bg-red-50 dark:bg-red-900/20 text-red-600 text-sm rounded-lg px-4 py-3"><AlertCircle size={16}/>{error}</div>}
          {success && <div className="text-center py-4"><div className="text-4xl mb-2">✅</div><p className="text-green-600 font-medium">Imported {preview.length} cards!</p></div>}
          {preview.length === 0 ? (
            <div onClick={() => fileRef.current?.click()}
              className="border-2 border-dashed border-gray-300 dark:border-slate-600 rounded-xl p-8 text-center cursor-pointer hover:border-indigo-400 transition"
              onDragOver={e => e.preventDefault()}
              onDrop={e => { e.preventDefault(); const f = e.dataTransfer.files[0]; if(f) handleFile(f); }}>
              <Upload className="mx-auto text-gray-400 mb-2" size={24}/>
              <p className="text-gray-600 dark:text-slate-300 font-medium">Drop your CSV here</p>
              <p className="text-gray-400 text-sm mt-1">or click to browse</p>
              <input ref={fileRef} type="file" accept=".csv" className="hidden" onChange={e => { if(e.target.files?.[0]) handleFile(e.target.files[0]); }}/>
            </div>
          ) : (
            <div>
              <p className="text-sm font-medium text-gray-700 dark:text-slate-300 mb-2">{preview.length} cards ready</p>
              <div className="max-h-40 overflow-y-auto space-y-1.5 rounded-lg border border-gray-200 dark:border-slate-700 p-3">
                {preview.slice(0,5).map((row,i) => (
                  <div key={i} className="text-xs text-gray-600 dark:text-slate-400 flex gap-2">
                    <span className="text-gray-900 dark:text-white font-medium truncate flex-1">{row.front}</span>
                    <span className="text-gray-400">→</span>
                    <span className="truncate flex-1">{row.back}</span>
                  </div>
                ))}
                {preview.length > 5 && <p className="text-xs text-gray-400 text-center">...and {preview.length-5} more</p>}
              </div>
            </div>
          )}
        </div>
        <div className="flex gap-3 p-5 border-t border-gray-200 dark:border-slate-700">
          <button onClick={onClose} className="flex-1 py-2.5 rounded-lg border border-gray-300 dark:border-slate-600 text-gray-700 dark:text-slate-300 hover:bg-gray-50 dark:hover:bg-slate-700 transition">Cancel</button>
          {preview.length > 0 && (
            <button onClick={handleImport} disabled={loading||success} className="flex-1 bg-indigo-600 hover:bg-indigo-700 disabled:opacity-60 text-white font-semibold py-2.5 rounded-lg transition">
              {loading ? "Importing…" : `Import ${preview.length} Cards`}
            </button>
          )}
        </div>
      </div>
    </div>
  );
}
'@

# ── app/dashboard/page.tsx ───────────────────────────────────────
Set-Content "app\dashboard\page.tsx" @'
import { createClient } from "@/lib/supabase-server";
import { redirect } from "next/navigation";
import Navbar from "@/components/Navbar";
import Link from "next/link";
import { Flame, Clock, BookOpen, TrendingUp, Plus } from "lucide-react";

export default async function DashboardPage() {
  const supabase = createClient();
  const { data: { session } } = await supabase.auth.getSession();
  if (!session) redirect("/login");
  const uid = session.user.id;
  const today = new Date().toISOString();
  const [profileRes, decksRes, dueRes, sessionsRes] = await Promise.all([
    supabase.from("profiles").select("*").eq("id", uid).single(),
    supabase.from("decks").select("*").eq("user_id", uid).order("updated_at", { ascending: false }).limit(6),
    supabase.from("cards").select("id").eq("user_id", uid).lte("due_date", today),
    supabase.from("study_sessions").select("cards_studied,cards_correct").eq("user_id", uid).limit(14),
  ]);
  const profile = profileRes.data;
  const decks = decksRes.data ?? [];
  const dueCount = dueRes.data?.length ?? 0;
  const sessions = sessionsRes.data ?? [];
  const totalStudied = sessions.reduce((a,s) => a+s.cards_studied, 0);
  const totalCorrect = sessions.reduce((a,s) => a+s.cards_correct, 0);
  const retention = totalStudied > 0 ? Math.round((totalCorrect/totalStudied)*100) : 0;
  const hour = new Date().getHours();
  const greeting = hour < 12 ? "morning" : hour < 17 ? "afternoon" : "evening";

  return (
    <div className="min-h-screen bg-gray-50 dark:bg-slate-900">
      <Navbar user={session.user} />
      <main className="max-w-6xl mx-auto px-4 py-8">
        <div className="mb-8">
          <h1 className="text-2xl font-bold text-gray-900 dark:text-white">Good {greeting}, {profile?.display_name ?? session.user.email?.split("@")[0]}! 👋</h1>
          <p className="text-gray-500 dark:text-slate-400 mt-1">Here is your learning overview.</p>
        </div>
        <div className="grid grid-cols-2 md:grid-cols-4 gap-4 mb-8">
          {[
            { icon: <Flame className="text-orange-500 streak-icon" size={22}/>, label: "Day Streak", value: profile?.streak_count ?? 0 },
            { icon: <Clock className="text-indigo-500" size={22}/>, label: "Due Today", value: dueCount, highlight: dueCount > 0 },
            { icon: <BookOpen className="text-green-500" size={22}/>, label: "Total Decks", value: decks.length },
            { icon: <TrendingUp className="text-blue-500" size={22}/>, label: "Retention", value: `${retention}%` },
          ].map((s,i) => (
            <div key={i} className={`bg-white dark:bg-slate-800 rounded-2xl border p-5 ${s.highlight ? "border-indigo-300 dark:border-indigo-700" : "border-gray-200 dark:border-slate-700"}`}>
              <div className="flex items-center gap-2 mb-2">{s.icon}<span className="text-sm text-gray-500 dark:text-slate-400">{s.label}</span></div>
              <p className={`text-2xl font-bold ${s.highlight ? "text-indigo-600" : "text-gray-900 dark:text-white"}`}>{s.value}</p>
            </div>
          ))}
        </div>
        {dueCount > 0 && (
          <div className="bg-indigo-600 rounded-2xl p-6 mb-8 flex items-center justify-between">
            <div>
              <p className="text-indigo-100 text-sm font-medium">Cards waiting for review</p>
              <p className="text-white text-3xl font-bold mt-1">{dueCount} cards due</p>
            </div>
            <Link href="/decks" className="bg-white text-indigo-600 font-semibold px-5 py-2.5 rounded-xl hover:bg-indigo-50 transition">Study Now →</Link>
          </div>
        )}
        <div className="flex items-center justify-between mb-4">
          <h2 className="text-lg font-semibold text-gray-900 dark:text-white">Your Decks</h2>
          <div className="flex gap-2">
            <Link href="/decks/new" className="flex items-center gap-1 bg-indigo-600 hover:bg-indigo-700 text-white text-sm font-medium px-4 py-2 rounded-lg transition"><Plus size={16}/>New Deck</Link>
            <Link href="/decks" className="text-sm text-indigo-600 dark:text-indigo-400 hover:underline py-2 px-2">View all</Link>
          </div>
        </div>
        {decks.length === 0 ? (
          <div className="text-center py-16 bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700">
            <div className="text-5xl mb-3">🃏</div>
            <p className="text-gray-500 dark:text-slate-400 font-medium">No decks yet. Create your first one!</p>
            <Link href="/decks/new" className="mt-4 inline-block bg-indigo-600 text-white font-medium px-5 py-2.5 rounded-lg hover:bg-indigo-700 transition">Create Deck</Link>
          </div>
        ) : (
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
            {decks.map(deck => (
              <Link key={deck.id} href={`/decks/${deck.id}`} className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 p-5 hover:shadow-md transition-all hover:-translate-y-0.5 group">
                <div className="flex items-center gap-3 mb-3">
                  <div className="w-10 h-10 rounded-xl flex-shrink-0" style={{ backgroundColor: deck.color }}/>
                  <h3 className="font-semibold text-gray-900 dark:text-white truncate group-hover:text-indigo-600 transition">{deck.name}</h3>
                </div>
                <p className="text-sm text-gray-500 dark:text-slate-400">{deck.card_count} card{deck.card_count !== 1 ? "s" : ""}</p>
              </Link>
            ))}
          </div>
        )}
      </main>
    </div>
  );
}
'@

# ── app/decks/page.tsx ───────────────────────────────────────────
Set-Content "app\decks\page.tsx" @'
import { createClient } from "@/lib/supabase-server";
import { redirect } from "next/navigation";
import Navbar from "@/components/Navbar";
import Link from "next/link";
import { Plus } from "lucide-react";

export default async function DecksPage() {
  const supabase = createClient();
  const { data: { session } } = await supabase.auth.getSession();
  if (!session) redirect("/login");
  const today = new Date().toISOString();
  const { data: decks } = await supabase.from("decks").select("*").eq("user_id", session.user.id).order("updated_at", { ascending: false });
  const { data: dueCounts } = await supabase.from("cards").select("deck_id").eq("user_id", session.user.id).lte("due_date", today);
  const dueMap: Record<string, number> = {};
  dueCounts?.forEach(c => { dueMap[c.deck_id] = (dueMap[c.deck_id] ?? 0) + 1; });

  return (
    <div className="min-h-screen bg-gray-50 dark:bg-slate-900">
      <Navbar user={session.user}/>
      <main className="max-w-5xl mx-auto px-4 py-8">
        <div className="flex items-center justify-between mb-6">
          <h1 className="text-2xl font-bold text-gray-900 dark:text-white">My Decks</h1>
          <Link href="/decks/new" className="flex items-center gap-2 bg-indigo-600 hover:bg-indigo-700 text-white font-medium px-4 py-2.5 rounded-lg transition"><Plus size={18}/>New Deck</Link>
        </div>
        {(!decks || decks.length === 0) ? (
          <div className="text-center py-20 bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700">
            <div className="text-6xl mb-4">🃏</div>
            <p className="text-xl font-semibold text-gray-700 dark:text-slate-200 mb-2">No decks yet</p>
            <Link href="/decks/new" className="bg-indigo-600 text-white font-medium px-6 py-3 rounded-lg hover:bg-indigo-700 transition">Create First Deck</Link>
          </div>
        ) : (
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
            {decks.map(deck => {
              const due = dueMap[deck.id] ?? 0;
              return (
                <div key={deck.id} className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 overflow-hidden hover:shadow-md transition-all hover:-translate-y-0.5">
                  <div className="h-2" style={{ backgroundColor: deck.color }}/>
                  <div className="p-5">
                    <h3 className="font-semibold text-gray-900 dark:text-white text-lg mb-1 truncate">{deck.name}</h3>
                    {deck.description && <p className="text-sm text-gray-500 dark:text-slate-400 mb-3 line-clamp-2">{deck.description}</p>}
                    <div className="flex items-center justify-between mt-3">
                      <span className="text-sm text-gray-500 dark:text-slate-400">{deck.card_count} cards</span>
                      {due > 0 && <span className="text-xs bg-indigo-100 dark:bg-indigo-900/40 text-indigo-600 dark:text-indigo-300 font-semibold px-2 py-1 rounded-full">{due} due</span>}
                    </div>
                    <div className="flex gap-2 mt-4">
                      <Link href={`/decks/${deck.id}/study`} className="flex-1 text-center bg-indigo-600 hover:bg-indigo-700 text-white text-sm font-medium py-2 rounded-lg transition">Study</Link>
                      <Link href={`/decks/${deck.id}`} className="flex-1 text-center bg-gray-100 dark:bg-slate-700 hover:bg-gray-200 dark:hover:bg-slate-600 text-gray-700 dark:text-slate-200 text-sm font-medium py-2 rounded-lg transition">Manage</Link>
                    </div>
                  </div>
                </div>
              );
            })}
          </div>
        )}
      </main>
    </div>
  );
}
'@

# ── app/decks/new/page.tsx ───────────────────────────────────────
Set-Content "app\decks\new\page.tsx" @'
"use client";
import { useState } from "react";
import { useRouter } from "next/navigation";
import Navbar from "@/components/Navbar";

const COLORS = ["#6366f1","#ec4899","#f59e0b","#10b981","#3b82f6","#ef4444","#8b5cf6","#06b6d4"];

export default function NewDeckPage() {
  const router = useRouter();
  const [name, setName] = useState(""); const [description, setDescription] = useState(""); const [color, setColor] = useState(COLORS[0]);
  const [loading, setLoading] = useState(false); const [error, setError] = useState("");
  const handleCreate = async (e: React.FormEvent) => {
    e.preventDefault(); setError("");
    if (!name.trim()) { setError("Deck name is required."); return; }
    setLoading(true);
    const res = await fetch("/api/decks", { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ name: name.trim(), description: description.trim(), color }) });
    const data = await res.json();
    if (!res.ok) { setError(data.error ?? "Failed."); setLoading(false); return; }
    router.push(`/decks/${data.id}`);
  };
  return (
    <div className="min-h-screen bg-gray-50 dark:bg-slate-900">
      <Navbar/>
      <main className="max-w-lg mx-auto px-4 py-10">
        <h1 className="text-2xl font-bold text-gray-900 dark:text-white mb-6">Create New Deck</h1>
        <div className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 p-6">
          <form onSubmit={handleCreate} className="space-y-5">
            {error && <div className="bg-red-50 text-red-600 text-sm rounded-lg px-4 py-3">{error}</div>}
            <div>
              <label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-1">Deck Name *</label>
              <input value={name} onChange={e => setName(e.target.value.slice(0,100))} required className="w-full px-4 py-2.5 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-indigo-500 outline-none" placeholder="e.g. Spanish Vocabulary"/>
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-1">Description</label>
              <textarea value={description} onChange={e => setDescription(e.target.value.slice(0,500))} rows={3} className="w-full px-4 py-2.5 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-indigo-500 outline-none resize-none" placeholder="Optional…"/>
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-2">Color</label>
              <div className="flex gap-3 flex-wrap">
                {COLORS.map(c => <button key={c} type="button" onClick={() => setColor(c)} className="w-8 h-8 rounded-full transition-transform hover:scale-110" style={{ backgroundColor: c, outline: color===c ? `3px solid ${c}` : "none", outlineOffset: "2px" }}/>)}
              </div>
            </div>
            <div className="flex gap-3 pt-2">
              <button type="button" onClick={() => router.back()} className="flex-1 py-2.5 rounded-lg border border-gray-300 dark:border-slate-600 text-gray-700 dark:text-slate-300 hover:bg-gray-50 transition">Cancel</button>
              <button type="submit" disabled={loading} className="flex-1 bg-indigo-600 hover:bg-indigo-700 disabled:opacity-60 text-white font-semibold py-2.5 rounded-lg transition">{loading ? "Creating…" : "Create Deck"}</button>
            </div>
          </form>
        </div>
      </main>
    </div>
  );
}
'@

# ── app/decks/[id]/page.tsx ──────────────────────────────────────
Set-Content "app\decks\[id]\page.tsx" @'
"use client";
import { useEffect, useState, useCallback } from "react";
import { useParams, useRouter } from "next/navigation";
import Navbar from "@/components/Navbar";
import ImportCSV from "@/components/ImportCSV";
import { createClient } from "@/lib/supabase-browser";
import type { Deck, Card } from "@/types";
import { Plus, Pencil, Trash2, BookOpen, Download, Upload } from "lucide-react";

export default function DeckDetailPage() {
  const { id } = useParams<{ id: string }>();
  const router = useRouter();
  const [deck, setDeck] = useState<Deck | null>(null);
  const [cards, setCards] = useState<Card[]>([]);
  const [loading, setLoading] = useState(true);
  const [showAddCard, setShowAddCard] = useState(false);
  const [showImport, setShowImport] = useState(false);
  const [front, setFront] = useState(""); const [back, setBack] = useState(""); const [hint, setHint] = useState("");
  const [adding, setAdding] = useState(false); const [error, setError] = useState("");

  const fetchData = useCallback(async () => {
    const supabase = createClient();
    const [deckRes, cardsRes] = await Promise.all([
      supabase.from("decks").select("*").eq("id", id).single(),
      supabase.from("cards").select("*").eq("deck_id", id).order("created_at", { ascending: false }),
    ]);
    if (deckRes.error) { router.push("/decks"); return; }
    setDeck(deckRes.data); setCards(cardsRes.data ?? []); setLoading(false);
  }, [id, router]);

  useEffect(() => { fetchData(); }, [fetchData]);

  const addCard = async (e: React.FormEvent) => {
    e.preventDefault(); setError("");
    if (!front.trim() || !back.trim()) { setError("Front and back are required."); return; }
    setAdding(true);
    const res = await fetch("/api/cards", { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ deck_id: id, front: front.trim(), back: back.trim(), hint: hint.trim() }) });
    const data = await res.json();
    if (!res.ok) { setError(data.error ?? "Failed."); setAdding(false); return; }
    setCards(prev => [data, ...prev]); setFront(""); setBack(""); setHint(""); setShowAddCard(false); setAdding(false);
  };

  const deleteCard = async (cardId: string) => {
    if (!confirm("Delete this card?")) return;
    await fetch(`/api/cards/${cardId}`, { method: "DELETE" });
    setCards(prev => prev.filter(c => c.id !== cardId));
  };

  const exportCSV = () => {
    const rows = [["Front","Back","Hint"], ...cards.map(c => [c.front, c.back, c.hint ?? ""])];
    const csv = rows.map(r => r.map(cell => `"${cell.replace(/"/g,'""')}"`).join(",")).join("\n");
    const a = Object.assign(document.createElement("a"), { href: URL.createObjectURL(new Blob([csv], { type: "text/csv" })), download: `${deck?.name ?? "deck"}.csv` });
    a.click();
  };

  if (loading) return <div className="min-h-screen flex items-center justify-center"><div className="animate-spin w-8 h-8 border-4 border-indigo-600 border-t-transparent rounded-full"/></div>;

  return (
    <div className="min-h-screen bg-gray-50 dark:bg-slate-900">
      <Navbar/>
      <main className="max-w-4xl mx-auto px-4 py-8">
        <div className="flex items-start justify-between mb-6">
          <div className="flex items-center gap-3">
            <div className="w-12 h-12 rounded-xl" style={{ backgroundColor: deck?.color }}/>
            <div>
              <h1 className="text-2xl font-bold text-gray-900 dark:text-white">{deck?.name}</h1>
              {deck?.description && <p className="text-gray-500 text-sm">{deck.description}</p>}
              <p className="text-gray-400 text-sm">{cards.length} cards</p>
            </div>
          </div>
          <div className="flex gap-2 flex-wrap">
            <button onClick={exportCSV} className="flex items-center gap-1.5 text-sm px-3 py-2 rounded-lg border border-gray-300 dark:border-slate-600 text-gray-700 dark:text-slate-300 hover:bg-gray-50 dark:hover:bg-slate-700 transition"><Download size={15}/>Export</button>
            <button onClick={() => setShowImport(true)} className="flex items-center gap-1.5 text-sm px-3 py-2 rounded-lg border border-gray-300 dark:border-slate-600 text-gray-700 dark:text-slate-300 hover:bg-gray-50 dark:hover:bg-slate-700 transition"><Upload size={15}/>Import</button>
            <button onClick={() => router.push(`/decks/${id}/edit`)} className="flex items-center gap-1.5 text-sm px-3 py-2 rounded-lg border border-gray-300 dark:border-slate-600 text-gray-700 dark:text-slate-300 hover:bg-gray-50 dark:hover:bg-slate-700 transition"><Pencil size={15}/>Edit</button>
            <button onClick={() => router.push(`/decks/${id}/study`)} className="flex items-center gap-2 bg-indigo-600 hover:bg-indigo-700 text-white text-sm font-medium px-4 py-2 rounded-lg transition"><BookOpen size={15}/>Study</button>
          </div>
        </div>
        <div className="mb-6">
          {showAddCard ? (
            <div className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 p-5">
              <h3 className="font-semibold text-gray-900 dark:text-white mb-4">Add New Card</h3>
              <form onSubmit={addCard} className="space-y-3">
                {error && <div className="text-red-600 text-sm">{error}</div>}
                <div className="grid grid-cols-2 gap-3">
                  <div>
                    <label className="block text-xs font-medium text-gray-600 dark:text-slate-400 mb-1">Front *</label>
                    <textarea value={front} onChange={e => setFront(e.target.value.slice(0,500))} rows={3} className="w-full px-3 py-2 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white text-sm focus:ring-2 focus:ring-indigo-500 outline-none resize-none" placeholder="Question…"/>
                  </div>
                  <div>
                    <label className="block text-xs font-medium text-gray-600 dark:text-slate-400 mb-1">Back *</label>
                    <textarea value={back} onChange={e => setBack(e.target.value.slice(0,1000))} rows={3} className="w-full px-3 py-2 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white text-sm focus:ring-2 focus:ring-indigo-500 outline-none resize-none" placeholder="Answer…"/>
                  </div>
                </div>
                <input value={hint} onChange={e => setHint(e.target.value.slice(0,200))} className="w-full px-3 py-2 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white text-sm focus:ring-2 focus:ring-indigo-500 outline-none" placeholder="Hint (optional)"/>
                <div className="flex gap-2 justify-end">
                  <button type="button" onClick={() => setShowAddCard(false)} className="px-4 py-2 text-sm text-gray-600 hover:bg-gray-100 dark:hover:bg-slate-700 rounded-lg transition">Cancel</button>
                  <button type="submit" disabled={adding} className="px-4 py-2 bg-indigo-600 hover:bg-indigo-700 disabled:opacity-60 text-white text-sm font-medium rounded-lg transition">{adding ? "Adding…" : "Add Card"}</button>
                </div>
              </form>
            </div>
          ) : (
            <button onClick={() => setShowAddCard(true)} className="flex items-center gap-2 w-full py-3 border-2 border-dashed border-gray-300 dark:border-slate-600 rounded-xl text-gray-500 dark:text-slate-400 hover:border-indigo-400 hover:text-indigo-500 transition"><Plus size={18}/>Add a card</button>
          )}
        </div>
        {showImport && <ImportCSV deckId={id} onClose={() => setShowImport(false)} onImported={fetchData}/>}
        {cards.length === 0 ? (
          <div className="text-center py-12 text-gray-500 dark:text-slate-400">No cards yet. Add your first one above!</div>
        ) : (
          <div className="space-y-3">
            {cards.map(card => (
              <div key={card.id} className="bg-white dark:bg-slate-800 rounded-xl border border-gray-200 dark:border-slate-700 p-4 flex items-center gap-4 group hover:shadow-sm transition">
                <div className="flex-1 grid grid-cols-2 gap-4 min-w-0">
                  <div><p className="text-xs font-medium text-gray-400 mb-0.5">Front</p><p className="text-gray-900 dark:text-white text-sm line-clamp-2">{card.front}</p></div>
                  <div><p className="text-xs font-medium text-gray-400 mb-0.5">Back</p><p className="text-gray-700 dark:text-slate-300 text-sm line-clamp-2">{card.back}</p></div>
                </div>
                <div className="flex items-center gap-2 opacity-0 group-hover:opacity-100 transition flex-shrink-0">
                  <span className="text-xs text-gray-400">{card.total_reviews > 0 ? `${Math.round((card.correct_reviews/card.total_reviews)*100)}%` : "New"}</span>
                  <button onClick={() => deleteCard(card.id)} className="p-1.5 rounded-lg hover:bg-red-50 dark:hover:bg-red-900/20 text-gray-400 hover:text-red-500 transition"><Trash2 size={15}/></button>
                </div>
              </div>
            ))}
          </div>
        )}
      </main>
    </div>
  );
}
'@

# ── app/decks/[id]/study/page.tsx ───────────────────────────────
Set-Content "app\decks\[id]\study\page.tsx" @'
"use client";
import { useEffect, useState, useCallback } from "react";
import { useParams, useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase-browser";
import StudySession from "@/components/StudySession";
import type { Card, Deck } from "@/types";
import { BookOpen } from "lucide-react";
import Link from "next/link";

export default function StudyPage() {
  const { id } = useParams<{ id: string }>();
  const router = useRouter();
  const [deck, setDeck] = useState<Deck | null>(null);
  const [dueCards, setDueCards] = useState<Card[]>([]);
  const [loading, setLoading] = useState(true);
  const [sessionDone, setSessionDone] = useState(false);
  const [sessionStats, setSessionStats] = useState({ studied: 0, correct: 0 });

  const loadDueCards = useCallback(async () => {
    const supabase = createClient();
    const today = new Date().toISOString();
    const [deckRes, cardsRes] = await Promise.all([
      supabase.from("decks").select("*").eq("id", id).single(),
      supabase.from("cards").select("*").eq("deck_id", id).lte("due_date", today).order("due_date").limit(50),
    ]);
    if (deckRes.error) { router.push("/decks"); return; }
    setDeck(deckRes.data); setDueCards(cardsRes.data ?? []); setLoading(false);
  }, [id, router]);

  useEffect(() => { loadDueCards(); }, [loadDueCards]);

  if (loading) return <div className="min-h-screen flex items-center justify-center bg-gray-50 dark:bg-slate-900"><div className="animate-spin w-10 h-10 border-4 border-indigo-600 border-t-transparent rounded-full"/></div>;

  if (sessionDone) return (
    <div className="min-h-screen flex items-center justify-center bg-gray-50 dark:bg-slate-900 px-4">
      <div className="text-center max-w-sm">
        <div className="text-6xl mb-4">🎉</div>
        <h2 className="text-2xl font-bold text-gray-900 dark:text-white mb-2">Session Complete!</h2>
        <p className="text-gray-500 dark:text-slate-400 mb-6">You reviewed <strong>{sessionStats.studied}</strong> cards with a <strong>{sessionStats.studied > 0 ? Math.round((sessionStats.correct/sessionStats.studied)*100) : 0}%</strong> correct rate.</p>
        <div className="flex gap-3 justify-center">
          <button onClick={() => { setSessionDone(false); loadDueCards(); }} className="px-5 py-2.5 bg-indigo-600 hover:bg-indigo-700 text-white font-medium rounded-lg transition">Study Again</button>
          <Link href={`/decks/${id}`} className="px-5 py-2.5 border border-gray-300 dark:border-slate-600 text-gray-700 dark:text-slate-300 font-medium rounded-lg hover:bg-gray-50 dark:hover:bg-slate-700 transition">Back to Deck</Link>
        </div>
      </div>
    </div>
  );

  if (dueCards.length === 0) return (
    <div className="min-h-screen flex items-center justify-center bg-gray-50 dark:bg-slate-900 px-4">
      <div className="text-center max-w-sm">
        <div className="text-6xl mb-4">✅</div>
        <h2 className="text-2xl font-bold text-gray-900 dark:text-white mb-2">All caught up!</h2>
        <p className="text-gray-500 dark:text-slate-400 mb-6">No cards due for <strong>{deck?.name}</strong> right now.</p>
        <Link href={`/decks/${id}`} className="px-5 py-2.5 bg-indigo-600 hover:bg-indigo-700 text-white font-medium rounded-lg transition">Back to Deck</Link>
      </div>
    </div>
  );

  return (
    <div className="min-h-screen bg-gray-50 dark:bg-slate-900">
      <div className="max-w-2xl mx-auto px-4 py-6">
        <div className="flex items-center justify-between mb-8">
          <div className="flex items-center gap-2"><BookOpen className="text-indigo-600" size={20}/><span className="font-semibold text-gray-900 dark:text-white">{deck?.name}</span></div>
          <Link href={`/decks/${id}`} className="text-sm text-gray-500 hover:text-gray-700 dark:text-slate-400 transition">✕ Exit</Link>
        </div>
        <StudySession cards={dueCards} deckId={id} onComplete={(stats) => { setSessionStats(stats); setSessionDone(true); }}/>
      </div>
    </div>
  );
}
'@

# ── app/decks/[id]/edit/page.tsx ─────────────────────────────────
Set-Content "app\decks\[id]\edit\page.tsx" @'
"use client";
import { useEffect, useState } from "react";
import { useParams, useRouter } from "next/navigation";
import Navbar from "@/components/Navbar";
import { createClient } from "@/lib/supabase-browser";

const COLORS = ["#6366f1","#ec4899","#f59e0b","#10b981","#3b82f6","#ef4444","#8b5cf6","#06b6d4"];

export default function EditDeckPage() {
  const { id } = useParams<{ id: string }>(); const router = useRouter();
  const [name, setName] = useState(""); const [description, setDescription] = useState(""); const [color, setColor] = useState(COLORS[0]);
  const [loading, setLoading] = useState(true); const [saving, setSaving] = useState(false); const [error, setError] = useState("");

  useEffect(() => {
    createClient().from("decks").select("*").eq("id", id).single().then(({ data, error }) => {
      if (error || !data) { router.push("/decks"); return; }
      setName(data.name); setDescription(data.description ?? ""); setColor(data.color); setLoading(false);
    });
  }, [id, router]);

  const handleSave = async (e: React.FormEvent) => {
    e.preventDefault(); setError("");
    if (!name.trim()) { setError("Name required."); return; }
    setSaving(true);
    const res = await fetch(`/api/decks/${id}`, { method: "PATCH", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ name: name.trim(), description: description.trim(), color }) });
    if (!res.ok) { setError("Failed to save."); setSaving(false); return; }
    router.push(`/decks/${id}`);
  };

  const handleDelete = async () => {
    if (!confirm("Delete this deck and ALL its cards?")) return;
    await fetch(`/api/decks/${id}`, { method: "DELETE" });
    router.push("/decks");
  };

  if (loading) return <div className="min-h-screen flex items-center justify-center"><div className="animate-spin w-8 h-8 border-4 border-indigo-600 border-t-transparent rounded-full"/></div>;

  return (
    <div className="min-h-screen bg-gray-50 dark:bg-slate-900">
      <Navbar/>
      <main className="max-w-lg mx-auto px-4 py-10">
        <h1 className="text-2xl font-bold text-gray-900 dark:text-white mb-6">Edit Deck</h1>
        <div className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 p-6">
          <form onSubmit={handleSave} className="space-y-5">
            {error && <div className="bg-red-50 text-red-600 text-sm rounded-lg px-4 py-3">{error}</div>}
            <div><label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-1">Name *</label>
              <input value={name} onChange={e => setName(e.target.value.slice(0,100))} required className="w-full px-4 py-2.5 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-indigo-500 outline-none"/></div>
            <div><label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-1">Description</label>
              <textarea value={description} onChange={e => setDescription(e.target.value.slice(0,500))} rows={3} className="w-full px-4 py-2.5 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-indigo-500 outline-none resize-none"/></div>
            <div><label className="block text-sm font-medium text-gray-700 dark:text-slate-300 mb-2">Color</label>
              <div className="flex gap-3 flex-wrap">{COLORS.map(c => <button key={c} type="button" onClick={() => setColor(c)} className="w-8 h-8 rounded-full transition-transform hover:scale-110" style={{ backgroundColor: c, outline: color===c ? `3px solid ${c}` : "none", outlineOffset: "2px" }}/>)}</div></div>
            <div className="flex gap-3 pt-2">
              <button type="button" onClick={() => router.back()} className="flex-1 py-2.5 rounded-lg border border-gray-300 dark:border-slate-600 text-gray-700 dark:text-slate-300 hover:bg-gray-50 transition">Cancel</button>
              <button type="submit" disabled={saving} className="flex-1 bg-indigo-600 hover:bg-indigo-700 disabled:opacity-60 text-white font-semibold py-2.5 rounded-lg transition">{saving ? "Saving…" : "Save"}</button>
            </div>
          </form>
          <div className="mt-6 pt-6 border-t border-gray-200 dark:border-slate-700">
            <button onClick={handleDelete} className="w-full py-2.5 rounded-lg bg-red-50 dark:bg-red-900/20 text-red-600 hover:bg-red-100 font-medium transition">🗑 Delete Deck</button>
          </div>
        </div>
      </main>
    </div>
  );
}
'@

# ── app/stats/page.tsx ───────────────────────────────────────────
Set-Content "app\stats\page.tsx" @'
import { createClient } from "@/lib/supabase-server";
import { redirect } from "next/navigation";
import Navbar from "@/components/Navbar";
import StatsChart from "@/components/StatsChart";

export default async function StatsPage() {
  const supabase = createClient();
  const { data: { session } } = await supabase.auth.getSession();
  if (!session) redirect("/login");
  const uid = session.user.id;
  const [sessionsRes, cardsRes] = await Promise.all([
    supabase.from("study_sessions").select("*").eq("user_id", uid).order("completed_at", { ascending: false }).limit(30),
    supabase.from("cards").select("total_reviews,correct_reviews,ease_factor,repetitions").eq("user_id", uid),
  ]);
  const sessions = sessionsRes.data ?? [];
  const cards = cardsRes.data ?? [];
  const totalReviews = cards.reduce((a,c) => a+c.total_reviews, 0);
  const totalCorrect = cards.reduce((a,c) => a+c.correct_reviews, 0);
  const retention = totalReviews > 0 ? Math.round((totalCorrect/totalReviews)*100) : 0;
  const masteredCards = cards.filter(c => c.repetitions >= 5).length;
  const avgEF = cards.length > 0 ? (cards.reduce((a,c) => a+c.ease_factor,0)/cards.length).toFixed(2) : "—";
  const dayMap: Record<string, { studied: number; correct: number }> = {};
  for (let i=13; i>=0; i--) { const d=new Date(); d.setDate(d.getDate()-i); dayMap[d.toISOString().slice(0,10)]={studied:0,correct:0}; }
  sessions.forEach(s => { const k=s.completed_at.slice(0,10); if(dayMap[k]){dayMap[k].studied+=s.cards_studied;dayMap[k].correct+=s.cards_correct;} });
  const chartData = Object.entries(dayMap).map(([date,v]) => ({ date: new Date(date).toLocaleDateString("en-US",{month:"short",day:"numeric"}), studied: v.studied, correct: v.correct, retention: v.studied>0?Math.round((v.correct/v.studied)*100):0 }));

  return (
    <div className="min-h-screen bg-gray-50 dark:bg-slate-900">
      <Navbar user={session.user}/>
      <main className="max-w-5xl mx-auto px-4 py-8">
        <h1 className="text-2xl font-bold text-gray-900 dark:text-white mb-6">Your Stats</h1>
        <div className="grid grid-cols-2 md:grid-cols-4 gap-4 mb-8">
          {[{label:"Total Reviews",value:totalReviews},{label:"Retention Rate",value:`${retention}%`},{label:"Cards Mastered",value:masteredCards},{label:"Avg. Ease Factor",value:avgEF}].map(s => (
            <div key={s.label} className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 p-5">
              <p className="text-sm text-gray-500 dark:text-slate-400 mb-1">{s.label}</p>
              <p className="text-2xl font-bold text-gray-900 dark:text-white">{s.value}</p>
            </div>
          ))}
        </div>
        <div className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 p-6 mb-6">
          <h2 className="font-semibold text-gray-900 dark:text-white mb-4">14-Day Activity</h2>
          <StatsChart data={chartData}/>
        </div>
        {sessions.length > 0 && (
          <div className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 p-6">
            <h2 className="font-semibold text-gray-900 dark:text-white mb-4">Recent Sessions</h2>
            <div className="space-y-3">
              {sessions.slice(0,10).map(s => (
                <div key={s.id} className="flex items-center justify-between py-2 border-b border-gray-100 dark:border-slate-700 last:border-0">
                  <div><p className="text-sm font-medium text-gray-900 dark:text-white">{s.cards_studied} cards</p><p className="text-xs text-gray-400">{new Date(s.completed_at).toLocaleDateString("en-US",{weekday:"short",month:"short",day:"numeric"})}</p></div>
                  <p className="text-sm font-semibold text-indigo-600">{s.cards_studied>0?Math.round((s.cards_correct/s.cards_studied)*100):0}%</p>
                </div>
              ))}
            </div>
          </div>
        )}
      </main>
    </div>
  );
}
'@

# ── app/api/decks/route.ts ───────────────────────────────────────
Set-Content "app\api\decks\route.ts" @'
import { createClient, requireAuth } from "@/lib/supabase-server";
import { NextResponse } from "next/server";
import { sanitizeText, sanitizeColor } from "@/lib/sanitize";

export async function GET() {
  try {
    const session = await requireAuth();
    const supabase = createClient();
    const { data, error } = await supabase.from("decks").select("*").eq("user_id", session.user.id).order("updated_at", { ascending: false });
    if (error) throw error;
    return NextResponse.json(data);
  } catch { return NextResponse.json({ error: "Unauthorized" }, { status: 401 }); }
}

export async function POST(req: Request) {
  try {
    const session = await requireAuth();
    const supabase = createClient();
    const body = await req.json().catch(() => ({}));
    const name = sanitizeText(body.name, 100);
    const description = sanitizeText(body.description, 500);
    const color = sanitizeColor(body.color);
    if (!name) return NextResponse.json({ error: "Name is required." }, { status: 400 });
    const { count } = await supabase.from("decks").select("id", { count: "exact", head: true }).eq("user_id", session.user.id);
    if ((count ?? 0) >= 50) return NextResponse.json({ error: "Deck limit (50) reached." }, { status: 400 });
    const { data, error } = await supabase.from("decks").insert({ user_id: session.user.id, name, description, color }).select().single();
    if (error) throw error;
    return NextResponse.json(data, { status: 201 });
  } catch (e: any) {
    if (e?.message === "Unauthorized") return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    return NextResponse.json({ error: "Internal error" }, { status: 500 });
  }
}
'@

# ── app/api/decks/[id]/route.ts ──────────────────────────────────
Set-Content "app\api\decks\[id]\route.ts" @'
import { createClient, requireAuth } from "@/lib/supabase-server";
import { NextResponse } from "next/server";
import { sanitizeText, sanitizeColor } from "@/lib/sanitize";

export async function PATCH(req: Request, { params }: { params: { id: string } }) {
  try {
    const session = await requireAuth();
    const supabase = createClient();
    const body = await req.json().catch(() => ({}));
    const name = sanitizeText(body.name, 100);
    const description = sanitizeText(body.description, 500);
    const color = sanitizeColor(body.color);
    if (!name) return NextResponse.json({ error: "Name is required." }, { status: 400 });
    const { data, error } = await supabase.from("decks").update({ name, description, color }).eq("id", params.id).eq("user_id", session.user.id).select().single();
    if (error) throw error;
    if (!data) return NextResponse.json({ error: "Not found" }, { status: 404 });
    return NextResponse.json(data);
  } catch (e: any) {
    if (e?.message === "Unauthorized") return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    return NextResponse.json({ error: "Internal error" }, { status: 500 });
  }
}

export async function DELETE(req: Request, { params }: { params: { id: string } }) {
  try {
    const session = await requireAuth();
    const supabase = createClient();
    await supabase.from("decks").delete().eq("id", params.id).eq("user_id", session.user.id);
    return NextResponse.json({ success: true });
  } catch (e: any) {
    if (e?.message === "Unauthorized") return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    return NextResponse.json({ error: "Internal error" }, { status: 500 });
  }
}
'@

# ── app/api/cards/route.ts ───────────────────────────────────────
Set-Content "app\api\cards\route.ts" @'
import { createClient, requireAuth } from "@/lib/supabase-server";
import { NextResponse } from "next/server";
import { sanitizeText } from "@/lib/sanitize";

export async function POST(req: Request) {
  try {
    const session = await requireAuth();
    const supabase = createClient();
    const body = await req.json().catch(() => ({}));
    const deck_id = typeof body.deck_id === "string" ? body.deck_id.trim() : "";
    const front = sanitizeText(body.front, 500);
    const back = sanitizeText(body.back, 1000);
    const hint = sanitizeText(body.hint, 200);
    if (!deck_id || !front || !back) return NextResponse.json({ error: "deck_id, front and back are required." }, { status: 400 });
    const { data: deck } = await supabase.from("decks").select("id").eq("id", deck_id).eq("user_id", session.user.id).single();
    if (!deck) return NextResponse.json({ error: "Deck not found." }, { status: 404 });
    const { count } = await supabase.from("cards").select("id", { count: "exact", head: true }).eq("deck_id", deck_id);
    if ((count ?? 0) >= 1000) return NextResponse.json({ error: "Card limit (1000) reached." }, { status: 400 });
    const { data, error } = await supabase.from("cards").insert({ deck_id, user_id: session.user.id, front, back, hint: hint||null }).select().single();
    if (error) throw error;
    return NextResponse.json(data, { status: 201 });
  } catch (e: any) {
    if (e?.message === "Unauthorized") return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    return NextResponse.json({ error: "Internal error" }, { status: 500 });
  }
}
'@

# ── app/api/cards/[id]/route.ts ──────────────────────────────────
Set-Content "app\api\cards\[id]\route.ts" @'
import { createClient, requireAuth } from "@/lib/supabase-server";
import { NextResponse } from "next/server";
import { sanitizeText } from "@/lib/sanitize";

export async function PATCH(req: Request, { params }: { params: { id: string } }) {
  try {
    const session = await requireAuth();
    const supabase = createClient();
    const body = await req.json().catch(() => ({}));
    const front = sanitizeText(body.front, 500);
    const back = sanitizeText(body.back, 1000);
    const hint = sanitizeText(body.hint, 200);
    if (!front || !back) return NextResponse.json({ error: "front and back required." }, { status: 400 });
    const { data, error } = await supabase.from("cards").update({ front, back, hint: hint||null }).eq("id", params.id).eq("user_id", session.user.id).select().single();
    if (error) throw error;
    return NextResponse.json(data);
  } catch (e: any) {
    if (e?.message === "Unauthorized") return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    return NextResponse.json({ error: "Internal error" }, { status: 500 });
  }
}

export async function DELETE(req: Request, { params }: { params: { id: string } }) {
  try {
    const session = await requireAuth();
    const supabase = createClient();
    await supabase.from("cards").delete().eq("id", params.id).eq("user_id", session.user.id);
    return NextResponse.json({ success: true });
  } catch (e: any) {
    if (e?.message === "Unauthorized") return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    return NextResponse.json({ error: "Internal error" }, { status: 500 });
  }
}
'@

# ── app/api/study/review/route.ts ────────────────────────────────
Set-Content "app\api\study\review\route.ts" @'
import { createClient, requireAuth } from "@/lib/supabase-server";
import { NextResponse } from "next/server";
import { calculateSRS } from "@/lib/srs";
import type { Rating } from "@/types";

export async function POST(req: Request) {
  try {
    const session = await requireAuth();
    const supabase = createClient();
    const body = await req.json().catch(() => ({}));
    const card_id = typeof body.card_id === "string" ? body.card_id.trim() : "";
    const deck_id = typeof body.deck_id === "string" ? body.deck_id.trim() : "";
    const rating = Number(body.rating) as Rating;
    if (!card_id || !deck_id || ![0,1,2,3].includes(rating)) return NextResponse.json({ error: "Invalid payload." }, { status: 400 });
    const { data: card, error: cardErr } = await supabase.from("cards").select("*").eq("id", card_id).eq("user_id", session.user.id).single();
    if (cardErr || !card) return NextResponse.json({ error: "Card not found." }, { status: 404 });
    const srs = calculateSRS(rating, card.ease_factor, card.interval_days, card.repetitions);
    const isCorrect = rating >= 2;
    await supabase.from("cards").update({ ease_factor: srs.ease_factor, interval_days: srs.interval_days, repetitions: srs.repetitions, due_date: srs.due_date, total_reviews: card.total_reviews+1, correct_reviews: card.correct_reviews+(isCorrect?1:0) }).eq("id", card_id).eq("user_id", session.user.id);
    await supabase.from("study_logs").insert({ user_id: session.user.id, card_id, deck_id, rating });
    return NextResponse.json({ ...srs, is_correct: isCorrect });
  } catch (e: any) {
    if (e?.message === "Unauthorized") return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    return NextResponse.json({ error: "Internal error" }, { status: 500 });
  }
}
'@

# ── app/api/import/route.ts ──────────────────────────────────────
Set-Content "app\api\import\route.ts" @'
import { createClient, requireAuth } from "@/lib/supabase-server";
import { NextResponse } from "next/server";
import { sanitizeText } from "@/lib/sanitize";

export async function POST(req: Request) {
  try {
    const session = await requireAuth();
    const supabase = createClient();
    const body = await req.json().catch(() => ({}));
    const deck_id = typeof body.deck_id === "string" ? body.deck_id.trim() : "";
    const rows: unknown[] = Array.isArray(body.rows) ? body.rows : [];
    if (!deck_id) return NextResponse.json({ error: "deck_id required." }, { status: 400 });
    if (rows.length === 0) return NextResponse.json({ error: "No rows provided." }, { status: 400 });
    if (rows.length > 500) return NextResponse.json({ error: "Max 500 rows per import." }, { status: 400 });
    const { data: deck } = await supabase.from("decks").select("id,card_count").eq("id", deck_id).eq("user_id", session.user.id).single();
    if (!deck) return NextResponse.json({ error: "Deck not found." }, { status: 404 });
    if ((deck.card_count ?? 0) + rows.length > 1000) return NextResponse.json({ error: "Would exceed 1000-card limit." }, { status: 400 });
    const cards = rows.map((row: any) => ({
      deck_id, user_id: session.user.id,
      front: sanitizeText(row.front ?? row[0], 500),
      back: sanitizeText(row.back ?? row[1], 1000),
      hint: sanitizeText(row.hint ?? row[2] ?? "", 200) || null,
    })).filter(c => c.front && c.back);
    if (cards.length === 0) return NextResponse.json({ error: "No valid rows found." }, { status: 400 });
    const { error } = await supabase.from("cards").insert(cards);
    if (error) throw error;
    return NextResponse.json({ imported: cards.length });
  } catch (e: any) {
    if (e?.message === "Unauthorized") return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    return NextResponse.json({ error: "Internal error" }, { status: 500 });
  }
}
'@

Write-Host ""
Write-Host "✅ All files created successfully!" -ForegroundColor Green
Write-Host ""
Write-Host "Next steps:" -ForegroundColor Yellow
Write-Host "1. Add your Supabase keys to .env.local" -ForegroundColor White
Write-Host "2. Run: npm run dev" -ForegroundColor White
Write-Host "3. Open: http://localhost:3000" -ForegroundColor White