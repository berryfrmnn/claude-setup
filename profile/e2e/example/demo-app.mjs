// Tiny demo app for the example scenarios: an "invite team member" form with a JSON API.
import { createServer } from 'node:http';

const invited = new Set(['demo-invite-taken@yopmail.com']);
const page = `<!doctype html><html lang="en"><head><meta charset="utf-8"><title>Team members</title><style>
body{font:16px system-ui;margin:0;background:#f6f7f9;color:#1c2430}main{max-width:560px;margin:70px auto;background:#fff;border:1px solid #e2e6ec;border-radius:12px;padding:28px}
label{display:block;font-weight:600;margin:14px 0 6px}input,select{width:100%;padding:10px;border:1px solid #c7ced8;border-radius:8px;font:inherit}
button{margin-top:18px;padding:10px 18px;border:0;border-radius:8px;background:#2563eb;color:#fff;font:inherit;font-weight:600;cursor:pointer}
[role=alert]{margin-top:14px;padding:10px 12px;border-radius:8px;background:#fee2e2;color:#b91c1c}[role=status]{margin-top:14px;padding:10px 12px;border-radius:8px;background:#dcfce7;color:#15803d}
li{padding:6px 0;border-bottom:1px solid #eef0f3}</style></head><body><main>
<h1>Team members</h1>
<form novalidate><label for="email">Email</label><input id="email" name="email" type="email" autocomplete="off">
<label for="role">Role</label><select id="role" name="role"><option value="viewer">Viewer</option><option value="editor">Editor</option></select>
<button type="submit">Send invite</button></form>
<div id="msg"></div><h2>Pending invites</h2><ul id="list"><li>demo-invite-taken@yopmail.com (viewer)</li></ul>
<script>
document.querySelector('form').addEventListener('submit', async (ev) => {
  ev.preventDefault();
  const body = { email: document.getElementById('email').value, role: document.getElementById('role').value };
  const r = await fetch('/api/invite', { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(body) });
  const j = await r.json(); const msg = document.getElementById('msg');
  msg.innerHTML = ''; const el = document.createElement('div'); el.setAttribute('role', r.ok ? 'status' : 'alert'); el.textContent = j.message; msg.appendChild(el);
  if (r.ok) { const li = document.createElement('li'); li.textContent = body.email + ' (' + body.role + ')'; document.getElementById('list').appendChild(li); }
});
</script></main></body></html>`;

export function startDemo(port = 0) {
  const server = createServer((req, res) => {
    if (req.method === 'POST' && req.url === '/api/invite') {
      let raw = '';
      req.on('data', (c) => { raw += c; });
      req.on('end', () => {
        const { email = '' } = JSON.parse(raw || '{}');
        const send = (status, message) => { res.writeHead(status, { 'content-type': 'application/json' }); res.end(JSON.stringify({ message })); };
        if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) return send(422, 'Enter a valid email address.');
        if (invited.has(email)) return send(409, 'This person already has a pending invite.');
        invited.add(email); send(201, `Invite sent to ${email}.`);
      });
      return;
    }
    if (req.url === '/favicon.ico') { res.writeHead(204); return res.end(); }
    res.writeHead(200, { 'content-type': 'text/html' }); res.end(page);
  });
  return new Promise((ok) => server.listen(port, '127.0.0.1', () => ok({ url: `http://127.0.0.1:${server.address().port}`, close: () => server.close() })));
}
