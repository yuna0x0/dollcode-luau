/**
 * Type declarations for roblox-ts. The functions are documented in
 * src/init.luau and in README.md.
 */
declare namespace dollcode {
	interface Alphabet {
		/** The glyphs for the digits 1, 2 and 3, in that order. */
		readonly digits: readonly [one: string, two: string, three: string];
		/** Ends each code point in encoded text. Defaults to U+200D. */
		readonly separator?: string;
	}

	/** The alphabet used when none is given. */
	const alphabet: Alphabet;

	/** Checks whether a table can be used as an alphabet. */
	function validateAlphabet(
		alphabet: Alphabet,
	): LuaTuple<[ok: boolean, problem: string | undefined]>;

	/** Writes a whole number from 0 to 2^53 - 1 as dollcode. */
	function encodeNumber(value: number, alphabet?: Alphabet): string;

	/** Reads a dollcode numeral back into a number, or undefined if it is not one. */
	function decodeNumber(code: string, alphabet?: Alphabet): number | undefined;

	/** Writes text as dollcode, one numeral per Unicode code point. */
	function encode(text: string, alphabet?: Alphabet): string;

	/** Reads dollcode text back, with the number of groups that could not be read. */
	function decode(code: string, alphabet?: Alphabet): LuaTuple<[text: string, invalid: number]>;
}

export = dollcode;
