# Releasing @rbxts/dollcode

Use one signed tag for npm, Wally and both pesde targets. Stage npm first. After the public npm install passes, publish [Wally and pesde](../README.md#publishing) from the same tag and verify each target before creating the GitHub Release.

Run the commands from the repository root. Use Node.js 26, npm 11.15.0 or newer, the pnpm version in `package.json`, Rokit and the GitHub CLI. Use a maintainer's interactive npm session with 2FA. Keep npm credentials out of GitHub Actions.

## Prepare the release

1. Review the changes, date the changelog entry and update its comparison link. Merge the workflow and package changes to `main`. Check that CI passes and that the public repository's `release` environment allows only `v*` tags.
2. Use a clean checkout of the reviewed commit. Check the npm account, registry, organization membership and package history.

   ```sh
   npm whoami
   npm config get registry
   npm org ls rbxts yuna0x0
   npm view @rbxts/dollcode versions dist-tags --json
   npm stage list @rbxts/dollcode
   ```

   Expect `yuna0x0`, `https://registry.npmjs.org/` and membership in [the roblox-ts organization](https://roblox-ts.com/join-org/). Confirm that the new version is absent from the registry and the staging queue. Stop on a conflict or an unexpected access error.

3. Check the archive locally and review changes to the runtime and declarations since the previous tag.

   ```sh
   node tests/roblox-ts/check.mjs
   git diff "$(git describe --tags --abbrev=0 --match 'v*')" -- src/init.luau index.d.ts
   ```

4. Create and push a signed tag matching `package.json` on the reviewed commit. Verify the remote tag points to that commit. Keep existing tags intact. The workflow is manual, so pushing the tag alone stages nothing.

## Stage through GitHub Actions

[npm trust](https://docs.npmjs.com/cli/v11/commands/npm-trust/) is specific to the package. Register the new publisher when the next release is ready. A new configuration must complete its first successful publish within [npm's two-day validation window](https://docs.npmjs.com/trusted-publishers/).

1. Keep **Require two-factor authentication and disallow tokens** enabled on npm. Check `npm trust list @rbxts/dollcode`. If the correct publisher is already active, reuse it. Remove an expired entry by its verified ID before replacing it.
2. If needed, register **stage-only** access. Check the repository, workflow filename, environment and allowed actions. Leave direct publishing and dist-tag management disabled.

   ```sh
   npm trust github @rbxts/dollcode --repo yuna0x0/dollcode-luau \
     --file npm-publish.yml --env release --allow-stage-publish
   npm trust list @rbxts/dollcode
   ```

3. Run [Stage npm release](https://github.com/yuna0x0/dollcode-luau/actions/workflows/npm-publish.yml) from the verified tag. Only the staging job gets OIDC access. It checks the stable version tag, package name, public access, entry points and file list, then submits the checked tarball with provenance.

   ```sh
   version=$(node -p 'require("./package.json").version')
   gh workflow run npm-publish.yml --ref "v$version"
   ```

4. Verify the run's commit and record the archive integrity value from its log. After publication, confirm npm shows the trusted publisher as validated and the provenance links to the reviewed GitHub commit and workflow.

## Review and approval

1. Find the stage with `npm stage list @rbxts/dollcode`. Set `STAGE_ID` to the ID from the local command or GitHub run. Confirm the expected publisher, version, `latest` tag and validation status. Stop if you cannot identify the stage unambiguously.

   ```sh
   npm stage view "$STAGE_ID"
   review=$(mktemp -d)
   (cd "$review" && npm stage download "$STAGE_ID")
   npm pack "$review"/*.tgz --dry-run --json --ignore-scripts
   ```

2. Match the SHA-512 integrity to the recorded value. Inspect the manifest, README, license, `index.d.ts` and `src/init.luau` against the tag. Run `node tests/roblox-ts/check.mjs "$review"/*.tgz`. If a check fails, withhold approval and investigate.
3. Once validation passes, a maintainer approves only that stage in **Staged Packages** on npm or with `npm stage approve "$STAGE_ID"` and 2FA. Approval makes the version public. If the result is unclear, check the registry and pending stages before retrying.
4. Wait for registry availability. Verify `latest` and the integrity value on [npm](https://www.npmjs.com/package/@rbxts/dollcode). Fetch the public archive and test it in a fresh consumer.

   ```sh
   version=$(node -p 'require("./package.json").version')
   npm view @rbxts/dollcode@latest version dist.integrity dist.attestations --json
   live=$(mktemp -d)
   npm pack "@rbxts/dollcode@$version" --pack-destination "$live" --ignore-scripts
   node tests/roblox-ts/check.mjs "$live"/*.tgz
   ```

## Package history

The first release under `@rbxts/dollcode`, 0.1.2, was staged with the npm CLI and approved manually. The old package `@yuna0x0/dollcode-luau` is deprecated and remains available for existing lockfiles. Keep its trusted publisher disabled. See the [migration instructions](../README.md#npm-roblox-ts).
