// engine.js (असली जनरेटर) से "सोने" के नतीजे: node tools/papergen/make_golden.js <डेटा-फ़ोल्डर> <engine.js> > golden.json
const fs = require('fs'), path = require('path');
const [dataDir, enginePath] = process.argv.slice(2);
globalThis.fetch = async (u) => ({ ok: true, json: async () => JSON.parse(fs.readFileSync(u, 'utf8')) });
require(path.resolve(enginePath));
const PGE = globalThis.PGE;
(async () => {
  await PGE.load(dataDir + '/');
  await PGE.ensure(PGE.allSubjects());
  const out = [];
  const cases = [];
  for (const [exam, langs] of [['CSBC', ['hi']], ['BPSSC', ['hi']], ['BPSSCM', ['hi']], ['GD', ['hi', 'en']], ['NT1', ['hi', 'en']], ['CGL1', ['hi']], ['GRD', ['hi', 'en']]])
    for (const lang of langs) for (const seed of [1, 2, 977, 123456, 4000000011]) cases.push({ exam, lang, seed });
  for (const c of cases) {
    const p = PGE.generate({ exam: c.exam, lang: c.lang, seed: c.seed, level: 'M', nMcq: PGE.examOf(c.exam).n, nOl: 0, nSubj: 0, order: 'subject', sets: 1 });
    const v = PGE.view(p, 'A');
    out.push({ ...c, ids: v.map(q => q.id), ans: v.map(q => q.a), opts: v.map(q => q.o.join('|')).map(s => s.length), shortfall: p.shortfall.map(s => [s.subject, s.want, s.got]) });
  }
  process.stdout.write(JSON.stringify(out));
})();
