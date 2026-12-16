// Bundles LoungeKit's JSON data into one pack the app can download, so rule and lounge
// updates ship without an App Store release.
import { readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const res = join(here, "..", "..", "LoungeKit", "Sources", "LoungeKit", "Resources");
const read = (n) => JSON.parse(readFileSync(join(res, `${n}.json`), "utf8"));
const pack = {
  dataVersion: read("manifest").dataVersion,
  airports: read("airports"),
  lounges: read("lounges"),
  rules: read("rules"),
  programs: read("programs"),
  carriers: read("carriers"),
};
writeFileSync(join(here, "..", "src", "datapack.json"), JSON.stringify(pack));
console.log(`datapack ${pack.dataVersion}: ${pack.lounges.length} lounges`);
