"use client";
import { useState, useRef } from "react";
import Papa from "papaparse";
import { Upload, X, AlertCircle } from "lucide-react";

interface Props { deckId: string; onClose: () => void; onImported: () => void; }

export default function ImportCSV({ deckId, onClose, onImported }: Props) {
  const fileRef = useRef<HTMLInputElement>(null);
  const [preview, setPreview] = useState<{ front: string; back: string; hint: string }[]>([]);
  const [error, setError] = useState("");
  const [loading, setLoading] = useState(false);
  const [success, setSuccess] = useState(false);

  const handleFile = (file: File) => {
    setError("");
    if (file.size > 1048576) { setError("File too large (max 1MB)."); return; }
    if (!file.name.endsWith(".csv")) { setError("Only CSV files are accepted."); return; }
    Papa.parse(file, {
      header: true, skipEmptyLines: true,
      complete: ({ data }: { data: any[] }) => {
        const rows = data.slice(0,500).map((row: any) => ({
          front: String(row.front ?? row.Front ?? row[Object.keys(row)[0]] ?? "").trim().slice(0,500),
          back: String(row.back ?? row.Back ?? row[Object.keys(row)[1]] ?? "").trim().slice(0,1000),
          hint: String(row.hint ?? row.Hint ?? row[Object.keys(row)[2]] ?? "").trim().slice(0,200),
        })).filter((r: any) => r.front && r.back);
        if (rows.length === 0) { setError("No valid rows. Columns needed: front, back, hint"); return; }
        setPreview(rows);
      },
      error: () => setError("Failed to parse CSV."),
    });
  };

  const handleImport = async () => {
    setLoading(true);
    const res = await fetch("/api/import", {
      method: "POST", headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ deck_id: deckId, rows: preview }),
    });
    const data = await res.json();
    if (!res.ok) { setError(data.error ?? "Import failed."); setLoading(false); return; }
    setSuccess(true);
    setTimeout(() => { onClose(); onImported(); }, 1500);
  };

  return (
    <div className="fixed inset-0 bg-black/50 flex items-center justify-center z-50 p-4">
      <div className="bg-white dark:bg-slate-800 rounded-2xl border border-gray-200 dark:border-slate-700 w-full max-w-lg shadow-xl">
        <div className="flex items-center justify-between p-5 border-b border-gray-200 dark:border-slate-700">
          <h3 className="font-semibold text-gray-900 dark:text-white">Import CSV</h3>
          <button onClick={onClose}><X size={20} className="text-gray-400 hover:text-gray-600" /></button>
        </div>
        <div className="p-5 space-y-4">
          <p className="text-sm text-gray-500 dark:text-slate-400">Columns: <code className="bg-gray-100 dark:bg-slate-700 px-1 rounded text-xs">front</code>, <code className="bg-gray-100 dark:bg-slate-700 px-1 rounded text-xs">back</code>, <code className="bg-gray-100 dark:bg-slate-700 px-1 rounded text-xs">hint</code> (optional). Max 500 rows.</p>
          {error && <div className="flex items-center gap-2 bg-red-50 dark:bg-red-900/20 text-red-600 text-sm rounded-lg px-4 py-3"><AlertCircle size={16}/>{error}</div>}
          {success && <div className="text-center py-4"><div className="text-4xl mb-2">✅</div><p className="text-green-600 font-medium">Imported {preview.length} cards!</p></div>}
          {preview.length === 0 ? (
            <div onClick={() => fileRef.current?.click()}
              className="border-2 border-dashed border-gray-300 dark:border-slate-600 rounded-xl p-8 text-center cursor-pointer hover:border-indigo-400 transition"
              onDragOver={e => e.preventDefault()}
              onDrop={e => { e.preventDefault(); const f = e.dataTransfer.files[0]; if(f) handleFile(f); }}>
              <Upload className="mx-auto text-gray-400 mb-2" size={24}/>
              <p className="text-gray-600 dark:text-slate-300 font-medium">Drop your CSV here</p>
              <p className="text-gray-400 text-sm mt-1">or click to browse</p>
              <input ref={fileRef} type="file" accept=".csv" className="hidden" onChange={e => { if(e.target.files?.[0]) handleFile(e.target.files[0]); }}/>
            </div>
          ) : (
            <div>
              <p className="text-sm font-medium text-gray-700 dark:text-slate-300 mb-2">{preview.length} cards ready</p>
              <div className="max-h-40 overflow-y-auto space-y-1.5 rounded-lg border border-gray-200 dark:border-slate-700 p-3">
                {preview.slice(0,5).map((row,i) => (
                  <div key={i} className="text-xs text-gray-600 dark:text-slate-400 flex gap-2">
                    <span className="text-gray-900 dark:text-white font-medium truncate flex-1">{row.front}</span>
                    <span className="text-gray-400">→</span>
                    <span className="truncate flex-1">{row.back}</span>
                  </div>
                ))}
                {preview.length > 5 && <p className="text-xs text-gray-400 text-center">...and {preview.length-5} more</p>}
              </div>
            </div>
          )}
        </div>
        <div className="flex gap-3 p-5 border-t border-gray-200 dark:border-slate-700">
          <button onClick={onClose} className="flex-1 py-2.5 rounded-lg border border-gray-300 dark:border-slate-600 text-gray-700 dark:text-slate-300 hover:bg-gray-50 dark:hover:bg-slate-700 transition">Cancel</button>
          {preview.length > 0 && (
            <button onClick={handleImport} disabled={loading||success} className="flex-1 bg-indigo-600 hover:bg-indigo-700 disabled:opacity-60 text-white font-semibold py-2.5 rounded-lg transition">
              {loading ? "Importing…" : `Import ${preview.length} Cards`}
            </button>
          )}
        </div>
      </div>
    </div>
  );
}
