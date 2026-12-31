#!/usr/bin/env node
// Unified test runner for Clowder: Alley Siege (Python + Node + Headless Godot suites + Parse/Boot check)
const { spawnSync } = require("child_process");
const path = require("path");

const repoRoot = path.resolve(__dirname, "..");
const godotOnly = process.argv.includes("--godot-only");
const godotBin = process.env.GODOT_BIN || "godot";
const pythonBin = process.env.PYTHON_BIN || (process.platform === "win32" ? "python" : "python3");

const steps = [];

if (!godotOnly) {
  steps.push(
    { name: "Balance & Atlas Harness (19 gates + Bub + Modifiers)", cmd: pythonBin, args: ["tools/balance_runner.py"] },
    { name: "Sunny Scripted Match Acceptance", cmd: pythonBin, args: ["tools/sunny_scripted_match.py"] },
    { name: "Grand Expansion Suite (Testing Lab & Alley Crawl)", cmd: "node", args: ["tools/run_expansion_tests.js"] }
  );
}

steps.push(
  { name: "Save Manager & Metaprogression (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_save_manager.gd"] },
  { name: "Phase 1: Daily Rewards, Backup & Cosmetics (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_daily_rewards.gd"] },
  { name: "Phase 2: Sprint, 3-Star, Economy & Boutique (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_phase2_retention.gd"] },
  { name: "Phase 3: Synergies, Duo Feats & Boss Phases (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_phase3_combat.gd"] },
  { name: "Phase 4: New Maps, Enemies, Honey & Seasonal Sets (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_phase4_content.gd"] },
  { name: "Engagement: Achievements, Weekly Challenge & Tutorial (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_engagement.gd"] },
  { name: "Asset Loading & Sprite Sheet Check (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_assets.gd"] },
  { name: "Round 3: Audio, Accessibility, Keybinds & Save Transfer (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_round3_settings_save.gd"] },
  { name: "Performance Gate: Spatial Grid, Pooling & VFX Merge (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_perf_gate.gd"] },
  { name: "Endless Mode: Scaling, Rewards & Per-Map Leaderboard (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_endless.gd"] },
  { name: "Round 4: Story Campaign, Dialogue & Migration (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_story_campaign.gd"] },
  { name: "Round 4: New Cats (Cinder, Vesper) & Hero (Captain Clover) (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_round4_roster.gd"] },
  { name: "Round 4: Deterministic Replays, Seek & Storage (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_replays.gd"] },
  { name: "Round 4: Lifetime Stats Tracking, Migration & Charts (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_stats.gd"] },
  { name: "Round 4: 3-Locale Parity (EN / UK / RU) (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_locale_parity.gd"] },
  { name: "Round 4: Touch Input Gestures & Hit Targets (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_touch_input.gd"] },
  { name: "Round 5: Gamepad Input, Prompts, Rebinding & Modal Focus (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_gamepad.gd"] },
  { name: "Round 5: Local Co-op Determinism, Replay Hash & Leaderboard (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_coop.gd"] },
  { name: "Round 5: Seasonal Events, Reward Track & Anti-Clock-Cheat (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_seasonal_events.gd"] },
  { name: "Round 5: Boss Rush Mode, Sim-Tick Splits & Reward Caps (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_boss_rush.gd"] },
  { name: "Round 5: Daily Quests Seeding, Reroll, Progress & Migration (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_daily_quests.gd"] },
  { name: "Round 5: Custom Map Sharing, Share Codes & Validation (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_custom_map_sharing.gd"] },
  { name: "Round 6: Expeditions Deckbuilder, Relics, Save/Resume & Balance (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_expedition.gd"] },
  { name: "Round 6: Cat Yard Hub Offline Cap, Anti-Clock-Cheat & Stat-Neutral (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_cat_yard.gd"] },
  { name: "Round 6: Commander Mode Action-TD Replay Hash & DPS Gate (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_commander.gd"] },
  { name: "Round 6: Daily Seeded Run, 1/Day Rule, Streak & Wordle Share (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_daily_seeded_run.gd"] },
  { name: "Round 6: Steam Deck 16:10 Layout, Photo Mode, Undo, Queue & Auto-Upgrade (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_qol_deck.gd"] },
  { name: "Round 6: Art Wiring, Relic Icons & Expedition/Cat Yard UI Smoke (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_round6_art_ui.gd"] },
  { name: "Expedition Polish: Card Text, Route Map, Building Art & Cost Badges (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_expedition_polish.gd"] },
  { name: "Expedition Building Auras: Scratching Post, Watchtower, Stacking, Replay (GDScript)", cmd: godotBin, args: ["--headless", "--path", ".", "--script", "tools/test_expedition_auras.gd"] },
  { name: "Expedition & Cat Yard Scripted Playtest (headless logic)", cmd: "node", args: ["tools/run_playtest.js", "--headless"] },
  { name: "Godot Headless Parse & Boot Check", cmd: godotBin, args: ["--headless", "--path", ".", "--quit"] }
);

let passed = 0;
let failed = 0;

console.log("==================================================");
console.log("   CLOWDER: ALLEY SIEGE — UNIFIED TEST SUITE      ");
console.log("==================================================");

for (const step of steps) {
  process.stdout.write("\n[RUN ] " + step.name + "...\n");
  const res = spawnSync(step.cmd, step.args, {
    cwd: repoRoot,
    encoding: "utf8",
    timeout: 120000,
    stdio: "pipe"
  });
  const out = (res.stdout || "") + (res.stderr || "");
  const hasScriptError = /SCRIPT ERROR:|Parse Error:|Compile Error:|Assertion failed/i.test(res.stderr || "");
  if (res.status === 0 && !hasScriptError) {
    console.log("[PASS] " + step.name);
    passed += 1;
  } else {
    console.error("[FAIL] " + step.name + " (exit " + res.status + ")");
    console.error(out.slice(-1200));
    failed += 1;
  }
}

console.log("\n==================================================");
console.log(`   SUMMARY: ${passed}/${steps.length} SUITES PASSED, ${failed} FAILED`);
console.log("==================================================");

process.exit(failed === 0 ? 0 : 1);
