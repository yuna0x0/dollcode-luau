--!strict

--[=[
	@class dollcode

	dollcode writes whole numbers with three glyphs: ▖ for 1, ▘ for 2 and ▌
	for 3. The digits belong to a base-3 system that has no zero digit
	(bijective base 3), written most significant digit first, so counting goes
	▖ ▘ ▌ ▖▖ ▖▘ ▖▌ ▘▖ and so on. Zero is the empty numeral.

	Text is written one Unicode code point at a time. Each code point becomes
	one numeral, and every numeral is followed by a separator, which is a
	zero-width joiner unless the alphabet says otherwise.

	The module has no dependencies and uses only the Luau standard library, so
	the same file runs in Roblox and in standalone runtimes such as Lune and
	the Luau CLI.
]=]
local dollcode = {}

--[=[
	@interface Alphabet
	@within dollcode
	.digits { string } -- The glyphs for the digits 1, 2 and 3, in that order.
	.separator string? -- Ends each code point in encoded text. Defaults to U+200D.

	The four glyphs may be any non-empty strings, of any byte length, as long
	as none of them is the beginning of another. That condition is what lets a
	code be read back from left to right in exactly one way.
]=]
export type Alphabet = {
	digits: { string },
	separator: string?,
}

-- A byte trie over the four glyphs. Inner nodes are tables keyed by byte, and
-- a leaf holds the digit value of the glyph that ends there, or SEPARATOR.
type Trie = { [number]: Trie | number }

type Compiled = {
	glyphs: { string },
	separator: string,
	trie: Trie,
}

local SEPARATOR = 0
local ZERO_WIDTH_JOINER = "\u{200D}"
local REPLACEMENT = 0xFFFD
local REPLACEMENT_CHARACTER = utf8.char(REPLACEMENT)
local MAX_CODE_POINT = 0x10FFFF
local FIRST_SURROGATE = 0xD800
local LAST_SURROGATE = 0xDFFF
local MAX_INTEGER = 2 ^ 53 - 1

-- The numerals with `width` digits are the 3^width consecutive values that
-- start at FIRST[width] = (3^width - 1) / 2: one digit covers 1 to 3, two
-- digits cover 4 to 12, three cover 13 to 39. WEIGHT[place] is 3^(place - 1),
-- the weight of a digit counted from the right. 34 digits reach past 2^53.
local MAX_WIDTH = 34
local FIRST: { number } = table.create(MAX_WIDTH)
local WEIGHT: { number } = table.create(MAX_WIDTH)
do
	local first, weight = 0, 1
	for width = 1, MAX_WIDTH do
		first += weight
		FIRST[width] = first
		WEIGHT[width] = weight
		weight *= 3
	end
end

-- Checks an alphabet and builds its trie. Returns nil and a description of
-- the problem when the alphabet cannot be used.
local function compile(alphabet: Alphabet): (Compiled?, string?)
	if type(alphabet) ~= "table" then
		return nil, "alphabet must be a table"
	end

	local digits = alphabet.digits
	if type(digits) ~= "table" or #digits ~= 3 then
		return nil, "alphabet.digits must be a list of exactly 3 glyphs"
	end

	local separator: string = alphabet.separator or ZERO_WIDTH_JOINER

	local names = { "digits[1]", "digits[2]", "digits[3]", "separator" }
	local glyphs: { any } = { digits[1], digits[2], digits[3], separator }
	local owner: { [Trie]: string } = {}
	local trie: Trie = {}

	for index, glyph in glyphs do
		local name = names[index]
		if type(glyph) ~= "string" or glyph == "" then
			return nil, `alphabet.{name} must be a non-empty string`
		end

		local node = trie
		local last = #glyph
		for position = 1, last do
			local byte = string.byte(glyph, position)
			local step = node[byte]
			-- The separator is added last, so a leaf met here is always a digit
			-- and its value is also its index in `names`.
			if position == last then
				if type(step) == "table" then
					return nil, `alphabet.{name} is the beginning of alphabet.{owner[step]}`
				elseif step ~= nil then
					return nil, `alphabet.{name} is the same as alphabet.{names[step]}`
				end
				node[byte] = if index == 4 then SEPARATOR else index
			elseif type(step) == "number" then
				return nil, `alphabet.{names[step]} is the beginning of alphabet.{name}`
			else
				if step == nil then
					step = {}
					node[byte] = step
					owner[step] = name
				end
				node = step
			end
		end
	end

	return {
		glyphs = { glyphs[1], glyphs[2], glyphs[3] },
		separator = separator,
		trie = trie,
	}
end

local DEFAULT_ALPHABET: Alphabet = table.freeze({
	digits = table.freeze({
		"\u{2596}", -- ▖ quadrant lower left
		"\u{2598}", -- ▘ quadrant upper left
		"\u{258C}", -- ▌ left half block
	}),
	separator = ZERO_WIDTH_JOINER,
})

