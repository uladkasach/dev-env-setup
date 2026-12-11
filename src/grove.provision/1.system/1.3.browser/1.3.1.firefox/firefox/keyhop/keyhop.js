/**
 * .what = keyhop — `f` to hint and click, `j`/`k` to scroll, `gg`/`G` to jump
 * .why = a small vimium: it does no work until a key arrives, so a heavy page
 *        (a large github diff) pays no cost for it in the background
 *   - no mutation observer, no timer, no page scan at load
 *   - `f` scans only the clickables inside the viewport, once, at the press
 */
(() => {
  // the hint alphabet: the home keys, so most hints sit under the fingers
  const HINT_KEYS = 'asdfghjkl';
  const SCROLL_STEP_PX = 60;
  const DOUBLE_G_WINDOW_MS = 800;

  // the element kinds a human may want to click or focus
  const CLICKABLE_SELECTOR = [
    'a[href]',
    'button',
    'input:not([type="hidden"])',
    'select',
    'textarea',
    'summary',
    'label[for]',
    '[role="button"]',
    '[role="link"]',
    '[role="tab"]',
    '[role="checkbox"]',
    '[role="menuitem"]',
    '[role="option"]',
    '[onclick]',
    '[contenteditable="true"]',
    '[tabindex]:not([tabindex="-1"])',
  ].join(',');

  // input kinds that take no text, so a key over them is still ours
  const INPUT_KINDS_WITHOUT_TEXT = ['checkbox', 'radio', 'button', 'submit', 'reset', 'image', 'range', 'color', 'file'];

  // the one mutable record: the last lone `g`, and the live hint session
  const session = { gPressedAt: 0, hints: null };

  /**
   * .what = is this element one that takes typed text
   * .why = keys typed into a field belong to the field, never to keyhop
   */
  const isTextEntry = (input) => {
    const el = input.el;
    if (!el) return false;
    if (el.isContentEditable) return true;
    if (el.tagName === 'TEXTAREA' || el.tagName === 'SELECT') return true;
    if (el.tagName !== 'INPUT') return false;
    return !INPUT_KINDS_WITHOUT_TEXT.includes((el.type || 'text').toLowerCase());
  };

  /**
   * .what = the focused element, read through any shadow roots
   * .why = a web component that wraps an input reports itself as active, not the input
   */
  const getFocusedElement = () => {
    const walk = (el) => (el && el.shadowRoot && el.shadowRoot.activeElement ? walk(el.shadowRoot.activeElement) : el);
    return walk(document.activeElement);
  };

  /**
   * .what = the element that scrolls the content a human looks at
   * .why = some apps scroll an inner pane rather than the document; walk up from
   *        the viewport center to the nearest pane at least half the viewport tall
   */
  const getScrollTarget = () => {
    const root = document.scrollingElement || document.documentElement;
    const isTallPane = (el) => {
      if (el.clientHeight < innerHeight / 2) return false;
      if (el.scrollHeight <= el.clientHeight + 1) return false;
      return /(auto|scroll|overlay)/.test(getComputedStyle(el).overflowY);
    };
    const walk = (el) => {
      if (!el || el === root || el === document.body) return root;
      return isTallPane(el) ? el : walk(el.parentElement);
    };
    return walk(document.elementFromPoint(innerWidth / 2, innerHeight / 2));
  };

  /**
   * .what = the clickables a human can see right now, each with its box
   * .why = a hint for an element under another layer would click the wrong
   *        element, so each candidate must be the topmost one at its own point
   */
  const getVisibleClickables = () => {
    const found = [];
    for (const el of document.querySelectorAll(CLICKABLE_SELECTOR)) {
      const rect = el.getBoundingClientRect();
      if (rect.width < 1 || rect.height < 1) continue;
      if (rect.bottom < 0 || rect.top > innerHeight || rect.right < 0 || rect.left > innerWidth) continue;
      const x = Math.min(Math.max(rect.left + Math.min(4, rect.width / 2), 0), innerWidth - 1);
      const y = Math.min(Math.max(rect.top + rect.height / 2, 0), innerHeight - 1);
      const topmost = document.elementFromPoint(x, y);
      if (!topmost || !(topmost === el || el.contains(topmost))) continue;
      found.push({ el, rect });
    }
    return found;
  };

  /**
   * .what = one label per target, all the same length, from the hint alphabet
   * .why = equal-length labels mean no label is a prefix of another, so a match
   *        is never ambiguous and needs no timeout
   */
  const asHintLabels = (input) => {
    const base = HINT_KEYS.length;
    const width = Math.max(1, Math.ceil(Math.log(Math.max(input.count, 1)) / Math.log(base)));
    const asLabel = (index) =>
      Array.from({ length: width }, (_, digit) => HINT_KEYS[Math.floor(index / base ** (width - 1 - digit)) % base]).join('');
    return Array.from({ length: input.count }, (_, index) => asLabel(index));
  };

  /**
   * .what = draw one hint badge per target, in a closed shadow root
   * .why = the page's own css cannot restyle or hide the badges
   */
  const genHintOverlay = (input) => {
    const host = document.createElement('div');
    host.dataset.keyhop = 'hints';
    host.style.cssText = 'position:fixed;inset:0;pointer-events:none;z-index:2147483647;';
    const shadow = host.attachShadow({ mode: 'closed' });
    const style = document.createElement('style');
    style.textContent = [
      '.hint{position:fixed;font:bold 12px/1 monospace;padding:2px 3px;border-radius:3px;',
      'background:#f2d98c;color:#2b2416;border:1px solid #9a7b2f;box-shadow:0 1px 2px rgba(0,0,0,.35);}',
      '.hint .typed{color:#b0521c;}',
    ].join('');
    shadow.append(style);

    const labels = asHintLabels({ count: input.targets.length });
    const hints = Array.from(input.targets, (target, index) => {
      const badge = document.createElement('span');
      badge.className = 'hint';
      badge.style.left = `${Math.max(0, target.rect.left)}px`;
      badge.style.top = `${Math.max(0, target.rect.top)}px`;
      badge.textContent = labels[index];
      shadow.append(badge);
      return { el: target.el, label: labels[index], badge };
    });
    document.documentElement.append(host);
    return { host, hints, typed: '' };
  };

  /**
   * .what = show which hints still fit what was typed, and how much of each was typed
   * .why = the human sees the field shrink with each key
   */
  const setHintsFiltered = (input) => {
    for (const hint of input.overlay.hints) {
      const fits = hint.label.startsWith(input.overlay.typed);
      hint.badge.hidden = !fits;
      if (!fits) continue;
      const typed = document.createElement('span');
      typed.className = 'typed';
      typed.textContent = input.overlay.typed;
      hint.badge.replaceChildren(typed, hint.label.slice(input.overlay.typed.length));
    }
  };

  /**
   * .what = remove the hint overlay and forget the session
   * .why = one exit path for escape, a match, a miss, a scroll, and a resize
   */
  const delHintSession = () => {
    if (!session.hints) return;
    session.hints.host.remove();
    session.hints = null;
    window.removeEventListener('scroll', delHintSession, true);
    window.removeEventListener('resize', delHintSession, true);
  };

  /**
   * .what = click or focus the chosen element
   * .why = a text field wants focus (to type), every other target wants a click
   */
  const setTargetActivated = (input) => {
    if (isTextEntry({ el: input.el })) {
      input.el.focus();
      return;
    }
    input.el.focus({ preventScroll: true });
    input.el.click();
  };

  /**
   * .what = begin a hint session over the visible clickables
   * .why = the `f` key
   */
  const genHintSession = () => {
    const targets = getVisibleClickables();
    if (targets.length === 0) return;
    session.hints = genHintOverlay({ targets });
    window.addEventListener('scroll', delHintSession, { capture: true, passive: true });
    window.addEventListener('resize', delHintSession, { capture: true, passive: true });
  };

  /**
   * .what = route one key inside a live hint session
   * .why = while hints show, every key belongs to the session
   */
  const onHintKey = (input) => {
    const overlay = session.hints;
    const key = input.event.key;

    if (key === 'Shift') return undefined; // a lone shift is a modifier on its way, never a miss
    if (key === 'Escape') return delHintSession();
    if (key === 'Backspace') {
      overlay.typed = overlay.typed.slice(0, -1);
      return setHintsFiltered({ overlay });
    }
    if (key.length !== 1 || !HINT_KEYS.includes(key.toLowerCase())) return delHintSession();

    overlay.typed += key.toLowerCase();
    const fits = overlay.hints.filter((hint) => hint.label.startsWith(overlay.typed));
    if (fits.length === 0) return delHintSession();

    const exact = fits.find((hint) => hint.label === overlay.typed);
    if (!exact) return setHintsFiltered({ overlay });

    delHintSession();
    return setTargetActivated({ el: exact.el });
  };

  /**
   * .what = route one key outside a hint session
   * .why = `f`, `j`, `k`, `gg`, `G`; returns false for a key keyhop leaves alone
   */
  const onPlainKey = (input) => {
    const key = input.event.key;

    if (key === 'f') {
      genHintSession();
      return true;
    }
    if (key === 'j' || key === 'k') {
      getScrollTarget().scrollBy({ top: key === 'j' ? SCROLL_STEP_PX : -SCROLL_STEP_PX, behavior: 'instant' });
      return true;
    }
    if (key === 'G') {
      const target = getScrollTarget();
      target.scrollTo({ top: target.scrollHeight, behavior: 'instant' });
      return true;
    }
    if (key === 'g') {
      const now = Date.now();
      const isSecond = now - session.gPressedAt < DOUBLE_G_WINDOW_MS;
      session.gPressedAt = isSecond ? 0 : now;
      if (isSecond) getScrollTarget().scrollTo({ top: 0, behavior: 'instant' });
      return true;
    }
    return false;
  };

  /**
   * .what = the one listener: claim the keys keyhop owns, pass every other key on
   * .why = it listens in the capture phase, so the page's own shortcuts never see a
   *        key keyhop handled; keys typed into a field, or pressed with
   *        ctrl/alt/meta, pass through untouched
   */
  const onKeyDown = (event) => {
    if (event.isComposing || event.ctrlKey || event.altKey || event.metaKey) {
      delHintSession();
      return;
    }

    const handled = session.hints
      ? (onHintKey({ event }), true)
      : !isTextEntry({ el: getFocusedElement() }) && onPlainKey({ event });
    if (!handled) return;

    event.preventDefault();
    event.stopImmediatePropagation();
  };

  window.addEventListener('keydown', onKeyDown, true);
})();
