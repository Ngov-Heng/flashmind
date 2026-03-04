# Mobile Enhancements Script
Write-Host "Adding mobile enhancements..." -ForegroundColor Cyan

# ── app/manifest.ts (PWA) ────────────────────────────────────────
Set-Content "app\manifest.ts" @'
import { MetadataRoute } from "next";

export default function manifest(): MetadataRoute.Manifest {
  return {
    name: "FlashMind - Smart Flashcards",
    short_name: "FlashMind",
    description: "Master anything with spaced repetition flashcards.",
    start_url: "/",
    display: "standalone",
    background_color: "#f9fafb",
    theme_color: "#6366f1",
    orientation: "portrait",
    icons: [
      { src: "/icon-192.png", sizes: "192x192", type: "image/png" },
      { src: "/icon-512.png", sizes: "512x512", type: "image/png" },
      { src: "/icon-512.png", sizes: "512x512", type: "image/png", purpose: "maskable" },
    ],
  };
}
'@

# ── app/layout.tsx (updated with PWA meta tags) ──────────────────
Set-Content "app\layout.tsx" @'
import type { Metadata, Viewport } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "FlashMind - Smart Flashcards",
  description: "Master anything with spaced repetition flashcards.",
  manifest: "/manifest.webmanifest",
  appleWebApp: {
    capable: true,
    statusBarStyle: "default",
    title: "FlashMind",
  },
};

export const viewport: Viewport = {
  themeColor: "#6366f1",
  width: "device-width",
  initialScale: 1,
  maximumScale: 1,
  userScalable: false,
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" suppressHydrationWarning>
      <head>
        <link rel="apple-touch-icon" href="/icon-192.png" />
        <meta name="mobile-web-app-capable" content="yes" />
      </head>
      <body>
        <script dangerouslySetInnerHTML={{ __html: `(function(){try{var t=localStorage.getItem("theme");if(t==="dark"||(!t&&window.matchMedia("(prefers-color-scheme: dark)").matches)){document.documentElement.classList.add("dark")}}catch(e){}})();` }} />
        {children}
      </body>
    </html>
  );
}
'@

# ── components/BottomNav.tsx ─────────────────────────────────────
Set-Content "components\BottomNav.tsx" @'
"use client";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { LayoutDashboard, BookOpen, BarChart2, Plus } from "lucide-react";

export default function BottomNav() {
  const pathname = usePathname();

  const links = [
    { href: "/dashboard", label: "Home", icon: LayoutDashboard },
    { href: "/decks", label: "Decks", icon: BookOpen },
    { href: "/decks/new", label: "New", icon: Plus, special: true },
    { href: "/stats", label: "Stats", icon: BarChart2 },
  ];

  return (
    <nav className="fixed bottom-0 left-0 right-0 z-50 md:hidden bg-white/90 dark:bg-slate-900/90 backdrop-blur-md border-t border-gray-200 dark:border-slate-700 safe-bottom">
      <div className="flex items-center justify-around px-2 py-2">
        {links.map(({ href, label, icon: Icon, special }) => {
          const active = pathname === href || (href !== "/decks/new" && pathname.startsWith(href));
          if (special) return (
            <Link key={href} href={href}
              className="flex flex-col items-center justify-center w-14 h-14 bg-indigo-600 rounded-2xl shadow-lg shadow-indigo-500/30 active:scale-95 transition-transform">
              <Icon size={22} className="text-white" />
            </Link>
          );
          return (
            <Link key={href} href={href}
              className={`flex flex-col items-center justify-center gap-1 px-3 py-1.5 rounded-xl min-w-[60px] active:scale-95 transition-all ${active ? "text-indigo-600 dark:text-indigo-400" : "text-gray-500 dark:text-slate-400"}`}>
              <Icon size={22} />
              <span className="text-[10px] font-medium">{label}</span>
            </Link>
          );
        })}
      </div>
    </nav>
  );
}
'@

# ── components/SwipeCard.tsx ─────────────────────────────────────
Set-Content "components\SwipeCard.tsx" @'
"use client";
import { useRef, useState } from "react";

interface Props {
  onSwipeLeft?: () => void;
  onSwipeRight?: () => void;
  onSwipeUp?: () => void;
  children: React.ReactNode;
}