local DEFAULT = assert(compile(DEFAULT_ALPHABET))

-- Compiled alphabets, kept for as long as the caller keeps the alphabet table.
local compiledAlphabets: { [Alphabet]: Compiled } = setmetatable({}, { __mode = "k" }) :: any

-- Returns the compiled form of an alphabet, raising an error in the caller of
-- the public function when the alphabet is not usable.
local function resolve(alphabet: Alphabet?): Compiled
	if alphabet == nil or alphabet == DEFAULT_ALPHABET then
		return DEFAULT
	end

	local known = compiledAlphabets[alphabet]
	if known ~= nil then
		-- The table may have been edited since it was compiled.
		local digits = alphabet.digits
		local glyphs = known.glyphs
		if
			type(digits) == "table"
			and #digits == 3
			and digits[1] == glyphs[1]
			and digits[2] == glyphs[2]
			and digits[3] == glyphs[3]
			and (alphabet.separator or ZERO_WIDTH_JOINER) == known.separator
		then
			return known
		end
	end

	local compiled, problem = compile(alphabet)
	if compiled == nil then
		error(`dollcode: {problem}`, 3)
	end
	compiledAlphabets[alphabet] = compiled
	return compiled
end

-- Appends the glyphs of `value` to `out`, which already holds `count` items,
-- and returns the new count. `value` must be a whole number from 0 to 2^53 - 1.
local function writeNumeral(
	out: { string },
	count: number,
	value: number,
	glyphs: { string }
): number
	if value == 0 then
		return count
	end

	local width = 1
	while width < MAX_WIDTH and FIRST[width + 1] <= value do
		width += 1
	end

	-- Among the numerals of this width, `value` is the one at offset `rest`.
	-- That offset in ordinary base 3, padded to `width` digits, gives the
	-- digits 0 to 2 that select glyphs 1 to 3.
	local rest = value - FIRST[width]
	for place = width, 1, -1 do
		local weight = WEIGHT[place]
		local digit = rest // weight
		rest -= digit * weight
		count += 1
		out[count] = glyphs[digit + 1]
	end
	return count
end

-- Reads the glyph that starts at byte `at`. Returns its digit value (or
-- SEPARATOR) and the index of the byte after it. Returns nil when no glyph
-- starts there.
local function readGlyph(code: string, at: number, trie: Trie): (number?, number)
	local node = trie
	local cursor = at
	while true do
		-- Past the end of the string there is no byte, and the lookup is nil.
		local step = node[string.byte(code, cursor)]
		if step == nil then
			return nil, at
		end
		cursor += 1
		if type(step) == "number" then
			return step, cursor
		end
		node = step
	end
end

--[=[
	@prop alphabet Alphabet
	@within dollcode
	@readonly

	The alphabet used when none is given: ▖ (U+2596), ▘ (U+2598) and ▌
	(U+258C) for the digits 1, 2 and 3, and a zero-width joiner (U+200D) as
	the separator. The table is frozen.
]=]
dollcode.alphabet = DEFAULT_ALPHABET

--[=[
	Checks whether a table can be used as an alphabet.

	```lua
	dollcode.validateAlphabet({ digits = { "1", "2", "3" }, separator = "|" }) --> true
	dollcode.validateAlphabet({ digits = { "a", "ab", "c" } }) --> false, "alphabet.digits[1] is the beginning of alphabet.digits[2]"
	```

	@within dollcode
	@param alphabet Alphabet
	@return boolean -- Whether the alphabet is usable.
	@return string? -- What is wrong with it, when it is not.
]=]
function dollcode.validateAlphabet(alphabet: Alphabet): (boolean, string?)
	local compiled, problem = compile(alphabet)
	return compiled ~= nil, problem
end

--[=[
	Writes a whole number as dollcode. Zero gives an empty string.

	```lua
	dollcode.encodeNumber(12345) --> "▖▘▖▘▖▌▌▖▌"
	```

	Raises an error when `value` is not a whole number from 0 to 2^53 - 1,
	which is the range a Luau number holds exactly.

	@within dollcode
	@param value number
	@param alphabet Alphabet? -- Defaults to `dollcode.alphabet`. The separator is not used.
	@return string
]=]
function dollcode.encodeNumber(value: number, alphabet: Alphabet?): string
	if type(value) ~= "number" or value % 1 ~= 0 or value < 0 or value > MAX_INTEGER then
		error("dollcode: value must be a whole number from 0 to 2^53 - 1", 2)
	end

	local out = {}
	writeNumeral(out, 0, value, resolve(alphabet).glyphs)
	return table.concat(out)
end

