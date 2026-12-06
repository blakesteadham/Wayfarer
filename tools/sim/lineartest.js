// The route inside a chapter is strictly in order: the step shown must not
// depend on where the player stands. Replays one state of Mount Hyjal
// (Alliance) from several positions through heretest.js and compares.
// The state is the one that went wrong on 2026-12-05: Balance Through
// Strength just accepted from Brerufa, the Barkskin still hostile; near the
// burrow the addon used to show the burrow's pick-ups instead of the kills.
const { execSync } = require('child_process');
const done = '91952 92842 95568 95569 94479 96833 93759 93747 95611 90487 91754 91755 91770 95766 95320 95318 95317 96321 95319 ' +
  '95379 95378 96435 96262 96131 92612 96209 95006 93773 96930 95380 95316 92702 92064 96559 93383';
const base = { ...process.env, GUIDES: 'Guides/Gen_Alliance.lua,Guides/Gen_Horde.lua,Guides/Tuning.lua', DONEQ: done,
  LOGQ: '96796 92171 96931 91881 93952', READYQ: '', LOGCAP: '40', OBJS: '1', ZONES: '616', PIN: 'G-A-616-55~27',
  MANUAL: 'G-A-616-55~27:28' };
const spots = { 'at Brerufa': '20.56,71.73', 'east side of the burrow': '22.5,78.5', 'north side of the burrow': '21.5,77.0',
  'in the Deadwood camp': '30.0,72.5', 'at the Curious Crow': '48.3,85.7', 'at Ketharas': '73.3,81.9' };
let first, bad = 0;
for (const [name, pos] of Object.entries(spots)) {
  const out = execSync('node heretest.js Dwarf WARRIOR Alliance 57', { env: { ...base, POS: pos }, cwd: __dirname }).toString();
  const line = (out.split('\n')[0] || '').replace(/^.*?-> /, '');
  if (first === undefined) first = line;
  const ok = line === first && /Kill Deadwood Den Guardian/.test(line);
  if (!ok) bad++;
  console.log((ok ? 'ok   ' : 'FAIL ') + name.padEnd(26) + line);
}
console.log(bad ? bad + ' position(s) changed the step' : 'the same step from every position');
process.exit(bad ? 1 : 0);
