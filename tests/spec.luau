--!strict

-- The test cases, independent of any runtime. The runner passes the library
-- in, so this file never has to know how it is required.

type Dollcode = typeof(require("../src"))

local ZWJ = "\u{200D}"
local REPLACEMENT_CHARACTER = "\u{FFFD}"
local MAX_INTEGER = 2 ^ 53 - 1

local PLAIN = { digits = { "1", "2", "3" }, separator = "|" }

-- Turns "2123|3132|" into the default alphabet, so that expected values can
-- be written without invisible characters in this file.
local function glyphs(digits: string): string
	local map = { ["1"] = "\u{2596}", ["2"] = "\u{2598}", ["3"] = "\u{258C}", ["|"] = ZWJ }
	return (string.gsub(digits, ".", map))
end

-- The digit-by-digit method described on the dollcode page: take the value
-- modulo 3, treat a remainder of 0 as the digit 3, and carry on with what is
-- left. The library works from the most significant digit instead, so the two
-- can be checked against each other.
local function referenceNumeral(value: number): string
	local digits = {}
	while value > 0 do
		local digit = value % 3
		if digit == 0 then
			digit = 3
		end
		value = (value - digit) / 3
		table.insert(digits, 1, tostring(digit))
	end
	return table.concat(digits)
end

-- One code point as a group in the PLAIN alphabet.
local function plainGroup(character: string): string
	return referenceNumeral(utf8.codepoint(character)) .. "|"
end

