import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { cpSync, mkdtempSync, readFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";

// Use the same consumer for the working tree, a downloaded stage and a registry tarball.
const cwd = mkdtempSync(join(tmpdir(), "dollcode-consumer-"));
try {
	const archive = process.argv[2] ? resolve(process.argv[2]) : join(cwd, "dollcode.tgz");
	if (!process.argv[2]) {
		execFileSync("pnpm", ["pack", "--out", archive], { stdio: "inherit" });
	}
	for (const file of ["package.json", "tsconfig.json", "default.project.json", "src"]) {
		cpSync(join(import.meta.dirname, file), join(cwd, file), { recursive: true });
	}
	execFileSync("npm", ["install", "--ignore-scripts", "--no-audit", "--no-fund", archive], {
		cwd, stdio: "inherit",
	});
	execFileSync("node_modules/.bin/rbxtsc", [], { cwd, stdio: "inherit" });

	// Run Rojo from the repository so Rokit picks up the pinned version.
	const project = join(cwd, "default.project.json");
	execFileSync("rojo", ["build", project, "--output", join(cwd, "test.rbxl")], { stdio: "inherit" });
	let instance = JSON.parse(execFileSync("rojo", ["sourcemap", project], { encoding: "utf8" }));
	const path = ["rbxts_include", "node_modules", "@rbxts", "dollcode", "src"];
	for (const name of ["ReplicatedStorage", ...path]) {
		instance = instance.children?.find(child => child.name === name);
		assert.ok(instance, `Missing ${name} in Rojo tree`);
	}
	assert.equal(instance.className, "ModuleScript");
	const output = readFileSync(join(cwd, "out/test.server.luau"), "utf8");
	assert.ok(output.includes(path.map(name => JSON.stringify(name)).join(", ")), "Unexpected import path");
} finally {
	rmSync(cwd, { recursive: true, force: true });
}
