// Writes the Zitadel login into Seerr's settings.json, before each start.
// On the first start the file only holds these keys: Seerr adds its defaults.
// Jellyfin login stays enabled: the first admin signs in with it, then links
// their Zitadel account (Profile > Settings > Linked Accounts).
const fs = require("fs");

const file = "/app/config/settings.json";
const cfg = fs.existsSync(file)
  ? JSON.parse(fs.readFileSync(file, "utf8"))
  : {};

cfg.main = {
  // 4 = not set up yet. Without it, Seerr takes the file for an Overseerr
  // install to migrate, and exits.
  mediaServerType: 4,
  ...cfg.main,
  applicationUrl: "https://seerr.bealv.io",
  oidcLogin: true,
};
// Behind the gateway and oauth2-proxy: needed for https redirect URLs
cfg.network = { ...cfg.network, trustProxy: true };
cfg.oidc = {
  providers: [
    {
      slug: "zitadel",
      name: "Zitadel",
      issuerUrl: "https://zitadel.bealv.io",
      clientId: process.env.OIDC_CLIENT_ID,
      clientSecret: process.env.OIDC_CLIENT_SECRET,
      newUserLogin: true,
    },
  ],
};

fs.writeFileSync(`${file}.tmp`, JSON.stringify(cfg, null, 1), { mode: 0o600 });
fs.renameSync(`${file}.tmp`, file);
console.log("Zitadel login configured");
