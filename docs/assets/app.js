// One step at a time, with progress, copy buttons and keyboard navigation.
(function () {
  const steps = [...document.querySelectorAll(".step")];
  const links = [...document.querySelectorAll(".steps a")];
  const bar = document.querySelector(".progress span");
  const prev = document.querySelector(".prev");
  const next = document.querySelector(".next");
  const left = document.querySelector(".left");
  const nav = document.querySelector(".steps");
  const menu = document.querySelector(".menu");
  const minutes = steps.map((s) => Number(s.dataset.minutes || 0));
  let seen = new Set();
  try { seen = new Set(JSON.parse(localStorage.getItem("kigali-seen") || "[]")); } catch (e) {}

  function current() {
    const m = location.hash.match(/^#step-(\d+)$/);
    const n = m ? Number(m[1]) : 1;
    return Math.min(Math.max(n, 1), steps.length);
  }

  function show(n) {
    steps.forEach((s, i) => (s.hidden = i !== n - 1));
    for (let i = 1; i < n; i++) seen.add(i);
    try { localStorage.setItem("kigali-seen", JSON.stringify([...seen])); } catch (e) {}
    links.forEach((a, i) => {
      a.classList.toggle("active", i === n - 1);
      a.classList.toggle("done", seen.has(i + 1) && i !== n - 1);
      if (i === n - 1) a.setAttribute("aria-current", "step"); else a.removeAttribute("aria-current");
    });
    bar.style.width = ((n - 1) / (steps.length - 1)) * 100 + "%";
    const remaining = minutes.slice(n - 1).reduce((a, b) => a + b, 0);
    left.textContent = n === steps.length ? "You made it" : `about ${remaining} min left`;
    prev.disabled = n === 1;
    next.textContent = n === steps.length ? "Done ✓" : "Next →";
    next.disabled = n === steps.length;
    document.title = `${steps[n - 1].querySelector("h2").textContent} · ${document.querySelector(".brand span:last-child").textContent}`;
    nav.classList.remove("open");
    menu.setAttribute("aria-expanded", "false");
    window.scrollTo({ top: 0 });
  }

  function go(n) { location.hash = `#step-${n}`; }
  prev.addEventListener("click", () => go(current() - 1));
  next.addEventListener("click", () => go(current() + 1));
  menu.addEventListener("click", () => {
    const open = nav.classList.toggle("open");
    menu.setAttribute("aria-expanded", String(open));
  });
  window.addEventListener("hashchange", () => show(current()));
  document.addEventListener("keydown", (e) => {
    if (e.target.closest("input, textarea") || e.metaKey || e.ctrlKey || e.altKey) return;
    if (e.key === "ArrowRight" && current() < steps.length) go(current() + 1);
    if (e.key === "ArrowLeft" && current() > 1) go(current() - 1);
  });

  document.querySelectorAll("pre > code").forEach((code) => {
    if (window.hljs && !code.classList.contains("language-text")) window.hljs.highlightElement(code);
    const btn = document.createElement("button");
    btn.className = "copy";
    btn.type = "button";
    btn.textContent = "Copy";
    btn.addEventListener("click", async () => {
      try {
        await navigator.clipboard.writeText(code.innerText.replace(/\n$/, ""));
        btn.textContent = "Copied";
        btn.classList.add("ok");
      } catch (e) {
        btn.textContent = "Select & copy";
      }
      setTimeout(() => { btn.textContent = "Copy"; btn.classList.remove("ok"); }, 1600);
    });
    code.parentElement.appendChild(btn);
  });

  show(current());
})();
