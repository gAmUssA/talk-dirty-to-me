"use strict";

function drawWave(canvas) {
  const ctx = canvas.getContext("2d");
  if (!ctx) return;
  const { width, height } = canvas;
  ctx.fillStyle = "#ffd1ad";
  ctx.fillRect(0, 0, width, height);

  // Draw the waveform once. Motion stays inside the example and its replay control.
  function ribbon(count, color, weight, heightAt) {
    ctx.strokeStyle = color;
    ctx.lineWidth = weight;
    for (let n = 0; n < count; n++) {
      ctx.beginPath();
      for (let x = -1; x <= width + 2; x += 3) {
        const y = heightAt(x / width, n / (count - 1)) * height;
        ctx.lineTo(x, y);
      }
      ctx.stroke();
    }
  }
  const turn = Math.PI * 2;
  ribbon(98, "#ff5935", 2.4, (x, t) => {
    const a = Math.sin(turn * (x * 1.38 + .08 * t));
    return .32 + t * .22 + (.27 - .1 * t) * a + .05 * Math.cos(turn * (x * 3.1 - t * .26));
  });
  ribbon(104, "#ea3021", 2.75, (x, t) => {
    const a = Math.sin(turn * (x * 1.03 + .32 + t * .21));
    return .47 + t * .37 + .25 * a - .115 * Math.cos(turn * (1.83 * x - .15 * t));
  });
  ribbon(74, "#b61d1b", 1.85, (x, t) => {
    const a = Math.sin(turn * (x * .93 + .56 - .28 * t));
    return .98 - t * .22 + .23 * a - .09 * Math.sin(turn * (1.52 * x + .33 * t));
  });
}

function setUpExample() {
  const demo = document.querySelector(".demo");
  const phrase = demo.querySelector("#phrase");
  const replay = demo.querySelector(".replay");
  const languages = demo.querySelector(".switch");
  const tryUkrainian = document.querySelector(".try-uk");
  const meter = demo.querySelector(".meter");
  const announcement = demo.querySelector("figcaption");
  const reduced = matchMedia("(prefers-reduced-motion: reduce)");
  const examples = {
    both: "Проверь pull request и пришли мне ссылку.",
    en: "Review the pull request and send me a link.",
    ru: "Проверь изменения и пришли мне ссылку.",
    uk: "Перевір зміни й надішли мені посилання.",
  };
  let timer;

  for (const [index, height] of [5, 10, 18, 9, 15, 21, 12, 6, 11, 5].entries()) {
    const bar = document.createElement("i");
    bar.style.height = height + "px";
    bar.style.setProperty("--delay", -index * .11 + "s");
    meter.append(bar);
  }

  function play() {
    clearTimeout(timer);
    const selection = languages.querySelector(":checked").value;
    const lang = selection === "both" ? "ru" : selection;
    const words = examples[selection].split(" ");
    let count = reduced.matches ? words.length : 1;
    phrase.parentElement.lang = lang;
    phrase.replaceChildren();
    announcement.textContent = "";
    demo.classList.add("playing");

    function write() {
      const visible = words.slice(0, count);
      phrase.replaceChildren();
      visible.forEach((word, index) => {
        if (index) phrase.append(" ");
        if (selection === "both" && (word === "pull" || word === "request")) {
          const term = document.createElement("strong");
          term.lang = "en";
          term.textContent = word;
          phrase.append(term);
        } else {
          phrase.append(word);
        }
      });
      if (count < words.length) {
        count++;
        timer = setTimeout(write, 225);
      } else {
        demo.classList.remove("playing");
        announcement.lang = lang;
        announcement.replaceChildren(...Array.from(phrase.childNodes, node => node.cloneNode(true)));
      }
    }
    write();
  }

  languages.addEventListener("change", play);
  replay.addEventListener("click", play);
  // A cached copy of the page can still have the three earlier examples.
  if (tryUkrainian) {
    const option = languages.querySelector('[value="uk"]');
    tryUkrainian.addEventListener("click", () => {
      option.checked = true;
      option.focus({ preventScroll: true });
      demo.scrollIntoView({ block: "center" });
      play();
    });
    tryUkrainian.hidden = false;
  }
  languages.hidden = false;
  replay.hidden = false;
}

function setUpStyles() {
  const controls = document.querySelector(".styles .switch");
  const previews = document.querySelectorAll(".revisions [data-style]");
  function selectStyle() {
    const style = controls.querySelector(":checked").value;
    for (const preview of previews) {
      preview.setAttribute("aria-hidden", String(preview.dataset.style !== style));
    }
  }
  controls.addEventListener("change", selectStyle);
  selectStyle();
  controls.hidden = false;
}

function setUpSpelling() {
  const demo = document.querySelector("#spelling");
  const checkbox = demo.querySelector("input");
  const term = demo.querySelector(".result strong");
  const alias = demo.querySelector(".alias").textContent;
  const preferred = term.textContent;
  function updateSpelling() {
    term.lang = checkbox.checked ? "en" : "ru";
    term.textContent = checkbox.checked ? preferred : alias;
  }
  checkbox.addEventListener("change", updateSpelling);
  updateSpelling();
  demo.querySelector("label").hidden = false;
}

function setUpCopy(block) {
  const copy = block.querySelector(".copy");
  const status = block.querySelector(".copy-status");
  const code = block.querySelector("code");
  copy.hidden = false;
  copy.addEventListener("click", async () => {
    if (typeof navigator.clipboard?.writeText === "function") {
      try {
        await navigator.clipboard.writeText(code.textContent);
        status.textContent = block.dataset.command + " command copied.";
        return;
      } catch (error) {
        if (!["NotAllowedError", "SecurityError", "AbortError"].includes(error.name)) throw error;
      }
    }
    const range = document.createRange();
    range.selectNodeContents(code);
    const selection = window.getSelection();
    if (!selection) {
      status.textContent = "Select the command and copy it.";
      return;
    }
    selection.removeAllRanges();
    selection.addRange(range);
    status.textContent = "Command selected. Use Copy or ⌘C.";
  });
}

drawWave(document.querySelector(".sound"));
setUpExample();
setUpStyles();
setUpSpelling();
document.querySelectorAll("[data-command]").forEach(setUpCopy);
