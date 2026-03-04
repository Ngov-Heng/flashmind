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
