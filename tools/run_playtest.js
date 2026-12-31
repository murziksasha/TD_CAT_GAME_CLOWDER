// Rendered playtest of the Expedition and Cat Yard screens.
//   npm run playtest              rendered run under xvfb (skipped if xvfb-run is missing)
//   npm run playtest -- --headless  logic-only run (also part of npm run test:all)
// Env: PLAYTEST_DIR (default /workspace/playtest), PLAYTEST_SIZE (1280x720 | 1280x800)
const { spawnSync } = require("child_process");
const path = require("path");
const fs = require("fs");

const repoRoot = path.resolve(__dirname, "..");
const godotBin = process.env.GODOT_BIN || "godot";
const headless = process.argv.includes("--headless");

function has(cmd) {
  const r = spawnSync(process.platform === "win32" ? "where" : "which", [cmd], { stdio: "ignore" });
  return r.status === 0;
}

const outDir = process.env.PLAYTEST_DIR || (fs.existsSync("/workspace") ? "/workspace/playtest" : path.join(repoRoot, "playtest-output"));
const env = Object.assign({}, process.env, { PLAYTEST_DIR: outDir });
const scriptArgs = ["--path", ".", "--script", "tools/playtest_expedition.gd"];
let cmd = godotBin;
let args = scriptArgs;
if (headless) {
  args = ["--headless"].concat(scriptArgs);
  env.PLAYTEST_HEADLESS = "1";
} else if (process.platform === "linux" && !process.env.DISPLAY) {
  if (!has("xvfb-run")) {
    console.log("[playtest] xvfb-run not found and no DISPLAY; skipping rendered playtest.");
    process.exit(0);
  }
  cmd = "xvfb-run";
  args = ["-a", godotBin, "--rendering-driver", "opengl3"].concat(scriptArgs);
} else {
  args = ["--rendering-driver", "opengl3"].concat(scriptArgs);
}
const res = spawnSync(cmd, args, { cwd: repoRoot, env, encoding: "utf8", timeout: 15 * 60 * 1000 });
const out = (res.stdout || "") + (res.stderr || "");
process.stdout.write(out);
const scriptErrors = out.split("\n").filter((l) => /SCRIPT ERROR|Parse Error|^ERROR:/.test(l.trim()));
if (scriptErrors.length) {
  console.error(`[playtest] ${scriptErrors.length} engine/script error line(s) in the log`);
}
if (!headless) console.log(`[playtest] screenshots: ${outDir}`);
process.exit(res.status === 0 && scriptErrors.length === 0 ? 0 : 1);
