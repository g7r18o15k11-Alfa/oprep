const path = require('path');
const fs = require('fs');
const root = require('child_process').execSync('npm root -g').toString().trim();
const auth = require(path.join(root, 'firebase-tools/lib/auth.js'));
(async () => {
  const st = JSON.parse(fs.readFileSync('/tmp/fblogin-state.json', 'utf8'));
  const creds = await auth.loginRemotelyComplete(process.argv[2].trim(), st.v);
  auth.recordCredentials(creds);
  console.log('OK', creds.user.email);
})().catch(e => { console.error('ERR', e.message); process.exit(1); });
