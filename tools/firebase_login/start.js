const path = require('path');
const fs = require('fs');
const root = require('child_process').execSync('npm root -g').toString().trim();
const auth = require(path.join(root, 'firebase-tools/lib/auth.js'));
(async () => {
  const s = await auth.loginRemotelyStart();
  fs.writeFileSync('/tmp/fblogin-state.json', JSON.stringify({ v: s.codeVerifier, p: s.sessionIdPrefix }), { mode: 0o600 });
  console.log(s.sessionIdPrefix);
  console.log(s.loginUrl);
})().catch(e => { console.error('ERR', e.message); process.exit(1); });
