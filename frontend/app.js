const cfg = window.TICTACTEST_CONFIG;

document.getElementById("console").src = cfg.consoleUrl;

// Die Umgebung kommt aus config.js (gehoert der Infrastruktur), nicht aus dem Artefakt.
document.getElementById("environment").textContent = cfg.environment || "unbekannt";
if (cfg.banner) {
  const banner = document.getElementById("env-banner");
  banner.textContent = cfg.banner;
  banner.hidden = false;
}

function show(id, url) {
  fetch(url, { cache: "no-store" })
    .then(r => { if (!r.ok) throw new Error(r.status); return r.text(); })
    .then(t => { document.getElementById(id).textContent = t.trim(); })
    .catch(() => { document.getElementById(id).textContent = "nicht erreichbar"; });
}

show("backend-version", cfg.versionUrl);
show("frontend-version", "frontend-version.txt");
