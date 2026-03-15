# Settings page + bigger logo
Write-Host "Adding Settings page and fixing logo..." -ForegroundColor Cyan

# ── Create settings folder ────────────────────────────────────────
New-Item -ItemType Directory -Force -Path "app\settings" | Out-Null

# ── app/settings/page.tsx ─────────────────────────────────────────
Set-Content "app\settings\page.tsx" @'
"use client";
import { useEffect, useState } from "react";
import { useRouter } from "next/navigation";
import Navbar from "@/components/Navbar";
import { createClient } from "@/lib/supabase-browser";
import { User, Type, Moon, Sun, LogOut, Trash2, ChevronRight, Check } from "lucide-react";

const FONT_SIZES = [
  { label: "Small", value: "text-sm", size: "14px" },
  { label: "Normal", value: "text-base", size: "16px" },
  { label: "Large", value: "text-lg", size: "18px" },
  { label: "Extra Large", value: "text-xl", size: "20px" },
];

export default function SettingsPage() {
  const router = useRouter();
  const [user, setUser] = useState<any>(null);
  const [displayName, setDisplayName] = useState("");
  const [email, setEmail] = useState("");
  const [saving, setSaving] = useState(false);
  const [saved, setSaved] = useState(false);
  const [error, setError] = useState("");
  const [fontSize, setFontSize] = useState("text-base");
  const [dark, setDark] = useState(false);
  const [showDeleteConfirm, setShowDeleteConfirm] = useState(false);

  useEffect(() => {
    const supabase = createClient();
    supabase.auth.getUser().then(({ data }) => {
      if (!data.user) { router.push("/login"); return; }
      setUser(data.user);
      setEmail(data.user.email ?? "");
      // Load profile
      supabase.from("profiles").select("*").eq("id", data.user.id).single().then(({ data: profile }) => {
        if (profile?.display_name) setDisplayName(profile.display_name);
      });
    });
    // Load saved font size
    try {
      const saved = localStorage.getItem("fontSize");
      if (saved) setFontSize(saved);
    } catch {}
    setDark(document.documentElement.classList.contains("dark"));
  }, [router]);

  const saveName = async () => {
    if (!displayName.trim()) { setError("Name cannot be empty."); return; }
    setSaving(true); setError("");
    const supabase = createClient();
    const { error: err } = await supabase.from("profiles").update({ display_name: displayName.trim().slice(0, 50) }).eq("id", user.id);
    if (err) { setError("Failed to save."); setSaving(false); return; }
    setSaved(true);
    setTimeout(() => setSaved(false), 2000);
    setSaving(false);
  };

  const changeFontSize = (size: string) => {
    setFontSize(size);
    try { localStorage.setItem("fontSize", size); } catch {}
    // Apply to document
    document.documentElement.classList.remove("text-sm", "text-base", "text-lg", "text-xl");
    document.documentElement.classList.add(size);
  };

  const toggleTheme = () => {
    const next = !dark;
    setDark(next);
    document.documentElement.classList.toggle("dark", next);
    try { localStorage.setItem("theme", next ? "dark" : "light"); } catch {}
  };

  const handleSignOut = async () => {
    const supabase = createClient();
    await supabase.auth.signOut();
    router.push("/login");
  };

  const handleDeleteAccount = async () => {
    // Sign out and clear data
    const supabase = createClient();
    await supabase.from("profiles").delete().eq("id", user.id);
    await supabase.auth.signOut();
    router.push("/login");
  };

  return (
    <div className="min-h-screen bg-gray-50 dark:bg-slate-900">
      <Navbar user={user} />
      <main className="max-w-lg mx-auto px-4 py-6 pb-28 animate-fade-in">
        <h1 className="text-xl font-bold text-gray-900 dark:text-white mb-6">Settings</h1>

        {/* Profile section */}
        <div className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 p-5 mb-4">
          <div className="flex items-center gap-3 mb-4">
            <div className="w-8 h-8 bg-indigo-100 dark:bg-indigo-900/30 rounded-lg flex items-center justify-center">
              <User size={16} className="text-indigo-600" />
            </div>
            <h2 className="font-semibold text-gray-900 dark:text-white">Profile</h2>
          </div>

          {/* Email (read only) */}
          <div className="mb-4">
            <label className="block text-xs font-medium text-gray-500 dark:text-slate-400 mb-1">Email</label>
            <p className="text-sm text-gray-700 dark:text-slate-300 bg-gray-50 dark:bg-slate-700/50 px-3 py-2.5 rounded-lg">{email}</p>
          </div>

          {/* Display name */}
          <div className="mb-4">
            <label className="block text-xs font-medium text-gray-500 dark:text-slate-400 mb-1">Display Name</label>
            <input
              value={displayName}
              onChange={e => setDisplayName(e.target.value.slice(0, 50))}
              placeholder="Your name"
              className="w-full px-3 py-2.5 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white text-sm focus:ring-2 focus:ring-indigo-500 outline-none"
            />
            <p className="text-xs text-gray-400 mt-1">{displayName.length}/50</p>
          </div>

          {error && <p className="text-red-600 text-xs mb-3">{error}</p>}

          <button onClick={saveName} disabled={saving}
            className="w-full bg-indigo-600 hover:bg-indigo-700 disabled:opacity-60 text-white font-semibold py-2.5 rounded-xl transition text-sm flex items-center justify-center gap-2">
            {saved ? <><Check size={16} /> Saved!</> : saving ? "Saving..." : "Save Changes"}
          </button>
        </div>

        {/* Appearance section */}
        <div className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 p-5 mb-4">
          <div className="flex items-center gap-3 mb-4">
            <div className="w-8 h-8 bg-purple-100 dark:bg-purple-900/30 rounded-lg flex items-center justify-center">
              <Type size={16} className="text-purple-600" />
            </div>
            <h2 className="font-semibold text-gray-900 dark:text-white">Appearance</h2>
          </div>

          {/* Dark mode toggle */}
          <div className="flex items-center justify-between mb-5 py-1">
            <div className="flex items-center gap-3">
              {dark ? <Moon size={18} className="text-indigo-400" /> : <Sun size={18} className="text-amber-500" />}
              <span className="text-sm text-gray-700 dark:text-slate-300">{dark ? "Dark Mode" : "Light Mode"}</span>
            </div>
            <button onClick={toggleTheme}
              className={`relative w-12 h-6 rounded-full transition-colors ${dark ? "bg-indigo-600" : "bg-gray-300"}`}>
              <div className={`absolute top-0.5 w-5 h-5 bg-white rounded-full shadow transition-transform ${dark ? "translate-x-6" : "translate-x-0.5"}`} />
            </button>
          </div>

          {/* Font size */}
          <div>
            <p className="text-sm text-gray-700 dark:text-slate-300 mb-3">Font Size</p>
            <div className="grid grid-cols-2 gap-2">
              {FONT_SIZES.map(f => (
                <button key={f.value} onClick={() => changeFontSize(f.value)}
                  className={`flex items-center justify-between px-3 py-2.5 rounded-xl border transition ${fontSize === f.value ? "border-indigo-500 bg-indigo-50 dark:bg-indigo-900/20 text-indigo-600" : "border-gray-200 dark:border-slate-600 text-gray-700 dark:text-slate-300 hover:bg-gray-50 dark:hover:bg-slate-700"}`}>
                  <span style={{ fontSize: f.size }} className="font-medium">{f.label}</span>
                  {fontSize === f.value && <Check size={14} className="text-indigo-600" />}
                </button>
              ))}
            </div>
          </div>
        </div>

        {/* Account section */}
        <div className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 overflow-hidden mb-4">
          <button onClick={handleSignOut}
            className="w-full flex items-center justify-between px-5 py-4 hover:bg-gray-50 dark:hover:bg-slate-700 transition">
            <div className="flex items-center gap-3">
              <LogOut size={18} className="text-gray-500" />
              <span className="text-sm text-gray-700 dark:text-slate-300">Sign Out</span>
            </div>
            <ChevronRight size={16} className="text-gray-400" />
          </button>
        </div>

        {/* Danger zone */}
        <div className="bg-white dark:bg-slate-800 rounded-2xl border border-red-200 dark:border-red-900/50 overflow-hidden">
          <div className="px-5 py-3 border-b border-red-100 dark:border-red-900/30">
            <p className="text-xs font-semibold text-red-500 uppercase tracking-wide">Danger Zone</p>
          </div>
          {!showDeleteConfirm ? (
            <button onClick={() => setShowDeleteConfirm(true)}
              className="w-full flex items-center justify-between px-5 py-4 hover:bg-red-50 dark:hover:bg-red-900/10 transition">
              <div className="flex items-center gap-3">
                <Trash2 size={18} className="text-red-500" />
                <span className="text-sm text-red-600">Delete Account</span>
              </div>
              <ChevronRight size={16} className="text-red-400" />
            </button>
          ) : (
            <div className="px-5 py-4">
              <p className="text-sm text-gray-700 dark:text-slate-300 mb-3">Are you sure? This will delete your profile and all data.</p>
              <div className="flex gap-2">
                <button onClick={() => setShowDeleteConfirm(false)}
                  className="flex-1 py-2 rounded-lg border border-gray-300 dark:border-slate-600 text-sm text-gray-600 dark:text-slate-400 hover:bg-gray-50 transition">
                  Cancel
                </button>
                <button onClick={handleDeleteAccount}
                  className="flex-1 py-2 rounded-lg bg-red-500 hover:bg-red-600 text-white text-sm font-medium transition">
                  Delete
                </button>
              </div>
            </div>
          )}
        </div>

        {/* App version */}
        <p className="text-center text-xs text-gray-400 mt-6">FlashMind v1.0.0 · Made with ❤️</p>
      </main>
    </div>
  );
}
'@

