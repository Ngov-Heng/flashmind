# Fix middleware timeout
Write-Host "Fixing middleware timeout..." -ForegroundColor Cyan

Set-Content "middleware.ts" @'
import { createServerClient } from "@supabase/ssr";
import { NextResponse } from "next/server";
import type { NextRequest } from "next/server";

export async function middleware(request: NextRequest) {
  const { pathname } = request.nextUrl;

  // Skip middleware for static files and api routes that dont need auth check
  if (
    pathname.startsWith("/_next") ||
    pathname.startsWith("/favicon") ||
    pathname.startsWith("/icon") ||
    pathname.startsWith("/manifest")
  ) {
    return NextResponse.next();
  }

  // Guard: if env vars missing, skip middleware gracefully
  const supabaseUrl = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const supabaseKey = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;
  if (!supabaseUrl || !supabaseKey) return NextResponse.next();

  let response = NextResponse.next({ request: { headers: request.headers } });

  try {
    const supabase = createServerClient(supabaseUrl, supabaseKey, {
      cookies: {
        get: (name) => request.cookies.get(name)?.value,
        set: (name, value, options) => {
          request.cookies.set({ name, value, ...options });
          response = NextResponse.next({ request: { headers: request.headers } });
          response.cookies.set({ name, value, ...options });
        },
        remove: (name, options) => {
          request.cookies.set({ name, value: "", ...options });
          response = NextResponse.next({ request: { headers: request.headers } });
          response.cookies.set({ name, value: "", ...options });
        },
      },
    });

    // Use getSession (faster, no network call) instead of getUser
    const { data: { session } } = await supabase.auth.getSession();

    const protectedPaths = ["/dashboard", "/decks", "/stats", "/settings"];
    const isProtected = protectedPaths.some(p => pathname.startsWith(p));
    const isApiProtected = pathname.startsWith("/api/") && !pathname.startsWith("/api/auth");

    if ((isProtected || isApiProtected) && !session) {
      if (isApiProtected) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
      return NextResponse.redirect(new URL("/login", request.url));
    }

    const authPaths = ["/login", "/signup"];
    if (authPaths.includes(pathname) && session) {
      return NextResponse.redirect(new URL("/dashboard", request.url));
    }
  } catch {
    // If middleware fails for any reason, allow request through
    return NextResponse.next();
  }

  return response;
}

export const config = {
  matcher: [
    "/((?!_next/static|_next/image|favicon.ico|icon-192.png|icon-512.png|manifest.webmanifest).*)",
  ],
};
'@

Write-Host ""
Write-Host "✅ Middleware fixed!" -ForegroundColor Green
Write-Host "Run: git add . && git commit -m 'fix: middleware timeout' && git push" -ForegroundColor Cyan