// The Android file name changes with every release; the feed is the one place
// that knows the current one, so read it instead of hard-coding a version.
(async () => {
  const labels = document.querySelectorAll("#version-label, #version-label-2");
  const buttons = document.querySelectorAll("#download-top, #download-card");

  try {
    const response = await fetch("update.json", { cache: "no-store" });
    if (response.ok) {
      const update = await response.json();
      if (update.apkUrl) {
        buttons.forEach((button) => {
          button.href = update.apkUrl;
          button.setAttribute("download", "sabiqoo.apk");
        });
      }
      if (update.versionName) {
        labels.forEach((label) => {
          label.textContent = `الإصدار ${update.versionName}`;
        });
      }
    }
  } catch (_) {
    // The hard-coded link is a working fallback; the page stays usable offline.
  }

  const year = document.getElementById("year");
  if (year) year.textContent = new Date().getFullYear();
})();
