.pragma library

// Deliberately limited arithmetic grammar. Never eval(), Function(), or
// execute shell code; a launcher query must not be executable JavaScript.
function calculate(expression) {
    var source = String(expression === undefined || expression === null ? "" : expression)
        .trim().replace(/×/g, "*").replace(/÷/g, "/").replace(/−/g, "-").replace(/π/g, "pi")
    if (!source.length)
        return { ok: false, value: "", error: "Enter an expression" }
    if (source.length > 256)
        return { ok: false, value: "", error: "Expression is too long" }

    var at = 0
    var depth = 0
    var operations = 0

    function fail(message) { throw new Error(message) }
    function checked(value) {
        if (!Number.isFinite(value)) fail("Result is not finite")
        return value
    }
    function count() {
        if (++operations > 128) fail("Expression is too complex")
    }
    function skip() {
        while (at < source.length && /\s/.test(source[at])) at++
    }
    function pop(character) {
        skip()
        if (source[at] !== character) return false
        at++
        count()
        return true
    }
    function nested(parser) {
        if (++depth > 32) fail("Expression is nested too deeply")
        try { return parser() } finally { depth-- }
    }

    function atom() {
        skip()
        if (pop("(")) {
            var group = nested(additive)
            if (!pop(")")) fail("Missing closing parenthesis")
            return group
        }
        var remaining = source.slice(at)
        var number = /^(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?/.exec(remaining)
        if (number) {
            at += number[0].length
            count()
            return checked(Number(number[0]))
        }
        var word = /^[a-zA-Z]+/.exec(remaining)
        if (word) {
            at += word[0].length
            count()
            var name = word[0].toLowerCase()
            if (name === "pi") return Math.PI
            if (name === "e") return Math.E
            if (name === "sqrt") {
                if (!pop("(")) fail("Use sqrt(expression)")
                var radicand = nested(additive)
                if (!pop(")")) fail("Missing closing parenthesis")
                if (radicand < 0) fail("Square root of a negative number")
                return checked(Math.sqrt(radicand))
            }
            fail("Unknown function or constant")
        }
        fail("Expected a number")
    }

    // Powers are right-associative; unary signs bind less tightly than
    // exponentiation: -2^2 = -4, 2^-2 = 0.25, 2^3^2 = 512.
    function power() {
        var value = atom()
        if (pop("^")) value = checked(Math.pow(value, nested(unary)))
        return value
    }

    function unary() {
        if (pop("+")) return nested(unary)
        if (pop("-")) return checked(-nested(unary))
        return power()
    }

    function multiplicative() {
        var value = unary()
        while (true) {
            if (pop("*")) value = checked(value * unary())
            else if (pop("/")) {
                var divisor = unary()
                if (divisor === 0) fail("Division by zero")
                value = checked(value / divisor)
            } else if (pop("%")) {
                var modulus = unary()
                if (modulus === 0) fail("Modulo by zero")
                value = checked(value % modulus)
            } else return value
        }
    }

    function additive() {
        var value = multiplicative()
        while (true) {
            if (pop("+")) value = checked(value + multiplicative())
            else if (pop("-")) value = checked(value - multiplicative())
            else return value
        }
    }

    try {
        var result = checked(additive())
        skip()
        if (at !== source.length) fail("Unexpected character")
        if (result === 0) result = 0
        // Preserve safe integer results and avoid noisy binary artifacts like
        // 0.30000000000000004. Display at most 12 significant digits otherwise.
        var formatted = Number.isSafeInteger(result) ? String(result) : String(Number(result.toPrecision(12)))
        return { ok: true, value: formatted, error: "" }
    } catch (error) {
        return { ok: false, value: "", error: error.message || "Invalid expression" }
    }
}
