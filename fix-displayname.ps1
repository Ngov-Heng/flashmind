# Fix emoji picker triggering form submit
Write-Host "Fixing emoji picker..." -ForegroundColor Cyan

Set-Content "components\DeckAvatarPicker.tsx" @'
"use client";
import { useState, useRef } from "react";
import { Camera, X } from "lucide-react";

const EMOJIS = [
  "📚","🧠","🎯","🔥","⚡","🌟","💡","🎓","🏆","📝",
  "🔬","🧪","🌍","🗺️","🎨","🎵","🏋️","💻","🧮","📊",
  "🇰🇭","🇺🇸","🇯🇵","🇫🇷","🇪🇸","🇩🇪","🇨🇳","🇰🇷",
  "🐶","🐱","🦁","🐯","🦊","🐼","🐨","🦋","🌸","🌺",
];

const COLORS = ["#6366f1","#ec4899","#f59e0b","#10b981","#3b82f6","#ef4444","#8b5cf6","#06b6d4","#14b8a6","#f97316"];

interface Props {
  currentEmoji?: string | null;
  currentColor: string;
  currentCoverUrl?: string | null;
  onEmojiChange: (emoji: string | null) => void;
  onColorChange: (color: string) => void;
  onCoverChange: (url: string | null, file?: File) => void;
}

export default function DeckAvatarPicker({ currentEmoji, currentColor, currentCoverUrl, onEmojiChange, onColorChange, onCoverChange }: Props) {
  const [tab, setTab] = useState<"color" | "emoji" | "photo">("color");
  const [previewUrl, setPreviewUrl] = useState<string | null>(currentCoverUrl ?? null);
  const fileRef = useRef<HTMLInputElement>(null);

  const handleFile = (file: File) => {
    if (file.size > 2 * 1024 * 1024) { alert("Image must be under 2MB"); return; }
    if (!file.type.startsWith("image/")) { alert("Please select an image file"); return; }
    const url = URL.createObjectURL(file);
    setPreviewUrl(url);
    onCoverChange(url, file);
  };

  // ALL handlers use e.preventDefault() + e.stopPropagation() to block form submit
  const pick = (e: React.MouseEvent, fn: () => void) => {
    e.preventDefault();
    e.stopPropagation();
    fn();
  };

  return (
    <div className="space-y-3">
      {/* Preview */}
      <div className="flex items-center gap-4">
        <div
          className="w-16 h-16 rounded-2xl flex-shrink-0 flex items-center justify-center text-3xl shadow-sm overflow-hidden"
          style={{ backgroundColor: previewUrl ? "transparent" : currentColor }}
        >
          {previewUrl ? (
            <img src={previewUrl} alt="cover" className="w-full h-full object-cover" />
          ) : currentEmoji ? (
            <span>{currentEmoji}</span>
          ) : (
            <span className="text-white font-bold text-xl">D</span>
          )}
        </div>
        {(previewUrl || currentEmoji) && (
          <button
            type="button"
            onClick={e => pick(e, () => { setPreviewUrl(null); onCoverChange(null); onEmojiChange(null); })}
            className="flex items-center gap-1 text-xs text-red-500 px-2 py-1 rounded-lg border border-red-200 dark:border-red-800 hover:bg-red-50 transition"
          >
            <X size={12} /> Reset
          </button>
        )}
      </div>

      {/* Tabs */}
      <div className="flex gap-1 bg-gray-100 dark:bg-slate-700 p-1 rounded-xl">
        {[
          { key: "color", label: "🎨 Color" },
          { key: "emoji", label: "😊 Emoji" },
          { key: "photo", label: "📷 Photo" },
        ].map(t => (
          <button
            key={t.key}
            type="button"
            onClick={e => pick(e, () => setTab(t.key as any))}
            className={`flex-1 text-xs font-medium py-1.5 rounded-lg transition ${tab === t.key ? "bg-white dark:bg-slate-600 text-gray-900 dark:text-white shadow-sm" : "text-gray-500 dark:text-slate-400"}`}
          >
            {t.label}
          </button>
        ))}
      </div>

      {/* Color tab */}
      {tab === "color" && (
        <div className="flex gap-2 flex-wrap p-1">
          {COLORS.map(c => (
            <button
              key={c}
              type="button"
              onClick={e => pick(e, () => { onColorChange(c); onEmojiChange(null); })}
              className="w-9 h-9 rounded-full transition-transform hover:scale-110 active:scale-95"
              style={{
                backgroundColor: c,
                outline: currentColor === c && !currentEmoji ? `3px solid ${c}` : "none",
                outlineOffset: "2px",
              }}
            />
          ))}
        </div>
      )}

      {/* Emoji tab */}
      {tab === "emoji" && (
        <div className="grid grid-cols-8 gap-1.5 max-h-36 overflow-y-auto p-1">
          {EMOJIS.map(e => (
            <button
              key={e}
              type="button"
              onClick={evt => pick(evt, () => onEmojiChange(e))}
              className={`text-xl p-1.5 rounded-lg hover:bg-gray-100 dark:hover:bg-slate-700 transition active:scale-95 ${currentEmoji === e ? "bg-indigo-100 dark:bg-indigo-900/40 ring-2 ring-indigo-500" : ""}`}
            >
              {e}
            </button>
          ))}
        </div>
      )}

      {/* Photo tab */}
      {tab === "photo" && (
        <div>
          <div
            onClick={e => { e.preventDefault(); e.stopPropagation(); fileRef.current?.click(); }}
            className="border-2 border-dashed border-gray-300 dark:border-slate-600 rounded-xl p-6 text-center cursor-pointer hover:border-indigo-400 transition"
          >
            <Camera className="mx-auto text-gray-400 mb-2" size={24} />
            <p className="text-sm text-gray-600 dark:text-slate-300 font-medium">Upload a photo</p>
            <p className="text-xs text-gray-400 mt-1">PNG, JPG up to 2MB</p>
            <input
              ref={fileRef}
              type="file"
              accept="image/*"
              className="hidden"
              onChange={e => { if (e.target.files?.[0]) handleFile(e.target.files[0]); }}
            />
          </div>
        </div>
      )}
    </div>
  );
}
'@

Write-Host "✅ Emoji picker fixed!" -ForegroundColor Green
Write-Host "Run: git add . && git commit -m 'fix: emoji picker no longer submits form' && git push" -ForegroundColor Cyan