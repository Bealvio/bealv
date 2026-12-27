// Runs in <head>, before jellyfin-web starts.

// Jellyfin 12 opens a new "Modern" layout by default, which the ElegantFin theme does
// not fully support. Start each browser on the previous one, once: whoever then picks
// another in Settings > Display ("Auto" = Modern) keeps it. TVs choose by themselves.
try {
  const ua = navigator.userAgent.toLowerCase();
  if (
    !localStorage.bealvLayout &&
    !/tv|viera|titanos|web0s|netcast|xbox|playstation|jellyfin(mediaplayer|desktop)/.test(
      ua,
    )
  ) {
    localStorage.bealvLayout = 1;
    const mobile = /mobi|ipad|iphone|ipod|silk/.test(ua) ? "mobile" : "desktop";
    const layout = localStorage.layout || mobile;
    // 'desktop' and 'mobile' were the names of the previous layout until 10.11
    if (layout === "desktop" || layout === "mobile")
      localStorage.layout = `${layout}-legacy`;
  }
} catch {
  /* no storage: Jellyfin picks */
}
