import { useEffect, useMemo, useState } from 'react';
import { Check, Copy, Download, FileCode2, FolderTree, Search } from 'lucide-react';
import type { GodotFileEntry } from '../types/workbench';

export function GodotFileExplorer() {
  const [files, setFiles] = useState<GodotFileEntry[]>([]);
  const [selectedPath, setSelectedPath] = useState<string>('scripts/physics/motorcycle_controller.gd');
  const [fileContent, setFileContent] = useState<string>('');
  const [loadingList, setLoadingList] = useState<boolean>(true);
  const [loadingFile, setLoadingFile] = useState<boolean>(false);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);
  const [searchQuery, setSearchQuery] = useState<string>('');
  const [activeCategory, setActiveCategory] = useState<string>('All');
  const [copied, setCopied] = useState<boolean>(false);

  useEffect(() => {
    let active = true;
    setLoadingList(true);
    fetch('/api/godot/files')
      .then((res) => {
        if (!res.ok) throw new Error('Unable to load Godot project directory');
        return res.json();
      })
      .then((data: { files: GodotFileEntry[] }) => {
        if (!active) return;
        setFiles(data.files);
        if (data.files.length > 0 && !data.files.some((f) => f.path === selectedPath)) {
          setSelectedPath(data.files[0].path);
        }
        setErrorMsg(null);
      })
      .catch((err) => {
        if (!active) return;
        setErrorMsg(err instanceof Error ? err.message : 'Failed to load files');
      })
      .finally(() => {
        if (active) setLoadingList(false);
      });
    return () => {
      active = false;
    };
  }, []);

  useEffect(() => {
    if (!selectedPath) return;
    let active = true;
    setLoadingFile(true);
    fetch(`/api/godot/file?path=${encodeURIComponent(selectedPath)}`)
      .then((res) => {
        if (!res.ok) throw new Error(`Could not read ${selectedPath}`);
        return res.json();
      })
      .then((data: { content: string }) => {
        if (!active) return;
        setFileContent(data.content);
        setErrorMsg(null);
      })
      .catch((err) => {
        if (!active) return;
        setErrorMsg(err instanceof Error ? err.message : 'Failed to read file');
      })
      .finally(() => {
        if (active) setLoadingFile(false);
      });
    return () => {
      active = false;
    };
  }, [selectedPath]);

  const categories = useMemo(() => {
    const unique = Array.from(new Set(files.map((f) => f.category)));
    return ['All', ...unique];
  }, [files]);

  const filteredFiles = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    return files.filter((f) => {
      const matchCategory = activeCategory === 'All' || f.category === activeCategory;
      const matchQuery = !q || f.path.toLowerCase().includes(q) || f.category.toLowerCase().includes(q);
      return matchCategory && matchQuery;
    });
  }, [files, activeCategory, searchQuery]);

  const activeEntry = files.find((f) => f.path === selectedPath);
  const totalLines = useMemo(() => files.reduce((acc, f) => acc + f.lineCount, 0), [files]);
  const totalBytes = useMemo(() => files.reduce((acc, f) => acc + f.sizeBytes, 0), [files]);

  const handleCopy = async () => {
    if (!fileContent) return;
    await navigator.clipboard.writeText(fileContent);
    setCopied(true);
    setTimeout(() => setCopied(false), 1800);
  };

  const handleDownloadSingle = () => {
    if (!fileContent || !activeEntry) return;
    const blob = new Blob([fileContent], { type: 'text/plain;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = activeEntry.name;
    a.click();
    URL.revokeObjectURL(url);
  };

  const lines = useMemo(() => fileContent.split(/\r?\n/), [fileContent]);

  return (
    <div className="space-y-6">
      {/* Section summary strip */}
      <div className="flex flex-col gap-4 border-b border-slate-800 pb-5 sm:flex-row sm:items-end sm:justify-between">
        <div>
          <h1 className="text-2xl font-semibold tracking-tight text-slate-50">
            Phase 1 Godot 4.3 Source Files
          </h1>
          <p className="mt-1 text-sm text-slate-400">
            Live files stored in <code className="font-mono text-slate-200">/godot_project/</code>. Open directly in Godot 4.3+ or download the complete archive.
          </p>
        </div>
        <div className="flex items-center gap-4 text-xs text-slate-400 tabular-nums">
          <span>{files.length} files</span>
          <span aria-hidden="true">·</span>
          <span>{totalLines.toLocaleString()} lines</span>
          <span aria-hidden="true">·</span>
          <span>{(totalBytes / 1024).toFixed(1)} KB total</span>
        </div>
      </div>

      {errorMsg && (
        <div className="rounded-lg border border-red-900/60 bg-red-950/40 px-4 py-3 text-sm text-red-200">
          {errorMsg}
        </div>
      )}

      {/* Main Split Explorer */}
      <div className="grid grid-cols-1 gap-6 lg:grid-cols-12">
        {/* Left File Tree */}
        <div className="flex flex-col rounded-lg border border-slate-800 bg-[#121722] lg:col-span-4">
          <div className="border-b border-slate-800 p-4 space-y-3">
            <div className="relative">
              <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-500" />
              <input
                type="text"
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                placeholder="Filter by file path..."
                aria-label="Filter Godot files"
                className="w-full rounded-md border border-slate-700 bg-[#0B0E14] py-2 pl-9 pr-3 text-sm text-slate-100 placeholder:text-slate-500 focus:border-orange-500 focus:outline-none"
              />
            </div>
            <div className="flex flex-wrap gap-1">
              {categories.map((cat) => (
                <button
                  key={cat}
                  type="button"
                  onClick={() => setActiveCategory(cat)}
                  className={`rounded-md px-2.5 py-1 text-xs font-medium whitespace-nowrap shrink-0 transition-colors ${
                    activeCategory === cat
                      ? 'bg-orange-600 text-white'
                      : 'bg-[#0B0E14] text-slate-400 hover:text-slate-100'
                  }`}
                >
                  {cat}
                </button>
              ))}
            </div>
          </div>

          <div className="max-h-[580px] overflow-y-auto divide-y divide-slate-800/70">
            {loadingList ? (
              <div className="space-y-2 p-4">
                {[1, 2, 3, 4, 5].map((i) => (
                  <div key={i} className="h-11 rounded bg-slate-800/50 animate-pulse" />
                ))}
              </div>
            ) : filteredFiles.length === 0 ? (
              <div className="p-6 text-center text-sm text-slate-400">
                <FolderTree className="mx-auto mb-2 h-6 w-6 text-slate-500" />
                No Godot files match your current filter.
                <div className="mt-3">
                  <button
                    type="button"
                    onClick={() => {
                      setSearchQuery('');
                      setActiveCategory('All');
                    }}
                    className="rounded-md border border-slate-700 px-3 py-1.5 text-xs text-slate-200 hover:bg-slate-800"
                  >
                    Reset Filter
                  </button>
                </div>
              </div>
            ) : (
              filteredFiles.map((file) => {
                const isSelected = file.path === selectedPath;
                return (
                  <button
                    key={file.path}
                    type="button"
                    onClick={() => setSelectedPath(file.path)}
                    className={`flex w-full items-start justify-between gap-3 px-4 py-3 text-left transition-colors ${
                      isSelected ? 'bg-slate-800/70 text-white' : 'text-slate-300 hover:bg-slate-800/35'
                    }`}
                  >
                    <div className="min-w-0">
                      <div className="flex items-center gap-2">
                        <FileCode2 className={`h-4 w-4 shrink-0 ${isSelected ? 'text-orange-400' : 'text-slate-500'}`} />
                        <span className="truncate font-mono text-xs font-medium">{file.path}</span>
                      </div>
                      <div className="mt-1 pl-6 text-xs text-slate-500">
                        {file.category} · <span className="tabular-nums">{file.lineCount} lines</span>
                      </div>
                    </div>
                  </button>
                );
              })
            )}
          </div>
        </div>

        {/* Right Code Viewer */}
        <div className="flex flex-col rounded-lg border border-slate-800 bg-[#121722] lg:col-span-8">
          <div className="flex flex-wrap items-center justify-between gap-3 border-b border-slate-800 px-4 py-3">
            <div className="min-w-0">
              <div className="truncate font-mono text-sm font-medium text-slate-100">
                godot_project/{selectedPath}
              </div>
              {activeEntry && (
                <div className="mt-0.5 text-xs text-slate-400 tabular-nums">
                  {activeEntry.category} · {activeEntry.lineCount} lines · {(activeEntry.sizeBytes / 1024).toFixed(2)} KB
                </div>
              )}
            </div>
            <div className="flex items-center gap-2 shrink-0">
              <button
                type="button"
                onClick={handleCopy}
                disabled={!fileContent}
                className="inline-flex items-center gap-1.5 rounded-md border border-slate-700 bg-[#0B0E14] px-3 py-1.5 text-xs font-medium text-slate-200 hover:border-slate-600 hover:bg-slate-800 disabled:opacity-50 whitespace-nowrap shrink-0"
              >
                {copied ? <Check className="h-3.5 w-3.5 text-emerald-400" /> : <Copy className="h-3.5 w-3.5" />}
                {copied ? 'Copied' : 'Copy Code'}
              </button>
              <button
                type="button"
                onClick={handleDownloadSingle}
                disabled={!fileContent}
                className="inline-flex items-center gap-1.5 rounded-md border border-slate-700 bg-[#0B0E14] px-3 py-1.5 text-xs font-medium text-slate-200 hover:border-slate-600 hover:bg-slate-800 disabled:opacity-50 whitespace-nowrap shrink-0"
              >
                <Download className="h-3.5 w-3.5" />
                Save File
              </button>
            </div>
          </div>

          <div className="max-h-[580px] overflow-auto bg-[#0B0E14] p-4 font-mono text-xs leading-6 text-slate-200">
            {loadingFile ? (
              <div className="space-y-2">
                {[1, 2, 3, 4, 5, 6, 7, 8].map((i) => (
                  <div key={i} className="h-4 w-3/4 rounded bg-slate-800/40 animate-pulse" />
                ))}
              </div>
            ) : (
              <table className="w-full border-collapse">
                <tbody>
                  {lines.map((line, idx) => (
                    <tr key={idx} className="hover:bg-slate-900/60">
                      <td className="w-10 select-none pr-4 text-right text-slate-600 tabular-nums align-top">
                        {idx + 1}
                      </td>
                      <td className="whitespace-pre text-slate-200">{line || ' '}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            )}
          </div>
        </div>
      </div>
    </div>
  );
}
