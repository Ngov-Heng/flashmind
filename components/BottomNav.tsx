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