return function(dollcode: Dollcode): (number, { string })
	local passed = 0
	local failures: { string } = {}

	local function test(name: string, body: () -> ...any)
		local ok, problem = pcall(body)
		if ok then
			passed += 1
		else
			table.insert(failures, `{name}: {problem}`)
		end
	end

	local function equal(actual: any, expected: any, what: string?)
		if actual ~= expected then
			error(
				`{what or "value"}: expected {string.format("%q", tostring(expected))}, got {string.format(
					"%q",
					tostring(actual)
				)}`,
				2
			)
		end
	end

	local function raises(body: () -> ...any, fragment: string)
		local ok, problem = pcall(body)
		if ok then
			error("expected an error", 2)
		elseif string.find(tostring(problem), fragment, 1, true) == nil then
			error(`expected an error mentioning "{fragment}", got "{problem}"`, 2)
		end
	end

	test("counts from 1 to 16 as on the dollcode page", function()
		local expected = "1 2 3 11 12 13 21 22 23 31 32 33 111 112 113 121"
		local index = 0
		for numeral in string.gmatch(expected, "%d+") do
			index += 1
			equal(dollcode.encodeNumber(index), glyphs(numeral), `encodeNumber({index})`)
			equal(dollcode.decodeNumber(glyphs(numeral)), index, `decodeNumber of {index}`)
		end
		equal(index, 16)
	end)

	test("encodes and decodes a known number", function()
		equal(dollcode.encodeNumber(12345), glyphs("121213313"))
		equal(dollcode.decodeNumber(glyphs("121213313")), 12345)
	end)

	test("treats zero as the empty numeral", function()
		equal(dollcode.encodeNumber(0), "")
		equal(dollcode.decodeNumber(""), 0)
	end)

	test("matches the digit-by-digit method for small numbers", function()
		for value = 0, 20000 do
			equal(
				dollcode.encodeNumber(value, PLAIN),
				referenceNumeral(value),
				`encodeNumber({value})`
			)
		end
	end)

	test("round-trips numbers around every change of width", function()
		local first = 0
		local weight = 1
		for _ = 1, 34 do
			first += weight
			weight *= 3
			for _, value in { first - 1, first, first + 1 } do
				local code = dollcode.encodeNumber(value, PLAIN)
				equal(code, referenceNumeral(value), `encodeNumber({value})`)
				equal(dollcode.decodeNumber(code, PLAIN), value, `decodeNumber({code})`)
			end
		end
	end)

	test("round-trips the largest supported number", function()
		local code = dollcode.encodeNumber(MAX_INTEGER, PLAIN)
		equal(code, referenceNumeral(MAX_INTEGER))
		equal(#code, 34)
		equal(dollcode.decodeNumber(code, PLAIN), MAX_INTEGER)
	end)

	test("round-trips scattered large numbers", function()
		local value = 1
		while value <= MAX_INTEGER do
			equal(
				dollcode.decodeNumber(dollcode.encodeNumber(value)),
				value,
				`round trip of {value}`
			)
			value = value * 7 + 5
		end
	end)

	test("rejects values that are not whole numbers in range", function()
		local message = "whole number from 0 to 2^53 - 1"
		for _, value in { -1, 1.5, 2 ^ 53, math.huge, -math.huge, 0 / 0 } do
			raises(function()
				dollcode.encodeNumber(value)
			end, message)
		end
		raises(function()
			dollcode.encodeNumber("12" :: any)
		end, message)
	end)

	test("decodeNumber returns nil for anything that is not a numeral", function()
		equal(dollcode.decodeNumber("hello"), nil)
		equal(dollcode.decodeNumber(glyphs("12") .. " "), nil)
		equal(dollcode.decodeNumber(glyphs("12|")), nil, "numeral with a separator")
		equal(dollcode.decodeNumber("124", PLAIN), nil)
		equal(dollcode.decodeNumber("\u{2596}\xE2\x96", nil), nil, "glyph cut short")
	end)

	test("decodeNumber returns nil above 2^53 - 1", function()
		local largest = dollcode.encodeNumber(MAX_INTEGER, PLAIN)
		equal(dollcode.decodeNumber(largest .. "1", PLAIN), nil)
		equal(dollcode.decodeNumber(string.rep("3", 34), PLAIN), nil)
		equal(dollcode.decodeNumber(string.rep("3", 400), PLAIN), nil)
	end)

	test("encodes text one code point per group", function()
		equal(dollcode.encode("Hello"), glyphs("2123|3132|3223|3223|3233|"))
		equal(dollcode.encode("A"), glyphs("1332|"))
		equal(dollcode.encode("A", PLAIN), "1332|")
		equal(dollcode.encode(""), "")
	end)

	test("decodes text", function()
		local text, invalid = dollcode.decode(glyphs("2123|3132|3223|3223|3233|"))
		equal(text, "Hello")
		equal(invalid, 0)

		text, invalid = dollcode.decode("")
		equal(text, "")
		equal(invalid, 0)
	end)

	test("accepts a last group without its separator", function()
		local text, invalid = dollcode.decode(glyphs("2123|3132"))
		equal(text, "He")
		equal(invalid, 0)
	end)

	test("round-trips text in several scripts", function()
		local samples = {
			"The quick brown fox, 0123456789!",
			"na\u{EF}ve fa\u{E7}ade",
			"\u{3053}\u{3093}\u{306B}\u{3061}\u{306F}",
			"\u{1FA86}\u{1F380}\u{1F9F8}",
			"line one\nline two\ttabbed",
			"\u{10FFFF}\u{FFFF}\u{D7FF}\u{E000}\u{80}\u{7F}",
		}
		for _, sample in samples do
			local text, invalid = dollcode.decode(dollcode.encode(sample))
			equal(text, sample)
			equal(invalid, 0)
		end
	end)

	test("round-trips the NUL character as an empty group", function()
		local sample = "a\0b\0"
		local code = dollcode.encode(sample, PLAIN)
		equal(code, plainGroup("a") .. "|" .. plainGroup("b") .. "|")
		local text, invalid = dollcode.decode(code, PLAIN)
		equal(text, sample)
		equal(invalid, 0)
	end)

	test("round-trips every Unicode scalar value", function()
		local block = 4096
		local points = table.create(block)
		for start = 0, 0x10FFFF, block do
			table.clear(points)
			for codePoint = start, math.min(start + block - 1, 0x10FFFF) do
				if codePoint < 0xD800 or codePoint > 0xDFFF then
					table.insert(points, utf8.char(codePoint))
				end
			end
			local sample = table.concat(points)
			local text, invalid = dollcode.decode(dollcode.encode(sample))
			if text ~= sample or invalid ~= 0 then
				error(`block starting at U+{string.format("%04X", start)} did not round-trip`)
			end
		end
	end)

	test("writes bytes that are not UTF-8 as the replacement character", function()
		local replacement = plainGroup(REPLACEMENT_CHARACTER)
		equal(dollcode.encode("a\xFFb", PLAIN), plainGroup("a") .. replacement .. plainGroup("b"))
		equal(dollcode.encode("\xFF", PLAIN), replacement)
		equal(dollcode.encode("\xC3", PLAIN), replacement, "sequence cut short")
		equal(
			dollcode.encode("\xED\xA0\x80", PLAIN),
			string.rep(replacement, 3),
			"encoded surrogate"
		)
		equal(
			dollcode.encode("\xC0\x80z", PLAIN),
			string.rep(replacement, 2) .. plainGroup("z"),
			"overlong form"
		)

		local text, invalid = dollcode.decode(dollcode.encode("\xFFok\xFE\xFDend\x80"))
		equal(text, "\u{FFFD}ok\u{FFFD}\u{FFFD}end\u{FFFD}")
		equal(invalid, 0)
	end)

	test("replaces a group holding bytes that are not glyphs", function()
		local text, invalid = dollcode.decode("oops" .. ZWJ .. glyphs("2123|"))
		equal(text, REPLACEMENT_CHARACTER .. "H")
		equal(invalid, 1)

		text, invalid = dollcode.decode(glyphs("2123|31") .. "x" .. glyphs("32|3223|"))
		equal(text, "H" .. REPLACEMENT_CHARACTER .. "l")
		equal(invalid, 1)

		text, invalid = dollcode.decode(glyphs("2123|") .. "trailing junk")
		equal(text, "H" .. REPLACEMENT_CHARACTER)
		equal(invalid, 1)

		text, invalid = dollcode.decode("1332|9|1332|9", PLAIN)
		equal(text, "A" .. REPLACEMENT_CHARACTER .. "A" .. REPLACEMENT_CHARACTER)
		equal(invalid, 2)
	end)

	test("replaces a group that is not a Unicode scalar value", function()
		local function group(value: number): string
			return dollcode.encodeNumber(value, PLAIN) .. "|"
		end

		local text, invalid =
			dollcode.decode(group(0x10FFFF) .. group(0x110000) .. group(0x41), PLAIN)
		equal(text, "\u{10FFFF}" .. REPLACEMENT_CHARACTER .. "A")
		equal(invalid, 1)

		text, invalid =
			dollcode.decode(group(0xD7FF) .. group(0xD800) .. group(0xDFFF) .. group(0xE000), PLAIN)
		equal(text, "\u{D7FF}" .. string.rep(REPLACEMENT_CHARACTER, 2) .. "\u{E000}")
		equal(invalid, 2)

		text, invalid = dollcode.decode(string.rep("3", 5000) .. "|1332|", PLAIN)
		equal(text, REPLACEMENT_CHARACTER .. "A")
		equal(invalid, 1)
	end)

	test("decoded text is always well-formed UTF-8", function()
		local junk = {
			"\xFF",
			glyphs("3"),
			ZWJ,
			"\xE2\x96",
			"a",
			glyphs("1"),
			"\xE2",
			glyphs("333333333333333"),
		}
		local state = 12345
		for _ = 1, 300 do
			local parts = {}
			for _ = 1, 12 do
				state = (state * 1103515245 + 12345) % 2147483648
				table.insert(parts, junk[state % #junk + 1])
			end
			local text = dollcode.decode(table.concat(parts))
			if utf8.len(text) == nil then
				error("decode returned text that is not UTF-8")
			end
		end
	end)

	test("supports glyphs of several bytes and of different lengths", function()
		local stars = { digits = { "\u{1F31F}", "\u{2B50}", "\u{2728}" }, separator = "\u{B7}" }
		equal(dollcode.encode("A", stars), "\u{1F31F}\u{2728}\u{2728}\u{2B50}\u{B7}")
		equal(dollcode.decode(dollcode.encode("Test \u{1F9F8}!", stars), stars), "Test \u{1F9F8}!")
		equal(dollcode.decodeNumber(dollcode.encodeNumber(12345, stars), stars), 12345)

		local uneven = { digits = { "a", "bb", "ccc" }, separator = ", " }
		equal(dollcode.encode("A", uneven), "accccccbb, ")
		equal(
			dollcode.decode(dollcode.encode("uneven \u{1F380}", uneven), uneven),
			"uneven \u{1F380}"
		)
		equal(dollcode.decodeNumber("abbccc", uneven), 1 * 9 + 2 * 3 + 3)
		equal(dollcode.decodeNumber("abbcc", uneven), nil, "glyph cut short")
	end)

	test("uses the default separator when an alphabet has none", function()
		local digitsOnly = { digits = { "1", "2", "3" } }
		equal(dollcode.encodeNumber(12345, digitsOnly), "121213313")
		equal(dollcode.encode("A", digitsOnly), "1332" .. ZWJ)
		equal(dollcode.decode("1332" .. ZWJ .. "1332", digitsOnly), "AA")
	end)

	test("exposes the default alphabet as a frozen table", function()
		equal(dollcode.alphabet.digits[1], "\u{2596}")
		equal(dollcode.alphabet.digits[2], "\u{2598}")
		equal(dollcode.alphabet.digits[3], "\u{258C}")
		equal(dollcode.alphabet.separator, ZWJ)
		equal(table.isfrozen(dollcode.alphabet), true)
		equal(table.isfrozen(dollcode.alphabet.digits), true)
		equal(dollcode.encode("A", dollcode.alphabet), dollcode.encode("A"))
	end)

	test("validateAlphabet accepts usable alphabets", function()
		equal(dollcode.validateAlphabet(dollcode.alphabet), true)
		equal(dollcode.validateAlphabet(PLAIN), true)
		equal(dollcode.validateAlphabet({ digits = { "a", "bb", "ccc" } }), true)
		equal(dollcode.validateAlphabet({ digits = { "ab", "ac", "ad" }, separator = "b" }), true)
	end)

	test("validateAlphabet explains what is wrong", function()
		local cases: { { any } } = {
			{ "nope", "alphabet must be a table" },
			{ {}, "alphabet.digits must be a list of exactly 3 glyphs" },
			{ { digits = { "1", "2" } }, "alphabet.digits must be a list of exactly 3 glyphs" },
			{
				{ digits = { "1", "2", "3", "4" } },
				"alphabet.digits must be a list of exactly 3 glyphs",
			},
			{ { digits = { "1", "", "3" } }, "alphabet.digits[2] must be a non-empty string" },
			{
				{ digits = { "1", "2", 3 :: any } },
				"alphabet.digits[3] must be a non-empty string",
			},
			{
				{ digits = { "1", "2", "3" }, separator = "" },
				"alphabet.separator must be a non-empty string",
			},
			{
				{ digits = { "1", "2", "3" }, separator = 0 },
				"alphabet.separator must be a non-empty string",
			},
			{
				{ digits = { "a", "a", "c" } },
				"alphabet.digits[2] is the same as alphabet.digits[1]",
			},
			{
				{ digits = { "a", "b", "b" } },
				"alphabet.digits[3] is the same as alphabet.digits[2]",
			},
			{
				{ digits = { "a", "b", "c" }, separator = "c" },
				"alphabet.separator is the same as alphabet.digits[3]",
			},
			{
				{ digits = { "a", "ab", "c" } },
				"alphabet.digits[1] is the beginning of alphabet.digits[2]",
			},
			{
				{ digits = { "ab", "a", "c" } },
				"alphabet.digits[2] is the beginning of alphabet.digits[1]",
			},
			{
				{ digits = { "a", "b", "c" }, separator = "bc" },
				"alphabet.digits[2] is the beginning of alphabet.separator",
			},
			{
				{ digits = { "a", "b", "cd" }, separator = "c" },
				"alphabet.separator is the beginning of alphabet.digits[3]",
			},
			{
				{ digits = { "\u{2596}", "\u{2598}", ZWJ } },
				"alphabet.separator is the same as alphabet.digits[3]",
			},
		}
		for _, case in cases do
			local ok, problem = dollcode.validateAlphabet(case[1])
			equal(ok, false, case[2])
			equal(problem, case[2])
		end
	end)

	test("raises an error when given an unusable alphabet", function()
		local broken = { digits = { "a", "a", "c" } }
		local message = "dollcode: alphabet.digits[2] is the same as alphabet.digits[1]"
		raises(function()
			dollcode.encode("A", broken)
		end, message)
		raises(function()
			dollcode.decode("a", broken)
		end, message)
		raises(function()
			dollcode.encodeNumber(1, broken)
		end, message)
		raises(function()
			dollcode.decodeNumber("a", broken)
		end, message)
	end)

	test("notices an alphabet that was edited after its first use", function()
		local alphabet = { digits = { "1", "2", "3" }, separator = "|" }
		equal(dollcode.encode("A", alphabet), "1332|")

		alphabet.digits[2] = "x"
		alphabet.separator = "/"
		equal(dollcode.encode("A", alphabet), "133x/")

		alphabet.digits[3] = "1"
		raises(function()
			dollcode.encode("A", alphabet)
		end, "alphabet.digits[3] is the same as alphabet.digits[1]")
	end)

	test("rejects arguments that are not strings", function()
		raises(function()
			dollcode.encode(65 :: any)
		end, "text must be a string")
		raises(function()
			dollcode.decode(nil :: any)
		end, "code must be a string")
		raises(function()
			dollcode.decodeNumber(123 :: any)
		end, "code must be a string")
	end)

	test("the module table is frozen", function()
		equal(table.isfrozen(dollcode), true)
	end)

	return passed, failures
end
