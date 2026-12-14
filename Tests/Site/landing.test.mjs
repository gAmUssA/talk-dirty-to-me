import assert from "node:assert/strict";
import { after, before, test } from "node:test";
import { chromium } from "playwright-core";

const url = process.env.SITE_URL ?? new URL("../../site/index.html", import.meta.url).href;
const examples = [
  "Проверь pull request и пришли мне ссылку.",
  "Review the pull request and send me a link.",
  "Проверь изменения и пришли мне ссылку.",
];
const command = "brew install --cask gamussa/talk-dirty-to-me/talk-dirty-to-me-preview";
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

test("the two download links identify the same development preview", async t => {
  const page = await visit(t, { javaScriptEnabled: false });
  assert.equal(await page.locator("h1").count(), 1);
  assert.equal(await page.locator("#phrase").textContent(), examples[0]);
  assert.equal(await page.locator(".command code").textContent(), command);
  assert.equal(await page.locator("button:visible").count(), 0);
  const urls = await page.locator('a[href$=".dmg"]').evaluateAll(links => links.map(link => link.href));
  assert.equal(urls.length, 2);
  assert.equal(urls[0], urls[1]);
  assert.match(urls[0], /^https:\/\/github\.com\/gAmUssA\/talk-dirty-to-me\/releases\/download\/v(\d+\.\d+\.\d+-preview\.\d+)\/TalkDirtyToMe-\1-arm64\.dmg$/);
  assert.match(await page.locator("#caution").textContent(), /may block/);
  assert.equal(await page.locator('a[href="https://github.com/anomalyco/hex#readme"]').count(), 1);
});

test("language choice follows the keyboard, including rapid switching and replay", async t => {
  const page = await visit(t);
  const options = page.getByRole("radio");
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
  assert.equal(await page.locator("figcaption").textContent(), examples[0]);
  assert.equal(await page.locator("figcaption [lang=en]").count(), 2);
  assert.equal(await page.locator("#phrase strong").count(), 2);
});

test("all example text and controls fit across phone, tablet and desktop layouts", async t => {
  const page = await visit(t, { reducedMotion: "reduce" });
  for (const width of [320, 375, 390, 640, 768, 881, 1024, 1280, 1440, 1920]) {
    await page.setViewportSize({ width, height: 850 });
    for (const [index, sentence] of examples.entries()) {
      await page.getByRole("radio").nth(index).click();
      assert.equal(await page.locator("#phrase").textContent(), sentence);
      const metrics = await page.evaluate(() => {
        const rect = selector => document.querySelector(selector).getBoundingClientRect();
        return {
          width: document.documentElement.scrollWidth,
          menu: rect(".brand").right <= rect("nav").left,
          replay: rect(".sheet").bottom <= rect(".replay").top,
          focus: document.querySelector("input:checked") === document.activeElement,
          motion: document.getAnimations().length,
        };
      });
      assert.deepEqual(metrics, { width, menu: true, replay: true, focus: true, motion: 0 });
    }
  }
});

test("in-page links and the Homebrew copy control work with and without clipboard access", async t => {
  const page = await visit(t);
  for (const id of ["install", "hex", "brew"]) {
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
  const lastHeading = page.locator(".instructions h3").last();
  const initialOffset = await lastHeading.evaluate(element => element.offsetTop);
  await button.click();
  assert.equal(await page.evaluate(() => window.copied), command);
  assert.match(await page.getByRole("status").textContent(), /copied/);
  for (const name of ["NotAllowedError", "SecurityError", "AbortError"]) {
    await page.evaluate(name => {
      navigator.clipboard.writeText = async () => { throw new DOMException("Denied", name); };
    }, name);
    await button.click();
    assert.equal(await page.evaluate(() => getSelection().toString()), command);
    assert.match(await page.getByRole("status").textContent(), /selected/);
    assert.equal(await lastHeading.evaluate(element => element.offsetTop), initialOffset);
  }
  await page.evaluate(() => Object.defineProperty(navigator, "clipboard", { value: undefined }));
  await button.click();
  assert.equal(await page.evaluate(() => getSelection().toString()), command);
  await page.evaluate(() => { window.getSelection = () => null; });
  await button.click();
  assert.match(await page.getByRole("status").textContent(), /Select the command/);
});
