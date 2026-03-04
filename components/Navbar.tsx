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
