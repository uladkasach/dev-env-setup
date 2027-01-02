import assert from 'node:assert';
import { readdirSync, statSync } from 'node:fs';
import { join } from 'node:path';
import { describe, it } from 'node:test';

const PLAY_DIR = join(import.meta.dirname, '..', '.play', 'permanent');

/**
 * .what = proves every snap dir of a permanent play pairs with its play file
 * .why = a snap dir with no play is a stale artifact no run can redden or refresh
 *
 * .note = this repo runs `tsx --test` (the node runner), which has no given/when/then
 *   words; each frame word rides the title of a nested describe or it, in the order
 *   given → when → then
 */
describe('given: [case1] the permanent plays dir', () => {
  const entries = readdirSync(PLAY_DIR);

  describe('when: [t0] its snap dirs are listed', () => {
    const snapDirs = entries.filter(
      (name) =>
        name.endsWith('.snap') && statSync(join(PLAY_DIR, name)).isDirectory(),
    );

    it('then: at least one snap dir is found', () => {
      assert.ok(snapDirs.length > 0, 'expected at least one .snap dir');
    });

    for (const snapDir of snapDirs) {
      it(`then: ${snapDir} pairs with a play file`, () => {
        const playFile = snapDir.replace(/\.snap$/, '.play.sh');
        assert.ok(
          entries.includes(playFile),
          `${snapDir} has no ${playFile} beside it; retire the snaps or restore the play`,
        );
      });
    }
  });
});