export default function SwipeCard({ onSwipeLeft, onSwipeRight, onSwipeUp, children }: Props) {
  const startX = useRef(0);
  const startY = useRef(0);
  const [dragging, setDragging] = useState(false);
  const [offset, setOffset] = useState(0);
  const THRESHOLD = 80;

  const onTouchStart = (e: React.TouchEvent) => {
    startX.current = e.touches[0].clientX;
    startY.current = e.touches[0].clientY;
    setDragging(true);
  };

  const onTouchMove = (e: React.TouchEvent) => {
    if (!dragging) return;
    const dx = e.touches[0].clientX - startX.current;
    const dy = e.touches[0].clientY - startY.current;
    if (Math.abs(dx) > Math.abs(dy)) {
      setOffset(dx);
    }
  };

  const onTouchEnd = (e: React.TouchEvent) => {
    const dx = e.changedTouches[0].clientX - startX.current;
    const dy = e.changedTouches[0].clientY - startY.current;
    setDragging(false);
    setOffset(0);

    if (Math.abs(dx) > Math.abs(dy)) {
      if (dx > THRESHOLD && onSwipeRight) onSwipeRight();
      else if (dx < -THRESHOLD && onSwipeLeft) onSwipeLeft();
    } else {
      if (dy < -THRESHOLD && onSwipeUp) onSwipeUp();
    }
  };

  return (
    <div
      onTouchStart={onTouchStart}
      onTouchMove={onTouchMove}
      onTouchEnd={onTouchEnd}
      style={{
        transform: `translateX(${offset}px) rotate(${offset * 0.03}deg)`,
        transition: dragging ? "none" : "transform 0.3s ease",
      }}
    >
      {/* Swipe hint overlays */}
      {offset > 30 && (
        <div className="absolute top-4 left-4 z-10 bg-green-500 text-white text-sm font-bold px-3 py-1 rounded-full opacity-90">
          😊 Good
        </div>
      )}
      {offset < -30 && (
        <div className="absolute top-4 right-4 z-10 bg-red-500 text-white text-sm font-bold px-3 py-1 rounded-full opacity-90">
          😓 Again
        </div>
      )}
      {children}
    </div>
  );
}
'@

# ── components/StudySession.tsx (updated with swipe) ────────────
Set-Content "components\StudySession.tsx" @'
"use client";
import { useState, useEffect, useCallback } from "react";
import type { Card, Rating } from "@/types";
import { RatingLabel, RatingColor } from "@/types";
import FlashCard from "./FlashCard";
import SwipeCard from "./SwipeCard";

interface Props {
  cards: Card[];
  deckId: string;
  onComplete: (stats: { studied: number; correct: number }) => void;
}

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

  // Keyboard shortcuts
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
    <div className="animate-fade-in pb-24 md:pb-0">
      {/* Progress */}
      <div className="mb-6">
        <div className="flex justify-between text-sm text-gray-500 dark:text-slate-400 mb-2">
          <span>{current + 1} / {queue.length}</span><span>{progress}%</span>
        </div>
        <div className="h-2 bg-gray-200 dark:bg-slate-700 rounded-full overflow-hidden">
          <div className="h-full bg-indigo-600 transition-all duration-300 rounded-full" style={{ width: `${progress}%` }} />
        </div>
      </div>

      {/* Swipeable card */}
      <div className="relative">
        <SwipeCard
          onSwipeRight={flipped ? () => handleRate(2) : undefined}
          onSwipeLeft={flipped ? () => handleRate(0) : undefined}
          onSwipeUp={!flipped ? () => setFlipped(true) : undefined}
        >
          <FlashCard card={currentCard} onFlip={setFlipped} />
        </SwipeCard>
      </div>

      {/* Mobile swipe hints */}
      {!flipped && (
        <p className="text-center text-xs text-gray-400 mt-3 md:hidden">
          Swipe up to flip
        </p>
      )}
      {flipped && (
        <p className="text-center text-xs text-gray-400 mt-1 md:hidden">
          Swipe right = Good · Swipe left = Again
        </p>
      )}

      {/* Rating buttons */}
      {flipped && (
        <div className="mt-6 animate-slide-up">
          <p className="text-center text-sm text-gray-500 dark:text-slate-400 mb-3 hidden md:block">How well did you know this?</p>
          <div className="grid grid-cols-4 gap-2 md:gap-3">
            {([0, 1, 2, 3] as Rating[]).map(r => (
              <button key={r} onClick={() => handleRate(r)} disabled={loading}
                className={`${RatingColor[r]} text-white font-semibold py-3 md:py-3 rounded-xl transition disabled:opacity-50 active:scale-95`}>
                <span className="block text-base md:text-lg">{r + 1}</span>
                <span className="block text-xs mt-0.5">{RatingLabel[r]}</span>
              </button>
            ))}
          </div>
          <p className="text-center text-xs text-gray-400 mt-3 hidden md:block">
            Keyboard: 1 Again · 2 Hard · 3 Good · 4 Easy
          </p>
        </div>
      )}
    </div>
  );
}
'@

