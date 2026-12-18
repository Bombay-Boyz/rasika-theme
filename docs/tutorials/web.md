# Tutorial: a website or web app

Goal: a page that uses the Rasika theme, in dark and light, with the brand fonts, in about five minutes. This is the flow
that [`conformance/check-package.mjs`](../../conformance/check-package.mjs) runs end to end (pack, install into a scratch project, build with Vite).

## 1. Get the package

The package is `@bombay-boyz/rasika-theme`. It has not been published yet (see [`docs/releasing.md`](../releasing.md)), so install the tarball:

```sh
git clone https://github.com/Bombay-Boyz/rasika-theme && cd rasika-theme
npm pack                                   # writes bombay-boyz-rasika-theme-0.6.0.tgz
cd /path/to/your/app
npm install /path/to/bombay-boyz-rasika-theme-0.6.0.tgz
```

Once it is published, this becomes `npm install @bombay-boyz/rasika-theme`.

## 2. Import the stylesheet

With a bundler (tested with Vite 6):

```js
// main.js
import '@bombay-boyz/rasika-theme/css/rasika.css';
```

The stylesheet refers to its fonts by relative path (`../assets/fonts/…`); the bundler resolves and emits them. Without a
bundler, copy the package's [`css/`](../../css/) and [`assets/`](../../assets/) directories side by side and link [`css/rasika.css`](../../css/rasika.css): the relative path must
keep working.

## 3. Use it

```html
<html data-theme="dark">          <!-- dark | light | auto (follows the system) -->
  <body>
    <button class="rk-button">Save</button>
    <p style="color: var(--rasika-semantic-subtle)">Ask for a meaning, never a colour.</p>
  </body>
</html>
```

- Switch theme by setting `data-theme` on `<html>`. `data-density="compact"` tightens padding.
- Use `var(--rasika-semantic-*)` for colour and the generated classes (`.rk-button`, `.rk-panel`, `.hs-keyword`, …). The full
  list is in [`docs/generated/tokens.md`](../generated/tokens.md) and [`docs/generated/semantics.md`](../generated/semantics.md).
- A toggle button should keep one label and report its state with `aria-pressed`; the gallery
  ([`examples/website/index.template.html`](../../examples/website/index.template.html)) is the reference.

## 4. Check it

Look at [`examples/website/index.html`](../../examples/website/index.html) (or [`./run-website.sh`](../../run-website.sh)) next to your page. Every state of every component is on it.
Do not restyle components by hand: if something is missing, that is a change to the canon ([`CONTRIBUTING.md`](../../CONTRIBUTING.md)).

## Not verified

Bundlers other than Vite, and Node versions other than 22, have not been tried. Firefox, Safari and touch devices have not
been exercised by the author (CI jobs exist; see [`docs/stability.md`](../stability.md)).
