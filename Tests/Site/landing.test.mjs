import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { readFile } from "node:fs/promises";
import { after, before, test } from "node:test";
import { chromium } from "playwright-core";

const url = process.env.SITE_URL ?? new URL("../../site/index.html", import.meta.url).href;
const examples = [
  "Проверь pull request и пришли мне ссылку.",
  "Review the pull request and send me a link.",
  "Проверь изменения и пришли мне ссылку.",
  "Перевір зміни й надішли мені посилання.",
];
const command = "brew install --cask gamussa/talk-dirty-to-me/talk-dirty-to-me";
const upgrade = "brew update && brew upgrade --cask --greedy talk-dirty-to-me";
const removePreview = "brew uninstall --cask talk-dirty-to-me-preview";
const styles = [
  ["Verbatim", "ну проверь проверь pull request 42 перед релизом"],
  ["Natural", "Ну, проверь, проверь pull request 42 перед релизом."],
  ["Clean", "Проверь pull request 42 перед релизом."],
];
const widths = [320, 375, 390, 440, 441, 640, 768, 880, 881, 1024, 1280, 1440, 1920];
let browser;

before(async () => {
  browser = await chromium.launch({ channel: "chrome" });
});

after(async () => {
  await browser?.close();
});

async function visit(t, options = {}) {
  const page = await browser.newPage(options);
  const errors = [];
  page.on("pageerror", error => errors.push(error.message));
  page.on("console", message => {
    if (message.type() === "error") errors.push(message.text());
  });
  page.on("request", request => {
    if (new URL(request.url()).origin !== new URL(url).origin) errors.push(request.url());
  });
  t.after(async () => {
    await page.close();
    assert.deepEqual(errors, []);
  });
  await page.goto(url);
  return page;
}

test("the two download links identify the same notarized stable build without JavaScript", async t => {
  const page = await visit(t, { javaScriptEnabled: false });
  assert.equal(await page.locator("h1").count(), 1);
  assert.equal(await page.locator("#phrase").textContent(), examples[0]);
  assert.equal(await page.locator('[data-command="Homebrew"] .command code').textContent(), command);
  assert.equal(await page.locator('[data-command="Upgrade"] .command code').textContent(), upgrade);
  assert.equal(await page.locator("button:visible").count(), 0);
  const urls = await page.locator('a[href$=".dmg"]').evaluateAll(links => links.map(link => link.href));
  assert.equal(urls.length, 2);
  assert.equal(urls[0], urls[1]);
  assert.match(urls[0], /^https:\/\/github\.com\/gAmUssA\/talk-dirty-to-me\/releases\/download\/v(\d+\.\d+\.\d+)\/TalkDirtyToMe-\1-arm64\.dmg$/);
  const version = urls[0].split("/").at(-2);
  const notes = "https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/" + version;
  assert.equal(await page.getByRole("link", { name: "Release notes and checksum" }).getAttribute("href"), notes);
  const readme = await readFile(new URL("../../README.md", import.meta.url), "utf8");
  assert.ok(readme.includes("[Version " + version.slice(1) + "](" + notes + ")"));
  assert.equal(await page.locator("#news-title").textContent(), "What’s new in " + version.slice(1));
  assert.ok(readme.includes("\n## What’s new in " + version.slice(1) + "\n"));
  assert.ok((await page.locator("#install .section-head").textContent()).includes(version.slice(1)));
  for (const guide of [await page.locator("#install").innerText(), readme.replaceAll("**", "")]) {
    assert.match(guide, /Review Report.*Planned delivery.*will try/);
    assert.match(guide, /same field until your words appear/);
    assert.match(guide, /Grok Bot.*main VS Code editor.*Privacy → Allow temporary paste/);
    assert.match(guide, /Claude Desktop.*Chrome.*Brave.*Safari.*Privacy → Allow temporary paste/);
    assert.match(guide, /[Tt]emporary paste.*setting off.*Copy after dictating/);
    assert.match(guide, /Check for Updates…/);
    assert.match(guide, /Automatically Check for Updates[^.]*off by default/);
    assert.match(guide, /you choose when to install/i);
  }
  const primary = page.getByRole("link", { name: "Download for Mac" });
  assert.equal(await primary.getAttribute("href"), urls[0]);
  assert.equal(await primary.getAttribute("aria-describedby"), "requirements release");
  assert.match(await page.locator("#requirements").textContent(), /Apple silicon · macOS 15 or later · \d+\.\d MB/);
  assert.equal(await page.locator("#release").textContent(), version.slice(1) + " · Notarized by Apple");
  assert.doesNotMatch(await page.locator('meta[name="description"]').getAttribute("content"), /preview/i);
  assert.doesNotMatch(await page.locator("body").textContent(), /xattr|quarantine|Apple Development|download preview|isn’t notarized/i);
  assert.equal(await page.locator('a[href="https://github.com/anomalyco/hex#readme"]').count(), 1);
  assert.equal(await page.locator(".styles .switch").isVisible(), false);
  assert.deepEqual(await page.locator(".output:visible").allTextContents(), styles.map(([, text]) => text));
  const tag = new URL(urls[0]).pathname.split("/").at(-2);
  assert.equal(await page.locator('.section-head a[href*="/releases/tag/"]').getAttribute("href"),
    "https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/" + tag);
  assert.ok((await page.locator("#install-title + p").textContent()).includes(tag.slice(1)));
});

