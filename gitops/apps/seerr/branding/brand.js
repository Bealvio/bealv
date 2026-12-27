// Bealv branding for Seerr, adapted from RPCU/atlas (homepage palette, see ../glance/glance.yml `theme`).
// Runs before `npm start`, on the container's own copy of the app.
// usage: node brand.js <branding dir> <app dir>
//
// Seerr has no theme setting and its Tailwind colours are compiled in: this writes
// a recoloured copy of the compiled CSS to public/bealv.css and links it from the
// document. (Editing the original files would not reach returning browsers, they
// are cached for a year.) Every step fails on its own: worst case, stock look.
const fs = require("fs");
const path = require("path");
const crypto = require("crypto");

const [src, app] = process.argv.slice(2);
const pub = path.join(app, "public");
const step = (name, fn) => {
  try {
    fn();
  } catch (e) {
    console.error(`bealv branding: ${name}: ${e.message}`);
  }
};

const PALETTE = {
  "#111827": "#1b1424", // gray-900, page background
  "#131928": "#1b1424", // sidebar gradient
  "#1f2937": "#271d36", // gray-800, cards
  "#374151": "#3a2e4c", // gray-700
  "#4b5563": "#54466a", // gray-600
  "#6b7280": "#7d7092", // gray-500
  "#818cf8": "#f65fa9", // indigo-400, homepage pink
  "#6366f1": "#e0388a", // indigo-500
  "#4f46e5": "#c22a73", // indigo-600, buttons (white text)
  "#4338ca": "#a02060", // indigo-700
  "#c084fc": "#47d6e6", // purple-400, homepage cyan
};
const rgb = (hex) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16));

step("images", () => {
  const copy = {
    "favicon.png": ["favicon-16x16.png", "favicon-32x32.png", "favicon.ico"],
    "touch-icon.png": ["apple-touch-icon.png"],
    "icon-192.png": ["android-chrome-192x192.png"],
    "icon-512.png": ["android-chrome-512x512.png"],
    "maskable-192.png": ["android-chrome-192x192_maskable.png"],
    "maskable-512.png": ["android-chrome-512x512_maskable.png"],
  };
  for (const [from, names] of Object.entries(copy)) {
    for (const to of names)
      fs.copyFileSync(path.join(src, from), path.join(pub, to));
  }
  const svg = (file, w, h) => {
    const data = fs.readFileSync(path.join(src, file)).toString("base64");
    return `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}"><image width="${w}" height="${h}" href="data:image/png;base64,${data}"/></svg>`;
  };
  fs.writeFileSync(path.join(pub, "logo_full.svg"), svg("banner.png", 365, 96));
  fs.writeFileSync(
    path.join(pub, "logo_stacked.svg"),
    svg("icon-512.png", 170, 170),
  );
  fs.writeFileSync(path.join(pub, "os_icon.svg"), svg("icon-192.png", 96, 96));
});

step("manifest", () => {
  const file = path.join(pub, "site.webmanifest");
  const m = JSON.parse(fs.readFileSync(file, "utf8"));
  Object.assign(m, {
    name: "Bealv Seerr",
    theme_color: "#1b1424",
    background_color: "#1b1424",
  });
  fs.writeFileSync(file, JSON.stringify(m, null, 2));
});

step("theme", () => {
  const dir = path.join(app, ".next/static/chunks");
  let css = fs
    .readdirSync(dir)
    .filter((f) => f.endsWith(".css"))
    .map((f) => fs.readFileSync(path.join(dir, f), "utf8"))
    .filter((t) => t.includes(".text-overseerr"))
    .join("\n");
  if (!css) throw new Error("main stylesheet not found");
  for (const [from, to] of Object.entries(PALETTE)) {
    css = css
      .replaceAll(new RegExp(from, "gi"), to)
      .replaceAll(
        new RegExp(`(rgba?\\()${rgb(from).join("[ ,]+")}(?=[\\s,/)])`, "g"),
        `$1${rgb(to).join(" ")}`,
      );
  }
  // rgba(r g b, a) left by the replacement above is invalid: back to commas
  css = css.replace(/(rgba?\()(\d+) (\d+) (\d+)\s*,/g, "$1$2,$3,$4,");
  // The copied rules may use urls relative to /_next/static/chunks/
  css = css.replace(/url\((["']?)\.\.\//g, "url($1/_next/static/");
  const hash = crypto
    .createHash("sha256")
    .update(css)
    .digest("hex")
    .slice(0, 12);

  const ssr = path.join(app, ".next/server/chunks/ssr");
  const main = /(\(0,(\w)\.jsx\)\(\w\.Main,\{\}\))/;
  const doc = fs
    .readdirSync(ssr)
    .filter((f) => f.endsWith(".js"))
    .map((f) => path.join(ssr, f))
    .find((f) => main.test(fs.readFileSync(f, "utf8")));
  if (!doc) throw new Error("document template not found");
  const text = fs.readFileSync(doc, "utf8");
  if (text.includes("/bealv.css")) return;
  fs.writeFileSync(path.join(pub, "bealv.css"), css);
  // First in <body>, so after the stock stylesheets
  fs.writeFileSync(
    doc,
    text.replace(
      main,
      (m, call, jsx) =>
        `(0,${jsx}.jsx)("link",{rel:"stylesheet",href:"/bealv.css?v=${hash}"}),${call}`,
    ),
  );
});