# ── Update BottomNav to include Settings ─────────────────────────
Set-Content "components\BottomNav.tsx" @'
"use client";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { LayoutDashboard, BookOpen, Plus, BarChart2, Settings } from "lucide-react";

export default function BottomNav() {
  const pathname = usePathname();
  const links = [
    { href: "/dashboard", label: "Home", icon: LayoutDashboard },
    { href: "/decks", label: "Decks", icon: BookOpen },
    { href: "/decks/new", label: "New", icon: Plus, special: true },
    { href: "/stats", label: "Stats", icon: BarChart2 },
    { href: "/settings", label: "Settings", icon: Settings },
  ];

  return (
    <nav className="fixed bottom-0 left-0 right-0 z-50 md:hidden bg-white/95 dark:bg-slate-900/95 backdrop-blur-md border-t border-gray-200 dark:border-slate-700 safe-bottom">
      <div className="flex items-center justify-around px-1 py-1">
        {links.map(({ href, label, icon: Icon, special }) => {
          const active = pathname === href ||
            (href !== "/decks/new" && href !== "/dashboard" && pathname.startsWith(href)) ||
            (href === "/dashboard" && pathname === "/dashboard");
          if (special) return (
            <Link key={href} href={href} prefetch={true}
              className="flex flex-col items-center justify-center w-11 h-11 bg-indigo-600 rounded-2xl shadow-lg shadow-indigo-500/25 active:scale-95 transition-transform">
              <Icon size={20} className="text-white" />
            </Link>
          );
          return (
            <Link key={href} href={href} prefetch={true}
              className={`flex flex-col items-center justify-center gap-0.5 px-2 py-1.5 rounded-xl min-w-[48px] active:scale-95 transition-all ${active ? "text-indigo-600 dark:text-indigo-400" : "text-gray-400 dark:text-slate-500"}`}>
              <Icon size={19} />
              <span className="text-[9px] font-medium">{label}</span>
            </Link>
          );
        })}
      </div>
    </nav>
  );
}
'@