# ── components/Navbar.tsx (hide on mobile, show on desktop) ──────
Set-Content "components\Navbar.tsx" @'
"use client";
import Link from "next/link";
import { useRouter, usePathname } from "next/navigation";
import { createClient } from "@/lib/supabase-browser";
import ThemeToggle from "./ThemeToggle";
import BottomNav from "./BottomNav";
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
    <>
      {/* Desktop navbar */}
      <nav className="sticky top-0 z-50 bg-white/80 dark:bg-slate-900/80 backdrop-blur-md border-b border-gray-200 dark:border-slate-700">
        <div className="max-w-6xl mx-auto px-4 flex items-center h-14 gap-6">
          <Link href="/dashboard" className="flex items-center gap-2 font-bold text-gray-900 dark:text-white">
            <div className="w-7 h-7 bg-indigo-600 rounded-lg flex items-center justify-center">
              <Brain size={16} className="text-white" />
            </div>
            <span className="hidden sm:inline">FlashMind</span>
          </Link>
          <div className="hidden md:flex items-center gap-1 flex-1">
            {links.map(({ href, label, icon: Icon }) => (
              <Link key={href} href={href}
                className={`flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-sm font-medium transition ${pathname.startsWith(href) ? "bg-indigo-50 dark:bg-indigo-900/30 text-indigo-600 dark:text-indigo-400" : "text-gray-600 dark:text-slate-400 hover:bg-gray-100 dark:hover:bg-slate-800"}`}>
                <Icon size={16} />{label}
              </Link>
            ))}
          </div>
          <div className="flex items-center gap-2 ml-auto">
            <ThemeToggle />
            {user && (
              <button onClick={handleSignOut}
                className="hidden md:flex items-center gap-1.5 text-sm text-gray-500 dark:text-slate-400 hover:text-gray-700 dark:hover:text-slate-200 px-2 py-1.5 rounded-lg hover:bg-gray-100 dark:hover:bg-slate-800 transition">
                <LogOut size={16} /> Sign out
              </button>
            )}
          </div>
        </div>
      </nav>

      {/* Mobile bottom nav */}
      <BottomNav />
    </>
  );
}
'@

# ── app/globals.css (add safe area + mobile tweaks) ──────────────
Set-Content "app\globals.css" @'
@tailwind base;
@tailwind components;
@tailwind utilities;

@import url('https://fonts.googleapis.com/css2?family=Inter:wght@300;400;500;600;700&display=swap');

:root { --foreground: #111827; --background: #f9fafb; --card-bg: #ffffff; --border: #e5e7eb; --muted: #6b7280; }
.dark { --foreground: #f9fafb; --background: #0f172a; --card-bg: #1e293b; --border: #334155; --muted: #94a3b8; }
* { box-sizing: border-box; }

body {
  font-family: "Inter", system-ui, sans-serif;
  background-color: var(--background);
  color: var(--foreground);
  transition: background-color 0.2s, color 0.2s;
  -webkit-tap-highlight-color: transparent;
  overscroll-behavior: none;
}

/* Safe area for notched phones */
.safe-bottom { padding-bottom: env(safe-area-inset-bottom); }

/* Add bottom padding on mobile so content isnt hidden by bottom nav */
main { padding-bottom: 5rem; }
@media (min-width: 768px) { main { padding-bottom: 0; } }

/* 3D Card Flip */
.perspective { perspective: 1000px; }
.card-inner { position: relative; width: 100%; height: 100%; transition: transform 0.5s cubic-bezier(0.4,0,0.2,1); transform-style: preserve-3d; }
.card-inner.flipped { transform: rotateY(180deg); }
.card-face { position: absolute; inset: 0; backface-visibility: hidden; -webkit-backface-visibility: hidden; border-radius: 1rem; display: flex; align-items: center; justify-content: center; }
.card-back { transform: rotateY(180deg); }

/* Animations */
@keyframes flipIn { 0%{transform:rotateY(90deg);opacity:0} 100%{transform:rotateY(0);opacity:1} }
@keyframes slideUp { 0%{transform:translateY(10px);opacity:0} 100%{transform:translateY(0);opacity:1} }
@keyframes fadeIn { 0%{opacity:0} 100%{opacity:1} }
@keyframes flicker { 0%,100%{opacity:1;transform:scale(1)} 50%{opacity:0.8;transform:scale(1.05)} }

.animate-flip-in { animation: flipIn 0.4s ease-out; }
.animate-slide-up { animation: slideUp 0.3s ease-out; }
.animate-fade-in { animation: fadeIn 0.3s ease-out; }
.streak-icon { animation: flicker 1.5s ease-in-out infinite; }

/* Scrollbar */
::-webkit-scrollbar { width: 6px; }
::-webkit-scrollbar-track { background: transparent; }
::-webkit-scrollbar-thumb { background: var(--border); border-radius: 3px; }

/* Better touch targets */
button, a { min-height: 44px; }
'@

Write-Host ""
Write-Host "✅ Mobile enhancements added!" -ForegroundColor Green
Write-Host ""
Write-Host "What was added:" -ForegroundColor Yellow
Write-Host "  - Swipe gestures on flashcards (up=flip, right=good, left=again)" -ForegroundColor White
Write-Host "  - Bottom navigation bar for mobile" -ForegroundColor White
Write-Host "  - PWA support (add to home screen)" -ForegroundColor White
Write-Host "  - Better touch targets (44px minimum)" -ForegroundColor White
Write-Host "  - Safe area support for notched phones" -ForegroundColor White
Write-Host ""
Write-Host "Now restart: npm run dev" -ForegroundColor Cyan