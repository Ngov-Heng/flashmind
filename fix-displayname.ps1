# Fix display name save and refresh
Write-Host "Fixing display name save..." -ForegroundColor Cyan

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
      supabase.from("profiles").select("*").eq("id", data.user.id).single().then(({ data: profile }) => {
        if (profile?.display_name) setDisplayName(profile.display_name);
      });
    });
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

    // Update both profiles table AND auth metadata
    const [profileRes, metaRes] = await Promise.all([
      supabase.from("profiles").update({ display_name: displayName.trim().slice(0, 50) }).eq("id", user.id),
      supabase.auth.updateUser({ data: { display_name: displayName.trim().slice(0, 50) } }),
    ]);

    if (profileRes.error) {
      setError("Failed to save: " + profileRes.error.message);
      setSaving(false);
      return;
    }

    setSaved(true);
    setSaving(false);
    setTimeout(() => {
      setSaved(false);
      // Force dashboard to reload with new name
      router.refresh();
    }, 1500);
  };

  const changeFontSize = (size: string) => {
    setFontSize(size);
    try { localStorage.setItem("fontSize", size); } catch {}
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

        {/* Profile */}
        <div className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 p-5 mb-4">
          <div className="flex items-center gap-3 mb-4">
            <div className="w-8 h-8 bg-indigo-100 dark:bg-indigo-900/30 rounded-lg flex items-center justify-center">
              <User size={16} className="text-indigo-600" />
            </div>
            <h2 className="font-semibold text-gray-900 dark:text-white">Profile</h2>
          </div>
          <div className="mb-4">
            <label className="block text-xs font-medium text-gray-500 dark:text-slate-400 mb-1">Email</label>
            <p className="text-sm text-gray-700 dark:text-slate-300 bg-gray-50 dark:bg-slate-700/50 px-3 py-2.5 rounded-lg">{email}</p>
          </div>
          <div className="mb-4">
            <label className="block text-xs font-medium text-gray-500 dark:text-slate-400 mb-1">Display Name</label>
            <input
              value={displayName}
              onChange={e => setDisplayName(e.target.value.slice(0, 50))}
              onKeyDown={e => e.key === "Enter" && saveName()}
              placeholder="Your name"
              className="w-full px-3 py-2.5 border border-gray-300 dark:border-slate-600 rounded-lg bg-white dark:bg-slate-700 text-gray-900 dark:text-white text-sm focus:ring-2 focus:ring-indigo-500 outline-none"
            />
            <p className="text-xs text-gray-400 mt-1">{displayName.length}/50</p>
          </div>
          {error && <p className="text-red-600 text-xs mb-3 bg-red-50 dark:bg-red-900/20 px-3 py-2 rounded-lg">{error}</p>}
          <button onClick={saveName} disabled={saving}
            className="w-full bg-indigo-600 hover:bg-indigo-700 disabled:opacity-60 text-white font-semibold py-2.5 rounded-xl transition text-sm flex items-center justify-center gap-2">
            {saved ? <><Check size={16} /> Saved! Redirecting...</> : saving ? "Saving..." : "Save Changes"}
          </button>
        </div>

        {/* Appearance */}
        <div className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 p-5 mb-4">
          <div className="flex items-center gap-3 mb-4">
            <div className="w-8 h-8 bg-purple-100 dark:bg-purple-900/30 rounded-lg flex items-center justify-center">
              <Type size={16} className="text-purple-600" />
            </div>
            <h2 className="font-semibold text-gray-900 dark:text-white">Appearance</h2>
          </div>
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

        {/* Sign out */}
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
              <p className="text-sm text-gray-700 dark:text-slate-300 mb-3">Are you sure? This cannot be undone.</p>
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

        <p className="text-center text-xs text-gray-400 mt-6">FlashMind v1.0.0 · Made with ❤️</p>
      </main>
    </div>
  );
}
'@

Write-Host "✅ Display name save fixed!" -ForegroundColor Green
Write-Host "Run: git add . && git commit -m 'fix: display name save and refresh' && git push" -ForegroundColor Cyan