# ── Update Navbar to include Settings link + bigger logo ─────────
Set-Content "components\Navbar.tsx" @'
"use client";
import Link from "next/link";
import { useRouter, usePathname } from "next/navigation";
import { createClient } from "@/lib/supabase-browser";
import ThemeToggle from "./ThemeToggle";
import BottomNav from "./BottomNav";
import { Brain, LayoutDashboard, BookOpen, BarChart2, Settings, LogOut } from "lucide-react";

interface Props { user?: { email?: string } | null; }

export default function Navbar({ user }: Props) {
  const router = useRouter();
  const pathname = usePathname();

  const handleSignOut = async () => {
    const supabase = createClient();
    await supabase.auth.signOut();
    router.push("/login");
    router.refresh();
  };

  const links = [
    { href: "/dashboard", label: "Dashboard", icon: LayoutDashboard },
    { href: "/decks", label: "Decks", icon: BookOpen },
    { href: "/stats", label: "Stats", icon: BarChart2 },
    { href: "/settings", label: "Settings", icon: Settings },
  ];

  return (
    <>
      <nav className="sticky top-0 z-50 bg-white/80 dark:bg-slate-900/80 backdrop-blur-md border-b border-gray-200 dark:border-slate-700">
        <div className="max-w-6xl mx-auto px-4 flex items-center h-14 gap-4">
          {/* Bigger logo */}
          <Link href="/dashboard" prefetch={true} className="flex items-center gap-2.5 font-bold text-gray-900 dark:text-white flex-shrink-0">
            <div className="w-9 h-9 bg-indigo-600 rounded-xl flex items-center justify-center shadow-md shadow-indigo-500/30">
              <Brain size={20} className="text-white" />
            </div>
            <span className="hidden sm:inline text-base font-bold">FlashMind</span>
          </Link>

          <div className="hidden md:flex items-center gap-1 flex-1">
            {links.map(({ href, label, icon: Icon }) => (
              <Link key={href} href={href} prefetch={true}
                className={`flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-sm font-medium transition ${pathname.startsWith(href) ? "bg-indigo-50 dark:bg-indigo-900/30 text-indigo-600 dark:text-indigo-400" : "text-gray-600 dark:text-slate-400 hover:bg-gray-100 dark:hover:bg-slate-800"}`}>
                <Icon size={15} />{label}
              </Link>
            ))}
          </div>

          <div className="flex items-center gap-1 ml-auto">
            <ThemeToggle />
            {user && (
              <button onClick={handleSignOut}
                className="hidden md:flex items-center gap-1.5 text-xs text-gray-500 dark:text-slate-400 hover:text-gray-700 px-2 py-1.5 rounded-lg hover:bg-gray-100 dark:hover:bg-slate-800 transition">
                <LogOut size={14} /> Sign out
              </button>
            )}
          </div>
        </div>
      </nav>
      <BottomNav />
    </>
  );
}
'@

