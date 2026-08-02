# Fix middleware - remove Supabase call entirely, use cookie check only
Write-Host "Fixing middleware..." -ForegroundColor Cyan

Set-Content "middleware.ts" @'
import { NextResponse } from "next/server";
import type { NextRequest } from "next/server";

export function middleware(request: NextRequest) {
  const { pathname } = request.nextUrl;

  const protectedPaths = ["/dashboard", "/decks", "/stats", "/settings"];
  const authPaths = ["/login", "/signup"];

  const isProtected = protectedPaths.some(p => pathname.startsWith(p));
  const isAuth = authPaths.some(p => pathname.startsWith(p));

  // Check for Supabase session cookie (fast — no network call)
  const hasSession = request.cookies.getAll().some(c =>
    c.name.includes("auth-token") || c.name.includes("sb-") && c.name.includes("-auth-token")
  );

  // Redirect to login if accessing protected page without session
  if (isProtected && !hasSession) {
    return NextResponse.redirect(new URL("/login", request.url));
  }

  // Redirect to dashboard if already logged in and visiting auth pages
  if (isAuth && hasSession) {
    return NextResponse.redirect(new URL("/dashboard", request.url));
  }

  return NextResponse.next();
}

export const config = {
  matcher: [
    "/dashboard/:path*",
    "/decks/:path*",
    "/stats/:path*",
    "/settings/:path*",
    "/login",
    "/signup",
  ],
};
'@

Write-Host ""
Write-Host "✅ Middleware fixed - no more timeouts!" -ForegroundColor Green
Write-Host "Run: git add . && git commit -m 'fix: remove Supabase from middleware, use cookie check' && git push" -ForegroundColor Cyan