test("link previews use a public JPEG that matches the static metadata", async t => {
  const page = await visit(t, { javaScriptEnabled: false });
  const og = key => page.locator('meta[property="og:' + key + '"]').getAttribute("content");
  const card = key => page.locator('meta[name="twitter:' + key + '"]').getAttribute("content");
  const canonical = await page.locator('link[rel="canonical"]').getAttribute("href");
  assert.equal(canonical, "https://gamov.io/talk-dirty-to-me/");
  assert.equal(await og("url"), canonical);
  assert.equal(await og("type"), "website");
  assert.equal(await card("card"), "summary_large_image");
  for (const key of ["title", "description", "image", "image:alt"]) {
    assert.ok((await og(key)).trim().length > 0);
    assert.equal(await card(key), await og(key));
  }
  const image = await og("image");
  assert.equal(image, new URL("dictation.jpg", canonical).href);
  assert.match(await og("image:alt"), /Talk Dirty to Me.*Dictate in English и по-русски/);
  const width = Number(await og("image:width"));
  const height = Number(await og("image:height"));
  assert.ok(width >= 1200 && height >= 630 && Math.abs(width / height - 1.91) < 0.02);
  assert.equal(await og("image:type"), "image/jpeg");
  const asset = new URL("dictation.jpg", url);
  if (asset.protocol === "https:") assert.equal(asset.href, image);
  let bytes;
  if (asset.protocol === "file:") {
    bytes = await readFile(asset);
  } else {
    const response = await page.request.get(asset.href, { maxRedirects: 0 });
    assert.equal(response.status(), 200);
    assert.equal(response.headers()["content-type"], "image/jpeg");
    bytes = await response.body();
  }
  const dimensions = await page.evaluate(async src => {
    const image = new Image();
    image.src = src;
    await image.decode();
    return [image.naturalWidth, image.naturalHeight];
  }, asset.href);
  assert.deepEqual(dimensions, [width, height]);
  assert.deepEqual([...bytes.subarray(0, 3)], [255, 216, 255]);
  assert.ok(bytes.length < 1_000_000);
});

test("preview migration explains the cask conflict without changing either install command", async t => {
  const page = await visit(t, { javaScriptEnabled: false });
  const migration = page.locator("#from-preview");
  await migration.locator("summary").focus();
  await page.keyboard.press("Enter");
  const text = await migration.innerText();
  assert.match(text, /Quit Talk Dirty to Me/);
  assert.match(text, /Applications/);
  assert.match(text, /Microphone and Accessibility/);
  assert.match(text, /imports.*preferences.*once/);
  assert.match(text, /model folder/);
  assert.deepEqual(await migration.locator("code").allTextContents(), ["brew update", removePreview]);
  assert.equal(await migration.locator("button").count(), 0);
  assert.equal(await page.locator('[data-command="Homebrew"] code').textContent(), command);
  assert.equal(await page.locator('[data-command="Upgrade"] code').textContent(), upgrade);
  for (const width of widths) {
    await page.setViewportSize({ width, height: 900 });
    assert.equal(await page.evaluate(() => document.documentElement.scrollWidth), width);
  }
});

