// Minimaler MCP-Client: startet godot-mcp über stdio und ruft Werkzeuge auf.
import { spawn } from 'node:child_process';
const [projectPath, scene] = process.argv.slice(2);
const srv = spawn('npx', ['-y', '@coding-solo/godot-mcp'], { env: process.env, stdio: ['pipe', 'pipe', 'inherit'] });
let buf = '', id = 0; const pending = {};
srv.stdout.on('data', d => { buf += d; let i; while ((i = buf.indexOf('\n')) >= 0) { const line = buf.slice(0, i); buf = buf.slice(i + 1); if (!line.trim()) continue; const m = JSON.parse(line); if (pending[m.id]) { pending[m.id](m); delete pending[m.id]; } } });
const rpc = (method, params) => new Promise(r => { const n = ++id; pending[n] = r; srv.stdin.write(JSON.stringify({ jsonrpc: '2.0', id: n, method, params }) + '\n'); });
const call = async (name, args = {}) => { const r = await rpc('tools/call', { name, arguments: args }); const t = r.result?.content?.map(c => c.text).join('\n') ?? JSON.stringify(r.error); console.log(`\n### ${name}\n${t.slice(0, 1500)}`); };
await rpc('initialize', { protocolVersion: '2024-11-05', capabilities: {}, clientInfo: { name: 'test', version: '1' } });
srv.stdin.write(JSON.stringify({ jsonrpc: '2.0', method: 'notifications/initialized' }) + '\n');
const tools = await rpc('tools/list', {});
console.log('Werkzeuge:', tools.result.tools.map(t => t.name).join(', '));
await call('get_godot_version');
await call('run_project', scene ? { projectPath, scene } : { projectPath });
await new Promise(r => setTimeout(r, 25000));
await call('get_debug_output');
await call('stop_project');
srv.kill(); process.exit(0);
