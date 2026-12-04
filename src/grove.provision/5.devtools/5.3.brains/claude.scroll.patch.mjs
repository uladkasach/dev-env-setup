// .what = read or write the scroll patch on claude's binary: a submit never moves the view
//
// .why  = claude 2.1.330 jumps the transcript to the bottom on every submit, even when the
//         person scrolled up to read. its one option (`autoScrollEnabled: false`) also stops
//         a reply from follow at the bottom, so neither value is what a human wants:
//           - follow the reply while the view sits at the bottom
//           - leave the view alone when the person scrolled up
//         no option, env var, or mod reaches this (anthropics/claude-code#98580), so two
//         same-length edits in its embedded js do:
//           1. `onSubmit` — the submit itself no longer repins:
//                if(!En)co.repin(!1,"onSubmit")   →   if(!1 )co.repin(!1,"onSubmit")
//              a view at the bottom is still sticky, so it follows the reply on its own
//           2. `promptLanded` — the prompt's line repins only where the view was not
//              scrolled away (`!this.#c`), the rule a queued prompt already obeys:
//                if(T||!this.#c)this.repin(!1,T?"ownSubmitLanded"
//                  →   if(0||!this.#c)this.repin(!1,T?"ownSubmitLanded"
//         pastes, images, @file, enter and ctrl+enter are untouched: no submit path changes
//
// .how it survives a pin bump
//   - each edit matches the code's SHAPE, never its minified names, which move per release
//   - the new condition is padded with spaces to the old one's length, so no offset moves
//   - a shape that no longer matches reads `unknown`: the logic moved, and a human re-reads it
//     (`howto.repatch-claude-scroll-on-a-pin-bump`)
//
// .usage
//   node claude.scroll.patch.mjs get <claude.exe>          → patched | unpatched | unknown
//   node claude.scroll.patch.mjs gen <claude.exe> <out>    → write a patched copy to <out>
//
// .guarantee
//   - `get` exits 0 for patched or unpatched, 2 for unknown
//   - `gen` writes only to <out>, a new path, with the source's mode; it never touches the
//     source, so a hardlinked file in pnpm's content cache stays pristine
//   - `gen` refuses unless the source reads `unpatched`; its copy is the source's length
import { readFileSync, writeFileSync, statSync, chmodSync } from 'node:fs';

// each edit: one regex over the shape, a test of whether a match is already patched,
// and the same-length replacement for an unpatched match
const EDITS = [
  {
    name: 'onSubmit',
    shape: /if\(!([\w$]+) *\)([\w$]+)\.repin\(!1,"onSubmit"\)/g,
    // `!1` is ours; `!X` where X is the pin itself is the first form this patch shipped
    isPatched: (m) => m[1] === '1' || m[1] === m[2],
    asPatched: (m) => `if(!1${' '.repeat(m[1].length - 1)})${m[2]}.repin(!1,"onSubmit")`,
  },
  {
    name: 'promptLanded',
    shape: /if\(([\w$]+) *\|\|!this\.(#?[\w$]+)\)this\.repin\(!1,([\w$]+)\?"ownSubmitLanded"/g,
    isPatched: (m) => m[1] === '0',
    asPatched: (m) => `if(0${' '.repeat(m[1].length - 1)}||!this.${m[2]})this.repin(!1,${m[3]}?"ownSubmitLanded"`,
  },
];

// count, per edit, the matches already patched and the ones not
const getStatus = (input) => {
  const counts = [];
  for (const edit of EDITS) {
    let patched = 0;
    let unpatched = 0;
    for (const m of input.text.matchAll(edit.shape)) {
      if (edit.isPatched(m)) patched += 1;
      else unpatched += 1;
    }
    counts.push({ name: edit.name, patched, unpatched });
  }
  const isPatched = counts.every((c) => c.patched >= 1 && c.unpatched === 0);
  const isUnpatched = counts.every((c) => c.unpatched >= 1 && c.patched === 0);
  const status = isPatched ? 'patched' : isUnpatched ? 'unpatched' : 'unknown';
  const detail = counts.reduce((text, c) => `${text}${text ? ' · ' : ''}${c.name}: patched=${c.patched} unpatched=${c.unpatched}`, '');
  return { status, detail };
};

// rewrite each unpatched match at the same length
const asPatchedText = (input) => {
  let text = input.text;
  for (const edit of EDITS) {
    text = text.replace(edit.shape, (...args) => {
      const m = args.slice(0, -2);
      if (edit.isPatched(m)) return m[0];
      const out = edit.asPatched(m);
      if (out.length !== m[0].length) throw new Error(`edit ${edit.name} changes length: ${m[0]}`);
      return out;
    });
  }
  return text;
};

const [verb, source, target] = process.argv.slice(2);
if (!['get', 'gen'].includes(verb) || !source || (verb === 'gen' && !target)) {
  process.stderr.write('✋ ConstraintError: usage: claude.scroll.patch.mjs get <claude.exe> | gen <claude.exe> <out>\n');
  process.exit(2);
}

// latin1 reads each byte as one char and writes it back unchanged, so the binary survives
const text = readFileSync(source).toString('latin1');
const { status, detail } = getStatus({ text });

if (verb === 'get') {
  process.stdout.write(`${status}\n`);
  process.stderr.write(`${detail}\n`);
  process.exit(status === 'unknown' ? 2 : 0);
}

if (status !== 'unpatched') {
  process.stderr.write(`✋ ConstraintError: gen needs an unpatched source, read ${status} (${detail})\n`);
  process.exit(2);
}
const patched = asPatchedText({ text });
if (patched.length !== text.length) {
  process.stderr.write('💥 MalfunctionError: the patched copy changed length\n');
  process.exit(1);
}
writeFileSync(target, Buffer.from(patched, 'latin1'));
chmodSync(target, statSync(source).mode & 0o7777);
const after = getStatus({ text: readFileSync(target).toString('latin1') });
if (after.status !== 'patched') {
  process.stderr.write(`💥 MalfunctionError: the copy reads ${after.status} after the write (${after.detail})\n`);
  process.exit(1);
}
process.stdout.write('patched\n');
