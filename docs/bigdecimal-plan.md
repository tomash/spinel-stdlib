# BigDecimal: the plan

Upstream's `packages/bigdecimal/bigdecimal.rb` is "a minimal BigDecimal"
(#4881). It is pure Ruby, sign × digit array × 10^exp, with digits least
significant first. Digits rather than one Integer, because a mantissa
outgrows a 64-bit Integer at 19 digits, and Spinel's Integer only grows past
that under `--int-overflow=promote`. It covers construction from Integer and
String, `+ - * /` (40 significant digits for `/`), comparison, `-@`, `abs`,
`to_f`/`to_i`/`to_s`/`inspect`, and `round` / `floor` / `ceil` / `truncate`
with the seven rounding modes.

`tools/surface.rb` puts it at 64 of 89 CRuby methods missing (some of them
are Numeric's in CRuby). It is the gap that matters most for money
arithmetic, JSON's `decimal_class:`, YAML floats and CSV converters.

## What's missing, grouped by what it needs

1. **Special values.** NaN, +Infinity, -Infinity and -0 need a representation
   (a `@kind` beside `@sign`) and arithmetic rules for them: `nan?`,
   `infinite?` (→ 1 / -1 / nil), `finite?`, `zero?` for -0. Then
   `BigDecimal("NaN")`, `BigDecimal("Infinity")`, division by zero under
   the default mode (→ Infinity), and `0/0` (→ NaN). Everything below
   depends on this.
2. **Precision-taking arithmetic:** `add(v, prec)`, `sub(v, prec)`, `mult(v,
   prec)`, `div(v)` (Integer floor division), `div(v, prec)`, `quo`,
   `remainder`, `%` / `modulo`, `divmod`. `div` with a precision replaces the
   fixed 40 digits with CRuby's rule (digits from the operands' sizes).
3. **Powers and roots:** `**` / `power(n, prec)` (Integer exponent:
   square-and-multiply on digit arrays; negative exponent through `div`),
   `sqrt(n)` (Newton on digit arrays, n significant digits).
4. **Introspection:** `exponent`, `precision`, `scale`, `precision_scale`,
   `n_significant_digits`, `sign` (the BigDecimal::SIGN_* constants), `split`
   → `[sign, "digits", 10, exponent]`, `frac`, `fix`, `to_r`, `to_d`,
   `hash`/`eql?` (so BigDecimals work as Hash keys), `nonzero?`.
5. **Formatting:** `to_s("F")`, `to_s("+")`, `to_s(" ")`, and digit grouping
   `to_s("3F")`, beside the "0.xxxen" form it has.
6. **Global modes:** `BigDecimal.mode(EXCEPTION_*, flag)`,
   `BigDecimal.mode(ROUND_MODE, mode)`, `BigDecimal.limit`,
   `save_rounding_mode { }` / `save_exception_mode { }` / `save_limit { }`.
   These are class-level state; the `save_*` forms are the
   yield-inside-ensure pattern, carried in a local (see
   `zlib.rb`'s `GzipReader.open`).
7. **`bigdecimal/util`:** `Integer#to_d`, `Float#to_d(prec)`,
   `String#to_d`, `Rational#to_d(prec)`, `BigDecimal#to_digits`,
   `nil.to_d`. These are small once 1–4 exist; a separate feature file
   `packages/bigdecimal/bigdecimal/util.rb`.
8. **`BigDecimal(Float, prec)`:** the exact binary value of the Float,
   rounded to prec digits (`Float#to_r`'s numerator/denominator through
   `div`).

## How to measure

ruby/spec `library/bigdecimal` has 282 examples, 310 with shared examples
inlined (`tools/libspec.sh bigdecimal`). Take the baseline first. Then each
group above lands with its examples, and with a snapshot test whose
`.expected` comes from CRuby 4.0.7's real bigdecimal 4.0.1.

## Order

1 → 4 → 2 → 5 → 3 → 6 → 7 → 8. Special values change every operation, and
introspection is what the tests read results through. Each group is a
reviewable PR on its own.

## Progress (2026-11-29)

Each group is a branch of tomash/spinel, stacked in plan order, each with a
snapshot test whose `.expected` is CRuby 4.0.7 + bigdecimal 4.0.1, matched
digit for digit:

| group | branch | test | upstream |
|---|---|---|---|
| 1 special values | `bigdecimal-special` | bigdecimal_special | merged #12891 |
| 4 introspection | `bigdecimal-introspect` | bigdecimal_introspect | merged in #12897 |
| 2 precision arithmetic | `bigdecimal-arith` | bigdecimal_arith | merged in #12897 |
| 5 formatting | `bigdecimal-format` | bigdecimal_format | merged in #12897 |
| 3 powers and roots | `bigdecimal-power` | bigdecimal_power | merged in #12897 |
| 7 bigdecimal/util (+ VpAlloc parser) | `bigdecimal-util` | bigdecimal_util, bigdecimal_huge | merged in #12897 |
| 6 modes, limit, save_*, half:, Rational operands | `bigdecimal-modes` | bigdecimal_mode, bigdecimal_rational | merged #12905 |
| bigdecimal/math + typed digit arrays (19x) | `bigdecimal-fast` | bigdecimal_math | #12909 |

Findings on the way:

- bigdecimal 4.0 moved `power`, `sqrt`, `BigMath.log` and `BigMath.exp` to
  Ruby (`lib/bigdecimal.rb`). They port almost verbatim (loops for
  `Integer#step`, `&` for `allbits?`), so group 3 is the gem's own code and
  agrees with CRuby digit for digit.
- `/` carries max(precision(a), precision(b)) + 16 digits, at least 32
  (`BigDecimal_div2`), not a fixed count; `divmod` answers
  `[Integer, BigDecimal]` in 4.0.
- `BigDecimal(Float)` needs no precision in 4.0 (the shortest decimal).
- The default exception mode raises nothing: `1 / 0` is Infinity, though
  `1 % 0` and `1.divmod(0)` raise ZeroDivisionError.

