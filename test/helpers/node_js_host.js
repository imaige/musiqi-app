// Test-only JS host: one JSON request per stdin line ({"js": "..."}),
// evaluated in one persistent context; answers {"ok":bool,"v":string}.
const vm = require('node:vm');
const readline = require('node:readline');
const ctx = vm.createContext({ structuredClone, URL, URLSearchParams, console });
const rl = readline.createInterface({ input: process.stdin, crlfDelay: Infinity });
rl.on('line', (line) => {
  let res;
  try {
    const { js } = JSON.parse(line);
    res = { ok: true, v: String(vm.runInContext(js, ctx)) };
  } catch (e) {
    res = { ok: false, v: String(e && e.stack || e) };
  }
  process.stdout.write(JSON.stringify(res) + '\n');
});
