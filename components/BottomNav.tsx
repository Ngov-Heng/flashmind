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
