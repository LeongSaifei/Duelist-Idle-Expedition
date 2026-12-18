(() => {
  const SERVER_MANIFEST_URL = "https://62.234.96.76/download/latest.json";

  function detectPlatform() {
    const ua = (navigator.userAgent || "").toLowerCase();
    const plat = ((navigator.userAgentData && navigator.userAgentData.platform) || navigator.platform || "").toLowerCase();
    if (plat.includes("mac") || ua.includes("macintosh") || ua.includes("mac os")) {
      return "macos";
    }
    if (plat.includes("win") || ua.includes("windows")) {
      return "windows";
    }
    return "other";
  }

  function formatBytes(bytes) {
    if (!Number.isFinite(bytes) || bytes <= 0) return "";
    const mb = bytes / (1024 * 1024);
    return `${mb.toFixed(1)} MB`;
  }

  function formatDate(iso) {
    if (!iso) return "";
    const d = new Date(iso);
    if (Number.isNaN(d.getTime())) return "";
    const y = d.getFullYear();
    const m = String(d.getMonth() + 1).padStart(2, "0");
    const day = String(d.getDate()).padStart(2, "0");
    return `发布于 ${y}-${m}-${day}`;
  }

  function highlightPlatform(os) {
    const osLabel = document.getElementById("detected-os");
    if (os === "windows") {
      osLabel.textContent = "已识别当前系统：Windows";
    } else if (os === "macos") {
      osLabel.textContent = "已识别当前系统：macOS";
    } else {
      osLabel.textContent = "请选择适合你电脑的系统版本";
    }

    const card = document.getElementById(`card-${os}`);
    if (card) {
      card.classList.add("recommended");
      const pill = card.querySelector(".rec-pill");
      if (pill) pill.classList.remove("hidden");
      const grid = document.getElementById("platform-grid");
      if (grid && grid.firstElementChild !== card) {
        grid.insertBefore(card, grid.firstElementChild);
      }
    }
  }

  function bindCopyButton(btn, sha) {
    if (!btn || !sha) return;
    btn.classList.remove("hidden");
    btn.addEventListener("click", async () => {
      try {
        await navigator.clipboard.writeText(sha);
        const old = btn.textContent;
        btn.textContent = "已复制 SHA-256";
        setTimeout(() => {
          btn.textContent = old;
        }, 1800);
      } catch (_err) {
        window.prompt("复制 SHA-256 校验值：", sha);
      }
    });
  }

  function renderManifest(manifest) {
    const badge = document.getElementById("version-badge");
    const dateEl = document.getElementById("release-date");
    const notesEl = document.getElementById("release-notes");
    const emptyBanner = document.getElementById("empty-notice");

    if (!manifest || !manifest.tag) {
      badge.textContent = "尚未发布正式版";
      emptyBanner.classList.remove("hidden");
      return;
    }

    emptyBanner.classList.add("hidden");
    badge.textContent = `最新版本 ${manifest.tag}`;
    dateEl.textContent = formatDate(manifest.published_at);

    const platforms = manifest.platforms || {};
    for (const key of ["windows", "macos"]) {
      const info = platforms[key];
      const btn = document.getElementById(`btn-${key}`);
      const meta = document.getElementById(`meta-${key}`);
      const shaBtn = document.getElementById(`sha-${key}`);
      if (info && info.url) {
        btn.href = info.url;
        btn.classList.remove("disabled");
        const sizeText = formatBytes(info.size_bytes);
        meta.textContent = sizeText ? `${info.filename} · ${sizeText}` : info.filename;
        if (info.sha256) {
          bindCopyButton(shaBtn, info.sha256);
        }
      } else {
        meta.textContent = "该平台安装包暂未随此版本发布";
      }
    }

    if (manifest.notes && manifest.notes.trim()) {
      notesEl.textContent = manifest.notes.trim();
    } else {
      notesEl.innerHTML = `<p class="muted">当前版本 ${manifest.tag} 已就绪，欢迎下载体验。</p>`;
    }
  }

  async function loadLatest() {
    const candidates = ["./latest.json", SERVER_MANIFEST_URL];
    for (const url of candidates) {
      try {
        const res = await fetch(url, { cache: "no-store" });
        if (res.ok) {
          const manifest = await res.json();
          if (manifest && manifest.tag) {
            renderManifest(manifest);
            return;
          }
        }
      } catch (_err) {
        // Try next candidate.
      }
    }

    renderManifest(null);
  }

  document.addEventListener("DOMContentLoaded", () => {
    highlightPlatform(detectPlatform());
    loadLatest();
  });
})();
