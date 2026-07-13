import React, { useState, useEffect, useRef } from 'react';
import {
  Sparkles,
  Code2,
  Image as ImageIcon,
  FileText,
  Send,
  RefreshCw,
  Copy,
  Check,
  Download,
  Info,
  Maximize2,
  Trash2,
  Play,
  Layers,
  Settings,
  HelpCircle,
  FileCode,
  Layout,
  ExternalLink,
  Github
} from 'lucide-react';

// Define Types
interface Message {
  role: 'user' | 'assistant';
  content: string;
}

interface CodeSandbox {
  prompt: string;
  html: string;
  css: string;
  js: string;
}

interface SVGIllustration {
  prompt: string;
  style: string;
  svgCode: string;
  explanation: string;
}

interface DocumentSection {
  heading: string;
  content: string;
}

interface DocumentDraft {
  topic: string;
  format: string;
  length: string;
  title: string;
  summary: string;
  sections: DocumentSection[];
}

export default function App() {
  // Navigation
  const [activeTab, setActiveTab] = useState<'chat' | 'sandbox' | 'svg' | 'document'>('chat');

  // API Status & Secrets Guidance State
  const [apiStatus, setApiStatus] = useState<{ status: string; hasApiKey: boolean; environment: string } | null>(null);
  const [checkingStatus, setCheckingStatus] = useState(true);

  // General Notification / Toast States
  const [copiedId, setCopiedId] = useState<string | null>(null);

  // High Density Diagnostic Audit Logs
  const [logs, setLogs] = useState<string[]>([
    `[${new Date().toLocaleTimeString()}] SYSTEM: Intel MotherEA loaded. Connected to proxy network.`,
    `[${new Date().toLocaleTimeString()}] LOCAL_STORE: Synchronized cached modules successfully.`,
    `[${new Date().toLocaleTimeString()}] HARDWARE: Reverse proxy routing on PORT 3000 enabled.`
  ]);

  const addLog = (msg: string) => {
    const timestamp = new Date().toLocaleTimeString();
    setLogs((prev) => [...prev.slice(-10), `[${timestamp}] ${msg}`]);
  };

  // 1. Chat State
  const [chatMessages, setChatMessages] = useState<Message[]>([]);
  const [chatInput, setChatInput] = useState('');
  const [chatSystemInstruction, setChatSystemInstruction] = useState('You are an inspiring senior developer, system architect, and creative technical guide.');
  const [isChatGenerating, setIsChatGenerating] = useState(false);
  const [chatError, setChatError] = useState<string | null>(null);

  // 2. Code Sandbox State
  const [sandboxPrompt, setSandboxPrompt] = useState('An interactive pomodoro timer with a clean layout, customizable intervals, progress ring animation, and beautiful audio feedback clicks');
  const [sandboxData, setSandboxData] = useState<CodeSandbox | null>(null);
  const [sandboxTab, setSandboxTab] = useState<'preview' | 'html' | 'css' | 'js'>('preview');
  const [isSandboxGenerating, setIsSandboxGenerating] = useState(false);
  const [sandboxError, setSandboxError] = useState<string | null>(null);

  // 3. SVG Illustrator State
  const [svgPrompt, setSvgPrompt] = useState('A sleek isometric orbital spacecraft flying near a vibrant nebula rings cosmic landscape');
  const [svgStyle, setSvgStyle] = useState('neon-cyberpunk');
  const [svgData, setSvgData] = useState<SVGIllustration | null>(null);
  const [isSvgGenerating, setIsSvgGenerating] = useState(false);
  const [svgError, setSvgError] = useState<string | null>(null);

  // 4. Document Composer State
  const [docTopic, setDocTopic] = useState('The transformative impact of server-less computing and modern AI orchestration on software engineering velocities');
  const [docFormat, setDocFormat] = useState('report');
  const [docLength, setDocLength] = useState('medium');
  const [docData, setDocData] = useState<DocumentDraft | null>(null);
  const [isDocGenerating, setIsDocGenerating] = useState(false);
  const [docError, setDocError] = useState<string | null>(null);

  // Chat container reference for auto-scroll
  const chatEndRef = useRef<HTMLDivElement>(null);

  // Time stamp for High Density Status Panel
  const [currentTime, setCurrentTime] = useState('');

  useEffect(() => {
    const updateTime = () => {
      const now = new Date();
      setCurrentTime(now.toISOString().replace('T', ' ').substring(0, 19) + ' UTC');
    };
    updateTime();
    const interval = setInterval(updateTime, 1000);
    return () => clearInterval(interval);
  }, []);

  // Load state from LocalStorage on mount
  useEffect(() => {
    // Check API health status
    checkApiStatus();

    try {
      const storedChat = localStorage.getItem('ai_sandbox_chat_messages');
      if (storedChat) setChatMessages(JSON.parse(storedChat));
      else {
        setChatMessages([
          { role: 'assistant', content: "Welcome to your AI Creative Sandbox! I am Gemini, your creative assistant. Let's design, code, illustrate, and draft documents together. Select a specialized tab above to get started." }
        ]);
      }

      const storedSandbox = localStorage.getItem('ai_sandbox_code_data');
      if (storedSandbox) setSandboxData(JSON.parse(storedSandbox));

      const storedSvg = localStorage.getItem('ai_sandbox_svg_data');
      if (storedSvg) setSvgData(JSON.parse(storedSvg));

      const storedDoc = localStorage.getItem('ai_sandbox_doc_data');
      if (storedDoc) setDocData(JSON.parse(storedDoc));
    } catch (e) {
      console.error("Error reading from localstorage", e);
    }
  }, []);

  // Save Chat Messages on update
  useEffect(() => {
    if (chatMessages.length > 0) {
      localStorage.setItem('ai_sandbox_chat_messages', JSON.stringify(chatMessages));
      chatEndRef.current?.scrollIntoView({ behavior: 'smooth' });
    }
  }, [chatMessages]);

  // Save Sandbox on update
  useEffect(() => {
    if (sandboxData) {
      localStorage.setItem('ai_sandbox_code_data', JSON.stringify(sandboxData));
    }
  }, [sandboxData]);

  // Save SVG on update
  useEffect(() => {
    if (svgData) {
      localStorage.setItem('ai_sandbox_svg_data', JSON.stringify(svgData));
    }
  }, [svgData]);

  // Save Document on update
  useEffect(() => {
    if (docData) {
      localStorage.setItem('ai_sandbox_doc_data', JSON.stringify(docData));
    }
  }, [docData]);

  const checkApiStatus = async () => {
    setCheckingStatus(true);
    try {
      const res = await fetch('/api/status');
      const data = await res.json();
      setApiStatus(data);
    } catch (e) {
      console.error('Failed to check API status:', e);
      setApiStatus({ status: 'offline', hasApiKey: false, environment: 'development' });
    } finally {
      setCheckingStatus(false);
    }
  };

  // Utility to handle copy actions
  const triggerCopy = (text: string, id: string) => {
    navigator.clipboard.writeText(text);
    setCopiedId(id);
    addLog(`CLIPBOARD: Exported dynamic [${id}] buffer.`);
    setTimeout(() => setCopiedId(null), 2000);
  };

  // 1. Submit Chat Handle
  const handleChatSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!chatInput.trim() || isChatGenerating) return;

    const userMsg = chatInput.trim();
    setChatInput('');
    setChatError(null);
    setIsChatGenerating(true);
    addLog(`CHAT: Outbound prompt sent. Length: ${userMsg.length} chars.`);

    const updatedMessages = [...chatMessages, { role: 'user', content: userMsg } as Message];
    setChatMessages(updatedMessages);

    try {
      const res = await fetch('/api/chat', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          messages: updatedMessages,
          systemInstruction: chatSystemInstruction
        }),
      });

      if (!res.ok) {
        const errData = await res.json();
        throw new Error(errData.error || 'Failed to generate response.');
      }

      const data = await res.json();
      setChatMessages([...updatedMessages, { role: 'assistant', content: data.content }]);
      addLog(`CHAT_OK: Incoming assistant token sequence loaded.`);
    } catch (err: any) {
      setChatError(err.message || 'An error occurred. Please verify your connection.');
      addLog(`CHAT_ERR: Sequence error: ${err.message || 'connection failed'}`);
    } finally {
      setIsChatGenerating(false);
    }
  };

  const clearChat = () => {
    const defaultMsg: Message[] = [
      { role: 'assistant', content: "Welcome to your AI Creative Sandbox! I am Gemini, your creative assistant. Let's design, code, illustrate, and draft documents together. Select a specialized tab above to get started." }
    ];
    setChatMessages(defaultMsg);
    localStorage.removeItem('ai_sandbox_chat_messages');
  };

  // 2. Submit Code Sandbox Handle
  const handleSandboxSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!sandboxPrompt.trim() || isSandboxGenerating) return;

    setSandboxError(null);
    setIsSandboxGenerating(true);
    addLog(`SANDBOX: Initiating layout blueprint compilation...`);

    try {
      const res = await fetch('/api/generate-code', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          prompt: sandboxPrompt,
          context: sandboxData ? `Previous prompt was "${sandboxData.prompt}"` : undefined
        }),
      });

      if (!res.ok) {
        const errData = await res.json();
        throw new Error(errData.error || 'Failed to generate code.');
      }

      const data = await res.json();
      setSandboxData({
        prompt: sandboxPrompt,
        html: data.html || '',
        css: data.css || '',
        js: data.js || ''
      });
      setSandboxTab('preview');
      addLog(`SANDBOX_OK: Compilation completed. Active preview available.`);
    } catch (err: any) {
      setSandboxError(err.message || 'An error occurred while generating layout.');
      addLog(`SANDBOX_ERR: Compilation failed. Details: ${err.message || 'unknown'}`);
    } finally {
      setIsSandboxGenerating(false);
    }
  };

  // Iframe compilation helper
  const getSrcDoc = (html: string, css: string, js: string) => {
    return `
      <!DOCTYPE html>
      <html lang="en">
        <head>
          <meta charset="UTF-8">
          <meta name="viewport" content="width=device-width, initial-scale=1.0">
          <script src="https://cdn.tailwindcss.com"></script>
          <style>
            body {
              font-family: ui-sans-serif, system-ui, -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Helvetica Neue", Arial, "Noto Sans", sans-serif;
              margin: 0;
              padding: 1rem;
              background-color: #0f172a;
              color: #f1f5f9;
              min-height: 100vh;
              display: flex;
              flex-direction: column;
              align-items: center;
              justify-content: center;
            }
            /* Custom CSS generated by AI */
            ${css}
          </style>
        </head>
        <body>
          ${html}
          <script>
            // Ensure console log works inside sandbox
            window.addEventListener('error', function(e) {
              console.error("Error inside frame:", e.message);
            });
            try {
              ${js}
            } catch (err) {
              console.error("Error running dynamic sandbox JS:", err);
              document.body.innerHTML += '<div style="margin-top:20px; padding:12px; background:#ef4444; color:white; border-radius:6px; font-family:monospace; font-size:13px; max-width:100%; box-sizing:border-box;"><strong>Script Error:</strong> ' + err.message + '</div>';
            }
          </script>
        </body>
      </html>
    `;
  };

  // 3. Submit SVG Illustrator Handle
  const handleSvgSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!svgPrompt.trim() || isSvgGenerating) return;

    setSvgError(null);
    setIsSvgGenerating(true);
    addLog(`ILLUSTRATOR: Initiating vector SVG graphic render...`);

    try {
      const res = await fetch('/api/generate-svg', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          prompt: svgPrompt,
          style: svgStyle
        }),
      });

      if (!res.ok) {
        const errData = await res.json();
        throw new Error(errData.error || 'Failed to generate vector SVG.');
      }

      const data = await res.json();
      setSvgData({
        prompt: svgPrompt,
        style: svgStyle,
        svgCode: data.svgCode || '',
        explanation: data.explanation || ''
      });
      addLog(`ILLUSTRATOR_OK: Vector SVG graphic successfully rendered.`);
    } catch (err: any) {
      setSvgError(err.message || 'An error occurred while rendering the vector.');
      addLog(`ILLUSTRATOR_ERR: Render aborted. Details: ${err.message || 'unknown'}`);
    } finally {
      setIsSvgGenerating(false);
    }
  };

  // 4. Submit Document Composer Handle
  const handleDocSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!docTopic.trim() || isDocGenerating) return;

    setDocError(null);
    setIsDocGenerating(true);
    addLog(`COMPOSER: Initiating structured document drafting...`);

    try {
      const res = await fetch('/api/generate-document', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          topic: docTopic,
          format: docFormat,
          length: docLength
        }),
      });

      if (!res.ok) {
        const errData = await res.json();
        throw new Error(errData.error || 'Failed to generate document.');
      }

      const data = await res.json();
      setDocData({
        topic: docTopic,
        format: docFormat,
        length: docLength,
        title: data.title || 'Untitled Draft',
        summary: data.summary || '',
        sections: data.sections || []
      });
      addLog(`COMPOSER_OK: Document composed successfully.`);
    } catch (err: any) {
      setDocError(err.message || 'An error occurred while compiling the document.');
      addLog(`COMPOSER_ERR: Composition failure. Details: ${err.message || 'unknown'}`);
    } finally {
      setIsDocGenerating(false);
    }
  };

  // Full document Markdown compilation
  const getCompiledMarkdown = () => {
    if (!docData) return '';
    let md = `# ${docData.title}\n\n`;
    md += `> **Executive Summary:** ${docData.summary}\n\n---\n\n`;
    docData.sections.forEach((sec) => {
      md += `## ${sec.heading}\n\n${sec.content}\n\n`;
    });
    return md;
  };

  // SVG Downloader
  const downloadSvgFile = () => {
    if (!svgData) return;
    const blob = new Blob([svgData.svgCode], { type: 'image/svg+xml' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `${svgData.prompt.toLowerCase().replace(/[^a-z0-9]+/g, '_')}.svg`;
    document.body.appendChild(a);
    a.click();
    document.body.removeChild(a);
    URL.revokeObjectURL(url);
  };

  const handleKillSwitch = () => {
    if (confirm('Are you sure you want to trigger the Kill Switch? This will wipe all current workspace sessions and reset to default.')) {
      localStorage.removeItem('ai_sandbox_chat_messages');
      localStorage.removeItem('ai_sandbox_code_data');
      localStorage.removeItem('ai_sandbox_svg_data');
      localStorage.removeItem('ai_sandbox_doc_data');
      
      setChatMessages([
        { role: 'assistant', content: "Welcome to your AI Creative Sandbox! I am Gemini, your creative assistant. Let's design, code, illustrate, and draft documents together. Select a specialized tab above to get started." }
      ]);
      setSandboxData(null);
      setSvgData(null);
      setDocData(null);
      setChatInput('');
      setSandboxPrompt('An interactive pomodoro timer with a clean layout, customizable intervals, progress ring animation, and beautiful audio feedback clicks');
      setSvgPrompt('A sleek isometric orbital spacecraft flying near a vibrant nebula rings cosmic landscape');
      setDocTopic('The transformative impact of server-less computing and modern AI orchestration on software engineering velocities');
    }
  };

  const handleTabChange = (tabKey: 'chat' | 'sandbox' | 'svg' | 'document') => {
    setActiveTab(tabKey);
    addLog(`SYSTEM: Switched workspace focus to [${tabKey.toUpperCase()}]`);
  };

  return (
    <div id="app-root" className="min-h-screen bg-[#0a0b0d] text-[#e2e8f0] font-sans flex flex-col p-3 select-none overflow-x-hidden selection:bg-indigo-600/40 selection:text-white">
      
      {/* Top Navigation / Global Status */}
      <header id="header-bar" className="flex flex-col xl:flex-row xl:items-center justify-between border-b border-[#2d3748] pb-2 mb-3 gap-3">
        <div className="flex flex-wrap items-center gap-4">
          <div className="flex items-center gap-2">
            <div className="w-3 h-3 bg-emerald-500 rounded-full shadow-[0_0_8px_rgba(16,185,129,0.5)] animate-pulse"></div>
            <h1 className="text-sm md:text-base font-extrabold tracking-tight text-white uppercase font-mono">
              AI CREATIVE <span className="text-indigo-400">MotherDEV</span> <span className="text-[10px] text-slate-500 font-normal">v2.4.0</span>
            </h1>
          </div>
          <div className="hidden md:block h-6 w-px bg-[#2d3748]"></div>
          <div className="flex flex-wrap gap-4 md:gap-6">
            <div className="flex flex-col">
              <span className="text-[9px] text-slate-500 uppercase font-semibold font-mono">System Time</span>
              <span className="text-xs font-mono text-emerald-400">{currentTime || 'SYNCING...'}</span>
            </div>
            <div className="flex flex-col">
              <span className="text-[9px] text-slate-500 uppercase font-semibold font-mono">Connection Gateway</span>
              <span className="text-xs font-mono text-slate-300">
                {checkingStatus ? 'VERIFYING...' : apiStatus?.hasApiKey ? 'Gemini 3.5 Core (32ms)' : 'Offline (No Key)'}
              </span>
            </div>
            <div className="flex flex-col">
              <span className="text-[9px] text-slate-500 uppercase font-semibold font-mono">Environment Mode</span>
              <span className="text-xs font-mono text-indigo-400">PROTOTYPE / LOCAL</span>
            </div>
          </div>
        </div>

        <div className="flex flex-wrap items-center gap-3">
          <div className="bg-[#1a202c] border border-[#2d3748] px-2.5 py-1 rounded-sm flex gap-4 font-mono">
            <div className="text-center">
              <p className="text-[9px] text-slate-500 uppercase">Chat Logs</p>
              <p className="text-xs font-bold text-white">{chatMessages.length}</p>
            </div>
            <div className="text-center">
              <p className="text-[9px] text-slate-500 uppercase">Sandbox</p>
              <p className="text-xs font-bold text-indigo-400">{sandboxData ? 'READY' : 'EMPTY'}</p>
            </div>
            <div className="text-center">
              <p className="text-[9px] text-slate-500 uppercase">Illustrator</p>
              <p className="text-xs font-bold text-emerald-400">{svgData ? 'RENDERED' : 'EMPTY'}</p>
            </div>
            <div className="text-center">
              <p className="text-[9px] text-slate-500 uppercase">Documents</p>
              <p className="text-xs font-bold text-amber-400">{docData ? 'COMPOSED' : 'EMPTY'}</p>
            </div>
          </div>
          <button 
            onClick={handleKillSwitch}
            className="bg-red-900/30 border border-red-500/50 text-red-500 px-3 py-1 text-xs font-bold rounded-sm hover:bg-red-600 hover:text-white uppercase tracking-wider transition-colors cursor-pointer font-mono"
          >
            Kill Switch
          </button>
        </div>
      </header>

      {/* Main Container */}
      <main className="flex-1 flex flex-col gap-3">
        
        {/* Missing API Key Warning Block */}
        {!checkingStatus && !apiStatus?.hasApiKey && (
          <div id="api-warning-banner" className="bg-red-950/20 border border-red-500/30 rounded-sm p-3 flex items-start gap-3">
            <div className="p-1 bg-red-500/10 text-red-400 rounded-sm mt-0.5">
              <Info className="h-4 w-4" />
            </div>
            <div className="flex-1 space-y-1 font-mono">
              <h3 className="text-xs font-bold text-red-200 uppercase tracking-wider">Warning: Gemini API Key Required</h3>
              <p className="text-[11px] text-slate-300 leading-normal">
                The application requires a Gemini API Key to establish secure proxy pipelines. 
                Configure your secret variables by adding <code className="px-1 py-0.2 bg-slate-900 rounded-sm font-mono text-[10px] text-red-300">GEMINI_API_KEY</code> to the system.
              </p>
              <button 
                onClick={checkApiStatus} 
                className="mt-1.5 px-3 py-1 bg-red-950/40 hover:bg-red-900/40 border border-red-500/40 rounded-sm text-[10px] font-bold text-red-200 transition-colors flex items-center gap-1.5 uppercase cursor-pointer"
              >
                <RefreshCw className="h-3 w-3" /> Reconnect Gateway
              </button>
            </div>
          </div>
        )}

        {/* Tab Selection Navigation */}
        <div id="tabs-container" className="grid grid-cols-2 md:grid-cols-4 bg-[#12161e] border border-[#2d3748] p-1 gap-1 rounded-sm">
          <button
            onClick={() => handleTabChange('chat')}
            className={`flex items-center justify-center gap-2 px-3 py-2 text-xs font-mono font-bold uppercase tracking-wider transition-all cursor-pointer rounded-sm ${
              activeTab === 'chat'
                ? 'bg-[#1a202c] text-white border-l-2 border-indigo-500 shadow-md'
                : 'text-slate-400 hover:text-slate-200 hover:bg-[#1a202c]/50'
            }`}
          >
            <Sparkles className="h-3.5 w-3.5 text-indigo-400" />
            <span>Chat Assistant</span>
          </button>
          <button
            onClick={() => handleTabChange('sandbox')}
            className={`flex items-center justify-center gap-2 px-3 py-2 text-xs font-mono font-bold uppercase tracking-wider transition-all cursor-pointer rounded-sm ${
              activeTab === 'sandbox'
                ? 'bg-[#1a202c] text-white border-l-2 border-indigo-500 shadow-md'
                : 'text-slate-400 hover:text-slate-200 hover:bg-[#1a202c]/50'
            }`}
          >
            <Code2 className="h-3.5 w-3.5 text-indigo-400" />
            <span>Code Sandbox</span>
          </button>
          <button
            onClick={() => handleTabChange('svg')}
            className={`flex items-center justify-center gap-2 px-3 py-2 text-xs font-mono font-bold uppercase tracking-wider transition-all cursor-pointer rounded-sm ${
              activeTab === 'svg'
                ? 'bg-[#1a202c] text-white border-l-2 border-indigo-500 shadow-md'
                : 'text-slate-400 hover:text-slate-200 hover:bg-[#1a202c]/50'
            }`}
          >
            <ImageIcon className="h-3.5 w-3.5 text-indigo-400" />
            <span>SVG Illustrator</span>
          </button>
          <button
            onClick={() => handleTabChange('document')}
            className={`flex items-center justify-center gap-2 px-3 py-2 text-xs font-mono font-bold uppercase tracking-wider transition-all cursor-pointer rounded-sm ${
              activeTab === 'document'
                ? 'bg-[#1a202c] text-white border-l-2 border-indigo-500 shadow-md'
                : 'text-slate-400 hover:text-slate-200 hover:bg-[#1a202c]/50'
            }`}
          >
            <FileText className="h-3.5 w-3.5 text-indigo-400" />
            <span>Document Composer</span>
          </button>
        </div>

        {/* Tab Content Rendering */}
        <div id="workspace-viewport" className="flex-1 min-h-[500px] flex flex-col gap-3">
          
          {/* 1. CHAT ASSISTANT VIEW */}
          {activeTab === 'chat' && (
            <div id="tab-chat" className="flex-1 flex flex-col lg:flex-row gap-3">
              {/* Left Settings Sidebar */}
              <div className="w-full lg:w-85 shrink-0 space-y-3">
                <div className="bg-[#12161e] border border-[#2d3748] rounded-sm p-3 space-y-3 font-mono">
                  <div className="flex items-center gap-2 pb-1.5 border-b border-[#2d3748]">
                    <Settings className="h-3.5 w-3.5 text-indigo-400" />
                    <h3 className="font-bold text-[11px] uppercase tracking-wider text-white">System Tuning</h3>
                  </div>
                  <div className="space-y-1">
                    <label className="text-[10px] text-slate-400 font-bold uppercase block tracking-wider">
                      Persona / Directive
                    </label>
                    <textarea
                      value={chatSystemInstruction}
                      onChange={(e) => {
                        setChatSystemInstruction(e.target.value);
                        addLog(`SYSTEM: Dynamic directive modified.`);
                      }}
                      rows={4}
                      className="w-full text-xs bg-[#0a0b0d] border border-[#2d3748] rounded-sm p-2 text-slate-200 focus:outline-none focus:border-indigo-500 resize-none leading-relaxed font-mono"
                      placeholder="Instruct how Gemini should respond..."
                    />
                  </div>
                  <div className="space-y-1.5 text-xs text-slate-400 leading-normal border-t border-[#2d3748]/60 pt-2">
                    <span className="font-bold text-[9px] text-slate-300 block mb-1 uppercase tracking-wider">Preset Core Routines</span>
                    <button 
                      onClick={() => {
                        setChatSystemInstruction('You are an inspiring senior developer, system architect, and creative technical guide.');
                        addLog(`SYSTEM: Loaded Senior Technical Architect routine.`);
                      }} 
                      className="w-full text-left py-1 text-[10px] hover:text-white transition-colors block border-b border-[#2d3748]/35"
                    >
                      • Senior Technical Architect
                    </button>
                    <button 
                      onClick={() => {
                        setChatSystemInstruction('You are an expert creative writer, copy editor, and stylistic word architect.');
                        addLog(`SYSTEM: Loaded Stylistic Creative Writer routine.`);
                      }} 
                      className="w-full text-left py-1 text-[10px] hover:text-white transition-colors block border-b border-[#2d3748]/35"
                    >
                      • Stylistic Creative Writer
                    </button>
                    <button 
                      onClick={() => {
                        setChatSystemInstruction('You are a rigorous code debugger. Analyze error stacktraces and explain the solutions step-by-step.');
                        addLog(`SYSTEM: Loaded Rigorous Code Debugger routine.`);
                      }} 
                      className="w-full text-left py-1 text-[10px] hover:text-white transition-colors block"
                    >
                      • Rigorous Code Debugger
                    </button>
                  </div>
                </div>
              </div>

              {/* Chat Canvas */}
              <div className="flex-1 flex flex-col border border-[#2d3748] bg-[#12161e] rounded-sm overflow-hidden min-h-[500px]">
                {/* Canvas Header */}
                <div className="px-4 py-2 bg-[#1a202c] border-b border-[#2d3748] flex justify-between items-center font-mono">
                  <div className="flex items-center gap-2">
                    <Sparkles className="h-3.5 w-3.5 text-indigo-400" />
                    <span className="text-[11px] font-bold uppercase tracking-wider text-white">Conversation Board Logs</span>
                  </div>
                  <button
                    onClick={() => {
                      clearChat();
                      addLog(`SYSTEM: Chat stream cache destroyed.`);
                    }}
                    className="p-1 hover:bg-[#0a0b0d] text-slate-400 hover:text-red-400 rounded-sm transition-colors cursor-pointer"
                    title="Clear Chat History"
                  >
                    <Trash2 className="h-3.5 w-3.5" />
                  </button>
                </div>

                {/* Messages Panel */}
                <div className="flex-1 p-3 overflow-y-auto space-y-3 max-h-[500px] bg-[#0a0b0d]/50 font-mono text-[11px]">
                  {chatMessages.map((msg, idx) => (
                    <div
                      key={idx}
                      className={`p-3 rounded-sm max-w-3xl leading-relaxed border-l-2 ${
                        msg.role === 'user'
                          ? 'ml-auto bg-[#1a202c]/80 border-indigo-500 text-slate-200'
                          : 'bg-[#12161e] border-emerald-500 text-slate-200'
                      }`}
                    >
                      <div className="flex justify-between items-center mb-1 pb-1 border-b border-[#2d3748]/30">
                        <span className="text-[9px] uppercase font-bold tracking-widest text-indigo-400">
                          {msg.role === 'user' ? 'Client request' : 'Warden Intel'}
                        </span>
                        <span className="text-[8px] text-slate-500">SYS_STREAM_OK</span>
                      </div>
                      <p className="whitespace-pre-wrap">{msg.content}</p>
                    </div>
                  ))}
                  {isChatGenerating && (
                    <div className="bg-[#12161e] border-l-2 border-amber-500 p-2.5 rounded-sm max-w-sm flex items-center gap-2">
                      <div className="flex gap-1">
                        <span className="w-1.5 h-1.5 bg-indigo-500 rounded-full animate-bounce"></span>
                        <span className="w-1.5 h-1.5 bg-indigo-500 rounded-full animate-bounce delay-75"></span>
                        <span className="w-1.5 h-1.5 bg-indigo-500 rounded-full animate-bounce delay-150"></span>
                      </div>
                      <span className="text-[10px] text-slate-400 uppercase tracking-widest">Compiling Core Intel...</span>
                    </div>
                  )}
                  {chatError && (
                    <div className="bg-red-950/20 border-l-2 border-red-500 text-red-300 p-3 rounded-sm">
                      {chatError}
                    </div>
                  )}
                  <div ref={chatEndRef} />
                </div>

                {/* Footer Input Bar */}
                <form onSubmit={handleChatSubmit} className="p-2 bg-[#1a202c] border-t border-[#2d3748] flex gap-2">
                  <input
                    type="text"
                    value={chatInput}
                    onChange={(e) => setChatInput(e.target.value)}
                    placeholder="Ask anything, request an analysis, or brainstorm new code..."
                    disabled={isChatGenerating}
                    className="flex-1 bg-[#0a0b0d] border border-[#2d3748] hover:border-slate-500 focus:border-indigo-500 focus:outline-none text-xs px-3 py-2 rounded-sm text-white placeholder-slate-600 disabled:opacity-50"
                  />
                  <button
                    type="submit"
                    disabled={isChatGenerating || !chatInput.trim()}
                    className="bg-indigo-900/40 border border-indigo-500/50 text-indigo-300 hover:bg-indigo-600 hover:text-white disabled:bg-indigo-950/20 disabled:border-slate-800 disabled:text-slate-600 p-2 rounded-sm transition-colors cursor-pointer flex items-center justify-center shrink-0 disabled:cursor-not-allowed font-mono"
                  >
                    <Send className="h-3.5 w-3.5" />
                  </button>
                </form>
              </div>
            </div>
          )}

          {/* 2. CODE SANDBOX VIEW */}
          {activeTab === 'sandbox' && (
            <div id="tab-sandbox" className="flex-1 flex flex-col gap-3">
              
              {/* Creator prompt bar */}
              <div className="bg-[#12161e] border border-[#2d3748] rounded-sm p-3">
                <form onSubmit={handleSandboxSubmit} className="space-y-2.5 font-mono">
                  <div className="flex justify-between items-center">
                    <label className="text-[11px] font-bold text-slate-400 uppercase tracking-widest flex items-center gap-2">
                      <Code2 className="h-3.5 w-3.5 text-indigo-400" />
                      <span>Web Component Blueprint Prompt</span>
                    </label>
                    <span className="text-[9px] text-slate-500 uppercase tracking-wider">MT5 UI Compiler</span>
                  </div>
                  <div className="flex flex-col md:flex-row gap-2">
                    <input
                      type="text"
                      value={sandboxPrompt}
                      onChange={(e) => setSandboxPrompt(e.target.value)}
                      placeholder="e.g. A gorgeous soundboard with ambient synth pads, custom waveforms, and neon buttons"
                      className="flex-1 bg-[#0a0b0d] border border-[#2d3748] hover:border-slate-500 focus:border-indigo-500 focus:outline-none text-xs px-3 py-2 rounded-sm text-white"
                    />
                    <button
                      type="submit"
                      disabled={isSandboxGenerating}
                      className="bg-indigo-900/40 border border-indigo-500/50 text-indigo-300 hover:bg-indigo-600 hover:text-white px-4 py-2 rounded-sm font-bold text-xs uppercase tracking-wider transition-colors cursor-pointer flex items-center justify-center gap-2 disabled:bg-indigo-950/20 disabled:border-slate-800 disabled:text-slate-600 shrink-0"
                    >
                      {isSandboxGenerating ? (
                        <>
                          <RefreshCw className="h-3.5 w-3.5 animate-spin" />
                          <span>Assembling Code...</span>
                        </>
                      ) : (
                        <>
                          <Play className="h-3.5 w-3.5 fill-current" />
                          <span>Compile & Execute</span>
                        </>
                      )}
                    </button>
                  </div>
                </form>
                {sandboxError && (
                  <div className="mt-2 bg-red-950/20 border-l-2 border-red-500 text-red-300 p-3 rounded-sm text-xs font-mono">
                    {sandboxError}
                  </div>
                )}
              </div>

              {/* Editor and Preview Layout split */}
              {sandboxData ? (
                <div className="flex-1 grid grid-cols-1 lg:grid-cols-2 gap-3 min-h-[500px]">
                  
                  {/* Left: Code Viewer Panel */}
                  <div className="border border-[#2d3748] bg-[#12161e] rounded-sm overflow-hidden flex flex-col font-mono text-xs">
                    <div className="bg-[#1a202c] border-b border-[#2d3748] px-3 py-2 flex justify-between items-center overflow-x-auto">
                      <div className="flex gap-1.5">
                        {['preview', 'html', 'css', 'js'].map((tabKey) => (
                          <button
                            key={tabKey}
                            onClick={() => setSandboxTab(tabKey as any)}
                            className={`px-2.5 py-1 rounded-sm text-[10px] font-bold uppercase transition-colors cursor-pointer ${
                              sandboxTab === tabKey
                                ? 'bg-[#0a0b0d] text-emerald-400 border border-[#2d3748]'
                                : 'text-slate-400 hover:text-slate-200'
                            }`}
                          >
                            {tabKey === 'preview' ? 'Console App' : `${tabKey === 'js' ? 'app.js' : tabKey === 'css' ? 'styles.css' : 'index.html'}`}
                          </button>
                        ))}
                      </div>

                      {/* Copy actions */}
                      <button
                        onClick={() => {
                          const codeText = 
                            sandboxTab === 'html' ? sandboxData.html :
                            sandboxTab === 'css' ? sandboxData.css :
                            sandboxTab === 'js' ? sandboxData.js :
                            getSrcDoc(sandboxData.html, sandboxData.css, sandboxData.js);
                          triggerCopy(codeText, sandboxTab);
                        }}
                        className="p-1 hover:bg-[#0a0b0d] text-slate-400 hover:text-white rounded-sm transition-colors cursor-pointer flex items-center gap-1 text-[10px]"
                      >
                        {copiedId === sandboxTab ? (
                          <>
                            <Check className="h-3 w-3 text-emerald-400" />
                            <span className="text-emerald-400">COPIED</span>
                          </>
                        ) : (
                          <>
                            <Copy className="h-3 w-3" />
                            <span>COPY</span>
                          </>
                        )}
                      </button>
                    </div>

                    {/* View content panel */}
                    <div className="flex-1 p-3 overflow-y-auto max-h-[500px] bg-[#0a0b0d]">
                      {sandboxTab === 'preview' && (
                        <div className="h-full min-h-[400px] bg-[#12161e] rounded-sm border border-[#2d3748] flex flex-col justify-center items-center p-6 text-center space-y-3">
                          <Layout className="h-10 w-10 text-indigo-500/40" />
                          <div className="font-mono">
                            <h4 className="text-xs font-bold text-slate-200 uppercase tracking-widest">Supervisor Sandbox Preview</h4>
                            <p className="text-[10px] text-slate-500 mt-1.5 max-w-sm leading-relaxed">
                              Active output frame compiled successfully. Review responsive UI metrics in the right-hand panel.
                            </p>
                          </div>
                        </div>
                      )}
                      
                      {sandboxTab !== 'preview' && (
                        <pre className="text-[11px] font-mono text-[#e2e8f0] leading-relaxed overflow-x-auto whitespace-pre-wrap select-all bg-[#0a0b0d] p-1.5">
                          {sandboxTab === 'html' ? sandboxData.html :
                           sandboxTab === 'css' ? sandboxData.css :
                           sandboxData.js}
                        </pre>
                      )}
                    </div>
                  </div>

                  {/* Right: Interactive Render Frame */}
                  <div className="border border-[#2d3748] bg-[#12161e] rounded-sm overflow-hidden flex flex-col">
                    <div className="bg-[#1a202c] border-b border-[#2d3748] px-3 py-2 flex justify-between items-center font-mono">
                      <div className="flex items-center gap-2">
                        <div className="w-2 h-2 bg-emerald-500 rounded-full animate-pulse shadow-[0_0_6px_rgba(16,185,129,0.5)]"></div>
                        <span className="text-[11px] font-bold text-white uppercase tracking-wider">Interactive Live Output</span>
                      </div>
                      <span className="text-[9px] text-emerald-400 uppercase font-bold tracking-widest bg-[#0a0b0d] px-2 py-0.5 rounded-sm border border-[#2d3748]">
                        PORT: 3000
                      </span>
                    </div>
                    <div className="flex-1 bg-[#0a0b0d] p-1.5 min-h-[450px]">
                      <iframe
                        srcDoc={getSrcDoc(sandboxData.html, sandboxData.css, sandboxData.js)}
                        title="Live Component Frame"
                        className="w-full h-full min-h-[450px] border border-[#2d3748] bg-[#0f172a] rounded-sm shadow-inner"
                        sandbox="allow-scripts"
                      />
                    </div>
                  </div>

                </div>
              ) : (
                <div className="border border-dashed border-[#2d3748] rounded-sm p-10 text-center max-w-xl mx-auto space-y-4 font-mono">
                  <div className="p-3 bg-[#12161e] text-indigo-400 rounded-sm w-fit mx-auto border border-[#2d3748]">
                    <Code2 className="h-6 w-6" />
                  </div>
                  <div className="space-y-1">
                    <h3 className="text-xs font-bold text-slate-200 uppercase tracking-wider">No Web App Assembled Yet</h3>
                    <p className="text-[10px] text-slate-500 max-w-sm mx-auto leading-relaxed">
                      Formulate instructions detailing an interactive widget, simulation utility, or data grid and compile to start.
                    </p>
                  </div>
                </div>
              )}

            </div>
          )}

          {/* 3. SVG ILLUSTRATOR VIEW */}
          {activeTab === 'svg' && (
            <div id="tab-svg" className="flex-1 flex flex-col lg:flex-row gap-3">
              
              {/* Sidebar controls */}
              <div className="w-full lg:w-85 shrink-0 space-y-3 font-mono">
                <div className="bg-[#12161e] border border-[#2d3748] rounded-sm p-3 space-y-3">
                  <div className="flex items-center gap-2 pb-1.5 border-b border-[#2d3748]">
                    <Layers className="h-3.5 w-3.5 text-indigo-400" />
                    <h3 className="font-bold text-[11px] uppercase tracking-wider text-white">Illustration Settings</h3>
                  </div>

                  {/* Prompt style list */}
                  <div className="space-y-1">
                    <label className="text-[10px] text-slate-400 font-bold uppercase block tracking-wider">
                      Vector Graphic Style
                    </label>
                    <select
                      value={svgStyle}
                      onChange={(e) => {
                        setSvgStyle(e.target.value);
                        addLog(`ILLUSTRATOR: Style routine updated to ${e.target.value}`);
                      }}
                      className="w-full text-xs bg-[#0a0b0d] border border-[#2d3748] rounded-sm p-2 text-slate-200 focus:outline-none cursor-pointer"
                    >
                      <option value="modern-flat">Modern Flat Vector</option>
                      <option value="neon-cyberpunk">Vibrant Neon Cyberpunk</option>
                      <option value="organic-minimalist">Organic Minimalist Line</option>
                      <option value="isometric">High-Fidelity Isometric</option>
                      <option value="abstract-geometric">Abstract Geometric shapes</option>
                    </select>
                  </div>

                  <form onSubmit={handleSvgSubmit} className="space-y-3">
                    <div className="space-y-1">
                      <label className="text-[10px] text-slate-400 font-bold uppercase block tracking-wider">
                        Vector Theme Topic
                      </label>
                      <textarea
                        value={svgPrompt}
                        onChange={(e) => setSvgPrompt(e.target.value)}
                        rows={3}
                        className="w-full text-xs bg-[#0a0b0d] border border-[#2d3748] rounded-sm p-2 text-slate-200 focus:outline-none focus:border-indigo-500 resize-none"
                        placeholder="What should the vector illustrate?"
                      />
                    </div>

                    <button
                      type="submit"
                      disabled={isSvgGenerating}
                      className="w-full bg-indigo-900/40 border border-indigo-500/50 text-indigo-300 hover:bg-indigo-600 hover:text-white py-2 rounded-sm font-bold text-xs uppercase tracking-wider transition-colors cursor-pointer flex items-center justify-center gap-2 disabled:bg-[#1a202c] disabled:text-slate-600"
                    >
                      {isSvgGenerating ? (
                        <>
                          <RefreshCw className="h-3.5 w-3.5 animate-spin" />
                          <span>Rendering Vector...</span>
                        </>
                      ) : (
                        <>
                          <Sparkles className="h-3.5 w-3.5" />
                          <span>Illustrate SVG</span>
                        </>
                      )}
                    </button>
                  </form>
                </div>
              </div>

              {/* Graphic Display Canvas */}
              <div className="flex-1 flex flex-col border border-[#2d3748] bg-[#12161e] rounded-sm overflow-hidden min-h-[500px]">
                {svgData ? (
                  <div className="flex-1 flex flex-col lg:flex-row divide-y lg:divide-y-0 lg:divide-x divide-[#2d3748]">
                    
                    {/* Visual Vector Container */}
                    <div className="flex-1 bg-[#0a0b0d] p-6 flex flex-col items-center justify-center min-h-[350px]">
                      <div className="w-full max-w-md aspect-square bg-[#12161e] rounded-sm p-4 border border-[#2d3748] shadow-xl flex items-center justify-center overflow-hidden relative">
                        <div className="absolute top-2 left-2 flex items-center gap-1.5 font-mono text-[8px] text-slate-500">
                          <span className="w-1.5 h-1.5 bg-emerald-500 rounded-full animate-pulse"></span>
                          <span>LIVE VECTOR OUTPUT</span>
                        </div>
                        <div 
                          className="w-full h-full flex items-center justify-center"
                          dangerouslySetInnerHTML={{ __html: svgData.svgCode }}
                        />
                      </div>
                    </div>

                    {/* Explanations and Actions */}
                    <div className="w-full lg:w-80 p-4 flex flex-col justify-between space-y-4 font-mono">
                      <div className="space-y-3">
                        <span className="text-[9px] uppercase font-bold tracking-widest text-indigo-400 bg-indigo-950/40 px-2 py-0.5 rounded-sm border border-indigo-900/30">
                          Asset Analysis
                        </span>
                        <h4 className="text-xs font-bold text-slate-100 italic leading-snug">
                          "{svgData.prompt}"
                        </h4>
                        <p className="text-[11px] text-slate-400 leading-relaxed font-mono">
                          {svgData.explanation}
                        </p>
                      </div>

                      <div className="space-y-2 pt-3 border-t border-[#2d3748]">
                        <button
                          onClick={() => triggerCopy(svgData.svgCode, 'svg')}
                          className="w-full py-2 hover:bg-[#1a202c] text-slate-300 border border-[#2d3748] rounded-sm text-[10px] font-bold uppercase transition-all flex items-center justify-center gap-1.5 cursor-pointer"
                        >
                          {copiedId === 'svg' ? (
                            <>
                              <Check className="h-3.5 w-3.5 text-emerald-400" />
                              <span className="text-emerald-400">Copied SVG Markup</span>
                            </>
                          ) : (
                            <>
                              <Copy className="h-3.5 w-3.5" />
                              <span>Copy SVG Code</span>
                            </>
                          )}
                        </button>
                        <button
                          onClick={() => {
                            downloadSvgFile();
                            addLog(`ILLUSTRATOR: Vector image file compiled and downloaded.`);
                          }}
                          className="w-full py-2 bg-indigo-900/40 border border-indigo-500/50 text-indigo-300 hover:bg-indigo-600 hover:text-white rounded-sm text-[10px] font-bold uppercase transition-colors flex items-center justify-center gap-1.5 cursor-pointer"
                        >
                          <Download className="h-3.5 w-3.5" />
                          <span>Download SVG File</span>
                        </button>
                      </div>
                    </div>

                  </div>
                ) : (
                  <div className="flex-1 flex flex-col justify-center items-center p-12 text-center space-y-3 max-w-sm mx-auto font-mono">
                    <ImageIcon className="h-10 w-10 text-indigo-500/40" />
                    <div>
                      <h4 className="text-xs font-bold text-slate-200 uppercase tracking-widest">Vector Illustrator Sandbox</h4>
                      <p className="text-[10px] text-slate-500 mt-1 leading-relaxed">
                        Execute instructions to render raw, responsive, pixel-perfect XML vectors and SVGs instantaneously.
                      </p>
                    </div>
                  </div>
                )}
              </div>

            </div>
          )}

          {/* 4. DOCUMENT COMPOSER VIEW */}
          {activeTab === 'document' && (
            <div id="tab-document" className="flex-1 flex flex-col lg:flex-row gap-3">
              
              {/* Left sidebar controller */}
              <div className="w-full lg:w-85 shrink-0 space-y-3 font-mono">
                <div className="bg-[#12161e] border border-[#2d3748] rounded-sm p-3 space-y-3">
                  <div className="flex items-center gap-2 pb-1.5 border-b border-[#2d3748]">
                    <FileText className="h-3.5 w-3.5 text-indigo-400" />
                    <h3 className="font-bold text-[11px] uppercase tracking-wider text-white">Composer Configuration</h3>
                  </div>

                  <form onSubmit={handleDocSubmit} className="space-y-3.5">
                    {/* Document Format */}
                    <div className="space-y-1">
                      <label className="text-[10px] text-slate-400 font-bold uppercase block tracking-wider">
                        Document Format
                      </label>
                      <select
                        value={docFormat}
                        onChange={(e) => {
                          setDocFormat(e.target.value);
                          addLog(`COMPOSER: Target layout routine modified to ${e.target.value}`);
                        }}
                        className="w-full text-xs bg-[#0a0b0d] border border-[#2d3748] rounded-sm p-2 text-slate-200 focus:outline-none cursor-pointer"
                      >
                        <option value="article">Technical Article</option>
                        <option value="report">Executive Report</option>
                        <option value="guide">Step-by-step Guide</option>
                        <option value="speech">Keynote Speech</option>
                        <option value="proposal">Project Proposal</option>
                      </select>
                    </div>

                    {/* Document Length */}
                    <div className="space-y-1">
                      <label className="text-[10px] text-slate-400 font-bold uppercase block tracking-wider">
                        Target Length
                      </label>
                      <select
                        value={docLength}
                        onChange={(e) => {
                          setDocLength(e.target.value);
                          addLog(`COMPOSER: Length constraint updated to ${e.target.value}`);
                        }}
                        className="w-full text-xs bg-[#0a0b0d] border border-[#2d3748] rounded-sm p-2 text-slate-200 focus:outline-none cursor-pointer"
                      >
                        <option value="short">Short (3 sections)</option>
                        <option value="medium">Medium (5 sections)</option>
                        <option value="long">Comprehensive (7 sections)</option>
                      </select>
                    </div>

                    {/* Document Topic */}
                    <div className="space-y-1">
                      <label className="text-[10px] text-slate-400 font-bold uppercase block tracking-wider">
                        Topic Specification
                      </label>
                      <textarea
                        value={docTopic}
                        onChange={(e) => setDocTopic(e.target.value)}
                        rows={3}
                        className="w-full text-xs bg-[#0a0b0d] border border-[#2d3748] rounded-sm p-2 text-slate-200 focus:outline-none focus:border-indigo-500 resize-none"
                        placeholder="Draft topic description..."
                      />
                    </div>

                    <button
                      type="submit"
                      disabled={isDocGenerating}
                      className="w-full bg-indigo-900/40 border border-indigo-500/50 text-indigo-300 hover:bg-indigo-600 hover:text-white py-2 rounded-sm font-bold text-xs uppercase tracking-wider transition-colors cursor-pointer flex items-center justify-center gap-2 disabled:bg-[#1a202c] disabled:text-slate-600"
                    >
                      {isDocGenerating ? (
                        <>
                          <RefreshCw className="h-3.5 w-3.5 animate-spin" />
                          <span>Composing Draft...</span>
                        </>
                      ) : (
                        <>
                          <Sparkles className="h-3.5 w-3.5" />
                          <span>Compose Document</span>
                        </>
                      )}
                    </button>
                  </form>
                </div>
              </div>

              {/* Document Editor/Presenter Canvas */}
              <div className="flex-1 flex flex-col border border-[#2d3748] bg-[#12161e] rounded-sm overflow-hidden min-h-[500px]">
                {docData ? (
                  <div className="flex-1 flex flex-col h-full bg-[#0a0b0d] font-mono text-xs">
                    
                    {/* Document Top Bar */}
                    <div className="px-3 py-2 bg-[#1a202c] border-b border-[#2d3748] flex justify-between items-center overflow-x-auto">
                      <div className="flex items-center gap-2">
                        <FileText className="h-3.5 w-3.5 text-indigo-400" />
                        <span className="text-[10px] font-bold uppercase text-slate-400 tracking-widest">
                          {docData.format} Structure Analyzed
                        </span>
                      </div>
                      <button
                        onClick={() => triggerCopy(getCompiledMarkdown(), 'md')}
                        className="p-1 hover:bg-[#0a0b0d] text-slate-400 hover:text-white rounded-sm transition-colors cursor-pointer flex items-center gap-1 text-[10px]"
                      >
                        {copiedId === 'md' ? (
                          <>
                            <Check className="h-3 w-3 text-emerald-400" />
                            <span className="text-emerald-400 font-bold">COPIED MARKDOWN</span>
                          </>
                        ) : (
                          <>
                            <Copy className="h-3 w-3" />
                            <span>COPY FULL MARKDOWN</span>
                          </>
                        )}
                      </button>
                    </div>

                    {/* Styled Document Page Canvas */}
                    <div className="flex-1 p-5 md:p-8 overflow-y-auto max-h-[500px] space-y-6 max-w-3xl mx-auto bg-[#0a0b0d] text-slate-200">
                      <div className="space-y-2 pb-4 border-b border-[#2d3748]/50">
                        <h1 className="text-xl font-bold text-white tracking-tight leading-snug">
                          {docData.title}
                        </h1>
                        <div className="text-[11px] font-mono text-slate-400 leading-relaxed pl-3 border-l-2 border-indigo-500 italic bg-[#12161e] py-1.5 rounded-r-sm pr-3">
                          <strong className="text-indigo-400 uppercase tracking-widest text-[9px] block mb-0.5">Abstract Overview:</strong>
                          {docData.summary}
                        </div>
                      </div>

                      <div className="space-y-5">
                        {docData.sections.map((sec, sidx) => (
                          <div key={sidx} className="space-y-1.5">
                            <h2 className="text-xs font-bold text-white border-b border-[#2d3748]/60 pb-0.5 pt-2 uppercase tracking-wide flex items-center gap-1.5">
                              <span className="w-1.5 h-1.5 bg-indigo-500 rounded-sm"></span>
                              {sec.heading}
                            </h2>
                            <p className="text-[11px] text-slate-300 leading-relaxed whitespace-pre-wrap font-sans">
                              {sec.content}
                            </p>
                          </div>
                        ))}
                      </div>
                    </div>

                  </div>
                ) : (
                  <div className="flex-1 flex flex-col justify-center items-center p-12 text-center space-y-3 max-w-sm mx-auto font-mono">
                    <FileText className="h-10 w-10 text-indigo-500/40" />
                    <div>
                      <h4 className="text-xs font-bold text-slate-200 uppercase tracking-widest">Document Drafting engine</h4>
                      <p className="text-[10px] text-slate-500 mt-1 leading-relaxed">
                        Formulate detailed briefs, code layout documentations, specs, speeches, or proposals with structured, sectioned outputs.
                      </p>
                    </div>
                  </div>
                )}
              </div>

            </div>
          )}

        </div>

        {/* High Density Terminal / Audit Log */}
        <div id="diagnostic-audit-log" className="bg-[#0a0b0d] border border-[#2d3748] rounded-sm font-mono p-3 overflow-hidden select-none">
          <h3 className="text-[10px] text-slate-500 uppercase mb-1.5 flex items-center justify-between">
            <span className="flex items-center gap-1.5 font-bold uppercase tracking-wider">
              <span className="w-1.5 h-1.5 bg-slate-500 rounded-full animate-pulse"></span>
              Diagnostic Audit Log Output
            </span>
            <span className="text-[9px] text-[#2d3748] font-bold">WORKSPACE_TUNER_v2.4</span>
          </h3>
          <div className="text-[10px] text-slate-400 space-y-0.5 h-24 overflow-y-auto font-mono">
            {logs.map((log, lidx) => {
              let textClass = "text-slate-400";
              if (log.includes("_OK")) textClass = "text-emerald-400 font-bold";
              else if (log.includes("_ERR")) textClass = "text-red-400 font-bold underline";
              else if (log.includes("SYSTEM")) textClass = "text-blue-400 font-medium";
              else if (log.includes("CLIPBOARD")) textClass = "text-amber-400";
              return (
                <p key={lidx} className={textClass}>
                  {log}
                </p>
              );
            })}
          </div>
        </div>

      </main>

      {/* Footer Bar */}
      <footer className="mt-3 flex flex-col sm:flex-row items-center justify-between border-t border-[#2d3748] pt-2 text-[10px] text-slate-500 font-mono">
        <div className="flex gap-4">
          <span>ARCHITECTURE: Modular-Sandboxes</span>
          <span>BUILD: Release v2.4.0-PROD</span>
        </div>
        <div className="flex items-center gap-2 mt-1 sm:mt-0">
          <span>CPU: 2.1%</span>
          <span className="text-[#2d3748]">|</span>
          <span>MEM: 94MB</span>
          <span className="text-[#2d3748]">|</span>
          <span className="text-emerald-500">ALGO ACTIVE</span>
        </div>
      </footer>

    </div>
  );
}