test("the optional checksum verifies only the stable DMG and agrees with the README", async t => {
  const page = await visit(t, { javaScriptEnabled: false });
  const details = page.locator(".verify");
  const code = details.locator("pre code");
  assert.equal(await code.isVisible(), false);
  await details.locator("summary").focus();
  await page.keyboard.press("Enter");
  assert.equal(await code.isVisible(), true);
  assert.match(await details.textContent(), /SHA-256/);
  assert.match(await details.textContent(), /OK/);
  const download = await page.locator('a[href$=".dmg"]').first().getAttribute("href");
  const name = download.split("/").at(-1);
  const snippet = await code.textContent();
  const lines = snippet.split("\n").map(line => line.trim());
  assert.equal(lines.length, 5);
  assert.match(lines[2], /^sha256=[a-f0-9]{64}$/);
  assert.deepEqual(lines, [
    "(",
    'dmg="$HOME/Downloads/' + name + '"',
    lines[2],
    `printf '%s  %s\\n' "$sha256" "$dmg" | shasum -a 256 -c -`,
    ")",
  ]);
  const readme = await readFile(new URL("../../README.md", import.meta.url), "utf8");
  assert.doesNotMatch(readme, /xattr|quarantine|releases\/(?:download|tag)\/v[\d.]+-preview/i);
  assert.ok(readme.includes("\n" + command + "\n"));
  const migration = readme.split("\n").find(line => line.includes(removePreview));
  assert.deepEqual(Array.from(migration.matchAll(/`([^`]+)`/g), match => match[1]), ["brew update", removePreview]);
  assert.ok(readme.includes("](" + download + ".sha256)"));
  assert.equal(await details.locator("a").getAttribute("href"), download + ".sha256");
  assert.ok(readme.includes("\n" + snippet + "\n"));
  assert.ok(readme.includes("](" + download + ")"));
  assert.ok(readme.includes("`" + upgrade + "`"));
  if (url === "https://gamov.io/talk-dirty-to-me/") {
    const release = "https://github.com/gAmUssA/talk-dirty-to-me/releases/download/";
    assert.ok(download.startsWith(release));
    const image = await page.request.get(download, { timeout: 60000 });
    assert.equal(image.status(), 200);
    const bytes = await image.body();
    const hash = createHash("sha256").update(bytes).digest("hex");
    assert.ok((await page.locator("#requirements").textContent()).endsWith((bytes.length / 1e6).toFixed(1) + " MB"));
    assert.equal(lines[2], "sha256=" + hash);
    const checksum = await page.request.get(download + ".sha256");
    assert.equal(checksum.status(), 200);
    assert.equal(await checksum.text(), hash + "  " + name + "\n");
  }
  for (const width of widths) {
    await page.setViewportSize({ width, height: 850 });
    assert.equal(await page.evaluate(() => document.documentElement.scrollWidth), width);
    assert.equal(await code.evaluate(el => el.parentNode.scrollWidth <= el.parentNode.clientWidth), true);
  }
});

test("language choice follows the keyboard, including rapid switching and replay", async t => {
  const page = await visit(t);
  const options = page.locator(".demo").getByRole("radio");
  const current = page.locator("#phrase");
  await page.keyboard.press("Tab");
  assert.equal(await page.locator(".skip").evaluate(el => el === document.activeElement), true);
  await options.nth(0).focus();
  await page.keyboard.press("ArrowRight");
  await page.keyboard.press("ArrowRight");
  await page.locator(".demo:not(.playing)").waitFor();
  assert.equal(await current.textContent(), examples[2]);
  await options.nth(1).click();
  await page.locator(".demo:not(.playing)").waitFor();
  assert.equal(await current.textContent(), examples[1]);
  await options.nth(0).click();
  await page.getByRole("button", { name: "Replay typing" }).click();
  await page.locator(".demo:not(.playing)").waitFor();
  assert.equal(await current.textContent(), examples[0]);
  assert.equal(await page.locator(".demo figcaption").textContent(), examples[0]);
  assert.equal(await page.locator(".demo figcaption [lang=en]").count(), 2);
  assert.equal(await page.locator("#phrase strong").count(), 2);
  assert.equal(await page.locator(".styles .output:visible").textContent(), styles[2][1]);
});

test("the Ukrainian example works from What’s new, the keyboard and replay", async t => {
  const page = await visit(t);
  const group = page.getByRole("group", { name: "Example language" });
  assert.equal(await group.getByRole("radio").count(), 4);
  const ukrainian = group.getByRole("radio", { name: "Українська" });
  const jump = page.getByRole("button", { name: "Try the Ukrainian example" });
  const demo = page.locator(".demo");
  assert.equal(await jump.getAttribute("aria-controls"), await demo.getAttribute("id"));
  const caption = demo.locator("figcaption");
  await jump.focus();
  await page.keyboard.press("Enter");
  assert.equal(await ukrainian.isChecked(), true);
  assert.ok(await ukrainian.evaluate(el => el === document.activeElement));
  assert.ok(await demo.evaluate(el => {
    const rect = el.getBoundingClientRect();
    return rect.top >= 0 && rect.bottom <= innerHeight;
  }));
  await page.keyboard.press("ArrowLeft");
  await page.keyboard.press("ArrowRight");
  await page.getByRole("button", { name: "Replay typing" }).click();
  await page.locator(".demo:not(.playing)").waitFor();
  assert.equal(await page.locator(".sample").getAttribute("lang"), "uk");
  assert.equal(await page.locator("#phrase").textContent(), examples[3]);
  assert.equal(await caption.getAttribute("lang"), "uk");
  assert.equal(await caption.textContent(), examples[3]);
  assert.equal(await caption.locator("[lang=en]").count(), 0);
  await group.getByRole("radio", { name: "English", exact: true }).click();
  await jump.click();
  await page.locator(".demo:not(.playing)").waitFor();
  assert.equal(await caption.textContent(), examples[3]);
  await page.keyboard.press("ArrowRight");
  await page.locator(".demo:not(.playing)").waitFor();
  assert.equal(await caption.getAttribute("lang"), "ru");
  assert.equal(await caption.textContent(), examples[0]);
  assert.equal(await caption.locator("strong[lang=en]").count(), 2);
});

test("What’s new explains the model, recording overrides and app profiles without scripts", async t => {
  const page = await visit(t, { javaScriptEnabled: false, viewport: { width: 320, height: 850 } });
  const section = page.locator("#whats-new");
  assert.equal(await section.count(), 1);
  assert.equal(await section.getByRole("button").count(), 0);
  assert.deepEqual(await section.locator('[lang="uk"]:visible').allTextContents(), [examples[3]]);
  const copy = await section.innerText();
  assert.match(copy, /AI Models → Compare….*TinyASR.*39\.2 MB.*Click its name/);
  assert.match(copy, /English, Russian or Ukrainian/i);
  assert.match(copy, /one language per recording/i);
  assert.match(copy, /GigaAM Multilingual v2/);
  assert.match(copy, /775 Russian recordings.*18% fewer word errors.*automatic detection/);
  assert.equal(await section.getByRole("link", { name: "775 Russian recordings" }).getAttribute("href"),
    "https://github.com/gAmUssA/talk-dirty-to-me/blob/main/docs/BENCHMARKS.md#tinyasr");
  assert.match(copy, /Follow Keyboard Layout.*Default Language/);
  assert.match(copy, /UK.*this recording/i);
  assert.match(copy, /Settings → Profiles → Assign App…/);
  assert.match(copy, /Last Dictation Report…/);
  assert.match(copy, /without.*words.*app names/);
  assert.match(await page.locator("#install").innerText(), /What’s New…/);
  for (const selector of ["title", ".summary"]) {
    assert.match(await page.locator(selector).textContent(), /Ukrainian/);
  }
  for (const selector of ['meta[name="description"]', 'meta[property="og:description"]', 'meta[name="twitter:description"]']) {
    assert.match(await page.locator(selector).getAttribute("content"), /Ukrainian/);
  }
  assert.equal(await page.evaluate(() => document.documentElement.scrollWidth), 320);
});

test("a cached page with three examples still supports typing, styles and copying", async t => {
  const page = await visit(t, { reducedMotion: "reduce" });
  await page.addInitScript(() => {
    document.addEventListener("readystatechange", () => {
      document.querySelector("#whats-new").remove();
      document.querySelector('input[value="uk"]').closest("label").remove();
    }, { once: true });
  });
  await page.reload();
  assert.equal(await page.locator(".demo").getByRole("radio").count(), 3);
  await page.getByRole("radio", { name: "Русский" }).click();
  assert.equal(await page.locator("#phrase").textContent(), examples[2]);
  await page.getByRole("radio", { name: "Verbatim" }).click();
  assert.equal(await page.locator(".styles .output:visible").textContent(), styles[0][1]);
  assert.ok(await page.getByRole("button", { name: "Copy", exact: true }).isVisible());
});

test("the selected language and style stay visible in forced colors after focus moves", async t => {
  const page = await visit(t, { forcedColors: "active", reducedMotion: "reduce" });
  await page.getByRole("radio", { name: "Українська" }).click();
  await page.getByRole("radio", { name: "Verbatim" }).click();
  await page.keyboard.press("Tab");
  for (const selector of [".demo", ".styles"]) {
    const marked = await page.locator(selector + " .switch label").evaluateAll(labels =>
      labels.filter(label => {
        const style = getComputedStyle(label.querySelector("span"));
        return style.borderTopStyle === "solid" && parseFloat(style.borderTopWidth) >= 2
          && style.borderTopColor !== style.backgroundColor;
      }).map(label => label.querySelector("input").value)
    );
    assert.deepEqual(marked, [selector === ".demo" ? "uk" : "verbatim"]);
  }
});

test("the three Mac editing styles keep the English identifier and leave the language example alone", async t => {
  const page = await visit(t, { reducedMotion: "reduce" });
  const chooser = page.getByRole("group", { name: "Transcription style" });
  const view = page.locator(".revisions");
  assert.equal(await view.getAttribute("aria-live"), "polite");
  await page.locator(".demo").getByRole("radio", { name: "English", exact: true }).click();
  const selected = chooser.getByRole("radio", { checked: true });
  assert.equal(await selected.inputValue(), "clean");
  await selected.focus();
  for (const [name, text] of styles) {
    await page.keyboard.press("ArrowRight");
    assert.equal(await selected.inputValue(), name.toLowerCase());
    assert.equal(await view.locator('[aria-hidden="false"]').count(), 1);
    assert.equal(await view.locator(".output:visible").textContent(), text);
    assert.equal(await view.locator(".output:visible").getAttribute("lang"), "ru");
    assert.equal(await view.locator(".output:visible strong[lang=en]").textContent(), "pull request 42");
    assert.equal(await page.locator("#phrase").textContent(), examples[1]);
  }
  for (const width of widths) {
    await page.setViewportSize({ width, height: 850 });
    const before = await page.locator(".hex-note").evaluate(el => el.offsetTop);
    for (const [name, text] of styles) {
      await chooser.getByRole("radio", { name }).click();
      assert.equal(await view.locator(".output:visible").textContent(), text);
      assert.equal(await view.locator(".output:visible strong").evaluate(el => el.getClientRects().length), 1);
      assert.equal(await page.locator(".hex-note").evaluate(el => el.offsetTop), before);
      assert.equal(await page.evaluate(() => document.documentElement.scrollWidth), width);
    }
  }
});

test("the spelling example works from the keyboard and stays separate from the other examples", async t => {
  const page = await visit(t, { reducedMotion: "reduce" });
  const checkbox = page.getByRole("checkbox", { name: "Use saved spelling" });
  const output = page.locator("#spelling [role=status]");
  const term = output.locator("strong");
  const original = "Проверь кубернетес перед релизом.";
  const corrected = "Проверь Kubernetes перед релизом.";
  assert.equal(await checkbox.count(), 1);
  assert.equal(await checkbox.isChecked(), true);
  assert.equal(await output.textContent(), corrected);
  assert.equal(await term.getAttribute("lang"), "en");
  await checkbox.focus();
  await page.keyboard.press("Space");
  assert.equal(await output.textContent(), original);
  assert.equal(await term.getAttribute("lang"), "ru");
  assert.equal(await page.locator("#phrase").textContent(), examples[0]);
  assert.equal(await page.locator(".styles .output:visible").textContent(), styles[2][1]);
  await page.getByRole("radio", { name: "Verbatim" }).click();
  assert.equal(await output.textContent(), original);
  for (const width of [...widths, 411, 1097, 1104]) {
    await page.setViewportSize({ width, height: 850 });
    const top = await checkbox.evaluate(input => input.getBoundingClientRect().top + scrollY);
    for (const text of [corrected, original]) {
      await page.locator("#spelling label").click();
      assert.equal(await output.textContent(), text);
      assert.equal(await page.locator(".styles .output:visible").textContent(), styles[0][1]);
      assert.equal(await page.evaluate(() => document.documentElement.scrollWidth), width);
      assert.equal(await checkbox.evaluate(input => input.getBoundingClientRect().top + scrollY), top);
    }
  }
});

test("the spelling and recovery guidance remains readable without scripts", async t => {
  const page = await visit(t, { javaScriptEnabled: false, viewport: { width: 320, height: 850 } });
  const example = page.locator("#spelling");
  assert.equal(await example.count(), 1);
  assert.equal(await example.locator("label").isVisible(), false);
  assert.match(await example.innerText(), /кубернетес/);
  assert.match(await example.innerText(), /Проверь Kubernetes перед релизом\./);
  const install = await page.locator("#install").innerText();
  assert.match(install, /Set up English \+ Russian with GigaAM/);
  assert.match(install, /Copy Last Dictation/);
  assert.match(install, /ten minutes/);
  assert.match(install, /off by default/);
  assert.match(install, /Check Editor/);
  assert.match(install, /Terminal, iTerm2, Ghostty or Rex/);
  assert.equal(await page.evaluate(() => document.documentElement.scrollWidth), 320);
});

test("both install guides explain microphone selection, browser focus and download recovery", async t => {
  const page = await visit(t, { javaScriptEnabled: false, viewport: { width: 320, height: 850 } });
  const readme = await readFile(new URL("../../README.md", import.meta.url), "utf8");
  for (const guide of [await page.locator("#install").innerText(), readme.replaceAll("**", "")]) {
    assert.match(guide, /Settings → Dictation → Check Input….*channel.*voice/);
    assert.match(guide, /Pause in Setup or Storage.*same drive.*Resume/);
    assert.match(guide, /supported browser.*waits briefly.*tries once more/i);
    assert.match(guide, /web editor.*wait for the recording cue before speaking/i);
    assert.match(guide, /switch (?:fields|tabs).*Copy/);
  }
});

test("both guides distinguish downloading from switching and explain ChatGPT delivery", async t => {
  const page = await visit(t, { javaScriptEnabled: false, viewport: { width: 320, height: 850 } });
  const readme = await readFile(new URL("../../README.md", import.meta.url), "utf8");
  for (const guide of [await page.locator("#install").innerText(), readme.replaceAll("**", "")]) {
    assert.match(guide, /AI Models.*Compare….*Download.*current model.*name to switch/);
    assert.match(guide, /Overview.*Ready to dictate with Copy/);
    assert.match(guide, /ChatGPT Mac message box.*Privacy → Allow temporary paste.*setting off.*Copy after dictating/);
  }
});

test("the install guide keeps the bilingual setup separate from the optional developer models", async t => {
  const page = await visit(t, { javaScriptEnabled: false, viewport: { width: 320, height: 850 } });
  const install = page.locator("#install");
  assert.match(await install.locator(".first-try").innerText(), /Set up English \+ Russian with GigaAM/);
  const readme = await readFile(new URL("../../README.md", import.meta.url), "utf8");
  for (const guide of [await install.innerText(), readme.replaceAll("**", "")]) {
    assert.match(guide, /[Dd]ownload GigaAM-Dev.*Settings → Storage.*AI Models/);
    assert.match(guide, /GigaAM-Dev 10K \(Experimental\)/);
    assert.match(guide, /Use Multilingual v2/);
  }
  const comparison = install.getByRole("link", { name: "Compare the GigaAM models" });
  assert.equal(await comparison.getAttribute("href"), "https://github.com/gAmUssA/talk-dirty-to-me/blob/main/docs/GIGAAM-DEV.md");
});

test("the install guide separates pending text, Copy Last and optional local History", async t => {
  const page = await visit(t, { javaScriptEnabled: false, viewport: { width: 320, height: 850 } });
  const guide = await page.locator("#install .first-try").innerText();
  assert.match(guide, /Check Editor/);
  assert.match(guide, /app name/);
  assert.match(guide, /Privacy…/);
  assert.match(guide, /Review Report/);
  assert.match(guide, /Safari.*Allow temporary paste/);
  assert.match(guide, /Clipboard managers may save the text/);
  assert.match(guide, /[Pp]assword fields block recording/);
  const recovery = await page.locator("#install .recovery").innerText();
  assert.match(recovery, /Copy Text/);
  assert.match(recovery, /Copy Last Dictation.*ten minutes/);
  assert.match(recovery, /History.*off by default/);
  assert.match(recovery, /100 encrypted phrases on this Mac/);
  assert.match(recovery, /1 hour, 1 day or 7 days/);
  assert.match(recovery, /⌘ F/);
  assert.match(recovery, /turning History off deletes saved phrases/i);
  for (const width of [320, 375, 640, 881, 1280]) {
    await page.setViewportSize({ width, height: 850 });
    const pairs = await page.locator("#install kbd + kbd").evaluateAll(keys =>
      keys.map(key => key.previousElementSibling.getBoundingClientRect().top === key.getBoundingClientRect().top)
    );
    assert.deepEqual(pairs, [true, true, true], "Shortcut split across lines at " + width + "px");
    assert.equal(await page.evaluate(() => document.documentElement.scrollWidth), width);
  }
});

test("all example text and controls fit across phone, tablet and desktop layouts", async t => {
  const page = await visit(t, { reducedMotion: "reduce" });
  for (const width of widths) {
    await page.setViewportSize({ width, height: 850 });
    for (const [index, sentence] of examples.entries()) {
      await page.locator(".demo").getByRole("radio").nth(index).click();
      assert.equal(await page.locator("#phrase").textContent(), sentence);
      assert.equal(await page.locator(".sample").getAttribute("lang"), ["ru", "en", "ru", "uk"][index]);
      const metrics = await page.evaluate(() => {
        const rect = selector => document.querySelector(selector).getBoundingClientRect();
        return {
          width: document.documentElement.scrollWidth,
          menu: rect(".brand").right + 12 <= rect("nav").left,
          controls: Array.from(document.querySelectorAll(".demo .switch span")).every(el => {
            const bounds = el.getBoundingClientRect();
            return el.scrollWidth <= el.clientWidth && bounds.left >= rect(".sheet").left
              && bounds.right <= rect(".sheet").right && bounds.height >= 32;
          }),
          replay: rect(".sheet").bottom <= rect(".replay").top,
          focus: document.querySelector("input:checked") === document.activeElement,
          motion: document.getAnimations().length,
        };
      });
      assert.deepEqual(metrics, { width, menu: true, controls: true, replay: true, focus: true, motion: 0 });
    }
  }
});

test("the optional verification command copies the full check only on request", async t => {
  const page = await visit(t, { viewport: { width: 320, height: 820 } });
  const details = page.locator(".verify");
  const brew = page.locator('[data-command="Homebrew"]');
  await page.evaluate(() => {
    window.copies = [];
    Object.defineProperty(navigator, "clipboard", {
      value: { writeText: async text => { window.copies.push(text); } },
    });
  });
  await details.locator("summary").click();
  const button = details.getByRole("button", { name: "Copy checksum command" });
  const text = await details.locator("pre code").textContent();
  assert.deepEqual(await page.evaluate(() => window.copies), []);
  await button.focus();
  await page.keyboard.press("Enter");
  assert.deepEqual(await page.evaluate(() => window.copies), [text]);
  assert.equal(await details.getByRole("status").textContent(), "Checksum command copied.");
  assert.equal(await brew.getByRole("status").textContent(), "");
  await brew.getByRole("button").click();
  assert.deepEqual(await page.evaluate(() => window.copies), [text, command]);
  assert.equal(await brew.getByRole("status").textContent(), "Homebrew command copied.");
  await page.evaluate(() => {
    navigator.clipboard.writeText = async () => { throw new DOMException("Denied", "NotAllowedError"); };
  });
  await button.click();
  assert.equal(await page.evaluate(() => getSelection().toString()), text);
  assert.match(await details.getByRole("status").textContent(), /selected/);
  assert.equal(await page.evaluate(() => document.documentElement.scrollWidth), 320);
});

test("the upgrade command is separate from installation and copies only on request", async t => {
  const page = await visit(t, { viewport: { width: 320, height: 960 } });
  const update = page.locator('[data-command="Upgrade"]');
  await page.evaluate(() => {
    window.copies = [];
    Object.defineProperty(navigator, "clipboard", {
      value: { writeText: async text => { window.copies.push(text); } },
    });
  });
  const button = update.getByRole("button", { name: "Copy upgrade command" });
  assert.equal(await button.isVisible(), false);
  await update.locator("summary").focus();
  await page.keyboard.press("Enter");
  assert.equal(await button.isVisible(), true);
  assert.match(await update.innerText(), /0\.1\.0 and 0\.1\.1/);
  for (const width of [320, 390, 768, 881, 1280]) {
    await page.setViewportSize({ width, height: 960 });
    assert.deepEqual(await page.locator(".command code span").evaluateAll(parts =>
      parts.map(part => [part.textContent, part.getClientRects().length])
    ), [["--cask", 1], ["gamussa/", 1], ["talk-dirty-to-me/", 1], ["talk-dirty-to-me", 1],
        ["--cask", 1], ["--greedy", 1], ["talk-dirty-to-me", 1]]);
    assert.equal(await page.evaluate(() => document.documentElement.scrollWidth), width);
  }
  await page.setViewportSize({ width: 320, height: 960 });
  assert.deepEqual(await page.evaluate(() => window.copies), []);
  await button.click();
  assert.deepEqual(await page.evaluate(() => window.copies), [upgrade]);
  assert.equal(await update.getByRole("status").textContent(), "Upgrade command copied.");
  assert.equal(await page.locator('[data-command="Homebrew"] [role="status"]').textContent(), "");
  await page.evaluate(() => {
    navigator.clipboard.writeText = async () => { throw new DOMException("Denied", "NotAllowedError"); };
  });
  await button.click();
  assert.equal(await page.evaluate(() => getSelection().toString()), upgrade);
  assert.match(await update.getByRole("status").textContent(), /selected/);
  assert.equal(await page.evaluate(() => document.documentElement.scrollWidth), 320);
});

test("in-page links and the Homebrew copy control work with and without clipboard access", async t => {
  const page = await visit(t);
  for (const id of ["whats-new", "install", "hex", "brew"]) {
    await page.locator('a[href="#' + id + '"]').click();
    assert.equal(new URL(page.url()).hash, "#" + id);
    assert.ok(await page.locator("#" + id).evaluate(el => el.getBoundingClientRect().top < innerHeight));
  }
  // Keep the host clipboard untouched and exercise both browser responses.
  await page.evaluate(() => {
    Object.defineProperty(navigator, "clipboard", {
      configurable: true,
      value: { writeText: async text => { window.copied = text; } },
    });
  });
  const button = page.getByRole("button", { name: "Copy", exact: true });
  const homebrewStatus = page.locator('[data-command="Homebrew"]').getByRole("status");
  const lastHeading = page.locator(".instructions h3").last();
  const initialOffset = await lastHeading.evaluate(element => element.offsetTop);
  await button.click();
  assert.equal(await page.evaluate(() => window.copied), command);
  assert.match(await homebrewStatus.textContent(), /copied/);
  for (const name of ["NotAllowedError", "SecurityError", "AbortError"]) {
    await page.evaluate(name => {
      navigator.clipboard.writeText = async () => { throw new DOMException("Denied", name); };
    }, name);
    await button.click();
    assert.equal(await page.evaluate(() => getSelection().toString()), command);
    assert.match(await homebrewStatus.textContent(), /selected/);
    assert.equal(await lastHeading.evaluate(element => element.offsetTop), initialOffset);
  }
  await page.evaluate(() => Object.defineProperty(navigator, "clipboard", { value: undefined }));
  await button.click();
  assert.equal(await page.evaluate(() => getSelection().toString()), command);
  await page.evaluate(() => { window.getSelection = () => null; });
  await button.click();
  assert.match(await homebrewStatus.textContent(), /Select the command/);
});