--[=[
	Reads a dollcode numeral back into a number. An empty string gives zero.

	```lua
	dollcode.decodeNumber("▖▘▖▘▖▌▌▖▌") --> 12345
	dollcode.decodeNumber("not dollcode") --> nil
	```

	Returns nil when `code` holds anything other than digit glyphs, a separator
	included, or when the number is larger than 2^53 - 1.

	@within dollcode
	@param code string
	@param alphabet Alphabet? -- Defaults to `dollcode.alphabet`.
	@return number?
]=]
function dollcode.decodeNumber(code: string, alphabet: Alphabet?): number?
	if type(code) ~= "string" then
		error("dollcode: code must be a string", 2)
	end

	local trie = resolve(alphabet).trie
	local size = #code
	local at = 1
	local value = 0
	while at <= size do
		local digit, after = readGlyph(code, at, trie)
		if digit == nil or digit == SEPARATOR then
			return nil
		end
		value = value * 3 + digit
		if value > MAX_INTEGER then
			return nil
		end
		at = after
	end
	return value
end

--[=[
	Writes text as dollcode: one numeral per Unicode code point, each followed
	by the separator. An empty string gives an empty string.

	```lua
	dollcode.encode("Hi") --> ▘▖▘▌ and ▌▘▖▌, each followed by a zero-width joiner
	```

	`text` is read as UTF-8. A byte that is not part of well-formed UTF-8 is
	written as U+FFFD, the replacement character, so the function accepts any
	string. Use `utf8.len` beforehand to reject such input instead.

	@within dollcode
	@param text string
	@param alphabet Alphabet? -- Defaults to `dollcode.alphabet`.
	@return string
]=]
function dollcode.encode(text: string, alphabet: Alphabet?): string
	if type(text) ~= "string" then
		error("dollcode: text must be a string", 2)
	end

	local compiled = resolve(alphabet)
	local glyphs = compiled.glyphs
	local separator = compiled.separator
	local size = #text
	local out = {}
	local count = 0
	local from = 1

	while from <= size do
		-- utf8.len stops at the first byte that breaks well-formed UTF-8.
		local _, broken = utf8.len(text, from)
		local upto = if broken == nil then size else broken - 1
		local run = if from == 1 and upto == size then text else string.sub(text, from, upto)

		for _, codePoint in utf8.codes(run) do
			count = writeNumeral(out, count, codePoint, glyphs)
			count += 1
			out[count] = separator
		end

		if broken ~= nil then
			count = writeNumeral(out, count, REPLACEMENT, glyphs)
			count += 1
			out[count] = separator
		end
		from = upto + 2
	end

	return table.concat(out)
end

--[=[
	Reads dollcode text back into a string.

	```lua
	local text, invalid = dollcode.decode(dollcode.encode("Hi")) --> "Hi", 0
	```

	The code is read as a series of groups, each ended by the separator. The
	separator after the last group may be missing. A group with no digits is
	the code point 0.

	A group that cannot be read becomes U+FFFD, the replacement character, and
	is counted in the second return value. That covers a group holding bytes
	that are not glyphs, and a group whose number is not a Unicode scalar value
	(above U+10FFFF, or a surrogate).

	@within dollcode
	@param code string
	@param alphabet Alphabet? -- Defaults to `dollcode.alphabet`.
	@return string -- The decoded text, always well-formed UTF-8.
	@return number -- How many groups could not be read.
]=]
function dollcode.decode(code: string, alphabet: Alphabet?): (string, number)
	if type(code) ~= "string" then
		error("dollcode: code must be a string", 2)
	end

	local compiled = resolve(alphabet)
	local trie = compiled.trie
	local separator = compiled.separator
	local size = #code
	local out = {}
	local count = 0
	local invalid = 0

	local at = 1
	local value = 0
	local pending = false -- whether digits have been read since the last separator

	local function close()
		count += 1
		if value > MAX_CODE_POINT or (value >= FIRST_SURROGATE and value <= LAST_SURROGATE) then
			invalid += 1
			out[count] = REPLACEMENT_CHARACTER
		else
			out[count] = utf8.char(value)
		end
		value = 0
		pending = false
	end

	while at <= size do
		local digit, after = readGlyph(code, at, trie)
		if digit == nil then
			-- Not a glyph: give up on this group and resume after its separator.
			local _, stop = string.find(code, separator, at, true)
			count += 1
			out[count] = REPLACEMENT_CHARACTER
			invalid += 1
			value = 0
			pending = false
			at = if stop == nil then size + 1 else stop + 1
		elseif digit == SEPARATOR then
			close()
			at = after
		else
			-- Past the largest code point the exact value no longer matters.
			value = math.min(value * 3 + digit, MAX_CODE_POINT + 1)
			pending = true
			at = after
		end
	end

	if pending then
		close()
	end

	return table.concat(out), invalid
end

return table.freeze(dollcode)
