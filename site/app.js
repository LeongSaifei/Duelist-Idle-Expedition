(() => {
  const REPO = "LeongSaifei/Duelist-Idle-Expedition";
  const GITHUB_API_LATEST = `https://api.github.com/repos/${REPO}/releases/latest`;
  const RELEASES_PAGE = `https://github.com/${REPO}/releases`;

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
    const relLink = document.getElementById("releases-link");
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
    if (manifest.release_url) {
      relLink.href = manifest.release_url;
    }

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
      notesEl.innerHTML = `<p class="muted">请前往 <a href="${manifest.release_url || RELEASES_PAGE}" target="_blank" rel="noopener noreferrer">GitHub 发布页</a> 查看本次更新详情。</p>`;
    }
  }

  function convertGitHubRelease(data) {
    if (!data || !data.tag_name) return null;
    const assets = Array.isArray(data.assets) ? data.assets : [];
    const winAsset = assets.find((a) => /windows.*\.zip$/i.test(a.name || ""));
    const macAsset = assets.find((a) => /macos.*\.zip$/i.test(a.name || ""));
    const platforms = {};
    if (winAsset) {
      platforms.windows = {
        filename: winAsset.name,
        url: winAsset.browser_download_url,
        size_bytes: winAsset.size || 0,
        sha256: "",
      };
    }
    if (macAsset) {
      platforms.macos = {
        filename: macAsset.name,
        url: macAsset.browser_download_url,
        size_bytes: macAsset.size || 0,
        sha256: "",
      };
    }
    return {
      version: String(data.tag_name).replace(/^v/i, ""),
      tag: data.tag_name,
      published_at: data.published_at || "",
      notes: data.body || "",
      release_url: data.html_url || RELEASES_PAGE,
      platforms,
    };
  }

  async function loadLatest() {
    try {
      const res = await fetch("./latest.json", { cache: "no-store" });
      if (res.ok) {
        const manifest = await res.json();
        if (manifest && manifest.tag) {
          renderManifest(manifest);
          return;
        }
      }
    } catch (_err) {
      // Fallback to GitHub Releases API below.
    }

    try {
      const res = await fetch(GITHUB_API_LATEST, {
        headers: { Accept: "application/vnd.github+json" },
      });
      if (res.ok) {
        const data = await res.json();
        renderManifest(convertGitHubRelease(data));
        return;
      }
    } catch (_err) {
      // Fall through to empty state.
    }

    renderManifest(null);
  }

  document.addEventListener("DOMContentLoaded", () => {
    highlightPlatform(detectPlatform());
    loadLatest();
  });
})();
