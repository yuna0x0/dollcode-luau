import dollcode from "@rbxts/dollcode";

const [text, invalid] = dollcode.decode(dollcode.encode("Hi"));
assert(text === "Hi" && invalid === 0);

const custom: dollcode.Alphabet = { digits: ["1", "2", "3"], separator: "|" };
const [ok, problem] = dollcode.validateAlphabet(custom);
assert(ok && problem === undefined);
assert(dollcode.decodeNumber(dollcode.encodeNumber(12345, custom), custom) === 12345);
assert(dollcode.decodeNumber("bad", dollcode.alphabet) === undefined);
