# dollcode

A Luau implementation of [dollcode](https://noe.sh/dollcode), a notation that writes numbers and text with the three glyphs `▖`, `▘` and `▌`.

It is a single file with no dependencies and uses only the Luau standard library. The same module runs in Roblox and in standalone runtimes such as Lune and the Luau CLI.

```lua
local dollcode = require("./dollcode") -- the path depends on how the module is installed

dollcode.encodeNumber(12345) --> "▖▘▖▘▖▌▌▖▌"
dollcode.decodeNumber("▖▘▖▘▖▌▌▖▌") --> 12345

local code = dollcode.encode("Hi") -- ▘▖▘▌ and ▌▘▖▌, each followed by a zero-width joiner
local text, invalid = dollcode.decode(code) --> "Hi", 0
```

## How dollcode works

### Numbers

A dollcode numeral is a number in base 3 with the digits 1, 2 and 3 instead of 0, 1 and 2 (bijective base 3). The most significant digit comes first.

| Digit | Glyph | Code point |
| ----- | ----- | ---------- |
| 1     | `▖`   | U+2596     |
| 2     | `▘`   | U+2598     |
| 3     | `▌`   | U+258C     |

Counting from 1 to 12 gives `▖ ▘ ▌ ▖▖ ▖▘ ▖▌ ▘▖ ▘▘ ▘▌ ▌▖ ▌▘ ▌▌`. Each digit is weighted by a power of 3, so `▘▖▘▌` is 2×27 + 1×9 + 2×3 + 3 = 72. Because there is no zero digit, every whole number has exactly one numeral, and zero is the empty numeral.

### Text

Text is written one Unicode code point at a time. Each code point becomes one numeral, and every numeral is followed by a separator: a zero-width joiner (U+200D) by default. `H` is code point 72, so it is written as `▘▖▘▌` and a zero-width joiner.

## Installation

### Wally (Roblox)

Add the package to `wally.toml` and run `wally install`:

```toml
[dependencies]
dollcode = "yuna0x0/dollcode@0.1.0"
```

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local dollcode = require(ReplicatedStorage.Packages.dollcode)
```

### pesde (Roblox, Luau, Lune)

```sh
pesde add yuna0x0/dollcode
pesde install
```

The package is published for the `roblox` and `luau` targets. A project with the `lune` target uses the `luau` one, and a project with the `roblox_server` target uses the `roblox` one.

```lua
-- luau and lune targets
local dollcode = require("./luau_packages/dollcode")
```

In a Roblox project the module is in `roblox_packages`, at the place your sync tool puts that folder.

### npm (roblox-ts)

```sh
pnpm add @yuna0x0/dollcode-luau
```

The package ships type declarations for roblox-ts. roblox-ts reads packages from the `@rbxts` scope by default, so another scope has to be added in two places:

- in `tsconfig.json`, add `"node_modules/@yuna0x0"` to `compilerOptions.typeRoots`;
- in the Rojo project file, add `"@yuna0x0": { "$path": "node_modules/@yuna0x0" }` next to the `@rbxts` entry under `node_modules`.

```ts
import dollcode from "@yuna0x0/dollcode-luau";

const [text, invalid] = dollcode.decode(dollcode.encode("Hi"));
```

### Without a package manager

- Copy `src/init.luau` into your project under the name `dollcode.luau` and require it by path.
- Or add this repository as a Git submodule and point a Rojo `$path` at its `src` folder.
- Or run `rojo build --output dollcode.rbxm` in a clone of this repository and insert the resulting model file in Roblox Studio. It holds one ModuleScript named `dollcode`.

## API

### `dollcode.encodeNumber(value: number, alphabet: Alphabet?): string`

Writes a whole number as dollcode. Zero gives an empty string.

Raises an error when `value` is not a whole number from 0 to 2^53 - 1 (9007199254740991), the range a Luau number holds exactly. A 64-bit identifier above that limit cannot be passed as a number.

### `dollcode.decodeNumber(code: string, alphabet: Alphabet?): number?`

Reads a dollcode numeral back into a number. An empty string gives zero.

Returns `nil` when `code` holds anything other than digit glyphs (a separator or whitespace included), or when the number is larger than 2^53 - 1.

### `dollcode.encode(text: string, alphabet: Alphabet?): string`

Writes text as dollcode: one numeral per Unicode code point, each followed by the separator. An empty string gives an empty string.

`text` is read as UTF-8. A byte that is not part of well-formed UTF-8 is written as U+FFFD, the replacement character, so the function accepts any string. Check the input with `utf8.len` beforehand to reject such input instead.

### `dollcode.decode(code: string, alphabet: Alphabet?): (string, number)`

Reads dollcode text back into a string. Returns the text and the number of groups that could not be read.

The code is read as a series of groups, each ended by the separator. The separator after the last group may be missing. A group that cannot be read becomes U+FFFD and is counted in the second return value. That covers a group holding bytes that are not glyphs, and a group whose number is not a Unicode scalar value (above U+10FFFF, or a surrogate). The returned text is always well-formed UTF-8.

```lua
local plain = { digits = { "1", "2", "3" }, separator = "|" }

dollcode.decode("2123|3213|", plain) --> "Hi", 0
dollcode.decode("2123|oops|3213|", plain) --> "H�i", 1
```

`decode` returns two values. Wrap the call in parentheses to keep only the text, for example in `table.insert(list, (dollcode.decode(code)))`.

### `dollcode.alphabet`

The alphabet used when none is given: `▖`, `▘` and `▌` for the digits 1, 2 and 3, and a zero-width joiner as the separator. The table is frozen.

### `dollcode.validateAlphabet(alphabet: Alphabet): (boolean, string?)`

Checks whether a table can be used as an alphabet. Returns `true`, or `false` and a description of the problem.

```lua
dollcode.validateAlphabet({ digits = { "a", "ab", "c" } })
--> false, "alphabet.digits[1] is the beginning of alphabet.digits[2]"
```

The other functions raise an error with the same description when they are given an alphabet that is not usable.

## Custom alphabets

Every function takes an optional alphabet:

```lua
type Alphabet = {
	digits: { string }, -- the glyphs for the digits 1, 2 and 3, in that order
	separator: string?, -- ends each code point in encoded text, U+200D by default
}
```

```lua
local plain = { digits = { "1", "2", "3" }, separator = "|" }

dollcode.encodeNumber(12345, plain) --> "121213313"
dollcode.encode("Hi", plain) --> "2123|3213|"
```

The glyphs may be any non-empty strings, of any byte length, and the three digits may have different lengths. The one condition is that none of the four glyphs is the beginning of another, which also rules out two equal glyphs. With that condition a code can be read from left to right in exactly one way.

## Compatibility

- Numbers are written the same way as by the generator at [noe.sh/dollcode](https://noe.sh/dollcode). The test suite checks the counting sequence shown on that page.
- Text uses the format of [dollcode-ts](https://github.com/Eriskii/dollcode-ts): one numeral per code point, each followed by a zero-width joiner. The test suite checks the `Hello` and `A` examples from that project.
- U+0000 is handled differently. Its numeral is empty, so this library writes it as a separator with no digits before it and reads an empty group back as U+0000. dollcode-ts 1.0.0 writes U+0000 as `▖`, which is also the group for U+0001, and skips empty groups when decoding. Text that does not contain U+0000 is not affected.

## Development

The tools are pinned in `rokit.toml`. Install them with [Rokit](https://github.com/rojo-rbx/rokit):

```sh
rokit install
```

```sh
stylua --check src tests
selene src tests
luau-lsp analyze --platform standard --ignore "tests/roblox.server.luau" src tests
lune run tests/run
luau tests/run.luau
```

The test cases are in `tests/spec.luau` and do not depend on a runtime. `tests/run.luau` runs them in Lune or the Luau CLI. To run them in Roblox, build the test place, open it in Roblox Studio and press Run. The result is printed to the Output window.

```sh
rojo build test.project.json --output test.rbxl
```

## Publishing

The version number is repeated in `wally.toml`, `pesde.toml` and `package.json`. Change all three before publishing.

### Wally

```sh
wally publish
```

### npm

Releases go through the `Publish Package to npmjs` workflow (`.github/workflows/npm-publish.yml`) and npm trusted publishing, so no npm token is stored in the repository. The workflow runs the checks from `ci.yml`, then stages the version on npm from the `release` environment, which only accepts `v*` tags. A staged version is not available on the registry until a maintainer approves it with two-factor authentication.

1. Create and push a tag for the version, for example `v0.1.0`.
2. Run the workflow from that tag, on the Actions page or with `gh workflow run npm-publish.yml --ref v0.1.0`.
3. Approve the staged version, on npmjs.com under Staged Packages or with `pnpm stage approve`.

The workflow is registered on npm as a trusted publisher of the package that is allowed to stage only:

```sh
npm trust github @yuna0x0/dollcode-luau --repo yuna0x0/dollcode-luau --file npm-publish.yml --env release --allow-stage-publish
```

Publishing with provenance requires the repository to be public.

### pesde

```sh
pesde publish
```

pesde publishes one target at a time, and `pesde.toml` holds the `luau` target. To publish the `roblox` target under the same version, replace the `[target]` section with the commented one below it, then run:

```sh
pesde install
pesde publish
```

Restore the `luau` target afterwards.

## License

[MIT](LICENSE)