# ── Fix StudySession — optimistic updates (instant UI, background sync) ──
Set-Content "components\StudySession.tsx" @'
"use client";
import { useState, useEffect, useCallback } from "react";
import type { Card, Rating } from "@/types";
import { RatingLabel, RatingBg } from "@/types";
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
  const currentCard = queue[current];
  const progress = Math.round((current / queue.length) * 100);

  const handleFlip = () => setFlipped(prev => !prev);

  const handleRate = useCallback((rating: Rating) => {
    if (!currentCard || !flipped) return;

    // ✅ OPTIMISTIC: update UI instantly
    const isCorrect = rating >= 2;
    const newStudied = studied + 1;
    const newCorrect = correct + (isCorrect ? 1 : 0);
    setStudied(newStudied);
    setCorrect(newCorrect);

    if (current + 1 >= queue.length) {
      onComplete({ studied: newStudied, correct: newCorrect });
    } else {
      setCurrent(p => p + 1);
      setFlipped(false);
    }

    // 🔄 BACKGROUND: sync with server silently
    fetch("/api/study/review", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ card_id: currentCard.id, deck_id: deckId, rating }),
    }).catch(() => {});
  }, [currentCard, flipped, studied, correct, current, queue.length, deckId, onComplete]);

  useEffect(() => {
    const handler = (e: KeyboardEvent) => {
      if (e.target instanceof HTMLInputElement || e.target instanceof HTMLTextAreaElement) return;
      if (e.key === " " || e.code === "Space") {
        e.preventDefault();
        setFlipped(prev => !prev);
        return;
      }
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
      {/* Progress */}
      <div className="mb-4">
        <div className="flex justify-between text-xs text-gray-500 dark:text-slate-400 mb-1.5">
          <span>{current + 1} / {queue.length}</span>
          <span>{progress}%</span>
        </div>
        <div className="h-1.5 bg-gray-200 dark:bg-slate-700 rounded-full overflow-hidden">
          <div className="h-full bg-indigo-600 transition-all duration-300 rounded-full" style={{ width: `${progress}%` }} />
        </div>
      </div>

      {/* Card */}
      <SwipeCard
        onSwipeRight={flipped ? () => handleRate(2) : undefined}
        onSwipeLeft={flipped ? () => handleRate(0) : undefined}
        onSwipeUp={!flipped ? () => setFlipped(true) : undefined}
      >
        <FlashCard card={currentCard} flipped={flipped} onFlip={handleFlip} />
      </SwipeCard>

      {!flipped && (
        <p className="text-center text-xs text-gray-400 mt-2 md:hidden">Tap card or swipe up to flip</p>
      )}
      {flipped && (
        <p className="text-center text-xs text-gray-400 mt-1 md:hidden">Swipe right = Good · Swipe left = Again</p>
      )}

      {/* Rating buttons */}
      {flipped && (
        <div className="mt-4 animate-slide-up">
          <p className="text-center text-xs text-gray-500 dark:text-slate-400 mb-3 hidden md:block">
            How well did you know this?
          </p>
          <div className="grid grid-cols-2 gap-3">
            {([0, 1, 2, 3] as Rating[]).map(r => (
              <button
                key={r}
                onClick={() => handleRate(r)}
                style={{ backgroundColor: RatingBg[r] }}
                className="text-white font-bold py-4 rounded-2xl transition-all active:scale-95 shadow-sm"
              >
                <span className="block text-xl">{r + 1}</span>
                <span className="block text-sm mt-0.5">{RatingLabel[r]}</span>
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

# ── Fix decks page text alignment ────────────────────────────────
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
      <Navbar user={session.user} />
      <main className="max-w-5xl mx-auto px-4 py-6 pb-28 animate-fade-in">
        <div className="flex items-center justify-between mb-5">
          <h1 className="text-xl sm:text-2xl font-bold text-gray-900 dark:text-white">My Decks</h1>
          <Link href="/decks/new" className="flex items-center gap-1.5 bg-indigo-600 hover:bg-indigo-700 text-white font-medium px-4 py-2.5 rounded-xl transition text-sm active:scale-95">
            <Plus size={16} /> New Deck
          </Link>
        </div>

        {(!decks || decks.length === 0) ? (
          <div className="text-center py-16 bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700">
            <div className="text-5xl mb-4">🃏</div>
            <p className="text-lg font-semibold text-gray-700 dark:text-slate-200 mb-2">No decks yet</p>
            <Link href="/decks/new" className="bg-indigo-600 text-white font-medium px-5 py-2.5 rounded-lg hover:bg-indigo-700 transition text-sm inline-block">
              Create First Deck
            </Link>
          </div>
        ) : (
          <div className="flex flex-col gap-3">
            {decks.map(deck => {
              const due = dueMap[deck.id] ?? 0;
              return (
                <div key={deck.id} className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 overflow-hidden hover:shadow-md transition-all active:scale-[0.99]">
                  <div className="h-1.5" style={{ backgroundColor: deck.color }} />
                  <div className="p-4">
                    <div className="flex items-start justify-between mb-1">
                      <h3 className="font-semibold text-gray-900 dark:text-white text-base">{deck.name}</h3>
                      {due > 0 && (
                        <span className="flex-shrink-0 ml-2 text-xs bg-indigo-100 dark:bg-indigo-900/40 text-indigo-600 dark:text-indigo-300 font-semibold px-2.5 py-1 rounded-full">
                          {due} due
                        </span>
                      )}
                    </div>
                    {deck.description && (
                      <p className="text-sm text-gray-500 dark:text-slate-400 mb-2 leading-relaxed">{deck.description}</p>
                    )}
                    <p className="text-xs text-gray-400 dark:text-slate-500 mb-3">{deck.card_count} card{deck.card_count !== 1 ? "s" : ""}</p>
                    <div className="flex gap-2">
                      <Link href={`/decks/${deck.id}/study`} prefetch={true}
                        className="flex-1 text-center bg-indigo-600 hover:bg-indigo-700 text-white text-sm font-semibold py-2.5 rounded-xl transition active:scale-95">
                        Study
                      </Link>
                      <Link href={`/decks/${deck.id}`} prefetch={true}
                        className="flex-1 text-center bg-gray-100 dark:bg-slate-700 hover:bg-gray-200 dark:hover:bg-slate-600 text-gray-700 dark:text-slate-200 text-sm font-medium py-2.5 rounded-xl transition active:scale-95">
                        Manage
                      </Link>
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

Write-Host ""
Write-Host "✅ Settings page + bigger logo added!" -ForegroundColor Green
Write-Host ""
Write-Host "What was added:" -ForegroundColor Yellow
Write-Host "  - Settings page with profile name editor" -ForegroundColor White
Write-Host "  - Font size selector (Small/Normal/Large/Extra Large)" -ForegroundColor White
Write-Host "  - Dark/Light mode toggle in settings" -ForegroundColor White
Write-Host "  - Sign out button" -ForegroundColor White
Write-Host "  - Delete account option" -ForegroundColor White
Write-Host "  - Settings icon in bottom nav and desktop nav" -ForegroundColor White
Write-Host "  - Bigger logo in navbar" -ForegroundColor White
Write-Host ""
Write-Host "Run: git add . && git commit -m 'feat: settings page and bigger logo' && git push" -ForegroundColor Cyan