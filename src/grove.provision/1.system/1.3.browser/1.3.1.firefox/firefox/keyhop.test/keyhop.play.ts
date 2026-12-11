import type { Page } from 'playwright';
import { promises as fs } from 'fs';
import * as path from 'path';
import { fileURLToPath } from 'url';

// the playbook loads as an es module, which has no __dirname
const HERE = path.dirname(fileURLToPath(import.meta.url));

/**
 * .what = a page with three clickables on screen and a long body below them
 * .why = equal-length labels from `asdfghjkl` give the three visible targets the
 *        hints `a`, `s`, `d`, in document order — so each case can name its hint
 */
const FIXTURE_HTML = `<!doctype html><html><body style="margin:0;font:16px sans-serif">
  <div style="margin:8px">
    <a id="link" href="#" onclick="window.__clicked = 'link'; return false;">a link</a>
    <button id="btn" onclick="window.__clicked = 'button'">a button</button>
    <input id="field" type="text" />
  </div>
  ${Array.from({ length: 400 }, (_, index) => `<p>line ${index}</p>`).join('')}
  <a id="deep" href="#" onclick="window.__clicked = 'deep'; return false;">off screen</a>
</body></html>`;

/**
 * .what = the number of keyhop overlays on the page, by the host's data-keyhop mark
 * .why = the overlay sits in a closed shadow root, so its host is what is visible
 */
const getOverlayCount = async (input: { page: Page }) =>
  input.page.evaluate(() => document.querySelectorAll('[data-keyhop="hints"]').length);

/**
 * .what = load keyhop into the fixture page, press keys, and assert each effect
 * .why = proves `j`/`k`/`gg`/`G`/`f` in a real browser before a package is signed
 */
export const action = async ({ page }: { page: Page }) => {
  const results: { case: string; ok: boolean; saw: unknown }[] = [];
  const expect = (input: { case: string; ok: boolean; saw: unknown }) => results.push(input);

  // a fresh page, with keyhop's source evaluated in it as firefox would at load
  const keyhopSource = await fs.readFile(path.join(HERE, '..', 'keyhop', 'keyhop.js'), 'utf8');
  // leave the browser's own new-tab page first: it refuses a plain html write
  await page.goto('about:blank');
  await page.setViewportSize({ width: 1000, height: 600 });
  await page.setContent(FIXTURE_HTML);
  await page.evaluate(keyhopSource);
  await page.evaluate(() => (document.activeElement as HTMLElement | null)?.blur());
  const scrollY = () => page.evaluate(() => window.scrollY);
  const maxY = await page.evaluate(() => document.documentElement.scrollHeight - innerHeight);

  // j / k
  await page.keyboard.press('j');
  await page.keyboard.press('j');
  await page.keyboard.press('j');
  expect({ case: 'j x3 scrolls down 180px', ok: (await scrollY()) === 180, saw: await scrollY() });
  await page.keyboard.press('k');
  expect({ case: 'k scrolls up 60px', ok: (await scrollY()) === 120, saw: await scrollY() });

  // G / gg
  await page.keyboard.press('Shift+G');
  expect({ case: 'G jumps to the bottom', ok: (await scrollY()) === maxY, saw: { y: await scrollY(), maxY } });
  await page.keyboard.press('g');
  expect({ case: 'a lone g does not move', ok: (await scrollY()) === maxY, saw: await scrollY() });
  await page.keyboard.press('g');
  expect({ case: 'gg jumps to the top', ok: (await scrollY()) === 0, saw: await scrollY() });

  // f, then escape
  await page.keyboard.press('f');
  expect({ case: 'f shows the hint overlay', ok: (await getOverlayCount({ page })) === 1, saw: await getOverlayCount({ page }) });
  await page.keyboard.press('Escape');
  expect({ case: 'escape removes the overlay', ok: (await getOverlayCount({ page })) === 0, saw: await getOverlayCount({ page }) });

  // f + hint clicks the target; only on-screen targets get hints
  await page.keyboard.press('f');
  await page.keyboard.press('a');
  expect({ case: 'f a clicks the link', ok: (await page.evaluate(() => (window as any).__clicked)) === 'link', saw: await page.evaluate(() => (window as any).__clicked) });
  await page.keyboard.press('f');
  await page.keyboard.press('s');
  expect({ case: 'f s clicks the button', ok: (await page.evaluate(() => (window as any).__clicked)) === 'button', saw: await page.evaluate(() => (window as any).__clicked) });

  // f + hint on a text field focuses it, and keys then type into it
  await page.keyboard.press('f');
  await page.keyboard.press('d');
  const focusedId = await page.evaluate(() => document.activeElement?.id);
  expect({ case: 'f d focuses the text field', ok: focusedId === 'field', saw: focusedId });
  await page.keyboard.type('jkgG');
  const fieldValue = await page.evaluate(() => (document.getElementById('field') as HTMLInputElement).value);
  expect({ case: 'keys in a field type, never scroll', ok: fieldValue === 'jkgG' && (await scrollY()) === 0, saw: { fieldValue, y: await scrollY() } });

  // a miss ends the session with no click
  await page.evaluate(() => {
    (document.activeElement as HTMLElement | null)?.blur();
    (window as any).__clicked = null;
  });
  await page.keyboard.press('f');
  await page.keyboard.press('l');
  const afterMiss = { overlays: await getOverlayCount({ page }), clicked: await page.evaluate(() => (window as any).__clicked) };
  expect({ case: 'a hint key with no target ends the session, no click', ok: afterMiss.overlays === 0 && afterMiss.clicked === null, saw: afterMiss });

  // ctrl-chords pass through to the page untouched
  await page.evaluate(() => {
    (window as any).__ctrlSeen = false;
    window.addEventListener('keydown', (event) => { if (event.ctrlKey && event.key === 'j') (window as any).__ctrlSeen = true; });
  });
  await page.keyboard.press('Control+j');
  const ctrlSeen = await page.evaluate(() => (window as any).__ctrlSeen);
  expect({ case: 'ctrl+j reaches the page, no scroll', ok: ctrlSeen === true && (await scrollY()) === 0, saw: { ctrlSeen, y: await scrollY() } });

  const failed = results.filter((result) => !result.ok);
  return { success: failed.length === 0, passed: results.length - failed.length, failed, results };
};
