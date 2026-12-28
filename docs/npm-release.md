# Releasing @rbxts/dollcode

The npm move uses a new package name and a new Git tag, `v0.1.2`. The repository stays at `yuna0x0/dollcode-luau`. Wally and both pesde targets stay at `yuna0x0/dollcode` 0.1.1. Skip their publish steps for this release.

Run the commands from the repository root. Use Node.js 26, npm 11.15.0 or newer, the pnpm version in `package.json`, Rokit and the GitHub CLI. Use a maintainer's interactive npm session with 2FA. Keep npm credentials out of GitHub Actions.

## Prepare the release

1. Review the changes, date the changelog entry and update its comparison link. Merge the workflow and package changes to `main`. Check that CI passes and that the public repository's `release` environment allows only `v*` tags.
2. Use a clean checkout of the reviewed commit. Check the npm account, registry, organization membership and package history.

   ```sh
   npm whoami
   npm config get registry
   npm org ls rbxts yuna0x0
   npm view @rbxts/dollcode versions dist-tags --json
   ```

   Expect `yuna0x0`, `https://registry.npmjs.org/` and membership in [the roblox-ts organization](https://roblox-ts.com/join-org/). For the first release, a 404 is consistent with an unused name. It does not reserve it. If a package already exists, confirm ownership and check pending stages before continuing. Stop on a conflict or an unexpected access error.

3. Check the archive locally. For the migration, confirm the runtime and declarations match the previous release.

   ```sh
   node tests/roblox-ts/check.mjs
   git diff v0.1.1 -- src/init.luau index.d.ts
   ```

4. Create and push a signed tag matching `package.json` on the reviewed commit. Verify the remote tag points to that commit. Keep existing tags intact. The workflow is manual, so pushing the tag alone stages nothing.

## Establish trust for the first release

[npm trust](https://docs.npmjs.com/cli/v11/commands/npm-trust/) requires an existing package. The old name's trusted publisher does not carry over. [Staging a new package](https://docs.npmjs.com/staged-publishing/) creates a public `0.0.0-stage` placeholder while keeping the candidate private. Use the reviewed archive to create the package, then replace the local stage with one from GitHub Actions for provenance.

1. From the tag, pack the candidate. For a rehearsal, append `--dry-run` to the staging command and stop there. Running it as written creates the public placeholder. Record the returned stage ID as `BOOTSTRAP_ID`. **Never approve this local stage.**

   ```sh
   work=$(mktemp -d)
   pnpm pack --out "$work/dollcode.tgz" --json
   npm stage publish "$work/dollcode.tgz" --access public --tag bootstrap
   ```

2. Check `npm stage view "$BOOTSTRAP_ID"` for the correct name, version, publisher and `bootstrap` tag. Check `npm access list collaborators @rbxts/dollcode` and the package's team grants on npm. [New organization packages can inherit team write access](https://docs.npmjs.com/about-developers-team/). Resolve unexpected writers or missing permissions with an organization admin before proceeding.
3. Register **stage-only** trust on the new package. In the package settings verify the repository, workflow filename and environment below. Leave direct publishing and dist-tag management disabled. Select **Require two-factor authentication and disallow tokens** for publishing access. Keep the repository public for provenance.

   ```sh
   npm trust github @rbxts/dollcode --repo yuna0x0/dollcode-luau \
     --file npm-publish.yml --env release --allow-stage-publish
   npm trust list @rbxts/dollcode
   ```

4. [Staged versions reserve their version number](https://docs.npmjs.com/cli/v11/commands/npm-stage/). Reject just the local stage with 2FA to free `0.1.2`. Confirm it is gone and the new trust is still present.

   ```sh
   npm stage reject "$BOOTSTRAP_ID"
   npm stage list @rbxts/dollcode
   npm trust list @rbxts/dollcode
   ```

5. Complete the first trusted release within [npm's two-day validation window](https://docs.npmjs.com/trusted-publishers/). If the configuration expires, remove the expired entry and recreate it when ready. If trust setup or staging fails, keep the old package active and resolve the error before retrying.

## Stage and review every release

1. Run [Stage npm release](https://github.com/yuna0x0/dollcode-luau/actions/workflows/npm-publish.yml) from the verified tag. Only the staging job gets OIDC access. It checks the stable version tag, package name, public access, entry points and file list, then submits the checked tarball with provenance.

   ```sh
   version=$(node -p 'require("./package.json").version')
   gh workflow run npm-publish.yml --ref "v$version"
   ```

2. Verify the run's commit and record its archive integrity value. Find the new stage with `npm stage list @rbxts/dollcode`. Set `STAGE_ID` to the ID for the GitHub run. Confirm its publisher, version, `latest` tag and validation status. Stop if you cannot identify the stage unambiguously.

   ```sh
   npm stage view "$STAGE_ID"
   review=$(mktemp -d)
   (cd "$review" && npm stage download "$STAGE_ID")
   npm pack "$review"/*.tgz --dry-run --json --ignore-scripts
   ```

3. Match the SHA-512 integrity to the workflow log. Inspect the manifest, README, license, `index.d.ts` and `src/init.luau` against the tag. Run `node tests/roblox-ts/check.mjs "$review"/*.tgz`. If any check fails, withhold approval. Reject the identified bad stage with `npm stage reject "$STAGE_ID"`. Use a fresh version and tag for any source correction.
4. Once validation passes, approve only that stage with `npm stage approve "$STAGE_ID"` and complete 2FA. Approval makes the version public. If the result is unclear, check the registry and pending stages before retrying.
5. Wait for registry availability. Verify `latest`, the integrity value and provenance linking the release to the reviewed GitHub commit and workflow on [npm](https://www.npmjs.com/package/@rbxts/dollcode). Fetch the public archive and test it in a fresh consumer.

   ```sh
   npm view @rbxts/dollcode@latest version dist.integrity dist.attestations --json
   live=$(mktemp -d)
   npm pack "@rbxts/dollcode@$version" --pack-destination "$live" --ignore-scripts
   node tests/roblox-ts/check.mjs "$live"/*.tgz
   ```

## Retire the old name after verifying the first release

After the public checks pass, link the [migration instructions](https://github.com/yuna0x0/dollcode-luau#npm-roblox-ts) in the GitHub release notes. State that only npm users need to change their dependency and imports. Confirm the new trusted publisher is validated and review any pending stages under the old name.

```sh
npm trust list @rbxts/dollcode
npm stage list @yuna0x0/dollcode-luau
npm trust list @yuna0x0/dollcode-luau
```

Revoke the old workflow's trust by its verified `OLD_TRUST_ID` so earlier tags cannot stage another legacy release. Keep the old name and all tarballs available. [Deprecation](https://docs.npmjs.com/deprecating-and-undeprecating-packages-or-package-versions/) adds a package-page notice and install warning. Dependencies and lockfiles still resolve the name they specify.

```sh
npm trust revoke @yuna0x0/dollcode-luau --id="$OLD_TRUST_ID"
message="Moved to @rbxts/dollcode. Update your dependency and imports. https://github.com/yuna0x0/dollcode-luau#npm-roblox-ts"
npm deprecate --dry-run @yuna0x0/dollcode-luau "$message"
```

Confirm the preview covers only the legacy package, including its `0.0.0-stage` placeholder. Then apply the notice.

```sh
npm deprecate @yuna0x0/dollcode-luau "$message"
npm view '@yuna0x0/dollcode-luau@>=0.1.0' version deprecated --json
```

Check the notice on both `0.1.0` and `0.1.1` and confirm the new package has no warning. Do not unpublish, transfer the old name or ship a forwarding dependency. If the new package proves unusable, clear the warning with `npm deprecate @yuna0x0/dollcode-luau ""`, point users back to [the previous release](https://github.com/yuna0x0/dollcode-luau/tree/v0.1.1) and stage a corrected patch under the new name. Restore the warning after verification.
